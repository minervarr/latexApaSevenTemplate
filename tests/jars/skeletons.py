#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""R-ETH-1, R-JARS-1: article-type skeletons made by scripts/new-paper.sh (P6-10.2).

Source check of all 48 papers (3 modes x 2 languages x 8 types): the headings of main.tex
follow the section list of the type in the book (manual 1.1-1.8, 3.13-3.18) and omit the
sections that type does not have. Build check: the 16 man papers and two stu/jou papers are
compiled and the heading order is read from the PDF text. Output: $APAX_TEST_OUT/skeletons/.
"""
import concurrent.futures as cf
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
OUT = Path(os.environ.get("APAX_TEST_OUT", ROOT / "build" / "tests")).resolve() / "skeletons"
NEW = ROOT / "scripts" / "new-paper.sh"

# type -> (EN headings in order, ES headings in order, EN forbidden, ES forbidden)
Q_EN = ["Method", "Participants", "Measures", "Procedure", "Data Analysis", "Results", "Discussion"]
Q_ES = ["Método", "Participantes", "Medidas", "Procedimiento", "Análisis de datos", "Resultados", "Discusión"]
SPEC = {
    "quant": (Q_EN, Q_ES, ["Findings"], ["Hallazgos"]),
    "qual": (
        ["Method", "Research Design", "Researcher Description", "Participants or Data Sources", "Recruitment",
         "Data Collection", "Data Analysis", "Findings", "First Theme", "Second Theme", "Discussion",
         "Limitations and Strengths", "Implications"],
        ["Método", "Diseño de la investigación", "Descripción de los investigadores",
         "Participantes o fuentes de datos", "Reclutamiento", "Recolección de datos", "Análisis de datos",
         "Hallazgos", "Primer tema", "Segundo tema", "Discusión", "Limitaciones y fortalezas", "Implicaciones"],
        ["Results"], ["Resultados"]),
    "mixed": (
        ["Method", "Research Design Overview", "Researcher Description", "Participants and Data Sources",
         "Qualitative Component", "Quantitative Component", "Recruitment and Data Collection", "Data Analysis",
         "Qualitative Analysis", "Quantitative Analysis", "Mixed Methods Analysis", "Findings",
         "Qualitative Findings", "Quantitative Results", "Integrated Results", "Discussion"],
        ["Método", "Panorama del diseño de la investigación", "Descripción de los investigadores",
         "Participantes y fuentes de datos", "Componente cualitativo", "Componente cuantitativo",
         "Reclutamiento y recolección de datos", "Análisis de datos", "Análisis cualitativo",
         "Análisis cuantitativo", "Análisis de métodos mixtos", "Hallazgos", "Hallazgos cualitativos",
         "Resultados cuantitativos", "Resultados integrados", "Discusión"],
        ["Results"], ["Resultados"]),
    "replication": (
        ["Method", "Type of Replication", "Comparison With the Original Study", "Participants", "Procedure",
         "Results", "Discussion"],
        ["Método", "Tipo de réplica", "Comparación con el estudio original", "Participantes", "Procedimiento",
         "Resultados", "Discusión"], [], []),
    "meta": (
        ["Method", "Inclusion Criteria", "Search Strategy", "Coding of Studies", "Synthesis", "Results",
         "Discussion"],
        ["Método", "Criterios de inclusión", "Estrategia de búsqueda", "Codificación de los estudios",
         "Síntesis", "Resultados", "Discusión"], [], []),
    "review": (
        ["State of the Research", "First Line of Research", "Second Line of Research",
         "Relations, Contradictions and Gaps", "Next Steps"],
        ["Estado de la investigación", "Primera línea de investigación", "Segunda línea de investigación",
         "Relaciones, contradicciones y vacíos", "Próximos pasos"],
        [], []),  # the book prescribes no sections for a review (1.6): nothing is forbidden
    "theory": (
        ["Development of the Theory", "Analysis of the Theory", "Empirical Support", "Implications"],
        ["Desarrollo de la teoría", "Análisis de la teoría", "Apoyo empírico", "Implicaciones"],
        [], []),  # 1.7: the order of sections can vary; no required sections
    "method": (
        ["The Proposed Method", "Comparison With Current Methods", "Illustration", "Discussion"],
        ["El método propuesto", "Comparación con los métodos actuales", "Ilustración", "Discusión"],
        [], []),  # 1.8: no required headings
}
BAD_LOG = [r"^! ", r"Warning: (Citation|Reference)", r"There were undefined", r"apa7x Warning",
           r"Overfull \\[hv]box", r"Empty bibliography"]
# compiled: every type in man; plus one stu paper and one jou paper in the other language
BUILD = [("man", lang, t) for lang in ("en", "es") for t in SPEC] + [("stu", "en", "qual"), ("jou", "es", "review")]


def run(cmd, **kw):
    return subprocess.run(cmd, capture_output=True, text=True, errors="replace", **kw)


def make(mode, lang, t):
    d = OUT / f"{mode}-{lang}-{t}"
    if d.exists():
        run(["rm", "-rf", str(d)])
    p = run([str(NEW), mode, lang, str(d), t])
    return d, p


def in_order(found, want):
    """Return the first heading of want that is missing or out of order, else None."""
    pos = 0
    for h in want:
        try:
            pos = found.index(h, pos) + 1
        except ValueError:
            return h
    return None


def source_headings(d):
    text = (d / "main.tex").read_text(encoding="utf-8")
    body = text.split("% BODY START", 1)[1].split("% BODY END", 1)[0]
    return re.findall(r"\\(?:sub)*section\{([^}]*)\}", body)


def check_source(mode, lang, t, errs):
    name = f"{mode}-{lang}-{t}"
    d, p = make(mode, lang, t)
    if p.returncode != 0:
        errs.append(f"{name}: new-paper.sh failed: {p.stderr.strip()}")
        return
    en, es, bad_en, bad_es = SPEC[t]
    want, bad = (en, bad_en) if lang == "en" else (es, bad_es)
    got = source_headings(d)
    miss = in_order(got, want)
    if miss:
        errs.append(f"{name}: heading '{miss}' missing or out of order in main.tex (got {got})")
    for b in bad:
        if b in got:
            errs.append(f"{name}: has a '{b}' heading, which this article type does not have")
    text = (d / "main.tex").read_text(encoding="utf-8")
    if "% Skeleton:" not in text and "% Esqueleto:" not in text:
        errs.append(f"{name}: main.tex does not contain the skeleton")
    if "SPDX" in text.split("% BODY START", 1)[1]:
        errs.append(f"{name}: the SPDX header of the skeleton was copied into the paper")


def heading_lines(pdf):
    out = run(["pdftotext", "-layout", str(pdf), "-"]).stdout
    return [re.sub(r"\s+", " ", ln).strip() for ln in out.splitlines()]


def find_headings(lines, want):
    """Index list of want in lines; a run-in Level 3 heading starts its line and ends with a period."""
    pos, missing = 0, None
    for h in want:
        for i in range(pos, len(lines)):
            if lines[i] == h or lines[i].startswith(h + "."):
                pos = i + 1
                break
        else:
            return h
    return missing


def check_build(mode, lang, t):
    name = f"{mode}-{lang}-{t}"
    errs = []
    d = OUT / f"{mode}-{lang}-{t}"
    env = dict(os.environ, APAX_OUT=str(d / "build"), max_print_line="10000", error_line="254",
               half_error_line="200")
    run(["latexmk", "main.tex"], cwd=d, env=env)
    log_f, pdf = d / "build" / "main.log", d / "build" / "main.pdf"
    log = log_f.read_text(errors="replace") if log_f.exists() else ""
    if not pdf.exists():
        return [f"{name}: no PDF produced"]
    for pat in BAD_LOG:
        if re.search(pat, log, re.M):
            errs.append(f"{name}: log matches {pat}")
    en, es, bad_en, bad_es = SPEC[t]
    want, bad = (en, bad_en) if lang == "en" else (es, bad_es)
    lines = heading_lines(pdf)
    miss = find_headings(lines, want)
    if miss:
        errs.append(f"{name}: heading '{miss}' not found in order in the PDF text")
    for b in bad:
        if any(ln == b or ln.startswith(b + ".") for ln in lines):
            errs.append(f"{name}: the PDF has a '{b}' heading")
    return errs


def check_script_args(errs):
    base = OUT / "args"
    run(["rm", "-rf", str(base)])
    p = run([str(NEW), "man", "en", str(base / "a"), "nonsense"])
    if p.returncode == 0:
        errs.append("new-paper.sh accepts an unknown type")
    if (base / "a").exists():
        errs.append("new-paper.sh created the folder although the type is unknown")
    p = run([str(NEW), "long", "en", str(base / "b"), "quant"])
    if p.returncode == 0:
        errs.append("new-paper.sh accepts a type for mode long")
    if (base / "b").exists():
        errs.append("new-paper.sh created the folder although the type is refused")
    p = run([str(NEW), "man", "en", str(base / "c")])
    if p.returncode != 0:
        errs.append("new-paper.sh without a type fails")
    elif "% Skeleton:" in (base / "c" / "main.tex").read_text(encoding="utf-8"):
        errs.append("new-paper.sh without a type inserted a skeleton")
    p = run([str(NEW), "man", "en", str(base / "d"), "qual"])
    q = run([str(NEW), "man", "en", str(base / "e"), "review"])
    if p.returncode or q.returncode or (base / "d" / "main.tex").read_text() == (base / "e" / "main.tex").read_text():
        errs.append("new-paper.sh gives the same paper for different types")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    errs = []
    check_script_args(errs)
    for mode in ("stu", "man", "jou"):
        for lang in ("en", "es"):
            for t in SPEC:
                check_source(mode, lang, t, errs)
    with cf.ThreadPoolExecutor(max_workers=6) as ex:
        for e in ex.map(lambda a: check_build(*a), BUILD):
            errs.extend(e)
    if errs:
        print("\n".join(errs))
        sys.exit(1)
    print(f"ok: 48 skeleton papers, {len(BUILD)} built")


if __name__ == "__main__":
    main()
