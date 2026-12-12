# Opening a file that a stream already has open (12/12/2026, r13979)

`tests/probe/sharing/sharing.rex` opens a file with one stream, then the same file
with another, for 8 × 8 pairs of OPEN options, and then runs `SharingProbe.java`
(java.nio with `com.sun.nio.file.ExtendedOpenOption.NOSHARE_READ`/`NOSHARE_WRITE`).
Stream's `TEST_STATE_ERROR` is one such pair (`BOTH SHARED`, then `WRITE REPLACE`).

| Run | Second opens that fail |
|---|---:|
| native Windows (`windows-native-r13979.out`, windows-native.yml run 48955006452) | **53 of 64** (`ERROR:13`) |
| rexxj on Windows (`windows-java-r13979.out`, windows-probe.yml run 48954984570) | **0 of 64** |

Why: native Windows passes a sharing mode to `_sopen()` (`StreamNative.cpp`: an
explicit OPEN is `RX_SH_DENYRW` unless SHARED, SHAREREAD or SHAREWRITE; an implicit
open `RX_SH_DENYWR`). A hosted build compiles `platform/unix`, whose `SysFile.hpp`
defines every `RX_SH_*` as 0 and whose `SysFile::open` ignores the mode, so nothing is
ever denied. Node on Windows fails the same test (oorexxwasm's
`suite-windows-r13979-series.csv`, Stream 1 failure).

java.nio can do what Windows does (the Java part of both runs, the same lines): a
`FileChannel` opened with `NOSHARE_READ`/`NOSHARE_WRITE` is refused or refuses ("being
used by another process") exactly by Win32's sharing rules. What is missing is the
mode: it never reaches the host.
