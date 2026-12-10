#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""R-ABS-4, R-HEAD-10, R-JARS-1, R-ETH-2, R-ETH-8: source check of the eight starters (P6-10.1)."""
import re
import sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent.parent / "templates"
bad = []
for lang in ("en", "es"):
    for mode in ("stu", "man", "jou", "long"):
        d = root / f"{mode}-{lang}"
        files = [d / "main.tex"] + sorted((d / "chapters").glob("*.tex"))
        text = "\n".join(f.read_text(encoding="utf-8") for f in files if f.exists())
        main = (d / "main.tex").read_text(encoding="utf-8")
        for s in ("without citations", "sin citas", "150 to 250", "150 a 250", "Cite only", "Cite solo", "reason for exemption", "motivo de la exención", "end by stating"):
            if s in text:
                bad.append(f"{d.name}: contains '{s}'")
        if not re.search(r"no more than 250 words|no más de 250 palabras", main):
            bad.append(f"{d.name}: abstract has no 250-word maximum")
        if not re.search(r"secondary data analysis|datos secundarios", main):
            bad.append(f"{d.name}: abstract omits the secondary-data statement")
        for s in ("1.11", "3.7", "3.8", "1.12"):
            if "\\S" + s not in text:
                bad.append(f"{d.name}: no prompt comment citing section {s}")
        if mode != "long":
            m = re.search(r"\\(\w*section)\{(?:Participants|Participantes)\}", main)
            p = re.search(r"\\(\w*section)\{(?:Procedure|Procedimiento)\}", main)
            if not (m and p and m.group(1) == p.group(1)):
                bad.append(f"{d.name}: Participants and Procedure are not siblings")
            if "\\authornote" in main and "\\S1.20" not in main:
                bad.append(f"{d.name}: no conflict-of-interest comment")
        else:
            c = (d / "chapters" / "02-method.tex").read_text(encoding="utf-8")
            if len(re.findall(r"\\section\{", c)) < 2:
                bad.append(f"{d.name}: method chapter lacks sibling sections")
if bad:
    print("\n".join(bad))
    sys.exit(1)
print("ok")
