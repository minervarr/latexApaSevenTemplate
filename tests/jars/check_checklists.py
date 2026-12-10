#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""R-ETH-2, R-ETH-3, R-ETH-5, R-ETH-7, R-ETH-8, R-JARS-1: source check of the checklists in
docs/checklists/ (P6-10.3). Fails if a file is missing, an item has no section sign, the English
and Spanish lists differ in size, or the disclaimers (journal rules first, author certifies) are gone."""
import re
import sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent.parent / "docs" / "checklists"
FILES = ("ethics.tex", "jars-quant.tex", "jars-qual.tex", "jars-mixed.tex", "jars-special.tex", "jars-abstract.tex")
MIN_ITEMS = {"ethics.tex": 18, "jars-quant.tex": 40, "jars-qual.tex": 24, "jars-mixed.tex": 15,
             "jars-special.tex": 10, "jars-abstract.tex": 10}
bad = []


def args(text, pos, n):
    """Read n brace groups starting at pos; return (list, end) or None if unbalanced."""
    out = []
    for _ in range(n):
        if pos >= len(text) or text[pos] != "{":
            return None
        depth, start = 0, pos
        while pos < len(text):
            c = text[pos]
            if c == "\\":
                pos += 2
                continue
            if c == "{":
                depth += 1
            elif c == "}":
                depth -= 1
                if depth == 0:
                    break
            pos += 1
        else:
            return None
        out.append(text[start + 1:pos])
        pos += 1
    return out, pos


for name in FILES:
    f = root / name
    if not f.exists():
        bad.append(f"{name}: file is missing")
        continue
    text = f.read_text(encoding="utf-8")
    if not text.startswith("% SPDX-License-Identifier: AGPL-3.0-or-later"):
        bad.append(f"{name}: no SPDX line")
    for need, why in (("\\S12.13", "certification by the author (12.13)"), ("\\S3.1", "flexible placement (3.1)"),
                      ("does not replace", "English 'does not replace the journal instructions'"),
                      ("No reemplaza", "Spanish 'no reemplaza las instrucciones'")):
        if need not in text:
            bad.append(f"{name}: missing {why}")
    body = text.split("\\begin{longtable}", 1)[-1]
    items = []
    for m in re.finditer(r"^\\ck\{", body, re.M):
        got = args(body, m.start() + 3, 5)
        if got is None:
            bad.append(f"{name}: unbalanced \\ck item near '{body[m.start():m.start() + 60]}'")
            continue
        items.append(got[0])
    if len(items) < MIN_ITEMS[name]:
        bad.append(f"{name}: only {len(items)} items, expected at least {MIN_ITEMS[name]}")
    en = [i for i in items if i[0].strip()]
    es = [i for i in items if i[1].strip()]
    if len(en) != len(es) or len(en) != len(items):
        bad.append(f"{name}: English list has {len(en)} items, Spanish {len(es)}, rows {len(items)}")
    for n, (e, s, sec, we, ws) in enumerate(items, 1):
        if "\\S" not in sec or not re.search(r"\d+\.\d+", sec):
            bad.append(f"{name}: item {n} has no section sign with a number: '{e[:40]}'")
        if not we.strip() or not ws.strip():
            bad.append(f"{name}: item {n} has no place in the paper")
        if e.strip() == s.strip():
            bad.append(f"{name}: item {n} Spanish equals English (not worded for Spanish): '{e[:40]}'")
    if name == "ethics.tex":
        n125 = sum(1 for i in items if re.search(r"\\S1\.25\b", i[2]))
        if n125 != 9:
            bad.append(f"ethics.tex: {n125} items cite 1.25, the checklist has nine questions")

if bad:
    sys.exit("\n".join(bad))
print("ok: six checklists, items with section, EN = ES")
