#requires -Version 5.1
<#
.SYNOPSIS
    Read-only C-drive inventory for c-drive-steward skill (v2).
.DESCRIPTION
    Reports drive free space and, for explicitly supplied candidate paths, counts files,
    total bytes, last write time, reparse points, and exclusive handle status.
    NEVER moves, modifies, or deletes any file. By default it does NOT recursively scan
    the whole C drive, so normal PC use is unaffected.
.PARAMETER Candidates
    Explicit candidate paths to inspect. Keep the list short (<= 10 recommended).
.PARAMETER IncludeTopLevel
    Opt-in: recursively measure C:\ top-level directory sizes. May take several minutes.
.PARAMETER ReportPath
    Opt-in: write the same UTF-8 text report to a file. Omit for console-only (fully read-only).
#>
[CmdletBinding()]
param(
    [string[]]$Candidates = @(),
    [switch]$IncludeTopLevel,
    [int]$IdleMinutes = 120,
    [string]$ReportPath = ''
)

$ErrorActionPreference = 'Stop'
$lines = New-Object System.Collections.Generic.List[string]
function Add-Line([string]$text) { $lines.Add($text); Write-Output $text }

Add-Line ('=== C 盘只读盘点 ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + ' ===')
Add-Line '本脚本只读取信息，不移动、不修改、不删除任何文件。'

Add-Line ''
Add-Line '--- 磁盘剩余空间 ---'
Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DriveType=3" |
    Sort-Object DeviceID |
    ForEach-Object {
        $free = [math]::Round($_.FreeSpace / 1GB, 2)
        $size = [math]::Round($_.Size / 1GB, 2)
        Add-Line ('{0}  剩余 {1} GB / 总 {2} GB ({3}%)' -f $_.DeviceID, $free, $size, [math]::Round(100 * $_.FreeSpace / $_.Size, 1))
    }

if ($IncludeTopLevel) {
    Add-Line ''
    Add-Line '--- C 盘一级目录体积（递归统计，可能较慢）---'
    Get-ChildItem -LiteralPath 'C:\' -Force -Directory -ErrorAction SilentlyContinue |
        ForEach-Object {
            $items = @(Get-ChildItem -LiteralPath $_.FullName -Recurse -Force -File -ErrorAction SilentlyContinue)
            $sum = ($items | Measure-Object -Property Length -Sum).Sum
            [pscustomobject]@{ Name = $_.Name; Files = $items.Count; GB = [math]::Round([double]$sum / 1GB, 2) }
        } | Sort-Object GB -Descending |
        ForEach-Object { Add-Line ('{0,-28} {1,8} GB   {2,9} 文件' -f $_.Name, $_.GB, $_.Files) }
}

if ($Candidates.Count -gt 0) {
    Add-Line ''
    Add-Line ('--- 候选目录检查（静止阈值 {0} 分钟）---' -f $IdleMinutes)
    $threshold = (Get-Date).AddMinutes(-$IdleMinutes)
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
            } catch { return $false }
            finally { if ($null -ne $stream) { $stream.Dispose() } }
        }
        return $true
    }

    foreach ($candidate in $Candidates) {
        if (-not (Test-Path -LiteralPath $candidate)) {
            Add-Line ('[跳过] 不存在: ' + $candidate)
            continue
        }
        $item = Get-Item -LiteralPath $candidate -Force
        $files = @(Get-ChildItem -LiteralPath $candidate -Recurse -Force -File -ErrorAction SilentlyContinue)
        $bytes = ($files | Measure-Object -Property Length -Sum).Sum
        $newest = if ($files.Count -gt 0) { ($files | Sort-Object LastWriteTime -Descending | Select-Object -First 1).LastWriteTime } else { $item.LastWriteTime }
        $idleOk = $newest -le $threshold
        $links = @(Get-ChildItem -LiteralPath $candidate -Recurse -Force -ErrorAction SilentlyContinue |
            Where-Object { ($_.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0 })
        $linkOk = ($links.Count -eq 0)

        $handleStatus = if (Test-ExclusiveLock $files) { '零独占' } else { '存在独占占用' }

        $green = ($idleOk -and $linkOk -and ($handleStatus -eq '零独占'))
        $tag = if ($green) { '[绿档候选]' } else { '[不满足绿档]' }
        Add-Line ('{0} {1}' -f $tag, $candidate)
        Add-Line ('  文件 {0} / {1} MB / 最后写入 {2} / 静止达标 {3} / 重解析点 {4} / 句柄 {5}' -f
            $files.Count, [math]::Round([double]$bytes / 1MB, 2), $newest.ToString('yyyy-MM-dd HH:mm'), $idleOk, $links.Count, $handleStatus)
    }
}

if ($ReportPath) {
    $dir = Split-Path -Parent $ReportPath
    if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    [System.IO.File]::WriteAllText($ReportPath, ($lines -join [Environment]::NewLine), (New-Object System.Text.UTF8Encoding($false)))
    Add-Line ('报告已写入: ' + $ReportPath)
}
