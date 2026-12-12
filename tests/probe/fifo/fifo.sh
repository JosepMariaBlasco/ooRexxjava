#!/bin/sh
# fifo.sh <work> -- builds fifo.c with build.sh's wasi-sdk in <work> and runs it
# under dist/'s launcher on a FIFO (with a writer in the background), /dev/null
# and a file; a measurement, not a test
set -e
WORK=${1:?work directory}
HERE=$(cd "$(dirname "$0")" && pwd)
T=$(mktemp -d)
"$WORK/wasi-sdk-34.0-x86_64-linux/bin/clang" --target=wasm32-wasip1-threads -pthread -O2 \
  "$HERE/fifo.c" -o "$T/fifo.wasm" -Wl,--import-memory,--export-memory,--max-memory=67108864
mkfifo "$T/f.fifo"; printf 'line1\nline2\n' > "$T/f.fifo" &
echo hi > "$T/file.txt"
for F in "$T/f.fifo" /dev/null "$T/file.txt"; do
  echo "== $F"
  env -u JAVA_TOOL_OPTIONS -u _JAVA_OPTIONS java -cp "$WORK/dist/rexxj.jar" rexxjvm.RunWasm "$T/fifo.wasm" "$F"
done
wait; rm -rf "$T"
