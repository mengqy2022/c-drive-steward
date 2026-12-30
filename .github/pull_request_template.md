## 变更类型

- [ ] 规则判据 / 阈值调整（`references/rules-v2.md`）
- [ ] 本机画像 / 历史教训更新（`references/machine-profile.md`）
- [ ] 脚本或校验器改进（`scripts/`）
- [ ] 文档 / README / CI 配置

## 依据与实测数据

<!-- 写明现象、实测数值与来源，禁止推测数据 -->

## 风险与回滚

<!-- 说明是否触及归档、联接或红档边界；如何回滚 -->

## 发布前检查

- [ ] `python scripts/validate_skill.py` 通过
- [ ] `python scripts/privacy_check.py` 无本机敏感信息
- [ ] PowerShell 脚本语法解析通过
- [ ] `references/rules-v2.md` 版本日志已追加
