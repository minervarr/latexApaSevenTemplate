#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Build the Arch package (apa7x-git) with one command -> dist/arch/apa7x-git-*.pkg.tar.zst
# Usage: scripts/build-package.sh [--clean] [--install]
#   --clean    remove build/packaging and previous packages first
#   --install  after building, install the package with sudo pacman -U
# Needs base-devel (makepkg). Builds the last COMMITTED state, so commit and push first.
set -euo pipefail

CLEAN=0; INSTALL=0
for a in "$@"; do
  case "$a" in
    --clean)   CLEAN=1 ;;
    --install) INSTALL=1 ;;
    -h|--help) sed -n 3,7p "$0"; exit 0 ;;
    *) echo "build-package: unknown option '$a'" >&2; exit 2 ;;
  esac
done

cd "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PKG_DIR=packaging/arch
DIST_DIR=dist/arch

# Keep makepkg's working files out of packaging/arch/ (by default it would put a clone of this
# whole repository there). Absolute paths: makepkg runs with its own $startdir.
export SRCDEST="$PWD/build/packaging/src"
export BUILDDIR="$PWD/build/packaging/build"
export PKGDEST="$PWD/$DIST_DIR"

command -v makepkg >/dev/null 2>&1 || { echo "error: makepkg not found; install base-devel" >&2; exit 2; }
[ -f "$PKG_DIR/PKGBUILD" ] || { echo "error: $PKG_DIR/PKGBUILD not found" >&2; exit 2; }

if [ "$CLEAN" -eq 1 ]; then
  echo "Cleaning build/packaging and previous packages..."
  rm -rf build/packaging
  rm -f "$DIST_DIR"/*.pkg.tar.zst
fi
mkdir -p "$SRCDEST" "$BUILDDIR" "$PKGDEST"

# The package is built from the committed state; refuse if the checkout differs from it.
if [ -n "$(git status --porcelain)" ]; then
  echo "error: uncommitted changes; commit and push first (git_wrapper save)" >&2
  exit 2
fi
git fetch --quiet origin main 2>/dev/null || echo "note: could not reach origin; trusting local remote refs" >&2
if [ -n "$(git rev-list origin/main..HEAD 2>/dev/null)" ]; then
  echo "error: local commits not pushed; run git_wrapper push" >&2
  exit 2
fi

export APA7X_LOCAL_SRC="$PWD"
rm -rf "$SRCDEST/apa7x"   # a stale clone from an earlier run is useless

echo "==> makepkg: apa7x-git"
# makepkg rewrites pkgver= in the PKGBUILD (pkgver()); put the file back so the tree stays clean
# and the next run passes the clean-tree check above.
pkgbuild_orig=$(cat "$PKG_DIR/PKGBUILD")
restore_pkgbuild() { printf '%s\n' "$pkgbuild_orig" > "$PKG_DIR/PKGBUILD"; }
trap restore_pkgbuild EXIT
( cd "$PKG_DIR" && makepkg -f )

shopt -s nullglob
built=("$DIST_DIR"/apa7x-git-*.pkg.tar.zst)
shopt -u nullglob
[ ${#built[@]} -gt 0 ] || { echo "error: makepkg reported success but produced no package" >&2; exit 1; }

echo
echo "Package in $DIST_DIR/:"
for p in "${built[@]}"; do printf '  %6s  %s\n' "$(du -h "$p" | cut -f1)" "$p"; done

if [ "$INSTALL" -eq 1 ]; then
  sudo pacman -U --noconfirm "${built[-1]}"
else
  echo
  echo "Install with: sudo pacman -U ${built[-1]}"
fi
