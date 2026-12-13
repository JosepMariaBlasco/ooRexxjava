#!/usr/bin/env bash
# Write the commits on top of tag "base" of a series repository (series-repo.sh)
# into patches/ as NNNN-name.patch (git format: `git am`, `patch -p1` and
# `svn patch` apply it), the name from each commit's subject before its colon
# ("wasi-build: ..." gives NNNN-wasi-build.patch). Also patches/SHA256SUMS.
# Usage: series-export.sh [DIR=/home/claude/work/series-git]
set -euo pipefail
DIR=${1:-/home/claude/work/series-git}
PROJECT=$(cd "$(dirname "$0")/.." && pwd)
P="$PROJECT/patches"; T=$(mktemp -d)
mkdir -p "$P"
(cd "$DIR" && git format-patch -q --no-signature --zero-commit -o "$T" base..HEAD)
rm -f "$P"/[0-9]*.patch
i=0
for f in $(ls "$T" | sort); do
  i=$((i+1))
  n=$(sed -n 's/^Subject: \[PATCH[^]]*\] *//p' "$T/$f" | head -1 | sed 's/:.*//; s/[^A-Za-z0-9]\+/-/g; s/^-//; s/-$//' | tr 'A-Z' 'a-z')
  mv "$T/$f" "$P/$(printf '%04d' $i)-$n.patch"
done
rmdir "$T"
(cd "$P" && sha256sum [0-9]*.patch > SHA256SUMS)
ls "$P"
