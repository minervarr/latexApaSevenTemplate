#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# P5-02: the CI entry point. Runs the same checks locally and on GitHub Actions.
# Usage: scripts/ci.sh            (build root: $APAX_TEST_OUT, default build/ci)
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
export APAX_TEST_OUT="${APAX_TEST_OUT:-build/ci}"
mkdir -p "$APAX_TEST_OUT"

# 1. required tools
missing=0
for t in lualatex biber latexmk chktex pdftotext pdftoppm pdfinfo compare qpdf python3 make kpsewhich; do
  command -v "$t" >/dev/null 2>&1 || { echo "ci.sh: missing tool: $t" >&2; missing=1; }
done
kpsewhich texgyretermes-regular.otf >/dev/null 2>&1 || { echo "ci.sh: missing TeX Gyre Termes" >&2; missing=1; }
[ "$missing" -eq 0 ] || exit 2
lualatex --version | head -n 1

# 2. lint, tests, examples (run all, report all, fail if any failed)
rc=0
# On GitHub Actions each failure line also becomes an annotation (readable without the full log).
annotate() {
  [ -n "${GITHUB_ACTIONS:-}" ] || return 0
  # one annotation per failed step (GitHub keeps at most 10 per step): FAIL lines with their reasons,
  # or the whole output for lint; newlines are encoded as %0A.
  { grep -A6 -E "^FAIL tests/" "$1" || head -80 "$1"; } | head -120 \
    | sed 's/%/%25/g; s/\r//g' | awk 'BEGIN{ORS="%0A"} {print}' | { read -r -d '' msg; echo "::error title=$2::$msg"; }
}
step() {
  echo "== $*"
  out="$APAX_TEST_OUT/ci-step.log"
  "$@" 2>&1 | tee "$out"
  if [ "${PIPESTATUS[0]}" -ne 0 ]; then
    echo "ci.sh: FAILED: $*" >&2; rc=1; annotate "$out" "$*"
  fi
}
step make lint
step make test
# make examples builds the eight starters (P4-01).
step make examples
exit "$rc"
