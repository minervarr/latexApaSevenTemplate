#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Copy an apa7x starter to a new folder and point its latexmkrc at this repository's class.
# Usage: scripts/new-paper.sh <stu|man|jou|long> <en|es> <new-folder> [type]
# type (P6-10.2, manual 1.1-1.8): quant qual mixed replication meta review theory method.
#   It replaces the body of the starter (between its BODY START and BODY END comments) with the
#   section skeleton in templates/types/<type>-<lang>.tex. Not available for mode long (the
#   chapters of the long starter are the thesis template).
set -euo pipefail

if [ $# -lt 3 ] || [ $# -gt 4 ]; then
  echo "usage: $0 <stu|man|jou|long> <en|es> <new-folder> [quant|qual|mixed|replication|meta|review|theory|method]" >&2
  exit 2
fi
mode=$1; lang=$2; dest=$3; type=${4:-}
repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
src="$repo/templates/$mode-$lang"

if [ ! -d "$src" ]; then
  echo "new-paper: no starter '$mode-$lang' (modes: stu man jou long; languages: en es)" >&2
  exit 1
fi
skeleton=
if [ -n "$type" ]; then
  skeleton="$repo/templates/types/$type-$lang.tex"
  if [ ! -f "$skeleton" ]; then
    echo "new-paper: unknown type '$type' (types: quant qual mixed replication meta review theory method)" >&2
    exit 1
  fi
  if [ "$mode" = long ]; then
    echo "new-paper: types are for stu, man and jou; mode long keeps the chapters of its starter" >&2
    exit 1
  fi
fi
if [ -e "$dest" ]; then
  echo "new-paper: '$dest' already exists; choose a new folder" >&2
  exit 1
fi
if [ -n "$skeleton" ] && { ! grep -q '^% BODY START' "$src/main.tex" || ! grep -q '^% BODY END' "$src/main.tex"; }; then
  echo "new-paper: $src/main.tex has no BODY START and BODY END comments" >&2
  exit 1
fi

# Build the paper in a temporary folder; the target folder is created only when every step worked.
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
chmod 755 "$work"
cp -r "$src"/. "$work"/
# The starter finds the class in ../../tex; a copy outside the repository needs the absolute path.
sed -i "s|dirname(abs_path(__FILE__)) \. '/\.\./\.\./tex'|'$repo/tex'|" "$work/latexmkrc"
if ! grep -q "'$repo/tex'" "$work/latexmkrc"; then
  echo "new-paper: could not rewrite the class path in latexmkrc" >&2
  exit 1
fi
if [ -n "$skeleton" ]; then
  awk -v f="$skeleton" '
    /^% BODY START/ { print; while ((getline l < f) > 0) if (l !~ /^% SPDX/) print l; skip = 1; next }
    /^% BODY END/ { skip = 0 }
    !skip { print }' "$work/main.tex" > "$work/main.tex.new"
  mv "$work/main.tex.new" "$work/main.tex"
fi
mkdir -p "$(dirname "$dest")"
mv "$work" "$dest"
trap - EXIT
echo "Created $dest from $mode-$lang${type:+ ($type)}. Build with: cd '$dest' && latexmk"
