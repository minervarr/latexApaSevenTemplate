#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Copy an apa7x starter to a new folder and point its latexmkrc at this repository's class.
# Usage: scripts/new-paper.sh <stu|man|jou|long> <en|es> <new-folder>
set -euo pipefail

if [ $# -ne 3 ]; then
  echo "usage: $0 <stu|man|jou|long> <en|es> <new-folder>" >&2
  exit 2
fi
mode=$1; lang=$2; dest=$3
repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
src="$repo/templates/$mode-$lang"

if [ ! -d "$src" ]; then
  echo "new-paper: no starter '$mode-$lang' (modes: stu man jou long; languages: en es)" >&2
  exit 1
fi
if [ -e "$dest" ]; then
  echo "new-paper: '$dest' already exists; choose a new folder" >&2
  exit 1
fi

mkdir -p "$dest"
cp -r "$src"/. "$dest"/
# The starter finds the class in ../../tex; a copy outside the repository needs the absolute path.
sed -i "s|dirname(abs_path(__FILE__)) \. '/\.\./\.\./tex'|'$repo/tex'|" "$dest/latexmkrc"
if ! grep -q "'$repo/tex'" "$dest/latexmkrc"; then
  echo "new-paper: could not rewrite the class path in $dest/latexmkrc" >&2
  exit 1
fi
echo "Created $dest from $mode-$lang. Build with: cd '$dest' && latexmk"
