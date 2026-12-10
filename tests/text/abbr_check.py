#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""P6-08.4: the bookmarks hold the full term (no garbage from \\abbr) and the checker report of NAME has no R-ABBR finding.

Usage: abbr_check.py NAME   (reads $APAX_TEST_OUT/text/NAME.pdf, NAME.apax-report; needs qpdf)
"""
import os
import sys
from pathlib import Path

import json
import subprocess

name = sys.argv[1]
root = Path(os.environ.get("APAX_TEST_OUT", "build/tests")) / "text"
# the bookmarks (PDF outline, read with qpdf) hold the full term and nothing else of the macro
data = json.loads(subprocess.run(["qpdf", "--json=2", "--json-key=outlines", str(root / f"{name}.pdf")],
                                 capture_output=True, text=True, check=True).stdout)
titles = [o["title"] for o in data.get("outlines", [])]
if not titles or not titles[0].endswith(" in school") and not titles[0].endswith(" en la escuela"):
    sys.exit(f"unexpected bookmarks: {titles}")
for t in titles:
    if any(w in t for w in ("false", "true", "abbr", "(", "[")):
        sys.exit(f"bookmark holds macro garbage or a definition: {t}")
found = [l for l in (root / f"{name}.apax-report").read_text(encoding="utf-8").splitlines()
         if l and not l.startswith("#") and "R-ABBR" in l]
if found:
    sys.exit(f"R-ABBR findings with check=warn: {found[0]}")
