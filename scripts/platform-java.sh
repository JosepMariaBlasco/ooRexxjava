#!/bin/sh
# The JAVA platform of ooRexx (platform/java, beside platform/unix and
# platform/windows), made in a source tree that already has the patches:
#
#   scripts/platform-java.sh <oorexx source tree>
#
# For every .../platform/unix directory of the tree it makes
# .../platform/java with the same files.  A source or header file there is
# one line that includes unix's (so what JAVA has not taken yet is trunk's
# unix code, with its fixes); anything else is copied.  Then the files of
# this repository's platform/java/ (the same paths, from the tree's root)
# replace them: those are JAVA's own.
#
# A unix source that includes a header by name finds unix's first (the
# including file's directory), not JAVA's: when a header is taken, take the
# sources that include it too.
set -eu
TREE=$1
HERE=$(cd "$(dirname "$0")/.." && pwd)
cd "$TREE"
# a file is written only when its content changes: the build sees no change
put() {   # put <target>, new content on stdin
  cat > "$1.new"
  if cmp -s "$1.new" "$1"; then rm "$1.new"; else mv "$1.new" "$1"; fi
}
find . -type d -path '*/platform/unix' | sort | while read -r U; do
  J="$(dirname "$U")/java"
  mkdir -p "$J"
  # what unix no longer has, JAVA's mirror drops (its own files come back below)
  (cd "$J" && find . -type f | sort) | while read -r F; do
    [ -f "$U/$F" ] || rm "$J/$F"
  done
  (cd "$U" && find . -type f | sort) | while read -r F; do
    F=${F#./}
    mkdir -p "$J/$(dirname "$F")"
    case "$F" in
      *.cpp|*.c|*.hpp|*.h)
        UP=$(echo "$F" | sed 's|[^/]*/|../|g; s|[^/]*$||')
        printf '// JAVA has not taken this file: it is the unix platform'"'"'s\n#include "%s../unix/%s"\n' "$UP" "$F" | put "$J/$F" ;;
      *) put "$J/$F" < "$U/$F" ;;
    esac
  done
done
if [ -d "$HERE/platform/java" ]; then
  (cd "$HERE/platform/java" && find . -type f ! -name README.md | sort) | while read -r F; do
    F=${F#./}
    mkdir -p "$(dirname "$F")"
    put "$F" < "$HERE/platform/java/$F"
  done
fi
