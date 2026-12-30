#requires -Version 5.1
<#
.SYNOPSIS
    Copy-verify-archive helper for c-drive-steward skill (v2). Dry-run by default.
.DESCRIPTION
    Reads a JSON list of approved items, enforces hard safety gates (Red tier, idle time,
    exclusive handles, symlinks, batch size <= 10), copies into E:\TempArchive\YYYYMMDD\
    (never a separate .verify duplicate), verifies counts/bytes/hashes, writes MANIFEST.json,
    and prints the rollback command.

    IMPORTANT: This script NEVER removes the C-drive source. After reviewing MANIFEST.json,
    the user manually removes the source via Windows Explorer / Recycle Bin. This keeps the
    destructive step fully under user control and avoids bypassing Windows safe-delete.
.PARAMETER ItemsFile
    UTF-8 JSON array: [{"source":"C:\\...","item":"ShortName"}, ...]
.PARAMETER RedExtraPrefixes
    Machine-specific Junction target directories to add to the Red tier (never archived).
    Keep real local paths out of this public script; pass them at runtime instead.
.PARAMETER Execute
    Opt-in switch. Without it, only a dry-run proposal is printed.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$ItemsFile,
    [string]$Batch = (Get-Date -Format 'yyyyMMdd'),
    [string]$ArchiveRoot = 'E:\TempArchive',
    [int]$IdleMinutes = 120,
    [int]$HashThresholdMB = 50,
    [int]$SamplePercent = 5,
    [string[]]$RedExtraPrefixes = @(),
    [switch]$Execute
)

$ErrorActionPreference = 'Stop'

$profileRoot = $env:USERPROFILE
$redPrefixes = @(
    'C:\Windows',
    'C:\Program Files',
    'C:\Program Files (x86)',
    (Join-Path $profileRoot '.codex'),
    (Join-Path $profileRoot 'Documents\WeChat Files')
) + $RedExtraPrefixes
$redExact = @(
    (Join-Path $profileRoot 'AppData'),
    (Join-Path $profileRoot 'AppData\Roaming\Tencent\xwechat')
)

function Get-Sha256([string]$path) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $stream = [System.IO.File]::OpenRead($path)
        try { return ([BitConverter]::ToString($sha.ComputeHash($stream))).Replace('-', '').ToLowerInvariant() }
        finally { $stream.Dispose() }
    }
    finally { $sha.Dispose() }
}

function Test-RedTier([string]$path) {
    $normalized = $path.TrimEnd('\')
    foreach ($exact in $redExact) { if ($normalized -ieq $exact.TrimEnd('\')) { return $true } }
    foreach ($prefix in $redPrefixes) { if ($normalized.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase)) { return $true } }
    if ($normalized -match '\\pagefile\.sys$|\\hiberfil\.sys$|\\pnpm-cache$|\\\.verify$') { return $true }
    return $false
}

# Pure .NET exclusive-lock probe: no external process, no file modification.
# Samples the 20 largest and 10 newest files; any FileShare.None failure means locked.
function Test-ExclusiveLock([object[]]$files) {
    if ($files.Count -eq 0) { return $true }
    $sample = @(
        @($files | Sort-Object Length -Descending | Select-Object -First 20) +
        @($files | Sort-Object LastWriteTime -Descending | Select-Object -First 10)
    ) | Sort-Object FullName -Unique
    foreach ($f in $sample) {
        $stream = $null
        try {
            $stream = [System.IO.File]::Open($f.FullName, [System.IO.FileMode]::Open,
                [System.IO.FileAccess]::Read, [System.IO.FileShare]::None)
        } catch {
            return $false
        } finally {
            if ($null -ne $stream) { $stream.Dispose() }
        }
    }
    return $true
}

$items = @(Get-Content -LiteralPath $ItemsFile -Raw -Encoding UTF8 | ConvertFrom-Json)
if ($items.Count -gt 10) { throw ('每批最多 10 项，当前为 ' + $items.Count + ' 项；请拆分批次。') }

$mode = if ($Execute) { '执行归档（不移除源）' } else { '试运行（不复制、不写入）' }
Write-Output ('=== c-drive-steward v2 批次 ' + $Batch + ' | ' + $mode + ' ===')
if (-not $Execute) { Write-Output '加 -Execute 才会真正复制并生成 MANIFEST.json。' }

$threshold = (Get-Date).AddMinutes(-$IdleMinutes)
$okCount = 0

foreach ($entry in $items) {
    $src = [string]$entry.source
    $name = [string]$entry.item
    Write-Output ''
    Write-Output ('--- ' + $name + ' : ' + $src + ' ---')

    if (-not (Test-Path -LiteralPath $src)) { Write-Output '[跳过] 源路径不存在'; continue }
    if (Test-RedTier $src) { Write-Output '[跳过] 命中红档，永不处理'; continue }

    $srcItem = Get-Item -LiteralPath $src -Force
    if (($srcItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { Write-Output '[跳过] 源为链接/Junction'; continue }

    $files = @(Get-ChildItem -LiteralPath $src -Recurse -Force -File -ErrorAction SilentlyContinue)
    $links = @(Get-ChildItem -LiteralPath $src -Recurse -Force -ErrorAction SilentlyContinue |
        Where-Object { ($_.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0 })
    if ($links.Count -gt 0) { Write-Output ('[跳过] 含 ' + $links.Count + ' 个重解析点/符号链接'); continue }

    $newest = if ($files.Count -gt 0) { ($files | Sort-Object LastWriteTime -Descending | Select-Object -First 1).LastWriteTime } else { $srcItem.LastWriteTime }
    if ($newest -gt $threshold) { Write-Output ('[跳过] 未静止 ' + $IdleMinutes + ' 分钟，最后写入 ' + $newest.ToString('yyyy-MM-dd HH:mm')); continue }

    if (-not (Test-ExclusiveLock $files)) {
        Write-Output '[跳过] 检测到独占占用（FileShare.None 探测），请关闭对应程序后重试'
        continue
    }

    $dst = Join-Path (Join-Path $ArchiveRoot $Batch) $name
    if (Test-Path -LiteralPath $dst) { Write-Output ('[跳过] 归档目标已存在，拒绝覆盖: ' + $dst); continue }

    $bytes = [long](($files | Measure-Object -Property Length -Sum).Sum)
    Write-Output ('[通过全部门槛] 文件 ' + $files.Count + ' / ' + [math]::Round($bytes / 1MB, 2) + ' MB → ' + $dst)
    $okCount++
    if (-not $Execute) { continue }

    $parent = Split-Path -Parent $dst
    if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    Get-ChildItem -LiteralPath $src -Force | Copy-Item -Destination $dst -Recurse -Force

    $dstFiles = @(Get-ChildItem -LiteralPath $dst -Recurse -Force -File -ErrorAction SilentlyContinue)
    $dstBytes = [long](($dstFiles | Measure-Object -Property Length -Sum).Sum)
    $verified = ($dstFiles.Count -eq $files.Count) -and ($dstBytes -eq $bytes)

    $hashes = @{}
    $large = @($dstFiles | Where-Object { $_.Length -ge ($HashThresholdMB * 1MB) })
    foreach ($f in $large) {
        $rel = $f.FullName.Substring($dst.Length).TrimStart('\')
        $hashes[$rel] = Get-Sha256 $f.FullName
    }
    $small = @($dstFiles | Where-Object { $_.Length -lt ($HashThresholdMB * 1MB) })
    $sampleCount = [math]::Max(1, [math]::Ceiling($small.Count * $SamplePercent / 100.0))
    foreach ($f in ($small | Sort-Object { Get-Random } | Select-Object -First $sampleCount)) {
        $rel = $f.FullName.Substring($dst.Length).TrimStart('\')
        $hashes[$rel] = Get-Sha256 $f.FullName
    }
    # 抽检文件也需与源文件哈希一致
    foreach ($rel in @($hashes.Keys)) {
        $sourceFile = Join-Path $src $rel
        if ((Test-Path -LiteralPath $sourceFile) -and ((Get-Sha256 $sourceFile) -ne $hashes[$rel])) { $verified = $false }
    }

    $rollback = "Move-Item -LiteralPath '$dst' -Destination '$src'"
    $manifest = [ordered]@{
        schema_version = '1.0'
        batch          = $Batch
        item           = $name
        source         = $src
        archive        = $dst
        files          = $files.Count
        bytes          = $bytes
        hash_policy    = ('all files count+bytes; >={0}MB full SHA256; small files {1}% stratified' -f $HashThresholdMB, $SamplePercent)
        hashes         = $hashes
        verified       = $verified
        archived_at    = (Get-Date).ToString('o')
        rollback       = $rollback
    }
    [System.IO.File]::WriteAllText((Join-Path $dst 'MANIFEST.json'),
        ($manifest | ConvertTo-Json -Depth 6), (New-Object System.Text.UTF8Encoding($false)))

    if ($verified) {
        Write-Output '[归档与校验通过] 源文件仍在 C 盘，未执行任何删除。'
        Write-Output ('核对 MANIFEST.json 后，请在资源管理器中手动将源移入回收站；回滚命令: ' + $rollback)
    } else {
        Write-Output '[校验失败] 源文件保持原样，禁止移除；请人工排查后重新运行。'
    }
}

Write-Output ''
Write-Output ('=== 批次结束：通过 ' + $okCount + ' / ' + $items.Count + ' 项 ===')
