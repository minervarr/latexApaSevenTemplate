#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Check that docs/ai-guide.tex covers the whole public API of docs/api.json (P4-03).

Usage: python3 scripts/check_ai_guide.py [--guide FILE] [--api FILE]
Every option, macro, environment, column type and \\authornote key of api.json must have an entry
'\\item[\\texttt{NAME}]' in the guide (macro names are written \\textbackslash{}name), and every file in
docs/recipes/ with the extension .tex or .bib must be named in the guide. Exit 1 on any gap.
P6-04.8: the content macros of apa7x-text.sty and apa7x-lang.sty in REQUIRED_MACROS must be in api.json even if
a gap hid in both files, and the guide must name the csquotes quotation forms and the star forms (REQUIRED_MENTIONS).
"""
import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# P6-04.8: macros that the guide must always document (api.json entry and guide entry).
REQUIRED_MACROS = ["\\epigraph", "\\sic", "\\emphadded", "\\eqnref", "\\apaxnum", "\\ci", "\\abbr",
                   "\\stat", "\\pval", "\\seriation"]
# Forms that api.json does not list as items (star forms, csquotes macros): they must appear in the guide text.
REQUIRED_MENTIONS = ["\\apaxnum*", "\\ci*", "\\abbr*", "\\textquote", "\\blockquote", "\\textcquote",
                     "\\blockcquote", "\\enquote", "\\footnote", "enumerate", "itemize"]


# P6-09.2: the guide must carry the style and bias-free checklist (rule IDs R-STYLE-14 to 16, R-BIAS-1 to 10)
# and name the opt-in switch of the style checks.
REQUIRED_RULES = ["R-STYLE-14", "R-STYLE-15", "R-STYLE-16"] + [f"R-BIAS-{i}" for i in range(1, 11)]
REQUIRED_STYLE_MENTIONS = ["checktiers={style}", "20-style-and-bias.tex"]


def label(name):
    return "\\item[\\texttt{" + name.replace("\\", "\\textbackslash{}") + "}]"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--guide", default=str(ROOT / "docs" / "ai-guide.tex"))
    ap.add_argument("--api", default=str(ROOT / "docs" / "api.json"))
    a = ap.parse_args()
    guide = Path(a.guide).read_text(encoding="utf-8")
    api = json.loads(Path(a.api).read_text(encoding="utf-8"))
    missing = []
    for kind, field in (("option", "options"), ("macro", "macros"), ("environment", "environments"),
                        ("column type", "columntypes"), ("authornote key", "authornote_keys")):
        for item in api.get(field, []):
            name = item.get("key") or item["name"]
            if label(name) not in guide:
                missing.append(f"{kind} {name}")
    listed = {m["name"] for m in api.get("macros", [])}
    for name in REQUIRED_MACROS:
        if name not in listed:
            missing.append(f"required macro {name} is not in api.json")
        if label(name) not in guide:
            missing.append(f"required macro {name}")
    for form in REQUIRED_MENTIONS:
        if "\\verb|" + form not in guide:
            missing.append(f"required form {form} (written \\verb|{form}...|)")
    for rid in REQUIRED_RULES:
        if not re.search(rf"{rid}(?![0-9])", guide):
            missing.append(f"style/bias rule {rid}")
    for form in REQUIRED_STYLE_MENTIONS:
        if form not in guide:
            missing.append(f"style/bias guidance mention {form}")
    recipes = sorted(p.name for p in (ROOT / "docs" / "recipes").iterdir() if p.suffix in (".tex", ".bib"))
    for r in recipes:
        if r not in guide:
            missing.append(f"recipe file {r}")
    if missing:
        print("check_ai_guide: not in docs/ai-guide.tex: " + ", ".join(missing))
        sys.exit(1)
    n = sum(len(api.get(f, [])) for f in ("options", "macros", "environments", "columntypes", "authornote_keys"))
    print(f"check_ai_guide: {n} API items and {len(recipes)} recipe files are in the guide")


if __name__ == "__main__":
    main()
