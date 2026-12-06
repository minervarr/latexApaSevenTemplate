#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""apa7x test runner (P0-04). Standard library only. See tests/guide.tex.

Usage:
  python3 tests/run.py [GROUP ...]            run all groups, or the named ones
  python3 tests/run.py --update-golden GROUP  rewrite tests/golden/GROUP/*.png
  options: --build-root DIR (default $APAX_TEST_OUT or build/tests), -j N, -v

A test is tests/<group>/<name>.tex plus tests/<group>/<name>.expect.
Groups and files whose name starts with "_" are ignored (templates).
"""
import argparse
import concurrent.futures as cf
import os
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TESTS = ROOT / "tests"
GOLDEN = TESTS / "golden"
DEFAULT_SNAP_MAX = 0.5  # percent of pixels allowed to differ


class Fail(Exception):
    pass


def run(cmd, **kw):
    return subprocess.run(cmd, capture_output=True, text=True, errors="replace", **kw)


def discover(groups):
    found = {}
    for gdir in sorted(TESTS.iterdir()):
        if not gdir.is_dir() or gdir.name.startswith(("_", ".")) or gdir.name == "golden":
            continue
        if groups and gdir.name not in groups:
            continue
        tests = [t for t in sorted(gdir.glob("*.tex")) if not t.name.startswith("_")]
        if tests:
            found[gdir.name] = tests
    for g in groups:
        if g not in found:
            sys.exit(f"run.py: no tests found for group '{g}'")
    return found


def parse_expect(path):
    """Return a list of (line_no, raw_line, key, value)."""
    checks = []
    for no, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if ":" not in line:
            raise Fail(f"{path.name}:{no}: not 'key: value': {raw}")
        key, value = line.split(":", 1)
        checks.append((no, raw, key.strip(), value.strip()))
    return checks


def compile_test(tex, outdir):
    outdir.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, APAX_OUT=str(outdir), max_print_line="10000", error_line="254",
               half_error_line="200")
    p = run(["latexmk", "-r", str(ROOT / "latexmkrc"), str(tex.relative_to(ROOT))], cwd=ROOT, env=env)
    return p.returncode, p.stdout + p.stderr


def read_log(outdir, name):
    f = outdir / f"{name}.log"
    return f.read_text(encoding="utf-8", errors="replace") if f.exists() else ""


UNITS = {"pt": 1.0, "bp": 72.27 / 72, "in": 72.27, "cm": 72.27 / 2.54, "mm": 72.27 / 25.4,
         "em": 1.0, "ex": 1.0, "": 1.0}


def num_unit(s):
    m = re.fullmatch(r"\s*([-+]?\d*\.?\d+)\s*([a-z]*)\s*", s)
    if not m or m.group(2) not in UNITS:
        return None
    return float(m.group(1)) * UNITS[m.group(2)], m.group(2)


def check_apatest(value, log):
    m = re.fullmatch(r"([\w.@-]+)\s*=\s*(.*?)(?:\s*(?:±|\+-|\+/-)\s*(.+))?", value)
    if not m:
        raise Fail("syntax: apatest: key = value [± tol]")
    key, want, tol = m.group(1), m.group(2).strip(), m.group(3)
    got = re.findall(rf"^APATEST:{re.escape(key)}=(.*)$", log, re.M)
    if not got:
        raise Fail(f"no 'APATEST:{key}=' line in the log (is the module logging it?)")
    got = [g.strip() for g in got]
    wn = num_unit(want)
    for g in got:
        gn = num_unit(g)
        if tol is not None:
            tn = num_unit(tol)
            if wn is None or gn is None or tn is None:
                raise Fail(f"tolerance needs numeric values (got '{g}', want '{want}')")
            if abs(gn[0] - wn[0]) <= tn[0] + 1e-9:
                return
        elif g == want or (wn and gn and abs(gn[0] - wn[0]) < 1e-9):
            return
    raise Fail(f"APATEST:{key} is {' | '.join(got)}, expected {want}" + (f" ± {tol}" if tol else ""))


WORD_RE = re.compile(r'<word xMin="([\d.]+)" yMin="([\d.]+)" xMax="[\d.]+" yMax="[\d.]+">([^<]*)</word>')


def check_gap(value, pdf):
    """'gap: A -> B = PT +- TOL': top-to-top distance (pt) from the first word A to the next word B.

    Words are the first occurrence of A and the first occurrence of B after it, in reading order of
    pdftotext -bbox. Both words are assumed to be in the same font size, so top-to-top equals the
    baseline distance.
    """
    m = re.fullmatch(r"\s*(\S+)\s*->\s*(\S+)\s*=\s*([\d.]+)\s*pt\s*\+-\s*([\d.]+)\s*", value)
    if not m:
        raise Fail("gap: expected 'A -> B = PT pt +- TOL'")
    a, b, want, tol = m.group(1), m.group(2), float(m.group(3)), float(m.group(4))
    words = WORD_RE.findall(run(["pdftotext", "-bbox", str(pdf), "-"]).stdout)
    ia = next((i for i, w in enumerate(words) if w[2] == a), None)
    if ia is None:
        raise Fail(f"gap: word '{a}' not found in PDF")
    ib = next((i for i in range(ia + 1, len(words)) if words[i][2] == b), None)
    if ib is None:
        raise Fail(f"gap: word '{b}' not found after '{a}'")
    got = float(words[ib][1]) - float(words[ia][1])
    if abs(got - want) > tol:
        raise Fail(f"gap '{a}' -> '{b}' is {got:.1f}pt, expected {want:g}pt ± {tol:g}")
    return f"{got:.1f}pt"


def check_ypos(value, pdf):
    """'ypos: WORD on page N = PT pt +- TOL': yMin of the first WORD on page N (pdftotext -bbox)."""
    m = re.fullmatch(r"\s*(\S+)\s+on page\s+(\d+)\s*=\s*([\d.]+)\s*pt\s*\+-\s*([\d.]+)\s*", value)
    if not m:
        raise Fail("ypos: expected 'WORD on page N = PT pt +- TOL'")
    word, page, want, tol = m.group(1), int(m.group(2)), float(m.group(3)), float(m.group(4))
    out = run(["pdftotext", "-bbox", "-f", str(page), "-l", str(page), str(pdf), "-"]).stdout
    hit = next((w for w in WORD_RE.findall(out) if w[2] == word), None)
    if hit is None:
        raise Fail(f"ypos: word '{word}' not found on page {page}")
    got = float(hit[1])
    if abs(got - want) > tol:
        raise Fail(f"ypos '{word}' on page {page} is {got:.1f}pt, expected {want:g}pt ± {tol:g}")
    return f"{got:.1f}pt"


def check_same_page(value, pdf):
    """'same-page: A, B': the first occurrence of word A and of word B are on the same page."""
    a, b = [x.strip() for x in value.split(",")]
    pages = run(["pdftotext", str(pdf), "-"]).stdout.split("\f")
    where = {}
    for word in (a, b):
        where[word] = next((i + 1 for i, t in enumerate(pages) if re.search(rf"\b{re.escape(word)}\b", t)), None)
        if where[word] is None:
            raise Fail(f"same-page: word '{word}' not found in PDF")
    if where[a] != where[b]:
        raise Fail(f"'{a}' is on page {where[a]} but '{b}' is on page {where[b]}")
    return f"page {where[a]}"


def norm(s):
    return re.sub(r"\s+", " ", s)


def check_snapshot(value, group, name, pdf, outdir, update):
    opts = dict(re.findall(r"(\w+)=(\S+)", value))
    page = int(opts.get("page", "1"))
    limit = float(opts.get("max", str(DEFAULT_SNAP_MAX)).rstrip("%"))
    prefix = outdir / f"{name}-snap{page}"
    p = run(["pdftoppm", "-r", "50", "-png", "-f", str(page), "-l", str(page), "-singlefile",
             str(pdf), str(prefix)])
    png = Path(f"{prefix}.png")
    if p.returncode or not png.exists():
        raise Fail(f"pdftoppm failed for page {page}: {p.stderr.strip()}")
    gold = GOLDEN / group / f"{name}-p{page}.png"
    if update:
        gold.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(png, gold)
        return f"golden written: {gold.relative_to(ROOT)}"
    if not gold.exists():
        raise Fail(f"golden image missing: {gold.relative_to(ROOT)} "
                   f"(create with: python3 tests/run.py --update-golden {group})")
    diff = outdir / f"{name}-diff{page}.png"
    c = run(["compare", "-metric", "AE", "-fuzz", "5%", str(gold), str(png), str(diff)])
    m = re.match(r"\s*([0-9.e+]+)", c.stderr)
    if not m:
        raise Fail(f"compare failed (different image size?): {c.stderr.strip()}")
    ae = float(m.group(1))
    w, h = map(int, run(["identify", "-format", "%w %h", str(png)]).stdout.split())
    pct = 100.0 * ae / (w * h)
    if pct > limit:
        raise Fail(f"page {page} differs from golden in {ae:.0f} px ({pct:.2f}% > {limit}%); diff: {diff}")
    return f"{pct:.2f}% differ"


def run_test(group, tex, build_root, update):
    """Return (name, [(status, label, detail)])."""
    name = tex.stem
    outdir = build_root / group
    results = []
    exp_path = tex.with_suffix(".expect")
    if not exp_path.exists():
        return name, [("FAIL", f"{name}.expect", "missing .expect file")]
    try:
        checks = parse_expect(exp_path)
    except Fail as e:
        return name, [("FAIL", "expect", str(e))]
    want_fail = any(k == "build" and v == "fail" for _, _, k, v in checks)
    rc, out = compile_test(tex, outdir)
    log = read_log(outdir, name)
    pdf = outdir / f"{name}.pdf"
    if want_fail:
        if rc == 0:
            results.append(("FAIL", "build: fail", "compilation succeeded but was expected to fail"))
        else:
            results.append(("ok", "build: fail", "failed as expected"))
    elif rc != 0 or not pdf.exists():
        tail = "\n".join((log or out).splitlines()[-15:])
        results.append(("FAIL", "build", f"latexmk exit {rc}; log tail:\n{tail}"))
        return name, results
    cache = {}

    def pdf_text():
        if "text" not in cache:
            cache["text"] = norm(run(["pdftotext", "-layout", str(pdf), "-"]).stdout)
        return cache["text"]

    for no, raw, key, value in checks:
        label = f"{name}.expect:{no}: {raw.strip()}"
        try:
            detail = ""
            if key == "build":
                if value not in ("ok", "fail"):
                    raise Fail("build: ok|fail")
                continue
            if key == "log-no":
                m = re.search(value, log, re.M)
                if m:
                    raise Fail(f"log matches /{value}/: ..{log[max(0, m.start()-40):m.end()+60].strip()}..")
            elif key == "log-has":
                if not re.search(value, log, re.M):
                    raise Fail(f"log has no match for /{value}/")
            elif key == "apatest":
                check_apatest(value, log)
            elif key == "text":
                if norm(value) not in pdf_text():
                    raise Fail(f"text not found in PDF: '{value}'")
            elif key == "gap":
                detail = check_gap(value, pdf)
            elif key == "same-page":
                detail = check_same_page(value, pdf)
            elif key == "ypos":
                detail = check_ypos(value, pdf)
            elif key == "text-order":
                parts = [norm(x.strip()) for x in value.split("<")]
                text, pos = pdf_text(), 0
                for part in parts:
                    i = text.find(part, pos)
                    if i < 0:
                        where = "after the previous item" if pos else "in the PDF"
                        raise Fail(f"'{part}' not found {where} (expected order: {' < '.join(parts)})")
                    pos = i + len(part)
            elif key == "pages":
                info = run(["pdfinfo", str(pdf)]).stdout
                m = re.search(r"^Pages:\s+(\d+)", info, re.M)
                got = int(m.group(1)) if m else -1
                if got != int(value):
                    raise Fail(f"PDF has {got} pages, expected {value}")
            elif key == "tagged":
                info = run(["pdfinfo", str(pdf)]).stdout
                m = re.search(r"^Tagged:\s+(\w+)", info, re.M)
                got = m.group(1).lower() if m else "?"
                if got != value.lower():
                    raise Fail(f"pdfinfo says Tagged: {got}, expected {value}")
            elif key == "font":
                fonts = run(["pdffonts", str(pdf)]).stdout
                if not re.search(re.escape(value), fonts):
                    raise Fail(f"font '{value}' not in pdffonts; fonts: "
                               + ", ".join(sorted({l.split()[0] for l in fonts.splitlines()[2:] if l.strip()})))
            elif key == "script":
                # run a command from the repo root; non-zero exit fails the check (P4-04)
                # the script sees the build root and this test's PDF (also with --build-root)
                env = dict(os.environ, APAX_TEST_OUT=str(outdir.parent), APAX_TEST_PDF=str(pdf))
                p = run(shlex.split(value), cwd=ROOT, env=env)
                if p.returncode:
                    raise Fail(f"'{value}' exited {p.returncode}:\n" + (p.stderr + p.stdout).strip())
                detail = p.stdout.strip().splitlines()[-1] if p.stdout.strip() else ""
            elif key == "snapshot":
                detail = check_snapshot(value, group, name, pdf, outdir, update)
            else:
                raise Fail(f"unknown check type '{key}'")
            results.append(("ok", label, detail))
        except Fail as e:
            results.append(("FAIL", label, str(e)))
    return name, results


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("groups", nargs="*")
    ap.add_argument("--update-golden", action="store_true",
                    help="rewrite snapshot PNGs of the given group(s) (only on purpose)")
    ap.add_argument("--build-root", default=os.environ.get("APAX_TEST_OUT", str(ROOT / "build" / "tests")))
    ap.add_argument("-j", type=int, default=min(4, os.cpu_count() or 1))
    ap.add_argument("-v", action="store_true", help="also list passing checks")
    a = ap.parse_args()
    if a.update_golden and not a.groups:
        sys.exit("run.py: --update-golden needs a group name")
    build_root = Path(a.build_root).resolve()
    found = discover(a.groups)
    jobs = [(g, t) for g, ts in found.items() for t in ts]
    with cf.ThreadPoolExecutor(max_workers=max(1, a.j)) as ex:
        futs = [ex.submit(run_test, g, t, build_root, a.update_golden) for g, t in jobs]
        done = [f.result() for f in futs]
    nfail = 0
    print(f"{'group/test':<34} {'checks':>6} {'failed':>6}  result")
    for (g, t), (name, res) in zip(jobs, done):
        bad = [r for r in res if r[0] == "FAIL"]
        nfail += len(bad)
        print(f"{g + '/' + name:<34} {len(res):>6} {len(bad):>6}  {'FAIL' if bad else 'ok'}")
    for (g, t), (name, res) in zip(jobs, done):
        for status, label, detail in res:
            if status == "FAIL":
                print(f"\nFAIL tests/{g}/{label}")
                print("     " + detail.replace("\n", "\n     "))
            elif a.v or a.update_golden:
                print(f"  ok  tests/{g}/{label}" + (f"  [{detail}]" if detail else ""))
    print(f"\n{len(jobs)} test(s), {nfail} failed check(s)")
    sys.exit(1 if nfail else 0)


if __name__ == "__main__":
    main()
