#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Fail if any argument string occurs in the text of the test PDF (APAX_TEST_PDF)."""
import os
import subprocess
import sys

text = subprocess.run(["pdftotext", "-layout", os.environ["APAX_TEST_PDF"], "-"],
                      capture_output=True, text=True, check=True).stdout
text = " ".join(text.split())
bad = [a for a in sys.argv[1:] if a in text]
if bad:
    print("unexpected text in the PDF: " + ", ".join(bad))
    sys.exit(1)
