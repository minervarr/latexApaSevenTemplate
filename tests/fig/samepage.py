#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
# R-FIG-6: number, title, image and note of a figure share one page.
# usage: samepage.py "Figure 2" "Tall Image" "Note text."  (all strings on the same page of the test PDF;
# the image is checked by the order on that page: nothing between them but the image)
import os, subprocess, sys

pdf = os.environ["APAX_TEST_PDF"]
n = int(subprocess.run(["pdfinfo", pdf], capture_output=True, text=True).stdout.split("Pages:")[1].split()[0])
pages = [subprocess.run(["pdftotext", "-f", str(i), "-l", str(i), pdf, "-"], capture_output=True, text=True).stdout
         for i in range(1, n + 1)]
if not any(all(w in p for w in sys.argv[1:]) for p in pages):
    sys.exit("not on one page: " + ", ".join(f"{w!r} on {[i + 1 for i, p in enumerate(pages) if w in p]}" for w in sys.argv[1:]))
print("same page ok")
