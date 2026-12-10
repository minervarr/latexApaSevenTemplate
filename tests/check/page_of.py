#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Check on which page words are in $APAX_TEST_OUT/check/NAME.pdf: page_of.py NAME WORD PAGE [WORD PAGE ...]."""
import os
import subprocess
import sys
from pathlib import Path

name, args = sys.argv[1], sys.argv[2:]
pdf = Path(os.environ.get("APAX_TEST_OUT", "build/tests")) / "check" / f"{name}.pdf"
pages = subprocess.run(["pdftotext", str(pdf), "-"], capture_output=True, text=True).stdout.split("\f")
for word, page in zip(args[0::2], args[1::2]):
    got = next((i + 1 for i, t in enumerate(pages) if word in t), None)
    if got != int(page):
        sys.exit(f"'{word}' is on page {got}, expected {page}")
