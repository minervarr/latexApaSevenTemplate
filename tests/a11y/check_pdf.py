#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Accessibility checks on a built test PDF (P5-01; rules R-A11Y-1, R-A11Y-2, R-A11Y-3).

usage: check_pdf.py <test-name> [key=value ...]
  Reads $APAX_TEST_OUT/a11y/<test-name>.pdf (default build/tests/a11y/...).
  Keys: title, author, keywords (substring of the pdfinfo field), lang (/Lang of the catalog),
        outlines=yes (the PDF has bookmarks), displaytitle=yes (DisplayDocTitle true),
        tagged=yes|no, th=<n> (at least n TH cells), figcaption=<n> (n Figure elements with a Caption child), ua=yes (the XMP metadata declares pdfuaid).
Exit code 1 and a message on the first failed check.
"""
import json, os, re, subprocess, sys
from pathlib import Path

def sh(*cmd):
    return subprocess.run(cmd, capture_output=True, text=True, check=False)

def main():
    name, *pairs = sys.argv[1:]
    root = Path(os.environ.get("APAX_TEST_OUT", "build/tests"))
    pdf = root / "a11y" / f"{name}.pdf"
    if not pdf.exists():
        sys.exit(f"missing {pdf}")
    info = sh("pdfinfo", str(pdf)).stdout
    q = json.loads(sh("qpdf", "--json", str(pdf)).stdout)
    objs = q["qpdf"][1]
    cat = next(v["value"] for k, v in objs.items() if isinstance(v.get("value"), dict)
               and v["value"].get("/Type") == "/Catalog")
    for p in pairs:
        key, want = p.split("=", 1)
        if key in ("title", "author", "keywords"):
            m = re.search(rf"^{key.capitalize()}:\s*(.*)$", info, re.M)
            got = m.group(1) if m else ""
            if want not in got:
                sys.exit(f"pdfinfo {key.capitalize()} is '{got}', expected it to contain '{want}'")
        elif key == "lang":
            got = cat.get("/Lang", "")
            if want not in got:
                sys.exit(f"catalog /Lang is '{got}', expected '{want}'")
        elif key == "outlines":
            if "/Outlines" not in cat:
                sys.exit("no /Outlines (bookmarks) in the catalog")
            if not q.get("outlines") and "outlines" in q:
                sys.exit("bookmarks are empty")
        elif key == "displaytitle":
            vp = cat.get("/ViewerPreferences", {})
            if isinstance(vp, str):  # indirect reference
                vp = objs.get("obj:" + vp, {}).get("value", {})
            if vp.get("/DisplayDocTitle") is not True:
                sys.exit("ViewerPreferences/DisplayDocTitle is not true")
        elif key == "tagged":
            m = re.search(r"^Tagged:\s+(\w+)", info, re.M)
            if (m.group(1).lower() if m else "?") != want:
                sys.exit(f"pdfinfo Tagged is not {want}")
        elif key == "ua":
            xmp = sh("qpdf", "--show-object=" + cat["/Metadata"].split()[0], "--filtered-stream-data", str(pdf)).stdout \
                if "/Metadata" in cat else ""
            if "pdfuaid" not in xmp:
                sys.exit("XMP metadata has no pdfuaid:part")
        elif key == "th":
            # at least <n> table header cells (/S /TH) in the structure tree
            n = sum(1 for v in objs.values() if isinstance(v.get("value"), dict)
                    and v["value"].get("/S") == "/TH")
            if n < int(want):
                sys.exit(f"{n} TH cells in the structure tree, expected at least {want}")
        elif key == "figcaption":
            # R-A11Y-3 (P6-02.7): <n> Caption elements that are children of a Figure with /Alt
            def deref(r):
                return objs["obj:" + r]["value"] if isinstance(r, str) and r.endswith(" R") else r
            n = 0
            for v in objs.values():
                v = v.get("value")
                if isinstance(v, dict) and v.get("/S") == "/Figure" and "/Alt" in v:
                    kids = deref(v.get("/K"))
                    kids = kids if isinstance(kids, list) else [kids]
                    n += sum(1 for c in kids if isinstance(deref(c), dict) and deref(c).get("/S") == "/Caption")
            if n != int(want):
                sys.exit(f"{n} Figure elements with a Caption child, expected {want}")
        else:
            sys.exit(f"unknown key {key}")
    print(f"a11y ok: {name}")

main()
