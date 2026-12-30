<div align="center">

# 🧭 c-drive-steward

### 个人 Windows 电脑的 C 盘治理规则集与 WorkBuddy Skill · 从「反复清理」到「源头托管」

> **少搬一次，多治一次根；只归档，不删数据；不影响日常使用。**

![Version](https://img.shields.io/badge/Rules-v2.1-8250df?style=for-the-badge)
![Platform](https://img.shields.io/badge/Windows-11-0078d4?style=for-the-badge&logo=windows11)
![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391fe?style=for-the-badge&logo=powershell)
![CI](https://img.shields.io/badge/CI-validate.yml-2ea043?style=for-the-badge&logo=githubactions)
![License](https://img.shields.io/badge/License-MIT-0969da?style=for-the-badge)

<br>

| 🟢 绿档一键授权 | 🟡 黄档逐项确认 | 🔴 红档永不触碰 |
|:---:|:---:|:---:|
| 静止 >120 分钟 · 零独占<br>无符号链接 · 非红档 | 需人工判断用途<br>需关闭程序或改设置 | 系统目录 · 聊天记录<br>历史会话 · 联接目标 |

</div>

> [!IMPORTANT]
> **`references/rules-v2.md` 是唯一规则源。** 后续所有 C 盘诊断、归档与优化只按此文件执行，不再另立口径。

> [!WARNING]
> **零影响承诺**：默认只读；永不删除个人数据、永不结束用户进程、永不留常驻后台、永不绕过 Windows 安全保护。归档脚本**绝不自动移除源文件**。

---

## 📑 目录

- [✨ 设计动机与版本演进](#-设计动机与版本演进)
- [🧭 工作流程决策图](#-工作流程决策图)
- [🗺️ 已落地的持久重定向架构](#-已落地的持久重定向架构)
- [🟢🟡🔴 三级分类速查](#-三级分类速查)
- [📦 项目结构](#-项目结构)
- [🚀 安装与快速开始](#-安装与快速开始)
- [🛡️ 零影响安全模型](#-零影响安全模型)
- [📊 实测记录](#-实测记录)
- [🔧 校验与发布前隐私检查](#-校验与发布前隐私检查)
- [🗺️ 路线图](#-路线图)
- [🤝 贡献与许可](#-贡献与许可)

---

## ✨ 设计动机与版本演进

v1 的规则足够安全（多轮实战零误删），但暴露出三个真实痛点：**同一目录反复搬、校验副本占双份空间、每轮都要人工来回盯**。v2 针对这三点做了结构性改造：

```text
  v1「搬了又涨」                              v2「治本 + 零双份」
  ─────────────────────────                   ─────────────────────────
  Temp\cb4sa2te 归档 ×4 次        ──►        复发 ≥2 次 → Junction 改源头
  .verify 全量副本 (双份占用)     ──►        直写最终归档 + MANIFEST.json
  逐项人工确认每轮重复            ──►        绿档打包授权 / 黄档逐项 / 红档锁死
  抽检哈希覆盖有限               ──►        文件数+字节全核对 + ≥50MB 全量 SHA256
  回滚路径靠手写记录             ──►        清单内 rollback 字段一键还原
```

| 维度 | v1（11-28 ~ 12-24） | v2（当前） |
|---|---|---|
| 清理策略 | 周期性归档缓存 | **复发 ≥2 次转持久重定向** |
| 校验方式 | `.verify` 全量副本 + 抽样哈希 | **直写归档 + `MANIFEST.json` 清单** |
| 空间开销 | 归档 + 校验副本 = 2 倍 | **1 倍，无孤儿副本** |
| 确认成本 | 每轮逐项确认 | **绿档打包 / 黄档逐项 / 红档排除** |
| 删除权 | 脚本移除源 | **脚本永不移除源，用户手工移入回收站** |

---

## 🧭 工作流程决策图

```mermaid
flowchart TD
    A[用户提出 C 盘相关请求] --> B{意图判断}
    B -->|只看空间 / 怎么又涨了| C[只读盘点 scan_readonly.ps1]
    B -->|清理 / 归档 / 处理| C
    B -->|系统目录 / 更新缓存| Z[仅给系统自带入口<br/>设置 → 系统 → 存储 → 临时文件]
    B -->|聊天记录 / .codex 历史| R[拒绝直接操作<br/>指引应用自带存储管理]

    C --> D[绿 / 黄 / 红 分级贴签]
    D --> R2[红档立即排除 · 长期跳过项单列]
    D --> E[静止 >120 分钟 + 零独占句柄 + 无符号链接]
    E -->|任一不满足| S[跳过 · 不结束进程]
    E -->|全部满足| F[列出完整路径清单 + ⚠️ 风险提示]
    F --> G[等待用户明确确认]
    G -->|未确认| STOP[停止 · 不动任何文件]
    G -->|已确认| H[复制到 E:/TempArchive/YYYYMMDD<br/>每批 ≤10 项]
    H --> I[文件数 + 总字节 + ≥50MB SHA256 + 5% 抽检]
    I -->|校验失败| KEEP[源文件保持原样 · 禁止移除]
    I -->|校验通过| J[写入 MANIFEST.json<br/>输出回滚命令]
    J --> USER[用户核对后在资源管理器手动移入回收站]
    J --> REC{同一目录累计归档 ≥2 次?}
    REC -->|是| FIX[提案 Junction / 环境变量 / 应用设置<br/>从源头根治]
```

---

## 🗺️ 已落地的持久重定向架构

所有「C 盘入口」路径保持不变，程序照常写入；数据通过 NTFS 目录联接（Junction）透明落到数据盘。**图中路径均为脱敏示意**，本机真实路径记录在不入库的 `references/machine-profile.md` 中。

```mermaid
flowchart LR
    subgraph C["C 盘（入口不变，几乎不占空间）"]
        C1[".../AppData/Local/Temp"]
        C2[".../AppData/Roaming/Tencent/xwechat"]
        C3[".../.workbuddy/skills/c-drive-steward"]
        C4["Desktop/百度网盘同步空间"]
    end
    subgraph E["数据盘（真实数据落点 · 路径已脱敏）"]
        E1["数据盘:/Temp"]
        E2["数据盘:/Temp/VS临时缓存"]
        E3["数据盘/微信数据目录/xwechat"]
        E4["数据盘/应用目录/skills/c-drive-steward"]
        E5["数据盘/网盘同步目录"]
    end
    C1 -->|"TEMP / TMP 环境变量"| E1
    C1 -->|"Junction · 2026-12-30"| E2
    C2 -->|"Junction · 2026-12-22"| E3
    C3 -->|"Junction · 2026-12-30"| E4
    C4 -->|"Junction · 2026-12-07"| E5
```

> **为什么 VS 缓存要用 Junction**：`TEMP`/`TMP` 早已指向数据盘的 Temp 目录，但 VS 仍显式写 `C:\...\Temp\cb4sa2te` 这类旧路径（曾反复归档 4 次）。对这种硬编码旧路径，Junction 是零侵入的根治解法——不必改 VS 设置，也不影响其运行。

---

## 🟢🟡🔴 三级分类速查

| 级别 | 大白话 | 专业判据 | 授权方式 |
|:---:|---|---|---|
| 🟢 **绿档** | 确认是临时垃圾或旧版本，静止很久、没人占用 | 缓存/临时/旧版残留 + 静止 **>120 分钟** + `FileShare.None` 零独占探测 + 0 重解析点 + 非红档 | **打包一次确认**，仍每批 ≤10 项 |
| 🟡 **黄档** | 拿不准还要不要，或要关软件/改设置才能动 | 近期下载、旧归档、应用持有缓存、用途待判断 | **逐项确认** |
| 🔴 **红档** | 系统命根子和重要记录，任何情况下不碰 | 见下方禁止清单 | **永不处理** |

<details>
<summary>🔴 点击展开完整红档禁止清单（含原因）</summary>

| 禁止对象 | 原因 |
|---|---|
| `C:\Windows`、`WinSxS`、`SoftwareDistribution\Download` | 系统目录受 safe-delete 保护；更新缓存走系统自带「磁盘清理 → 清理系统文件」 |
| `pagefile.sys`、`hiberfil.sys` | 页面文件 / 休眠文件，删除会导致系统异常或无法休眠 |
| `C:\Program Files`、`C:\Program Files (x86)` 主程序 | 已安装程序本体 |
| `C:\Users\<用户名>\AppData` **整体** | 只允许动其中已逐项识别的具体缓存子目录 |
| `.codex` 历史会话（`sessions`、sqlite） | 用户明确要求保留旧对话 |
| 微信聊天记录本体、`Documents\WeChat Files`、`xwechat_files` | 直接删目录会损坏记录，须用微信自带「存储空间」 |
| 系统还原点、恢复分区 | 系统兜底保险 |
| Junction 的**目标目录** | 是数据真实落点，不是垃圾；删联接用 `Remove-Item` 且**勿加 `-Recurse`** |
| 含符号链接目录（如 `pnpm-cache`） | 普通复制会展开链接，483MB 可膨胀到 2.5GB；仅可 7z 或跳过 |
| 未达静止 / 零占用的活跃缓存 | 归档后会被重建，纯属白搬 |

</details>

---

## 📦 项目结构

```text
c-drive-steward/
├── SKILL.md                          # Skill 入口：触发条件、零影响底线、七步流程
├── README.md                         # 本说明
├── CONTRIBUTING.md                   # 规则迭代与贡献流程
├── LICENSE                           # MIT
├── .gitignore                        # 排除本地状态、报告、个人数据
├── .github/
│   ├── workflows/validate.yml        # CI：结构校验 + 红线检查 + PowerShell 语法
│   └── pull_request_template.md      # PR 模板
├── references/
│   ├── rules-v2.md                   # ★ 唯一规则源（绿黄红、七步、版本日志）
│   ├── machine-profile.md            # 本机画像、已落地方案、历史教训
│   └── manifest-template.json        # MANIFEST.json 的 JSON Schema
├── scripts/
│   ├── scan_readonly.ps1             # 只读盘点（默认不递归扫全盘）
│   ├── archive_batch.ps1             # 默认试运行的复制/校验/归档助手
│   ├── validate_skill.py             # 结构与安全红线校验器
│   └── privacy_check.py              # 上传前隐私脱敏检查
└── assets/
    └── REPORT-TEMPLATE.md            # 大白话版 / 专业版双版本报告模板
```

---

## 🚀 安装与快速开始

### 1. 安装为 WorkBuddy Skill

将仓库放到用户级 skills 目录，使 `SKILL.md` 位于：

```text
%USERPROFILE%\.workbuddy\skills\c-drive-steward\SKILL.md
```

也可以克隆到任意目录后建立目录联接（既不占 C 盘，又保留单点源码）：

```powershell
New-Item -ItemType Junction `
  -Path "$env:USERPROFILE\.workbuddy\skills\c-drive-steward" `
  -Target "E:\your-clone\c-drive-steward"
```

安装后，提出「清理 C 盘」「归档缓存」「看看 C 盘怎么又涨了」等请求即可自动触发。

### 2. 只读盘点（不改任何文件）

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\scan_readonly.ps1 `
  -Candidates 'C:\Users\<用户名>\AppData\Local\Temp\cb4sa2te'
```

### 3. 归档试运行 → 确认后执行

```powershell
# 试运行：只打印各候选项是否通过安全门槛，不复制、不写入
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\archive_batch.ps1 -ItemsFile .\approved-items.json

# 确认清单无误后：复制 + 校验 + 写 MANIFEST.json（源仍保留在 C 盘）
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\archive_batch.ps1 -ItemsFile .\approved-items.json -Execute
```

`approved-items.json` 格式：

```json
[
  {
    "source": "C:\\Users\\<用户名>\\AppData\\Local\\Temp\\cb4sa2te",
    "item": "Temp_VS_InstallerCache"
  }
]
```

核对生成的 `MANIFEST.json` 后，由用户在资源管理器中手动把源移入回收站；回滚命令已写在 `rollback` 字段。

---

## 🛡️ 零影响安全模型

| 承诺 | 实现护栏 |
|---|---|
| 只归档，不删个人数据 | 复制到 `E:\TempArchive\YYYYMMDD\` + `MANIFEST.json`，随时可回滚 |
| 不拖慢电脑 | 默认只读盘点，不递归扫全盘；无常驻进程 / 计划任务 |
| 不打断正在运行的程序 | 不结束任何进程；独占句柄或活跃写入一律跳过 |
| 校验不过不动源 | 文件数 + 总字节全核对，≥50MB 全量 SHA256，小文件 5% 分层抽检 |
| 不占双份空间 | v2 取消 `.verify` 全量副本，直写最终归档 + 清单 |
| 不绕过系统保护 | `C:\Windows`、safe-delete、系统还原点交系统自带工具 |
| 破坏性动作归用户 | `archive_batch.ps1` 默认 DryRun，加 `-Execute` 也**不移除源** |
| 复发治本 | 同一目录归档 ≥2 次，转 Junction / 环境变量 / 应用设置 |

<details>
<summary>📟 点击展开真实只读盘点输出（2026-12-30）</summary>

```text
=== C 盘只读盘点 2026-12-30 10:49:23 ===
本脚本只读取信息，不移动、不修改、不删除任何文件。

--- 磁盘剩余空间 ---
C:  剩余 39.58 GB / 总 200.01 GB (19.8%)
E:  剩余 461.85 GB / 总 976.56 GB (47.3%)

--- 候选目录检查（静止阈值 1 分钟）---
[绿档候选] C:\Users\<用户名>\AppData\Local\Temp\cb4sa2te
  文件 642 / 1804.03 MB / 最后写入 2026-12-30 10:22 / 静止达标 True / 重解析点 0 / 句柄 零独占
```

</details>

---

## 📊 实测记录

| 日期 | 事件 | 结果 |
|---|---|---|
| 11-28 | 规则 v1 建立 + `TEMP`/`TMP` 重定向到数据盘 | C 盘 Temp 从 2.61GB → 0.01GB |
| 12-02 | 微信缓存归档后发现自动重建 | 证实缓存类必须 Junction；`pnpm-cache` 符号链接展开 483MB → 2.5GB 教训入库 |
| 12-07 | 桌面网盘同步目录 Junction | 绕开失效 `.lnk`，双击直达 |
| 12-22 | 微信 `xwechat` Junction | 缓存持续落数据盘，不再回涨 |
| 12-24 | `.verify` 全量副本 4.81GB 被安全策略拦住 | 促成 v2 取消双份副本，改 `MANIFEST.json` |
| 12-30 | 规则固化为 Skill v2；Skill 与 VS `cb4sa2te` 两处 Junction | 642 文件 / 1,891,664,075 字节校验一致，最大 10 文件 SHA256 一致；VSCode 使用后联接完好、C 盘无异常回落 |

---

## 🔧 校验与发布前隐私检查

```bash
# 结构、JSON、绿黄红分级、脚本安全红线校验（本地与 CI 通用）
python scripts/validate_skill.py

# 发布前检查：本机用户名、主机名、内网 IP、MAC 及本机专属绝对路径指纹
python scripts/privacy_check.py
```

`privacy_check.py` 只报告不修改文件；如命中敏感信息，请先把 `references/machine-profile.md` 中的本机路径脱敏为 `<用户名>` 后再提交。

---

## 🗺️ 路线图

- [x] v2.0 唯一规则源、绿黄红分级、七步流程、`MANIFEST.json`、CI 校验
- [x] v2.1 Skill 实体与 VS 临时目录 Junction 根治、隐私检查脚本
- [ ] 月度只读趋势快照（一级目录体积自动对比）
- [ ] 复发自动计数与「改源头」建议模板
- [ ] 报告导出为单文件自包含 HTML（大白话 / 专业版切换）
- [ ] 多机器配置模板（把路径与阈值抽成 `local-overrides.json`）

---

## 🤝 贡献与许可

规则演进方式见 [`CONTRIBUTING.md`](CONTRIBUTING.md)：**先改 `references/rules-v2.md` 并记版本日志 → 再改实现 → 跑 `validate_skill.py` 与 `privacy_check.py` → 提交 PR**。

本仓库以 [MIT License](LICENSE) 发布，可自由使用、修改与分发；但请保留安全模型与红档约束，不要删减零影响护栏。

<br>

<div align="center">
  <sub>用系统自带工具，把电脑问题变成照着点就能解决的一二三步 · Made for daily PC use</sub>
</div>
