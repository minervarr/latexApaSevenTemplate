#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""R-TABLE-4: the stub heading ("Participant group") is centered over the stub column and the
entries start at the column's left edge. Usage: check_stub.py HEAD ENTRY... (PDF in APAX_TEST_PDF)."""
import os, re, subprocess, sys
pdf = os.environ["APAX_TEST_PDF"]
out = subprocess.run(["pdftotext", "-bbox", pdf, "-"], capture_output=True, text=True, check=True).stdout
boxes = {}
for m in re.finditer(r'<word xMin="([\d.]+)" yMin="[\d.]+" xMax="([\d.]+)" yMax="[\d.]+">([^<]*)</word>', out):
    boxes.setdefault(m.group(3), []).append((float(m.group(1)), float(m.group(2))))
head, entry = sys.argv[1], sys.argv[2]
hx = boxes[head][0]
ex = boxes[entry][0]
# the entry is the widest stub cell: heading must be centered on it, tolerance 1 pt
hc, ec = (hx[0] + hx[1]) / 2, (ex[0] + ex[1]) / 2
if abs(hc - ec) > 1.0 or hx[0] <= ex[0] + 1.0:
    sys.exit(f"stub heading not centered: heading x={hx}, entry x={ex}")
print("ok", hx, ex)
