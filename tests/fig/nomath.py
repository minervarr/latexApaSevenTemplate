#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""R-FIG-5 (P6-02.1): fonts embedded in a built fig test.
usage: nomath.py <test-name> [--allow-math] [--allow-cm]
  default: no font with "Math" in its name and no Computer Modern / Latin Modern font.
  --allow-math: the document math font may be embedded (symbols come from it).
  --no-heros: fail when a sans serif face is embedded (body math must stay as before).
  --allow-cm: Computer Modern / Latin Modern is the document font (font=cm).
Reads $APAX_TEST_OUT/fig/<test-name>.pdf."""
import os, re, subprocess, sys
from pathlib import Path

name, *flags = sys.argv[1:]
group = os.environ.get("APAX_FIG_GROUP", "fig")
pdf = Path(os.environ.get("APAX_TEST_OUT", "build/tests")) / group / f"{name}.pdf"
out = subprocess.run(["pdffonts", str(pdf)], capture_output=True, text=True).stdout
for line in out.splitlines()[2:]:
    face = line.split()[0] if line.strip() else ""
    if "--no-heros" in flags and "Heros" in face:
        sys.exit("sans serif face embedded: " + face)
    if "--allow-math" not in flags and "Math" in face:
        sys.exit("serif math font embedded: " + face)
    if "--allow-cm" not in flags and re.search(r"\+(CM[A-Z]+\d+|LM|LatinModern)", face):
        sys.exit("Computer Modern font embedded: " + face)
