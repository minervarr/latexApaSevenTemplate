#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Check that the manual's tables-and-figures chapter states the Spanish case of float titles (P6-08.6, R-LANG-4).

Usage: python3 scripts/check_doc_titlecase.py [FILE]
The sentence about the float title must say 'title case' (English) and 'sentence case' (Spanish).
Exit 1 otherwise.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
path = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "documentationApa/chapters/05-tables-figures.tex"
text = re.sub(r"\s+", " ", re.sub(r"(?m)^%.*$", "", path.read_text(encoding="utf-8")))
m = re.search(r"The title is written in[^.]*\.", text)
if not m:
    sys.exit(f"{path}: no sentence 'The title is written in ...' found")
s = m.group(0)
if "title case" not in s or "sentence case" not in s or "Spanish" not in s:
    sys.exit(f"{path}: the title sentence must give title case (English) and sentence case (Spanish): {s!r}")
print("float title case: ok")
