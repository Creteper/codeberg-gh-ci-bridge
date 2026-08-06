#!/usr/bin/env python3
"""从 update.md 提取版本章节。stdin 或文件路径。"""
from __future__ import annotations

import re
import sys
from pathlib import Path


def normalize_version(v: str) -> str:
    v = v.strip()
    if v.lower().startswith("v"):
        v = v[1:]
    return v


def split_sections(text: str) -> list[tuple[str, str]]:
    pattern = re.compile(r"^##\s+[Vv]?(\d+\.\d+(?:\.\d+)?)\s*$", re.MULTILINE)
    matches = list(pattern.finditer(text))
    sections: list[tuple[str, str]] = []
    for i, m in enumerate(matches):
        ver = m.group(1)
        start = m.end()
        end = matches[i + 1].start() if i + 1 < len(matches) else len(text)
        body = text[start:end].strip()
        body = re.sub(r"^\s*---\s*$", "", body, flags=re.MULTILINE).strip()
        sections.append((ver, body))
    return sections


def main() -> int:
    if len(sys.argv) < 2:
        print("usage: extract-changelog.py <file|-> [version]", file=sys.stderr)
        return 2
    src = sys.argv[1]
    text = sys.stdin.read() if src == "-" else Path(src).read_text(encoding="utf-8")
    sections = split_sections(text)
    if not sections:
        print(text.strip())
        return 0
    want = normalize_version(sys.argv[2]) if len(sys.argv) > 2 and sys.argv[2] else None
    if want:
        for ver, body in sections:
            if ver == want:
                print(f"## V{ver}\n")
                print(body)
                return 0
    ver, body = sections[0]
    print(f"## V{ver}\n")
    print(body)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
