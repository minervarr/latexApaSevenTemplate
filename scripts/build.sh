#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Usage: scripts/build.sh <file.tex>   (output dir: $APAX_OUT, default build/)
set -euo pipefail
[ $# -eq 1 ] || { echo "usage: $0 <file.tex>" >&2; exit 2; }
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
out="${APAX_OUT:-build}"
mkdir -p "$out"
export APAX_OUT="$out"
exec latexmk -r "$root/latexmkrc" "$1"
