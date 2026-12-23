#!/bin/bash
# Rebuild ooRexx for WASI (wasm32-wasip1-threads) and the Java launcher (Endive).
# Needs: svn, git, cmake, make, Java 11+ (22+ for the jar's fallback without Unsafe) and Maven, network for wasi-sdk 34, GitHub and Maven Central.
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${1:-$HOME/oorexx-jvm}
mkdir -p "$WORK" && cd "$WORK"
[ -d wasi-sdk-34.0-x86_64-linux ] || { curl -sSLf -o wasi-sdk.tar.gz https://github.com/WebAssembly/wasi-sdk/releases/download/wasi-sdk-34/wasi-sdk-34.0-x86_64-linux.tar.gz; tar xzf wasi-sdk.tar.gz; }
W=$WORK/wasi-sdk-34.0-x86_64-linux
# BSF4ooRexx (Rony G. Flatscher's ooRexx-Java bridge, Apache 2.0), layer 1 of Java from
# Rexx: its native library compiled into rexx.wasm, its Java classes and BSF.CLS as they
# are, from a fixed revision of its SVN branch 850 on SourceForge (r1131: Rony's id2x fix
# for 32-bit interpreters; the Git import stops at r1125)
BSF_REV=1131
if [ "$(cat BSF4ooRexx/.svn-rev 2>/dev/null)" != "$BSF_REV" ]; then
  rm -rf BSF4ooRexx BSF4ooRexx.tmp
  svn export -q -r "$BSF_REV" https://svn.code.sf.net/p/bsf4oorexx/code/branches/850 BSF4ooRexx.tmp
  echo "$BSF_REV" > BSF4ooRexx.tmp/.svn-rev && mv BSF4ooRexx.tmp BSF4ooRexx
fi
# ooRexx's trunk, from a fixed revision (since r13881 it has the generic WebAssembly
# layer, platform/hosted, that oorexxwasm's 0001 carried); our patch only on a fresh
# export: applying it again to a patched tree breaks it. An export is no working copy, so CMake cannot
# read the revision from SVN (it would be 0: .RexxInfo~revision): it is given to CMake
# as -DORX_BLD_LVL (respected since r13703, #2194)
OOREXX_REV=14284
# the export is marked with its revision and the series it carries: another series is
# a fresh export, and a fresh build tree (its toolchain file may have changed)
MARK="$OOREXX_REV $(sha256sum < "$HERE/patches/SHA256SUMS" | cut -c1-16)"
if [ "$(cat oorexx/.svn-rev 2>/dev/null)" != "$MARK" ]; then
  rm -rf oorexx oorexx.tmp build
  svn export -q -r "$OOREXX_REV" https://svn.code.sf.net/p/oorexx/code-0/main/trunk oorexx.tmp
  # the series for ooRexx's trunk (patches/, scripts/series-repo.sh), in order
  # (in trunk already: the first series, wasi-build to wasi-java-embedded, r14046-r14049; the second, wasi-user and wasi-java-samefile, r14072-r14073; wasi-java-rexxutil, r14101; wasm-windows-links, r14108; wasm-windows-keys, r14189; wasm-windows-pipes, r14210; wasm-windows-pipes-lines, r14284)
  for p in "$HERE"/patches/[0-9]*.patch; do
    [ -e "$p" ] || continue
    (cd oorexx.tmp && patch -p1 -s < "$p")
  done
  echo "$MARK" > oorexx.tmp/.svn-rev && mv oorexx.tmp oorexx
fi
# JAVA is trunk's WASI build with the JVM as its host (-DORX_WASM_HOST=java, patches/0003:
# common/platform/java): unix's platform code, which asks platform/hosted where hosts
# differ (as Node does), and the host's functions over the launcher's imports.
# the Java launcher (Endive 1.3.0, Chicory's successor)
(cd "$HERE/host" && "$HERE/scripts/mvn22.sh" -q -B clean package -DskipTests)
JAR=$HERE/host/target/rexxjvm-0.1.jar
printf '#!/bin/sh\nexec java -jar %s "$@"\n' "$JAR" > runwasm; chmod +x runwasm
C=$HERE/compat
# the options trunk gives its own objects (cmake/wasm-wasi.cmake, with ORX_WASM_HOST=java),
# for the objects compiled here: what wasi-libc lacks (common/platform/wasi), native
# exceptions (exnref), wasi-libc's emulations, the launcher's file system calls
WASI=$WORK/oorexx/common/platform/wasi
EMU="-D_WASI_EMULATED_SIGNAL -D_WASI_EMULATED_GETPID -D_WASI_EMULATED_PROCESS_CLOCKS -D_WASI_EMULATED_MMAN"
CF="-isystem $WASI -include $WASI/SysWasiCompat.h -fwasm-exceptions -mllvm -wasm-use-legacy-eh=false $EMU -include $WORK/oorexx/common/platform/java/SysFileCallsJava.h"
# the mini-JNI (layer 0 of Java from Rexx): a JNIEnv over the launcher's object table,
# with the JDK's own jni.h (the JDK that builds the launcher) and compat/jni's jni_md.h
JNI_INCLUDE=$(dirname "$(dirname "$(readlink -f "$(command -v javac)")")")/include
"$W/bin/clang" --target=wasm32-wasip1-threads -pthread -O2 -I "$C/jni" -I "$JNI_INCLUDE" -c "$C/orx_jni.c" -o jni.o
# BSF4ooRexx.cc unchanged, against the mini-JNI: it loads the JVM with dlopen/dlsym, which
# are orx_bsf.c's (the JVM is the one running the module); its Java_... functions, the
# native methods of its Java side, are exported (host/.../Natives.java calls them)
BSF_CC=BSF4ooRexx/bsf4oorexx.dev/source_cc/BSF4ooRexx.cc
"$W/bin/clang++" --target=wasm32-wasip1-threads -pthread -O2 -std=gnu++11 $CF -DHAVE_CONFIG_H -DOPSYS_WASI -DORX_WASM -DUNIX -DLINUX \
  -Ddlopen=orx_bsf_dlopen -Ddlsym=orx_bsf_dlsym -Ddlerror=orx_bsf_dlerror -w \
  -I oorexx/api -I oorexx/api/platform/unix -I "$C/jni" -I "$JNI_INCLUDE" -c "$BSF_CC" -o bsf.o
"$W/bin/clang" --target=wasm32-wasip1-threads -pthread -O2 -I "$C/jni" -I "$JNI_INCLUDE" -c "$C/orx_bsf.c" -o bsf-lib.o
BSF_EXPORTS=$("$W/bin/llvm-nm" --defined-only --extern-only bsf.o | awk '$2 == "T" && $3 ~ /^Java_/ {printf " -Wl,--export=%s", $3}')
LF="$WORK/jni.o $WORK/bsf.o $WORK/bsf-lib.o$BSF_EXPORTS"
# trunk's toolchain file (cmake/wasi-sdk-p1-threads.cmake), which takes wasi-sdk's directory
TOOLCHAIN="-DCMAKE_TOOLCHAIN_FILE=$WORK/oorexx/cmake/wasi-sdk-p1-threads.cmake -DWASI_SDK_PREFIX=$W"
# a fresh tree: configure first without our objects, which need the interpreter's own
# symbols (RexxCreateInterpreter...) and make CMake's compiler checks fail to link; the
# checks' results stay in the cache, and the second configure below only adds them
if [ ! -f build/CMakeCache.txt ]; then
  cmake -S oorexx -B build $TOOLCHAIN -DCMAKE_BUILD_TYPE=Release -DORX_WASM_HOST=java \
    -DCMAKE_CROSSCOMPILING_EMULATOR="$WORK/runwasm" -DORX_BLD_LVL="$OOREXX_REV"
fi
cmake -S oorexx -B build $TOOLCHAIN -DCMAKE_BUILD_TYPE=Release -DORX_WASM_HOST=java \
  -DCMAKE_EXE_LINKER_FLAGS="$LF" \
  -DCMAKE_CROSSCOMPILING_EMULATOR="$WORK/runwasm" -DORX_BLD_LVL="$OOREXX_REV"
# the objects above reach the link through the linker flags, so CMake does not know
# rexx depends on them: link it again every time (it takes seconds)
rm -f build/bin/rexx build/bin/rexximage   # the objects above are no CMake dependency: relink both
cmake --build build --target rexx_exe rexx_img -j"$(nproc)"
mkdir -p dist && cp build/bin/rexx dist/rexx.wasm && cp build/bin/rexx.img dist/
# the Rexx side of the embedded native packages (::requires "rxregexp.cls"),
# and the extensions written in Rexx alone
for f in rxregexp/rxregexp.cls rxsock/socket.cls rxsock/streamsocket.cls rxsock/mime.cls rxsock/smtp.cls json/json.cls yaml/yaml.cls logicalwrapper/logicalwrapper.cls \
         dateparser/dateparser.cls csvStream/csvStream.cls checksum/checksum.cls rxftp/rxftp.cls; do
  cp "oorexx/extensions/$f" dist/
done
# wasmsystem.cls (since r14009: the build and the host of a WebAssembly ooRexx)
cp oorexx/extensions/platform/wasm/rxwasmsys/wasmsystem.cls dist/
# the Rexx Parser and Highlighter (RFE #878, in ooRexx since r13570), as ooRexx installs
# it: parser.cls and parser/ next to it, and its three utilities (shebang as rexx's)
rm -rf dist/parser && cp -r oorexx/extensions/parser/parser oorexx/extensions/parser/parser.cls dist/
for f in highlight.rex fencedcode.rex rexxcheck.rex; do
  sed '1s|@OOREXX_SHEBANG_PROGRAM@|/usr/bin/env rexx|' "oorexx/extensions/parser/utilities/$f" > "dist/$f"
done
# BSF4ooRexx: BSF.CLS (and the Rexx packages that go with it), and its Java side in one
# jar: bsf4oorexx.dev/source_java compiled for Java 8 (the classes compiled at the
# repository's root are older: RexxRedirectingCommandHandler is missing), over the
# repository's Apache BSF and Janino classes and their resources
for f in BSF.CLS BSF_OnTheFly.cls rgf_util2.rex; do cp "BSF4ooRexx/bsf4oorexx.dev/bin/$f" dist/; done
rm -rf bsf-stage && mkdir bsf-stage
(cd BSF4ooRexx && find org META-INF/services -type f \( -name '*.class' -o -name '*.properties' -o -path 'META-INF/services/*' \) \
   -exec cp --parents {} ../bsf-stage/ \;)
(cd BSF4ooRexx && javac -nowarn -encoding ISO-8859-1 --release 8 -cp . -d ../bsf-stage bsf4oorexx.dev/source_java/*.java 2>&1 | grep -v '^Note:\|^warning:\|^1 warning' || true)
rm -f dist/bsf4oorexx.jar && jar cf dist/bsf4oorexx.jar -C bsf-stage .
# the samples, where the test suite looks for them (.RexxInfo~executable/../samples)
mkdir -p dist/samples && find oorexx/samples -maxdepth 1 -type f ! -name CMakeLists.txt -exec cp {} dist/samples/ \;
# rexxj.jar: the launcher with rexx.wasm translated to JVM bytecode at build time
# (Chicory's build-time compiler), so that start-up does not translate it again
(cd "$HERE/host" && "$HERE/scripts/mvn22.sh" -q -B clean package -DskipTests -Pembedded -Dwasm.file="$WORK/dist/rexx.wasm")
cp "$HERE/host/target/rexxj.jar" dist/
# rexxj: launchers/unix/rexxj (the JVM's options, CLASSPATH, REXXJ_SERVER, Unsafe on Java 23+)
cp "$HERE/launchers/unix/rexxj" dist/rexxj
chmod +x dist/rexxj
# rexxjs: built on Linux only for now (the server opens the client's streams as
# /proc/PID/fd/N, or with a terminal or REXXJ_SERVER_RELAY they are relayed through the socket, the
# mode macOS and Windows will need: client/rexxjs.c); without a C compiler, or
# elsewhere, there is none and rexxj runs as usual
rm -f dist/rexxjs
if [ "$(uname -s)" = Linux ] && command -v cc >/dev/null; then
  cc -O2 -Wall -o dist/rexxjs "$HERE/client/rexxjs.c" || rm -f dist/rexxjs
fi
# the usual names, as commands (the test suite runs "rexx ..."): rexx is rexxj; the
# utilities are in the interpreter's binary (multi-call, rexx --orx-wasm-TOOL)
printf '#!/bin/sh\nexec "$(dirname "$(readlink -f "$0")")/rexxj" "$@"\n' > dist/rexx
for t in rexxc rxqueue rxsubcom; do
  printf '#!/bin/sh\nexec "$(dirname "$(readlink -f "$0")")/rexxj" --orx-wasm-%s "$@"\n' "$t" > "dist/$t"
done
chmod +x dist/rexx dist/rexxc dist/rxqueue dist/rxsubcom
# the launchers for Windows (README.md, "Windows"): dist/ runs there as it is
cp "$HERE"/launchers/windows/*.cmd dist/
echo "done: $WORK/dist/rexxj program.rex"
