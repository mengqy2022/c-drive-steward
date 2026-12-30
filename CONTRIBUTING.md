# 贡献指南

欢迎改进本规则集。由于本 Skill 直接操作个人电脑磁盘，**任何贡献都必须以「不影响日常使用」为前提**。

## 规则优先原则

1. `references/rules-v2.md` 是唯一规则源。要改判据、阈值或流程，先改它并在「版本日志」追加一行；
2. `SKILL.md` 只保留入口与流程骨架，避免与规则文件重复；
3. `references/machine-profile.md` 只记录实测事实，不写推测或编造数值；
4. 改完后运行 `python scripts/validate_skill.py`。

## 硬性禁止项（PR 会被 CI 拒绝）

- `rm -rf`、`del /S /Q`、`Remove-Item -Recurse`
- `Add-Type` 运行时编译代码、`Stop-Process` / `taskkill` 结束用户进程
- 自动删除或永久移除 C 盘源文件（归档脚本只复制、校验、写清单）
- 绕过 Windows safe-delete 或手工操作系统目录
- 删除 / 修改红档清单中的任何条目

## 提交前检查清单

- [ ] `python scripts/validate_skill.py` 通过
- [ ] `python scripts/privacy_check.py` 无本机敏感信息（用户名、主机名、内网 IP、MAC）
- [ ] PowerShell 脚本已做语法解析（未实际执行破坏性动作）
- [ ] 新规则有真实实测依据，已在版本日志注明日期与变更

## 提出新优化建议

在 Issue 中说明：**现象 → 实测数据 → 期望规则变更 → 风险评估**。不接受「一键提速」「清理所有缓存」这类无边界提议。
