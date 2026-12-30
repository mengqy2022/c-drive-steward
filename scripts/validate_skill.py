#!/usr/bin/env python3
"""Validate the c-drive-steward skill structure and safety red lines.

Runs locally and in GitHub Actions. Uses only the Python standard library.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

REQUIRED_FILES = [
    "SKILL.md",
    "README.md",
    "CONTRIBUTING.md",
    "LICENSE",
    ".gitignore",
    ".github/workflows/validate.yml",
    ".github/pull_request_template.md",
    "references/rules-v2.md",
    "references/machine-profile.example.md",
    "references/manifest-template.json",
    "scripts/scan_readonly.ps1",
    "scripts/archive_batch.ps1",
    "scripts/validate_skill.py",
    "scripts/privacy_check.py",
    "assets/REPORT-TEMPLATE.md",
]

# Constructed from parts so this validator does not trip its own forbidden-pattern check.
FORBIDDEN_PATTERNS = [
    ("recursive force delete", "rm" + " -rf"),
    ("windows del tree", "del " + "/S /Q"),
    ("runtime C# compile", "Add-" + "Type"),
    ("kill process", "Stop-" + "Process"),
    ("task kill", "task" + "kill"),
    ("recursive item removal", "Remove-Item" + " -Recurse"),
    ("dotnet dynamic load", "LoadWithPartialName"),
]


def main() -> int:
    errors: list[str] = []

    skill_md = ROOT / "SKILL.md"
    if not skill_md.is_file():
        errors.append("missing SKILL.md")
        return report(errors)

    text = skill_md.read_text(encoding="utf-8")
    match = re.match(r"^---\s*\n(.*?)\n---\s*\n", text, re.DOTALL)
    if not match:
        errors.append("SKILL.md missing valid YAML frontmatter")
    else:
        front = match.group(1)
        for key in ("name", "description", "agent_created"):
            if not re.search(rf"^{key}\s*:", front, re.MULTILINE):
                errors.append(f"SKILL.md frontmatter missing {key}")
        if not re.search(r"^agent_created\s*:\s*true\s*$", front, re.MULTILINE):
            errors.append("SKILL.md frontmatter requires agent_created: true")
        name_match = re.search(r"^name\s*:\s*(\S+)\s*$", front, re.MULTILINE)
        if name_match and name_match.group(1) != ROOT.name:
            errors.append(f"name '{name_match.group(1)}' does not match directory '{ROOT.name}'")
        if not re.search(r"TODO|\[TODO", text):
            pass
        else:
            errors.append("SKILL.md still contains TODO placeholders")

    for rel in REQUIRED_FILES:
        if not (ROOT / rel).is_file():
            errors.append(f"missing required file: {rel}")

    for path in sorted(ROOT.rglob("*.json")):
        try:
            json.loads(path.read_text(encoding="utf-8"))
        except (json.JSONDecodeError, UnicodeDecodeError) as exc:
            errors.append(f"invalid JSON {path.relative_to(ROOT)}: {exc}")

    rules = ROOT / "references/rules-v2.md"
    if rules.is_file():
        rules_text = rules.read_text(encoding="utf-8")
        for label in ("绿档", "黄档", "红档"):
            if label not in rules_text:
                errors.append(f"rules-v2.md missing classification tier: {label}")
        if "唯一规则源" not in rules_text:
            errors.append("rules-v2.md missing single-source-of-truth declaration")

    scripts_dir = ROOT / "scripts"
    if scripts_dir.is_dir():
        for script in sorted(scripts_dir.iterdir()):
            if not script.is_file() or script.name == "validate_skill.py":
                continue
            content = script.read_text(encoding="utf-8", errors="replace")
            for label, pattern in FORBIDDEN_PATTERNS:
                if pattern.lower() in content.lower():
                    errors.append(f"forbidden {label} in {script.relative_to(ROOT)}")

    return report(errors)


def report(errors: list[str]) -> int:
    if errors:
        print("SKILL VALIDATION FAILED")
        for item in errors:
            print("  - " + item)
        return 1
    print(f"SKILL VALIDATION OK ({ROOT.name})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
