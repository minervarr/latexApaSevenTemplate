# latexApaSevenTemplate — `apa7x`

A LuaLaTeX class for **APA 7th edition** papers, made to be ready to write in, and documented so that
AI agents can use it correctly.

- Docs: plain `.tex` files, meant to be read as source
- License: AGPL-3.0-or-later
- Modes: student paper, professional manuscript, journal-style preprint, long-form (thesis, dissertation, report)
- Languages: English and Spanish (`lang=en|es`)
- References: `biblatex-apa` + biber
- Build: `latexmk` with LuaLaTeX

> **Status: in development.** The work follows [`ROADMAP.tex`](ROADMAP.tex). Run `make status` to see progress.

## For contributors and agents
| File | What it is |
|------|------------|
| [`AGENTS.md`](AGENTS.md) | Rules for every agent: roles, task lifecycle, file ownership, definition of done |
| [`ROADMAP.tex`](ROADMAP.tex) | Phases, task index, dependency waves, orchestrator playbook, risks |
| [`tasks/`](tasks/) | One file per task, with its status, owned files, steps and acceptance criteria |
| [`docs/spec/apa7-rules.tex`](docs/spec/apa7-rules.tex) | The APA 7 rules with IDs (source of truth for tests) |
| [`docs/spec/architecture.tex`](docs/spec/architecture.tex) | Class design and public API |

```sh
make status          # task board
make ready           # tasks that can start now
make check-roadmap   # unknown deps, cycles, overlapping file ownership
```

The quickstart for writing papers will be added in task P4-02.
