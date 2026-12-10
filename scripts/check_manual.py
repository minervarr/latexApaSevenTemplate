#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Check the built user manual (documentationApa/main.pdf) against what it teaches (P6-07.1).

Rules: R-PAGE-3 (one page number per page), R-LONG-2 (front matter numbering), R-FONT-7 (code stays in the margins),
R-HEAD-1, R-HEAD-2, R-HEAD-3, R-CAP-5 (headings in title case, P6-07.3),
R-TABLE-16 (every table and figure is called out by number in the text, P6-07.4),
R-CITE-1, R-REF-1 (the manual cites the APA manual: no 'Empty bibliography' in the log, P6-07.5),
R-NUM-1 (no spelled-out number of 10 or more in the chapter sources, P6-07.6),
R-LIST-5 (one punctuation style per list in the chapter sources, P6-07.7).

Usage: python3 -I scripts/check_manual.py [--build OUTDIR] [--overflow] [PDF]
  --build OUTDIR  (or @test = $APAX_TEST_OUT/docmanual-build) first build the manual with latexmk into OUTDIR (sets APAX_OUT); the PDF is OUTDIR/main.pdf
  --overflow      also check (b): no word ends right of the right margin (540 pt on US Letter) + 2 pt
  --callouts      check only the chapter sources: every tab:/fig: label of a float has a \\ref in the text (no build)
  --numbers       check only the chapter sources: no spelled-out ten to ninety-nine inside a sentence (no build)
  --lists         check only the chapter sources: each itemize/enumerate keeps one style (no build)
  --headings      check only the chapter sources: every heading word of four or more letters starts upper case (no build)
Checks: (a) no two pages print the same page-number token at the top right (and the log has no
'duplicate destination' warning when a log is next to the PDF); (b) the overflow above.
Exit 1 with a message per problem. Standard library only; needs poppler (pdftotext).
"""
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RIGHT_LIMIT = 540 + 2


def pdftotext(*args):
    p = subprocess.run(["pdftotext", *args], capture_output=True, text=True, errors="replace")
    if p.returncode:
        sys.exit(f"pdftotext failed: {p.stderr.strip()}")
    return p.stdout


def page_numbers(pdf):
    """Return {pdf page: token} for the last non-blank token on the first non-blank line of each page."""
    out = {}
    pages = pdftotext("-layout", str(pdf), "-").split("\f")
    for i, text in enumerate(pages, 1):
        lines = [l for l in text.splitlines() if l.strip()]
        if not lines:
            continue
        m = re.search(r"(\S+)\s*$", lines[0])
        # a page number is a roman or arabic numeral; a heading or text line is not
        if m and re.fullmatch(r"[ivxlc]+|\d+", m.group(1)):
            out[i] = m.group(1)
    return out


HEADING = re.compile(r"^\s*\\(?:chapter|section|subsection|subsubsection|paragraph)\*?(?:\[[^\]]*\])?\{(.*?)\}\s*(?:\\label\{[^}]*\})?\s*$")


def heading_problems():
    """Source check (R-CAP-5): in chapters/*.tex a heading word of 4+ letters (outside \\texttt, math, macros) must not start lower case."""
    out = []
    for f in sorted((ROOT / "documentationApa/chapters").glob("*.tex")):
        text = re.sub(r"(?ms)^\\begin\{verbatim\}.*?^\\end\{verbatim\}", lambda m: "\n" * m.group(0).count("\n"), f.read_text(encoding="utf-8"))
        for n, line in enumerate(text.splitlines(), 1):
            if line.lstrip().startswith("%"):
                continue
            m = HEADING.match(line)
            if not m:
                continue
            t = re.sub(r"\\texttt\{(?:[^{}]|\{[^{}]*\})*\}|\\verb(.).*?\1|\$[^$]*\$|\\[A-Za-z]+", " ", m.group(1))
            for w in re.findall(r"[^\W\d_]+(?:['-][^\W\d_]+)*\w*", t):
                if len(re.sub(r"\W", "", w)) >= 4 and w[0].islower() and not re.search(r"\d", w):
                    out.append(f"{f.name}:{n}: heading word '{w}' is not capitalized (R-CAP-5, title case)")
    return out


TENS = "twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety"
UNITS = "one|two|three|four|five|six|seven|eight|nine"
SPELLED = re.compile(r"\b(?:ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen"
                     rf"|(?:{TENS})(?:-(?:{UNITS}))?)\b", re.I)


def number_problems():
    """Source check (R-NUM-1): numbers 10 to 99 are numerals; flag spelled-out ones not at the start of a sentence (outside verbatim, \\texttt, \\verb, quotes)."""
    out = []
    for f in sorted((ROOT / "documentationApa/chapters").glob("*.tex")):
        text = re.sub(r"(?ms)^\\begin\{verbatim\}.*?^\\end\{verbatim\}", lambda m: "\n" * m.group(0).count("\n"), f.read_text(encoding="utf-8"))
        prev = ""
        for n, line in enumerate(text.splitlines(), 1):
            if line.lstrip().startswith("%"):
                continue
            t = re.sub(r"\\texttt\{(?:[^{}]|\{[^{}]*\})*\}|\\verb(.).*?\1|\\[A-Za-z]+(?:\[[^\]]*\])?(?=\{)|``[^']*''", " ", line)
            for m in SPELLED.finditer(t):
                before = (prev + " " + t[:m.start()]).rstrip()
                if not before or re.search(r"[.!?:]$|\\item$|\}$", before) and m.group(0)[0].isupper():
                    continue  # sentence start (R-NUM-1 exception)
                out.append(f"{f.name}:{n}: spelled-out number '{m.group(0)}' (R-NUM-1, use a numeral from 10)")
            if t.strip():
                prev = t[-40:]
    return out


def _first_letter(item):
    """First letter of an item, looking inside a leading \\texttt, \\verb or other macro; '' when none."""
    t = re.sub(r"^\s*\\item(?:\[[^\]]*\])?\s*", "", item)
    t = re.sub(r"\\verb(.)(.*?)\1", r"\2", t)
    t = re.sub(r"\\[A-Za-z]+\*?(?:\[[^\]]*\])?", "", t)
    m = re.search(r"[^\W\d_]", t)
    return m.group(0) if m else ""


def list_problems():
    """Source check (R-LIST-5): the items of one list do not mix a capital and a lower-case start, and a list of
    lower-case phrases does not end every item with a period (semicolons and a final period, or none)."""
    out = []
    for f in sorted((ROOT / "documentationApa/chapters").glob("*.tex")):
        text = re.sub(r"(?ms)^\\begin\{verbatim\}.*?^\\end\{verbatim\}", lambda m: "\n" * m.group(0).count("\n"), f.read_text(encoding="utf-8"))
        text = "\n".join(re.sub(r"(?<!\\)%.*", "", l) for l in text.splitlines())
        stack = []  # [start line, [item offsets]]
        for m in re.finditer(r"\\(?:begin|end)\{(?:itemize|enumerate)\}|\\item\b", text):
            if m.group(0).startswith("\\begin"):
                stack.append([text.count("\n", 0, m.start()) + 1, []])
            elif m.group(0).startswith("\\item"):
                if stack:
                    stack[-1][1].append(m.start())
            elif stack:
                start, offs = stack.pop()
                offs.append(m.start())
                body = [text[offs[i]:offs[i + 1]] for i in range(len(offs) - 1)]
                body = [re.split(r"\\begin\{(?:itemize|enumerate)\}", b)[0] for b in body]  # keep the part before a nested list
                if len(body) < 2:
                    continue
                # items with an inner sentence break are complete sentences that open with a code term (\\texttt{x} takes ...):
                # a list where half or more of the items are like that is a list of sentences and is left alone
                if 2 * sum(bool(re.search(r"[.!?]\s+(?:[A-Z]|\\)", b)) for b in body) >= len(body):
                    continue
                first = [_first_letter(b) for b in body]
                if any(c.isupper() for c in first) and any(c.islower() for c in first):
                    out.append(f"{f.name}:{start}: list mixes capital and lower-case item starts (R-LIST-5)")
                elif all(c.islower() for c in first) and all(b.rstrip().endswith(".") for b in body):
                    out.append(f"{f.name}:{start}: every phrase item ends with a period; use semicolons and a final period, or none (R-LIST-5)")
    return out


def callout_problems():
    """Source check (R-TABLE-16): each tab:/fig: label of an apatable, apalongtable or apafigure outside verbatim has a \\ref to it."""
    labels, refs = [], set()
    for f in sorted((ROOT / "documentationApa/chapters").glob("*.tex")):
        raw = f.read_text(encoding="utf-8")
        text = re.sub(r"(?ms)^\\begin\{verbatim\}.*?^\\end\{verbatim\}", lambda m: "\n" * m.group(0).count("\n"), raw)
        text = "\n".join(l for l in text.splitlines() if not l.lstrip().startswith("%"))
        text = re.sub(r"\\verb(.).*?\1", "", text)
        for m in re.finditer(r"\\begin\{(?:apatable\*?|apalongtable|apafigure\*?)\}.*?\{((?:tab|fig):[^}]*)\}", text):
            labels.append((f.name, m.group(1)))
        refs |= set(re.findall(r"\\(?:auto|c|C)?ref\{([^}]*)\}", text))
    return [f"{n}: {lab} is never called out in the text (R-TABLE-16)" for n, lab in labels if lab not in refs]


def main():
    args = sys.argv[1:]
    build = overflow = False
    outdir = None
    pdf = None
    while args:
        a = args.pop(0)
        if a == "--build":
            val = args.pop(0)
            if val == "@test":  # the test output folder of tests/run.py
                val = os.path.join(os.environ.get("APAX_TEST_OUT", str(ROOT / "build/tests")), "docmanual-build")
            outdir = Path(val).resolve()
        elif a == "--headings":
            p = heading_problems()
            sys.exit("\n".join(p)) if p else print("manual headings: title case, ok") or sys.exit(0)
        elif a == "--numbers":
            p = number_problems()
            sys.exit("\n".join(p)) if p else print("manual numbers: numerals from 10, ok") or sys.exit(0)
        elif a == "--lists":
            p = list_problems()
            sys.exit("\n".join(p)) if p else print("manual lists: one punctuation style per list, ok") or sys.exit(0)
        elif a == "--callouts":
            p = callout_problems()
            sys.exit("\n".join(p)) if p else print("manual callouts: every float is called out, ok") or sys.exit(0)
        elif a == "--overflow":
            overflow = True
        else:
            pdf = Path(a)
    if outdir:
        outdir.mkdir(parents=True, exist_ok=True)
        env = dict(os.environ, APAX_OUT=str(outdir))
        p = subprocess.run(["latexmk", "-g", "main.tex"], cwd=ROOT / "documentationApa", env=env,
                           capture_output=True, text=True, errors="replace")
        if p.returncode:
            sys.exit("manual build failed:\n" + (p.stdout + p.stderr)[-2000:])
        pdf = outdir / "main.pdf"
    if pdf is None:
        pdf = ROOT / "documentationApa/build/main.pdf"
    if not pdf.exists():
        sys.exit(f"{pdf}: not found")
    problems = heading_problems() + callout_problems() + number_problems() + list_problems()
    seen = {}
    for pg, tok in page_numbers(pdf).items():
        if tok in seen:
            problems.append(f"page number {tok} printed on PDF pages {seen[tok]} and {pg} (R-PAGE-3)")
        else:
            seen[tok] = pg
    log = pdf.with_suffix(".log")
    if log.exists() and re.search(r"Empty bibliography", log.read_text(errors="replace")):
        problems.append(f"{log.name}: 'Empty bibliography' warning, the manual cites nothing (R-CITE-1, R-REF-1)")
    if log.exists() and re.search(r"duplicate destination", log.read_text(errors="replace")):
        problems.append(f"{log.name}: 'ignoring duplicate destination' warning")
    if overflow:
        box = pdftotext("-bbox", str(pdf), "-")
        page = 0
        for line in box.splitlines():
            if "<page " in line:
                page += 1
            m = re.search(r'xMax="([\d.]+)".*>(.*)</word>', line)
            if m and float(m.group(1)) > RIGHT_LIMIT:
                problems.append(f"PDF page {page}: '{m.group(2)}' ends at {m.group(1)} pt, past the right margin (R-FONT-7)")
    if problems:
        sys.exit("\n".join(problems))
    print(f"manual: {len(seen)} numbered pages, no duplicate number" + (", no overflow" if overflow else ""))


main()
