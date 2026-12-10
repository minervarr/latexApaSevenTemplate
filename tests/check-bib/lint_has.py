#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Run scripts/apax-bib-lint.py on a file of tests/check-bib and check its output.

Usage: lint_has.py FILE.bib [--lang es] REGEX [REGEX ...]   every regex must match a line of the output
       lint_has.py FILE.bib [--lang es] --none               no finding
       lint_has.py FILE.bib [--lang es] --absent REGEX       no line matches
"""
import re
import subprocess
import sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent.parent
args = sys.argv[1:]
bib = root / "tests" / "check-bib" / args.pop(0)
extra = []
if args[:1] == ["--lang"]:
    extra, args = args[:2], args[2:]
out = subprocess.run([sys.executable, str(root / "scripts" / "apax-bib-lint.py"), *extra, str(bib)],
                     capture_output=True, text=True).stdout
lines = out.splitlines()
if args == ["--none"]:
    sys.exit(f"unexpected finding: {lines[0]}" if lines else 0)
if args[:1] == ["--absent"]:
    hit = [l for l in lines if re.search(args[1], l)]
    sys.exit(f"unexpected line: {hit[0]}" if hit else 0)
for rx in args:
    if not any(re.search(rx, l) for l in lines):
        sys.exit(f"no line of the linter output matches /{rx}/:\n{out}")
