# SPDX-License-Identifier: AGPL-3.0-or-later
"""masked-en: no author name in the PDF text, no Author in the metadata."""
import os, subprocess, sys
pdf = os.environ["APAX_TEST_PDF"]
txt = subprocess.run(["pdftotext", pdf, "-"], capture_output=True, text=True).stdout
info = subprocess.run(["pdfinfo", pdf], capture_output=True, text=True).stdout
bad = [w for w in ("Quibblewick", "Nowhereville", "Author Note", "nowhere.example") if w in txt]
if bad:
    sys.exit(f"identity in the text: {bad}")
author = [l for l in info.splitlines() if l.startswith("Author:")]
if author and author[0].split(":", 1)[1].strip():
    sys.exit(f"Author metadata present: {author}")
print("masked: text and metadata clean")
