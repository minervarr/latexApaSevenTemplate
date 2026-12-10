# SPDX-License-Identifier: AGPL-3.0-or-later
.PHONY: status ready check-roadmap

# Roadmap board (owned by the roadmap; P0-01 adds build/test/lint/clean/examples below)
status:
	@python3 scripts/roadmap_status.py

ready:
	@python3 scripts/roadmap_status.py --ready

check-roadmap:
	@python3 scripts/roadmap_status.py --check

# --- P0-01: build, clean and placeholders ---
.PHONY: build clean test lint examples install uninstall dist package

build:
	@scripts/build.sh examples/sandbox.tex

clean:
	rm -rf build

# P0-04: make test [T=<group>]  (build root: $$APAX_TEST_OUT, default build/tests)
test:
	@python3 tests/run.py $(T)

# P0-04: static chktex check of sources and .tex documentation (never compiled)
LINT_FILES = $(shell find tex templates tests docs tasks -type f \( -name '*.tex' -o -name '*.sty' -o -name '*.cls' -o -name '*.def' \) 2>/dev/null)

lint:
	@fail=0; for f in $(LINT_FILES) ROADMAP.tex; do \
	  [ -f "$$f" ] || continue; \
	  out=$$(chktex -q -v0 -l .chktexrc "$$f" </dev/null 2>&1); \
	  if [ -n "$$out" ]; then echo "$$out"; fail=1; fi; \
	done; \
	python3 scripts/check_ui_strings.py || fail=1; \
	if [ $$fail -ne 0 ]; then echo "make lint: FAILED"; exit 1; fi; echo "make lint: ok"

# P4-01: build every starter in templates/ into build/examples/<mode>-<lang>/ and fail on any
# error, undefined citation or undefined reference.
examples:
	@fail=0; for d in templates/*/; do \
	  n=$$(basename $$d); out=$$(pwd)/build/examples/$$n; mkdir -p $$out; \
	  if ! (cd $$d && APAX_OUT=$$out latexmk -interaction=nonstopmode -halt-on-error >$$out/latexmk.stdout 2>&1); then \
	    echo "make examples: $$n FAILED (see $$out/latexmk.stdout)"; fail=1; continue; fi; \
	  if grep -E "There were undefined|Citation .* undefined|Reference .* undefined|Empty bibliography" $$out/*.log $$out/*.blg 2>/dev/null; then \
	    echo "make examples: $$n has undefined citations or references"; fail=1; continue; fi; \
	  echo "make examples: $$n ok"; \
	done; \
	if [ $$fail -ne 0 ]; then echo "make examples: FAILED"; exit 1; fi; echo "make examples: ok"

# P5-04: install the class into the user's TEXMF tree (no root needed); override with TEXMFHOME=...
TEXMFHOME ?= $(shell kpsewhich -var-value TEXMFHOME)
APAX_INSTALL = $(TEXMFHOME)/tex/lualatex/apa7x

install:
	@test -n "$(TEXMFHOME)" || { echo "make install: TEXMFHOME is empty"; exit 1; }
	mkdir -p "$(APAX_INSTALL)"
	cp tex/*.cls tex/*.sty tex/*.def tex/*.lua "$(APAX_INSTALL)/"
	@echo "make install: installed in $(APAX_INSTALL)"

uninstall:
	@test -n "$(TEXMFHOME)" || { echo "make uninstall: TEXMFHOME is empty"; exit 1; }
	rm -rf "$(APAX_INSTALL)"
	@echo "make uninstall: removed $(APAX_INSTALL)"

# Arch package: scripts/build-package.sh (committed + pushed state) -> dist/arch/*.pkg.tar.zst
package:
	scripts/build-package.sh

# P5-04: CTAN-style archive in build/dist/apa7x.zip
dist:
	rm -rf build/dist/apa7x
	mkdir -p build/dist/apa7x/tex build/dist/apa7x/docs
	cp tex/*.cls tex/*.sty tex/*.def tex/*.lua build/dist/apa7x/tex/
	cp README.md LICENSE CHANGELOG.tex build/dist/apa7x/
	cp -r docs/*.tex docs/spec docs/recipes docs/audit build/dist/apa7x/docs/
	cp -r templates build/dist/apa7x/templates
	cd build/dist && rm -f apa7x.zip && zip -qr apa7x.zip apa7x
	@echo "make dist: build/dist/apa7x.zip"
