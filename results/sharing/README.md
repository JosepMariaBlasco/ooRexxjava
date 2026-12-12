# Opening a file that a stream already has open (12/12/2026, r13979)

`tests/probe/sharing/sharing.rex` opens a file with one stream, then the same file
with another, for 8 × 8 pairs of OPEN options, and then runs `SharingProbe.java`
(java.nio with `com.sun.nio.file.ExtendedOpenOption.NOSHARE_READ`/`NOSHARE_WRITE`).
Stream's `TEST_STATE_ERROR` is one such pair (`BOTH SHARED`, then `WRITE REPLACE`).

| Run | Second opens that fail |
|---|---:|
| native Windows (`windows-native-r13979.out`, windows-native.yml run 48955006452) | **53 of 64** (`ERROR:13`) |
| rexxj on Windows (`windows-java-r13979.out`, windows-probe.yml run 48954984570) | **0 of 64** |
| rexxj on Windows, r13983, SHARED through WASI (`windows-java-r13983-denyno-wasi.out`, run 48961053515, `b5c5299`) | 53 of 64, 11 of them `ERROR:5` |
| rexxj on Windows, r13983 (`windows-java-r13983.out`, run 48961517674, `b47e164`) | **53 of 64, as native line for line** |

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

## Since r13983 (12/12/2026)

main/trunk r13982 (oorexxwasm's, at our proposal) gives `SysFile::open()`'s sharing
mode to the host: under `ORX_WASM` the `RX_SH_*` keep Windows' values, and
`SysWasmHost.hpp`'s weak `orxWasmOpen(name, flags, mode, share)` returns a
descriptor, -1 with errno (`EACCES` for a sharing violation) or -2 for libc's
`open()`. `compat/orx_wasi_fs.c` answers it on a Windows host: `FileSys.java`'s
`file_open` opens the file with `NOSHARE_READ`/`NOSHARE_WRITE`, and the file becomes
a descriptor of `orx_wasi_fs.c`'s own (as a device's), with read, write, lseek, fstat
and close through the launcher.

The first version (`b5c5299`) left `RX_SH_DENYNO` (SHARED) to WASI: Windows refused
the same opens, but Endive gave the violation as EIO, so the 11 SHARED second opens
that native refuses said `ERROR:5` instead of `ERROR:13`. Since `b47e164` every open
of a stream on a Windows host comes to `file_open` (SHARED denying nothing), and the
probe prints what native prints, line for line.
