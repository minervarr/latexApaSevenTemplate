#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Fail if a UI string from tex/apa7x-lang-*.def appears literally in another module (AGENTS.md §6.6).

Reads every \\apax@defstr{key}{text} value from the language files and searches the code (comments
removed) of tex/apa7x.cls, tex/apa7x-*.sty and tex/apa7x-*.lua (Lua comments "--" removed; P6-12) for those texts as whole words, case-sensitive.
Very short values (under 4 characters, such as "y" or "and") are skipped. A line that ends with the
comment "% lint-ok: not-ui" is skipped (for words that are not UI text, such as PDF structure tag names).
"""
import pathlib
import re
import sys

root = pathlib.Path(__file__).resolve().parent.parent / "tex"
strings = set()
for d in root.glob("apa7x-lang-*.def"):
    for m in re.finditer(r"\\apax@defstr\{[^}]*\}\{([^{}]*)\}", d.read_text(encoding="utf-8")):
        text = m.group(1).strip()
        if len(text) >= 4 and not text.startswith("\\"):
            strings.add(text)

failed = False
for f in sorted([root / "apa7x.cls", *root.glob("apa7x-*.sty"), *root.glob("apa7x-*.lua")]):
    for n, line in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
        if "lint-ok: not-ui" in line:
            continue
        code = re.sub(r"--.*", "", line) if f.suffix == ".lua" else re.sub(r"(?<!\\)%.*", "", line)
        for s in strings:
            if re.search(r"(?<![\\\w])" + re.escape(s) + r"(?!\w)", code):
                print(f"{f.relative_to(root.parent)}:{n}: UI string '{s}' outside apa7x-lang-*.def")
                failed = True
sys.exit(1 if failed else 0)
