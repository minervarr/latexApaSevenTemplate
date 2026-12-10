#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""P6-06.3 (R-LANG-2, R-APPX-2): starter wording. "Correo:" must be "Correo electronico:";
a bare "Vease~\\ref" / "See~\\ref" (sole appendix prints only "Apendice") needs "el" / "the";
the comment must not say \\ref prints the letter for a sole appendix. Exit 1 on a hit."""
import pathlib, re, sys
root = pathlib.Path(__file__).resolve().parents[2]
bad = re.compile(r"Correo:|Véase~\\ref|See~\\ref|palabra y la letra|word and the letter")
files = sorted(root.glob("templates/*/main.tex")) + sorted(root.glob("templates/long-*/chapters/*.tex"))
hits = [f"{p}:{n}: {l.strip()[:80]}" for p in files
        for n, l in enumerate(p.read_text(encoding="utf-8").splitlines(), 1) if bad.search(l)]
print("\n".join(hits) if hits else "starter wording ok")
sys.exit(1 if hits else 0)
