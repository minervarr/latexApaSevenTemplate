#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Compare the public names defined in tex/ with docs/api.json, both ways (P4-04).

Usage: python3 scripts/check_api.py [--tex DIR] [--api FILE]
       (defaults: tex/ and docs/api.json; env APAX_API_TEX and APAX_API_JSON override the defaults)

Public = a name without '@' or '_' defined by \\NewDocumentCommand, \\DeclareDocumentCommand,
\\NewExpandableDocumentCommand, \\newcommand, \\DeclareRobustCommand,
\\NewDocumentEnvironment, \\DeclareDocumentEnvironment, \\newenvironment, \\newcolumntype
or \\apax@long@defpage\\name; class options and \\apaxsetup keys come from \\apax@declare@choice
and \\DeclareKeys[apax]; \\authornote keys from \\keys_define:nn { apax / authornote }.

Direction 1 (source -> api): every public name defined in tex/ must be listed in api.json.
Direction 2 (api -> source): every listed name must be defined in tex/ (a \\renew... or
\\let\\name\\apax@... counts),
unless the item has "origin": "latex" (standard LaTeX, not defined by the class).
Items with status other than "implemented" are reported too. Exit 1 on any drift.
"""
import argparse
import json
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# P6-04.8: content macros that must be both defined in tex/ and listed in api.json. The two-way comparison
# alone would pass if one of them were removed from both places.
REQUIRED_MACROS = ["epigraph", "sic", "emphadded", "eqnref", "apaxnum", "ci", "abbr", "stat", "pval", "seriation"]
NAME = r"[A-Za-z]+(?![A-Za-z@_:])\*?"


def strip_comments(text):
    out = []
    for line in text.splitlines():
        out.append(re.sub(r"(?<!\\)%.*", "", line))
    return "\n".join(out)


def brace_block(text, start):
    """Return the text of the {...} group whose '{' is at text[start]."""
    depth = 0
    for i in range(start, len(text)):
        c = text[i]
        if c == "\\":
            continue
        if c == "{":
            depth += 1
        elif c == "}":
            depth -= 1
            if depth == 0:
                return text[start + 1:i]
    return text[start + 1:]


def public(name):
    return "@" not in name and "_" not in name


def scan(tex_dir):
    new = {"macros": set(), "environments": set(), "columntypes": set(), "options": set(),
           "authornote_keys": set()}
    defined = {"macros": set(), "environments": set()}
    files = sorted(Path(tex_dir).glob("*.sty")) + sorted(Path(tex_dir).glob("*.cls"))
    for f in files:
        t = strip_comments(f.read_text(encoding="utf-8", errors="replace"))
        for m in re.finditer(r"\\(?:New|Declare|Provide)(?:Expandable)?DocumentCommand\s*\{?\s*\\(" + NAME + r")", t):
            new["macros"].add(m.group(1))
        for m in re.finditer(r"\\(?:newcommand|DeclareRobustCommand)\s*\*?\s*\{?\s*\\(" + NAME + r")", t):
            new["macros"].add(m.group(1))
        for m in re.finditer(r"\\apax@long@defpage\s*\\(" + NAME + r")", t):
            new["macros"].add(m.group(1))
        for m in re.finditer(r"\\Renew(?:Expandable)?DocumentCommand\s*\{?\s*\\(" + NAME + r")", t):
            defined["macros"].add(m.group(1))
        for m in re.finditer(r"\\renewcommand\s*\*?\s*\{?\s*\\(" + NAME + r")", t):
            defined["macros"].add(m.group(1))
        for m in re.finditer(r"\\let\s*\\(" + NAME + r")\s*\\apax@", t):
            defined["macros"].add(m.group(1))
        for m in re.finditer(r"\\(?:New|Declare)DocumentEnvironment\s*\{\s*(" + NAME + r")\s*\}", t):
            new["environments"].add(m.group(1))
        for m in re.finditer(r"\\newenvironment\s*\{\s*(" + NAME + r")\s*\}", t):
            new["environments"].add(m.group(1))
        for m in re.finditer(r"\\Renew(?:Document)?Environment\s*\{\s*(" + NAME + r")\s*\}", t):
            defined["environments"].add(m.group(1))
        for m in re.finditer(r"\\newcolumntype\s*\{\s*(\w)\s*\}", t):
            new["columntypes"].add(m.group(1))
        for m in re.finditer(r"\\apax@declare@choice\s*\{\s*(\w+)\s*\}", t):
            new["options"].add(m.group(1))
        for m in re.finditer(r"\\DeclareKeys\s*\[\s*apax\s*\]\s*\{", t):
            blk = brace_block(t, m.end() - 1)
            new["options"].update(re.findall(r"(\w+)\s+\.\w+\s*=", blk))
        for m in re.finditer(r"\\keys_define:nn\s*\{\s*apax\s*/\s*authornote\s*\}\s*\{", t):
            blk = brace_block(t, m.end() - 1)
            new["authornote_keys"].update(re.findall(r"(\w+)\s+\.\w+(?::\w+)?\s*=", blk))
    for k in ("macros", "environments"):
        new[k] = {n for n in new[k] if public(n)}
        defined[k] = {n for n in defined[k] if public(n)} | new[k]
    return new, defined


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--tex", default=os.environ.get("APAX_API_TEX", str(ROOT / "tex")))
    ap.add_argument("--api", default=os.environ.get("APAX_API_JSON", str(ROOT / "docs" / "api.json")))
    a = ap.parse_args()
    api = json.loads(Path(a.api).read_text(encoding="utf-8"))
    new, defined = scan(a.tex)
    problems = []

    def listed(section, key):
        return {i[key]: i for i in api.get(section, [])}

    sections = [("macros", "name", lambda n: "\\" + n), ("environments", "name", lambda n: n),
                ("columntypes", "name", lambda n: n), ("options", "key", lambda n: n),
                ("authornote_keys", "key", lambda n: n)]
    for section, key, show in sections:
        items = listed(section, key)
        keyed = {(k[1:] if section == "macros" and k.startswith("\\") else k): v for k, v in items.items()}
        # source -> api
        for n in sorted(new[section] - set(keyed)):
            problems.append(f"in tex/ but not in api.json [{section}]: {show(n)}")
        # api -> source
        have = defined.get(section, new[section])
        for n, item in sorted(keyed.items()):
            if n not in have and item.get("origin") != "latex":
                problems.append(f"in api.json but not defined in tex/ [{section}]: {show(n)}")
            if item.get("status") != "implemented" and section not in ("options", "authornote_keys"):
                problems.append(f"status is '{item.get('status')}', not 'implemented' [{section}]: {show(n)}")
    for n in REQUIRED_MACROS:
        if n not in new["macros"]:
            problems.append(f"required macro not defined in tex/: \\{n}")
        if "\\" + n not in listed("macros", "name"):
            problems.append(f"required macro not in api.json: \\{n}")
    if problems:
        print("check_api: docs/api.json and the class have drifted apart:", file=sys.stderr)
        for p in problems:
            print("  " + p, file=sys.stderr)
        print("Fix: add/remove the item in docs/api.json (or define/remove it in tex/).", file=sys.stderr)
        sys.exit(1)
    n = sum(len(api.get(s, [])) for s, _, _ in sections)
    print(f"check_api: ok ({n} api.json items match tex/)")


if __name__ == "__main__":
    main()
