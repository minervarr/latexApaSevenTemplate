# AGENTS.md — rules for every agent working in this repo

You are building **apa7x**, a LuaLaTeX class for APA 7th-edition papers (English + Spanish;
student, professional, journal and long-form modes). Read this file fully before you start.

## Parameters

Always use `git_wrapper` instead of plain `git`.

To write documentation always use .tex files, render them is not needed.

Decisions already made (do not reopen them):
- **Pure LaTeX.** No Word/.docx export, no Markdown/HTML documentation.
- **Documentation is plain `.tex`** with the vanilla `article` class and standard packages. It is
  written to be read as source and is **never compiled** as part of the work (`make lint` checks it with chktex).
  The only Markdown files are `AGENTS.md`, `CLAUDE.md` (agent tools load them by name) and `README.md` (GitHub landing page).
  **Exception:** `documentationApa/` is the user manual written *with* apa7x (`mode=long`). It is compiled later by the user; it is the only folder allowed to break the plain-`article` rule.
- **Accessibility is on by default**: documents, tests and starters start with `\DocumentMetadata{...tagging=on}`.
- **The long-document mode is `mode=long`** (theses, dissertations, reports). Never hardcode the word "thesis";
  the kind of document is free text (`\documenttype{...}`).
- **License: AGPL-3.0-or-later.** Every new file in `tex/`, `scripts/` and `tests/` starts with
  `% SPDX-License-Identifier: AGPL-3.0-or-later` (or `#` for scripts).

## 1. Read first (in this order)
1. `ROADMAP.tex`: phases, task index, dependency graph.
2. Your task file `tasks/<ID>-*.tex`: goal, owned files, steps, acceptance criteria.
3. `docs/spec/apa7-rules.tex`: the APA rules (rule IDs `R-*`). This is the source of truth.
4. `docs/spec/architecture.tex`: file layout, public API, internal conventions.
5. When it exists: `docs/ai-guide.tex` (how to **use** the class to write papers).

## 2. Roles
- **Orchestrator** (human or lead agent): assigns tasks, reviews, **commits**.
- **Worker**: does one task. Does not commit and does not push.
- **Reviewer**: checks a task in `review` against its acceptance criteria and the rules, then sets it to `done` or back to `todo` with notes. A reviewer never reviews its own work.

## 3. Task lifecycle
Status is stored **only** in the comment header at the top of the task file (the `% status:` line), never in
`ROADMAP.tex`. Keep the `% key: value` format exactly; `scripts/roadmap_status.py` reads it. Run `make status` to see the board and the tasks that are ready.

```
todo ──claim──▶ claimed:<agent-name> ──finish──▶ review ──approve──▶ done
                     │                              │
                     └──blocked──▶ blocked:<reason> └──reject──▶ todo (notes in Log)
```
- A task is **ready** when all `depends_on` tasks are `done`. Do not start a task that is not ready.
- To claim: change `% status:` to `claimed:<your-name>` and add a line to the task's `Log` section (newest last, `YYYY-MM-DD name: text`).
- If you are blocked, set `status: blocked:<short reason>`, explain in the Log, and stop.
- When you finish: set `status: review` and fill in the Log (what changed, how it was verified, open issues).

## 4. Git (important: the wrapper stages everything)
`git_wrapper` only supports `commit`, `push`, `save`, `keys` and `version`. `git_wrapper commit "<msg>"`
stages **all** changes in the working tree. Because of that:
- **Workers never commit.** Several workers may share one working tree; a commit by one would
  include the half-finished files of another.
- The orchestrator commits once per reviewed task, when no worker is running, with the message
  `"<ID>: <title>"` (e.g., `"P1-03: APA headings levels 1–5"`).
- Read-only git commands (`git status`, `git diff`, `git log`) are fine for inspection.

## 5. File ownership (how parallel work avoids conflicts)
- Each task lists `owned_files`. **Only edit files you own**, plus your own task file.
- Need a change in a file you do not own? Do not edit it. Write the request in your Log and
  set `status: blocked:needs-<ID>` if you cannot continue without it.
- `tex/apa7x.cls`, `docs/spec/architecture.tex` and `docs/api.json` belong to P0-03. After P0, a
  change to them needs its own task.
- `docs/spec/apa7-rules.tex` may be edited by anyone **only to add** a missing rule, with its
  manual section. Never change the meaning of an existing rule without a task for it.
- Build output goes to `build/<task-id>/`, so parallel builds do not overwrite each other.

## 6. Definition of done (a task may go to `review` only if all are true)
1. Every acceptance criterion in the task file is met, and each is checked off (change `\item[$\square$]` to `\item[$\boxtimes$]`).
2. `make test` passes (all tests, not only yours) and `make lint` passes.
3. Tests compile with tagging on, and each rule ID the task implements has at least one test in `tests/` that would fail without the change.
4. Golden snapshots were updated only on purpose, and the Log says why.
5. If the public API changed: `docs/api.json` and `docs/ai-guide.tex` are updated (only possible in tasks that own them).
6. No literal English or Spanish UI strings outside `tex/apa7x-lang-*.def`.
7. The module header lists the rule IDs it implements.

## 7. Rules about content
- Do not make up APA rules. If you are unsure, look for the rule in `apa7-rules.tex`. If it is not there,
  add it with the section reference, or mark it `[VERIFY]` and say so in your Log.
- Do not change how `biblatex-apa` formats references (R-REF-8). Only configure it.
- Do not write manual spacing (`\vspace`, `\\[..]`, `\hspace`) in templates or examples.
  Spacing belongs in the class.
- LuaLaTeX only. Do not add pdfLaTeX/XeLaTeX branches.
- Prefer kernel features (hooks, `\NewDocumentCommand`, `\ProcessKeyOptions`) over old packages.

## 8. Commands
| Command | What it does |
|---------|--------------|
| `make status` | Shows the task board and lists the ready tasks |
| `make build` | Builds the example document *(from P0-01)* |
| `make test` | Runs all tests *(from P0-04)* |
| `make test T=<group>` | Runs one test group *(from P0-04)* |
| `make lint` | Runs chktex with `.chktexrc` *(from P0-04)* |
| `make examples` | Builds all starters *(from P4-01)* |
| `make clean` | Removes `build/` *(from P0-01)* |

## 9. Environment
Arch Linux, TeX Live 2026, LuaHBTeX 1.24, biber, latexmk, chktex, poppler (`pdftotext`, `pdftoppm`),
ImageMagick (`compare`), python3. Times New Roman is not installed; TeX Gyre Termes is.
