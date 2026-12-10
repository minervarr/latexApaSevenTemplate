#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""R-STYLE-14: a sole author writes ``I'', never ``we'' (book 4.16; ES 4.15).

Checks every templates/*/main.tex (plus chapters) with exactly one \\author:
the disclosures, acknowledgments and body text must have no first person plural.
"""
import re
import sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent / "templates"
# "us" is matched only in lower case or capitalized ("Us"): "US" is the country.
plural = re.compile(r"\b(?i:we|our|ours|nosotros|nosotras|nuestr[oa]s?|tenemos)\b|\b[Uu]s\b")
bad = []
checked = 0
for d in sorted(root.iterdir()):
    main = d / "main.tex"
    if not main.is_file():
        continue
    files = [main] + sorted((d / "chapters").glob("*.tex"))
    text = "\n".join(f.read_text(encoding="utf-8") for f in files)
    text = re.sub(r"(?m)(?<!\\)%.*$", "", text)
    if len(re.findall(r"\\author\{", text)) != 1:
        continue
    checked += 1
    for m in plural.finditer(text):
        line = text.count("\n", 0, m.start()) + 1
        bad.append(f"{d.name}: first person plural '{m.group(0)}' (text line {line})")
if not checked:
    bad.append("no single-author starter found")
for b in bad:
    print(b)
sys.exit(1 if bad else 0)
