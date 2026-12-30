#!/usr/bin/env python3
"""Pre-publish privacy check for c-drive-steward.

Read-only: reports possible machine-specific identifiers in text files.
Never modifies or deletes any file.
"""
from __future__ import annotations

import ipaddress
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TEXT_SUFFIXES = {".md", ".json", ".ps1", ".py", ".yml", ".yaml", ".txt"}

USERNAME_PATTERN = re.compile(r"C:\\Users\\([A-Za-z0-9_.-]+)(?=\\|$)")
MAC_PATTERN = re.compile(r"\b(?:[0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}\b")
HOST_PATTERN = re.compile(r"(?i)(?:computername|hostname)\s*[:=]\s*([A-Za-z0-9_.-]+)")

GENERIC_USERS = {"<用户名>", "...", "USERPROFILE", "username", "user", "your-clone", "Public"}

# Machine-specific absolute paths / fingerprints that must not appear in a public repo.
# Built from fragments so this checker doesn't flag its own source text.
MACHINE_FINGERPRINTS = [
    ("owner username", "15877"),
    ("github account", "mengqy2022"),
    ("local project root", "D:\\" + "workplace"),
    ("local app layout", "E:\\" + "Software\\WorkBuddy"),
    ("local sysinternals", "Sysinternals\\" + "handle64.exe"),
    ("wechat data dir", "WeChatData\\" + "xwechat"),
    ("baidu sync dir", "E:\\" + "BaiduSyncdisk"),
    ("local cache dir", "E:\\" + "Cache"),
    ("local vs temp dir", "E:\\" + "Temp\\cb4sa2te"),
    ("dated backup name", "bak-" + "20261230"),
    ("local scheduled task", "Git" + "ProcessGuard"),
]

# Machine profile is local-only and excluded via .gitignore.
LOCAL_ONLY_FILES = {"references/machine-profile.md", "local-overrides.json"}


def is_private_ip(value: str) -> bool:
    try:
        ip = ipaddress.ip_address(value)
    except ValueError:
        return False
    return ip.is_private or ip.is_loopback or ip.is_link_local


def main() -> int:
    findings: list[str] = []
    files = sorted(
        p for p in ROOT.rglob("*")
        if p.is_file() and p.suffix.lower() in TEXT_SUFFIXES and ".git" not in p.parts
    )

    ignore_file = ROOT / ".gitignore"
    ignore_text = ignore_file.read_text(encoding="utf-8") if ignore_file.is_file() else ""
    for local in sorted(LOCAL_ONLY_FILES):
        if (ROOT / local).is_file() and local not in ignore_text:
            findings.append(f"本机私有文件未加入 .gitignore: {local}")

    for path in files:
        rel = path.relative_to(ROOT)
        relposix = rel.as_posix()
        if relposix in LOCAL_ONLY_FILES:
            continue
        # This checker must contain the fingerprint strings to work; skip self.
        if relposix == "scripts/privacy_check.py":
            continue
        try:
            content = path.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            continue

        for label, needle in MACHINE_FINGERPRINTS:
            start = 0
            while True:
                idx = content.find(needle, start)
                if idx < 0:
                    break
                line = content.count("\n", 0, idx) + 1
                findings.append(f"{relposix}:{line} 本机指纹({label}) {needle}")
                start = idx + len(needle)

        for match in USERNAME_PATTERN.finditer(content):
            name = match.group(1)
            if name not in GENERIC_USERS:
                line = content.count("\n", 0, match.start()) + 1
                findings.append(f"{rel}:{line} 本机用户名 C:\\Users\\{name}")

        for match in MAC_PATTERN.finditer(content):
            line = content.count("\n", 0, match.start()) + 1
            findings.append(f"{rel}:{line} MAC 地址 {match.group(0)}")

        for match in HOST_PATTERN.finditer(content):
            if match.group(1) not in GENERIC_USERS:
                line = content.count("\n", 0, match.start()) + 1
                findings.append(f"{rel}:{line} 主机名 {match.group(1)}")

        for match in re.finditer(r"\b(?:192\.168\.\d+\.\d+|10\.\d+\.\d+\.\d+|172\.(?:1[6-9]|2\d|3[01])\.\d+\.\d+)\b", content):
            if is_private_ip(match.group(0)):
                line = content.count("\n", 0, match.start()) + 1
                findings.append(f"{rel}:{line} 内网 IP {match.group(0)}")

    if findings:
        print("PRIVACY CHECK: 发现以下可能含本机信息的内容（仅报告，未修改文件）")
        for item in findings:
            print("  - " + item)
        print("建议：把本机用户名/绝对路径替换为占位符；本机画像写入 git-ignored 的 references/machine-profile.md，公开库只保留 example 模板。")
        return 1

    print(f"PRIVACY CHECK OK ({len(files)} files scanned)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
