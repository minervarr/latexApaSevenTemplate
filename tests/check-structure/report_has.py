#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Check the <name>.apax-report file of a tests/check-structure test (used by `script:` lines of .expect files).

Usage: report_has.py NAME REGEX [REGEX ...]    every regex must match a line of the report
       report_has.py NAME --none               the report has no finding line
       report_has.py NAME --absent REGEX       no line of the report matches
The report is read from $APAX_TEST_OUT/check-structure/NAME.apax-report.
"""
import os
import re
import sys
from pathlib import Path

name, args = sys.argv[1], sys.argv[2:]
path = Path(os.environ.get("APAX_TEST_OUT", "build/tests")) / "check-structure" / f"{name}.apax-report"
if not path.exists():
    sys.exit(f"report file missing: {path}")
lines = path.read_text(encoding="utf-8").splitlines()
body = [l for l in lines if l and not l.startswith("#")]
if args == ["--none"]:
    sys.exit(f"{len(body)} unexpected finding(s): {body[0]}" if body else 0)
if args[:1] == ["--absent"]:
    hit = [l for l in lines if re.search(args[1], l)]
    sys.exit(f"unexpected line: {hit[0]}" if hit else 0)
for rx in args:
    if not any(re.search(rx, l) for l in lines):
        sys.exit(f"no line of {path.name} matches /{rx}/")
