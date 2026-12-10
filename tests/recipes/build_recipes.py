#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Build every recipe in docs/recipes/ (P4-03) and check the result.

Usage: python3 tests/recipes/build_recipes.py [recipe-stem ...]
Output goes to $APAX_TEST_OUT/recipes/<stem>/ (default build/tests/recipes/<stem>/).
Each recipe must compile with latexmk (LuaLaTeX + biber) from docs/recipes/, leave no error,
no apa7x warning, no undefined citation or reference and no overfull box, give a tagged PDF,
and print the strings listed in EXPECT below (read from the PDF text).
"""
import concurrent.futures as cf
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
RECIPES = ROOT / "docs" / "recipes"
OUT = Path(os.environ.get("APAX_TEST_OUT", ROOT / "build" / "tests")).resolve() / "recipes"

# stem -> strings that must occur in the PDF text (whitespace collapsed)
EXPECT = {
    "01-table-notes": ["Table 1", "Mean Recall Scores by Sleep Condition", "Note.", "Scores range from 0 to 20",
                       "Eight hours in bed", "< .01", "Grady"],
    "02-long-table": ["Table 1", "Scores of Every Participant", "P50", "Scores range from 0 to 20"],
    "03-landscape-table": ["Table 1", "Correlations Among the Twelve Study Variables", "Pearson coefficients",
                           "After the table the text continues"],
    "04-figure-file": ["Figure 1", "Mean Recall Score by Group", "The square marks the group mean"],
    "05-figure-tikz": ["Figure 1", "Conceptual Model of Sleep and Memory", "Sleep", "Memory",
                       "Arrows show the expected direction"],
    "06-block-quote": ["Self-talk is a pervasive feature", "(Smith, 2020, p. 5)", "The text continues here",
                       "Storybooks give young readers", "(Grady et al., 2019, p. 207)", "a narrow set of emotions",
                       "(Grady et al., 2019, p. 208)"],
    "07-seriation": ["(a) read the instructions", "(b) completed the task", "and (c) answered a questionnaire",
                     "1. The experimenter greeted the participant."],
    "08-appendix-table": ["Appendix", "Questionnaire Items", "Table A1", "Wording of the Questionnaire Items",
                          "Grady"],
    "09-authors-affiliations": ["Ana Lopez", "Ben Ortega", "Carla Diaz", "Faculty of Education, Another University",
                                "Author Note", "no known conflict of interest"],
    "10-spanish-paper": ["Tabla 1", "Referencias", "Método", "Según Jackson", "Puntuaciones medias de recuerdo"],
    "11-long-chapter": ["Contents", "Chapter 1", "Introduction", "Chapter 2", "Appendix", "References"],
    "12-all-citations": ["(Grady", "R Core Team", "Pew Research Center", "National Institute of Mental Health",
                         "Merriam-Webster", "PsyArXiv", "References"],
    "13-statistics-quotes": ["An epigraph is a block set apart", "Ana Lopez, Notes on Method", "nine dropped out", "Dropouts were not replaced",
                             "= 14.2", "the interval is 95% CI [.35, .95]", "[−2.43, 4.31]", "1234", "1,234,567",
                             "working memory (WM)", "intelligence quotients (IQs)", "disorder [ADHD])", "Later the same calls print only the abbreviations: WM and IQs", "there [sic] pets",
                             "never [emphasis added]", "(Grady et al., 2019, p. 208)", "1. The experimenter greeted"],
    "19-thesis-to-article": ["Sleep and Memory in College Students", "Author Note", "based on the doctoral dissertation", "Keywords: sleep, memory, students",
                             "Method", "Participants", "Table 1", "Discussion", "References", "Appendix"],
    "20-style-and-bias": ["Writing Style and Bias-Free Language", "I examined how adults", "older adults", "Black, Latina, or White",
                          "gave their own account", "References"],
    "18-legal-es-mexico-colombia": ["Referencias", "Código Penal Federal (1931)", "Proceso 26103, 2007", "(Colombia), en 1887."],
    "17-legal-references": ["Brown v. Board of Education, 347 U.S. 483 (1954).", "Obergefell v. Hodges, 576 U.S. ___ (2015).",
                            "Daubert v. Merrell Dow Pharmaceuticals, Inc., 951 F.2d 1128 (9th Cir. 1991).",
                            "aff’d, 727 F.2d 888 (10th Cir. 1984)", "Florida Mental Health Act, Fla. Stat. § 394 (1971 & rev. 2009).",
                            "U.S. Const. amend. XVIII (repealed 1933).", "S.C. Const. art. XI, § 3.", "Durflinger v. Artiles (1981/1984)"],
}
BAD_LOG = [r"^! ", r"Warning: (Citation|Reference)", r"There were undefined", r"apa7x Warning",
           r"Overfull \\[hv]box", r"Empty bibliography"]


def run(cmd, **kw):
    return subprocess.run(cmd, capture_output=True, text=True, errors="replace", **kw)


def build(stem):
    out = OUT / stem
    out.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, APAX_OUT=str(out), max_print_line="10000", error_line="254", half_error_line="200")
    p = run(["latexmk", f"{stem}.tex"], cwd=RECIPES, env=env)
    errs = []
    pdf = out / f"{stem}.pdf"
    log_f = out / f"{stem}.log"
    log = log_f.read_text(errors="replace") if log_f.exists() else ""
    if p.returncode or not pdf.exists():
        tail = "\n".join((log or p.stdout + p.stderr).splitlines()[-12:])
        return [f"{stem}: latexmk exit {p.returncode}\n{tail}"]
    for pat in BAD_LOG:
        m = re.search(pat, log, re.M)
        if m:
            errs.append(f"{stem}: log matches /{pat}/: {log[max(0, m.start() - 30):m.end() + 80].strip()!r}")
    blg = out / f"{stem}.blg"
    if blg.exists() and re.search(r"^(WARN|ERROR) ", blg.read_text(errors="replace"), re.M):
        errs.append(f"{stem}: biber reported warnings or errors ({blg})")
    info = run(["pdfinfo", str(pdf)]).stdout
    if not re.search(r"^Tagged:\s+yes", info, re.M):
        errs.append(f"{stem}: PDF is not tagged")
    text = re.sub(r"\s+", " ", run(["pdftotext", "-layout", str(pdf), "-"]).stdout)
    for s in EXPECT.get(stem, []):
        if re.sub(r"\s+", " ", s) not in text:
            errs.append(f"{stem}: text not found in the PDF: {s!r}")
    return errs


def main():
    stems = sys.argv[1:] or sorted(f.stem for f in RECIPES.glob("*.tex"))
    missing = [s for s in stems if s not in EXPECT]
    if missing and not sys.argv[1:]:
        sys.exit(f"build_recipes: no expectations for {missing}; add them to EXPECT")
    with cf.ThreadPoolExecutor(max_workers=4) as ex:
        results = list(ex.map(build, stems))
    bad = [e for r in results for e in r]
    for stem, r in zip(stems, results):
        print(f"{stem}: {'FAIL' if r else 'ok'}")
    for e in bad:
        print("FAIL " + e)
    print(f"{len(stems)} recipe(s), {len(bad)} problem(s)")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
