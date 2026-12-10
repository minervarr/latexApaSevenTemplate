#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
# R-FIG-6: check the rendered width (pt) of the images of the test PDF.
# usage: imgsize.py <max|eq>:<w1>[,<w2>...]   (one value per image in page order; max = at most, eq = about)
import os, subprocess, sys

mode, vals = sys.argv[1].split(":")
want = [float(v) for v in vals.split(",")]
out = subprocess.run(["pdfimages", "-list", os.environ["APAX_TEST_PDF"]], capture_output=True, text=True).stdout
rows = [l.split() for l in out.splitlines()[2:] if l.strip()]
sizes = [(int(r[3]) / float(r[12]) * 72, int(r[4]) / float(r[13]) * 72) for r in rows if r[2] == "image"]
if len(sizes) != len(want):
    sys.exit(f"{len(sizes)} images, expected {len(want)}")
for (w, h), x in zip(sizes, want):
    if mode == "max" and (w > x + 0.5 or h > 9 * 72):
        sys.exit(f"image {w:.1f} x {h:.1f} pt exceeds the text block ({x} pt wide)")
    if mode == "eq" and abs(w - x) > 1:
        sys.exit(f"image {w:.1f} pt wide, expected {x}")
print("images:", ", ".join(f"{w:.0f}x{h:.0f}pt" for w, h in sizes))
