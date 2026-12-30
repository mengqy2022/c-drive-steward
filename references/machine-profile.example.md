# 本机画像与实战记录（模板）

> 用途：给后续清理轮次提供「已确认事实」，避免重复试错。
> 本文件是**脱敏模板**。请复制为 `machine-profile.example.md` 同目录下的 `machine-profile.md` 填写本机真实值；该文件已被 `.gitignore` 排除，**不会进入 Git 仓库**。
> 本文件只记实测结论，不编造数值；每次实战后追加新条目。

## 1. 磁盘与关键路径（按本机实际填写）

- 系统：Windows 11，用户目录 `C:\Users\<用户名>`
- 主工作盘：`<工作盘>:\<项目目录>\`（如有独立 Git 规则的项目目录，注明不归本 skill 管辖）
- 归档根目录：`<归档盘>:\TempArchive\YYYYMMDD\`（回滚保险，保留 30～60 天，建议上限 20GB）
- 临时目录：`TEMP` / `TMP` 已重定向到 `<数据盘>:\Temp`
- Skill 实体目录：`<数据盘>:\<应用目录>\skills\c-drive-steward`（由 `C:\Users\<用户名>\.workbuddy\skills\c-drive-steward` Junction 指向）
- VS 临时缓存真实落点：`<数据盘>:\Temp\<VS 临时目录>`（由 `C:\Users\<用户名>\AppData\Local\Temp\<VS 临时目录>` Junction 指向）
- 微信缓存真实落点：`<数据盘>:\<微信数据目录>\xwechat`（由 `C:\Users\<用户名>\AppData\Roaming\Tencent\xwechat` Junction 指向）
- 网盘同步空间：`<数据盘>:\<同步目录>`（桌面 Junction 指向）
- 独占检测：优先脚本内置纯 .NET `FileShare.None` 抽样探测（零外部进程、毫秒级）；外部句柄工具仅作单次复核备用，路径自行配置。

> 若本机 Junction 目标目录需要额外红档保护，运行归档脚本时通过 `-RedExtraPrefixes` 传入，例如：
> ```
> .\scripts\archive_batch.ps1 -ItemsFile <清单.json> -Execute -RedExtraPrefixes '<数据盘>:\<微信数据目录>','<数据盘>:\<同步目录>'
> ```

## 2. 已确认的长期跳过项（每轮不再重复扫描提案）

| 项 | 原因 | 处理方式 |
|---|---|---|
| `.codex` 历史会话 | 用户明确要保留旧对话 | 红档锁死 |
| 输入法 mmap 模型 | 守护进程重建、独占持有 | 长期跳过，不改自启 |
| `pnpm-cache` | 含 npm 标准符号链接，普通复制会膨胀 | 不纳入普通归档；如必须处理仅用 7z |
| `C:\Windows\SoftwareDistribution\Download` | 系统目录受 safe-delete 保护 | 交系统自带「磁盘清理 → 清理系统文件」 |

## 3. 反复重建项（触发「复发 ≥2 次改源头」）

| 项 | 归档次数 | 状态与下一步 |
|---|---|---|
| VS 扩展/组件解压缓存 | 达到 2 次即转源头 | 用 Junction 把旧路径透明指向数据盘；`TEMP`/`TMP` 已重定向但程序仍显式写旧路径时，改 Junction 而非改环境变量 |
| 微信 `xwechat` 缓存 | 达到 2 次即转源头 | 做 Junction 前须微信完全退出；若 C 盘仍重建说明联接失效需重做 |

## 4. 已落地持久方案（不要重复实施）

1. `TEMP` / `TMP` 用户级 + 进程级 → `<数据盘>:\Temp`（注销重登后生效）
2. 桌面网盘同步目录 Junction → `<数据盘>:\<同步目录>`
3. `AppData\Roaming\Tencent\xwechat` Junction → `<数据盘>:\<微信数据目录>\xwechat`
4. `.workbuddy\skills\c-drive-steward` Junction → Skill 实体目录
5. VS 临时目录 Junction → `<数据盘>:\Temp\<VS 临时目录>`

**保留的回滚备份（确认无误后由用户手工移入回收站）**：在此逐条记录本机 `.bak` 路径与大小。

## 5. 环境限制与本工具坑

- 本机安全策略可能拦截 `Add-Type` 运行时编译 .NET 代码（回收站 API 调用失败）；算哈希用 `[System.Security.Cryptography.SHA256]::Create()` 等静态 .NET 类，不用 `Add-Type`。
- `C:\Windows` 下目录受 safe-delete 保护，trash failed 时不绕过。
- 磁盘剩余空间在移除源后可能短时不变（统计延迟），用 WMI 复核。
- `Copy-Item -LiteralPath (Join-Path $src '*')` 不展开通配符，改用 `Get-ChildItem -LiteralPath $src -Force | Copy-Item -Destination $dst -Recurse -Force`。
- Windows 11 默认由 Windows Terminal 托管 PowerShell，`-WindowStyle Hidden` 无效；本 skill 不留常驻后台。
- 同一 PowerShell 命令内连续多次启动外部句柄工具可能被环境硬终止；全量句柄快照耗时过长。故独占检测改为脚本内置纯 .NET `FileShare.None` 抽样探测。

## 6. 已验证的回滚方法

- 普通归档：`Move-Item` 把 `<归档盘>:\TempArchive\YYYYMMDD\<item>` 移回 `MANIFEST.json` 记录的 `source`。
- 微信 Junction：先确认微信完全退出 → `Remove-Item` 删 Junction（**不加 `-Recurse`**）→ 把数据盘目录移回原路径。
