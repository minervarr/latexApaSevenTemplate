#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""R-FIG-5 (P6-02.1): negative axis numbers use the true minus sign U+2212, not a hyphen.
usage: minus.py <test-name> ; reads $APAX_TEST_OUT/fig/<test-name>.pdf"""
import os, re, subprocess, sys
from pathlib import Path

pdf = Path(os.environ.get("APAX_TEST_OUT", "build/tests")) / "fig" / f"{sys.argv[1]}.pdf"
txt = subprocess.run(["pdftotext", str(pdf), "-"], capture_output=True, text=True).stdout
if "−" not in txt:
    sys.exit("no U+2212 minus sign in the figure text")
bad = [l for l in txt.splitlines() if re.fullmatch(r"-\d+", l.strip())]
if bad:
    sys.exit("hyphen used as minus: " + bad[0])
