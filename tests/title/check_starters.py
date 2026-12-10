#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""P6-03.6: starters must not tell authors the abstract has no citations (EN/ES 3.3)
and Spanish starters must print "Correo electronico:" (ES 2.7). Exit 1 on a hit."""
import pathlib, re, sys
root = pathlib.Path(__file__).resolve().parents[2]
bad = re.compile(r"without citations|sin citas|Correo:")
hits = [f"{p}:{n}: {l.strip()[:80]}"
        for p in sorted(root.glob("templates/*/main.tex"))
        for n, l in enumerate(p.read_text(encoding="utf-8").splitlines(), 1) if bad.search(l)]
rec = root / "docs/recipes/09-authors-affiliations.tex"
hits += [f"{rec}:{n}" for n, l in enumerate(rec.read_text(encoding="utf-8").splitlines(), 1) if bad.search(l)]
print("\n".join(hits) if hits else "starters ok")
sys.exit(1 if hits else 0)
