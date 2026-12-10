#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Task board for the apa7x roadmap.

Reads the comment header of every tasks/*.tex file ("% key: value" lines between "% ---" markers) and prints:
  1. the board (each task with its status),
  2. the tasks that are READY (status todo and every dependency done),
  3. problems: unknown dependencies, dependency cycles, files owned by more than one task.

Usage: python3 scripts/roadmap_status.py [--ready] [--check]
  --ready  print only the IDs of ready tasks (one per line), for orchestrator scripts
  --check  print only problems; exit code 1 if there are any
Standard library only.
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
TASKS = ROOT / "tasks"


def parse(path):
    text = path.read_text(encoding="utf-8")
    m = re.search(r"^% ---\n(.*?)\n% ---\n", text, re.S | re.M)
    if not m:
        raise SystemExit(f"{path}: missing task header")
    data, key = {}, None
    for line in m.group(1).splitlines():
        line = line[2:] if line.startswith("% ") else line.lstrip("%")
        if line.startswith("  - ") and key:
            data[key].append(line[4:].strip())
            continue
        k, _, v = line.partition(":")
        key, v = k.strip(), v.strip()
        if v.startswith("[") and v.endswith("]"):
            data[key] = [x.strip() for x in v[1:-1].split(",") if x.strip()]
        elif v == "":
            data[key] = []
        else:
            data[key] = v
    data["file"] = path.name
    return data


def load():
    tasks = {}
    for p in sorted(TASKS.glob("*.tex")):
        t = parse(p)
        tasks[t["id"]] = t
    return tasks


def problems(tasks):
    out = []
    for t in tasks.values():
        for d in t.get("depends_on", []):
            if d not in tasks:
                out.append(f"{t['id']}: unknown dependency {d}")
    # cycles (DFS)
    state = {}

    def visit(n, stack):
        state[n] = 1
        for d in tasks[n].get("depends_on", []):
            if d not in tasks:
                continue
            if state.get(d) == 1:
                out.append("cycle: " + " -> ".join(stack + [d]))
            elif not state.get(d):
                visit(d, stack + [d])
        state[n] = 2

    for n in tasks:
        if not state.get(n):
            visit(n, [n])
    # ownership overlaps: a file shared by two open tasks is a problem only when neither
    # depends (transitively) on the other. Done tasks and tasks merged into another are history.
    # The path is the first word of the entry; "(...)" after it is a comment.
    def ancestors(n, seen=None):
        seen = set() if seen is None else seen
        for d in tasks.get(n, {}).get("depends_on", []):
            if d in tasks and d not in seen:
                seen.add(d)
                ancestors(d, seen)
        return seen

    def closed(t):
        st = t.get("status", "")
        return st == "done" or st.startswith("blocked:merged")

    # Files that several open tasks may extend independently (new strings, new sections, new
    # test files): tasks only append to them, so they need no ordering (ROADMAP section 6c).
    shared_append = ("tex/apa7x-lang-en.def", "tex/apa7x-lang-es.def", "docs/ai-guide.tex",
                     "docs/usage.tex", "docs/known-issues.tex", "docs/api.json",
                     "tests/recipes/build_recipes.py", "scripts/check_ai_guide.py",
                     "scripts/check_api.py")

    anc = {n: ancestors(n) for n in tasks}
    owners = {}
    for t in tasks.values():
        if closed(t):
            continue
        for f in t.get("owned_files", []):
            path = f.split()[0] if f.split() else f
            if path in shared_append or path.startswith("tests/"):
                continue
            owners.setdefault(path, []).append(t["id"])
    for f, ids in owners.items():
        for i, a in enumerate(ids):
            for b in ids[i + 1:]:
                if a not in anc[b] and b not in anc[a]:
                    out.append(f"file owned by two unordered open tasks: {f} -> {a}, {b}")
    return out


def ready(tasks):
    return [t["id"] for t in tasks.values()
            if t.get("status") == "todo"
            and all(tasks.get(d, {}).get("status") == "done" for d in t.get("depends_on", []))]


def main():
    tasks = load()
    if "--ready" in sys.argv:
        print("\n".join(ready(tasks)))
        return 0
    probs = problems(tasks)
    if "--check" in sys.argv:
        print("\n".join(probs) or "no problems")
        return 1 if probs else 0

    counts = {}
    phase = None
    for t in tasks.values():
        st = t.get("status", "?")
        counts[st.split(":")[0]] = counts.get(st.split(":")[0], 0) + 1
        if t["phase"] != phase:
            phase = t["phase"]
            print(f"\n{phase}")
        deps = ",".join(t.get("depends_on", [])) or "-"
        print(f"  {t['id']:<7} {st:<22} {t['title']:<55} deps: {deps}")
    print("\nTotals: " + ", ".join(f"{k}={v}" for k, v in sorted(counts.items())))
    r = ready(tasks)
    print("Ready now: " + (", ".join(r) if r else "(none)"))
    if probs:
        print("\nPROBLEMS:\n  " + "\n  ".join(probs))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
