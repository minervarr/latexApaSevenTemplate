#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Check that docs/ai-guide.tex covers the whole public API of docs/api.json (P4-03).

Usage: python3 scripts/check_ai_guide.py [--guide FILE] [--api FILE]
Every option, macro, environment, column type and \\authornote key of api.json must have an entry
'\\item[\\texttt{NAME}]' in the guide (macro names are written \\textbackslash{}name), and every file in
docs/recipes/ with the extension .tex or .bib must be named in the guide. Exit 1 on any gap.
"""
import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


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
