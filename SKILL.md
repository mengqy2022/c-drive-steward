---
name: c-drive-steward
description: This skill is the sole rule set for C-drive space cleanup, cache archiving, and disk-growth diagnosis on this Windows PC. Use it whenever the user asks to clean, slim, archive, inspect, or optimize C-drive space, temp caches, old installers, or recurring disk growth. It enforces the Green/Yellow/Red classification, read-only-first workflow, copy-and-verify-before-remove archiving, and zero-impact-on-daily-use contract defined in references/rules-v2.md. It never deletes personal data, never terminates user processes, never installs background services, and never bypasses system protections.
agent_created: true
---

# C Drive Steward (v2)

## 1. Single Source of Truth

Treat `references/rules-v2.md` as the **only** rule source for every C-drive cleanup task. Never improvise rules from memory or from ad-hoc checklists. Load the local-only `references/machine-profile.md` for machine-specific known items, persistent redirects, and historical lessons before proposing any action; if it is absent (e.g. a fresh clone), use `references/machine-profile.example.md` as the template and fill in values from read-only discovery. The local profile is git-ignored and must never be committed or published.

Record every rule change in the version log at the bottom of `references/rules-v2.md`, then run `python scripts/validate_skill.py` to confirm the skill remains valid.

## 2. Zero-Impact Contract (Non-Negotiable)

Protect normal daily PC use above all else. Never violate any of the following:

- Run read-only discovery by default; produce a proposal before touching any file.
- Never delete personal data. Only **move to a verifiable archive** under `E:\TempArchive\YYYYMMDD\` that can be rolled back.
- Never terminate user processes to free handles or space. Skip occupied items; ask the user to close the owning application.
- Never leave resident background processes, watchers, or scheduled tasks behind.
- Never bypass Windows safe-delete protection or manually remove files under `C:\Windows`.
- Never move or remove any Red-tier item (see section 4).
- Never remove a source file unless copy verification passes on file count, total bytes, and hashes.
- Never exceed 10 items per batch.
- Never use third-party "optimizer" suites, unknown one-click scripts, or `rm -rf` / `del /S /Q` / `Add-Type` code compilation.

Present a bold ⚠️ risk warning **before** any step involving commands, archives, junctions, or removal, listing affected paths and rollback steps.

## 3. Workflow Decision Tree

| User intent | Path |
|---|---|
| "看看 C 盘怎么又涨了" / 只读盘点 | Run `scripts/scan_readonly.ps1` → classify → report Green/Yellow/Red → **stop, touch nothing** |
| "清理 / 归档 / 处理这几项" | Scan → classify → list every affected path with size and reason → ⚠️ warning → **wait for explicit confirmation** → `scripts/archive_batch.ps1` → verify → write `MANIFEST.json` → report C/E free space |
| Same directory archived ≥2 times | Propose a persistent fix (change app cache path, environment variable, or NTFS Junction) instead of another archive; require separate confirmation |
| `C:\Windows`, update cache, system protected paths | Give only the built-in Windows UI path (`设置 → 系统 → 存储 → 临时文件` / `磁盘清理 → 清理系统文件`); never force it |
| Personal records (chat history, `.codex` sessions, Documents) | Refuse direct removal; point to the application's own storage manager or leave untouched |

## 4. Green / Yellow / Red Classification (Quick Reference)

Full criteria live in `references/rules-v2.md §1`.

- **🟢 Green — bundle into one confirmation**: identified cache / temp / superseded installer residue, last write **>120 minutes ago**, zero exclusive handles (`FileShare.None` probe passes; optional single `handle64.exe` check), no symlink / reparse point, not in Red tier. Still execute in batches ≤10 with per-item verification.
- **🟡 Yellow — confirm item by item**: ambiguous usefulness, recent downloads, old archive retention, app-owned caches needing the app to exit, or items requiring a setting change.
- **🔴 Red — never touch**: `C:\Windows`, `WinSxS`, `SoftwareDistribution\Download`, `pagefile.sys`, `hiberfil.sys`, `C:\Program Files` and `(x86)`, `AppData` as a whole, `.codex` history, WeChat chat records, system restore points, Junction **targets**, symlink-containing directories under plain copy, and any actively written cache.

## 5. Standard Seven-Step Execution

1. **Read-only inventory**: run `scripts/scan_readonly.ps1`; capture C/E free space, top-level directory sizes, and top growth candidates.
2. **Classify**: label Green / Yellow / Red; exclude Red and "long-term skip" items immediately.
3. **Dual safety check**: confirm >120 minutes idle **and** zero exclusive handles. Skip on any failure; do not kill processes.
4. **Reparse-point precheck**: skip or route to 7z when symlinks / junctions are present.
5. **Archive directly with manifest**: copy into `E:\TempArchive\YYYYMMDD\<item>\`, compute hashes during copy, write `MANIFEST.json` from `references/manifest-template.json`. Verification = all file counts + all total bytes + full SHA256 for files ≥50MB + 5% stratified sample for small files. **Never remove the source if verification fails.** Do not create a separate `.verify` full duplicate.
6. **Remove source and recheck**: batch ≤10; confirm source path is gone; use WMI if disk statistics lag.
7. **Report and log**: produce a short summary using `assets/REPORT-TEMPLATE.md` (plain-language + technical sections), include rollback commands, and append any new lesson to `references/machine-profile.md`.

## 6. Output Style

Default to plain language: one-line diagnosis, ⚠️ risk warning before risky steps, numbered steps with clickable UI paths for Win10/Win11, copyable command blocks, and a concrete next step. Add a technical section with thresholds, paths, and metrics when the user wants detail or when commands are involved. Report actual measured numbers only — never fabricate disk sizes, item counts, or scan results.

## 7. Bundled Resources

- `references/rules-v2.md` — complete v2 rule set (single source of truth)
- `references/machine-profile.md` — machine-specific items, persistent redirects, historical lessons
- `references/manifest-template.json` — archive manifest schema
- `scripts/scan_readonly.ps1` — read-only disk inventory and classification helper
- `scripts/archive_batch.ps1` — dry-run-by-default copy/verify/archive helper with hard safety gates
- `scripts/validate_skill.py` — local and CI validator for skill structure and red lines
- `scripts/privacy_check.py` — read-only pre-publish check for machine-specific identifiers
- `assets/REPORT-TEMPLATE.md` — dual-version cleanup report template
