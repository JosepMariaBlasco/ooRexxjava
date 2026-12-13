#!/usr/bin/env bash
# The patch series for ooRexx's trunk (patches/, applied by build.sh on a fresh
# export) as git commits, oorexxwasm's way: a git repository of ooRexx trunk at
# build.sh's OOREXX_REV (svn export), tagged base, with patches/*.patch applied by
# `git am`, one commit each. Edit, add or reorder commits there (a non-interactive
# rebase: GIT_SEQUENCE_EDITOR), then write the series back with series-export.sh.
# Usage: series-repo.sh [DIR=/home/claude/work/series-git]
set -euo pipefail
PROJECT=$(cd "$(dirname "$0")/.." && pwd)
REV=${OOREXX_REV:-$(sed -n 's/^OOREXX_REV=//p' "$PROJECT/build.sh")}
DIR=${1:-/home/claude/work/series-git}
[[ -e "$DIR" ]] && { echo "$DIR exists" >&2; exit 1; }
svn export -q -r "$REV" https://svn.code.sf.net/p/oorexx/code-0/main/trunk "$DIR"
cd "$DIR"
git init -q
git config user.name "Josep Maria Blasco"; git config user.email josep.maria.blasco@epbcn.com
git add -A && git commit -qm "ooRexx trunk r$REV" && git tag base
ls "$PROJECT"/patches/*.patch >/dev/null 2>&1 && git am -q "$PROJECT"/patches/*.patch
git log --oneline
