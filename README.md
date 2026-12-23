# ooRexx for Java

Running ooRexx under Java: the ooRexx interpreter itself (the C++
sources, unchanged but for a small patch) compiled to WebAssembly with
WASI, and run on any Java virtual machine by
[Endive](https://github.com/bytecodealliance/endive), a WebAssembly runtime
written in pure Java (no JNI, no native code): the Bytecode Alliance's
continuation of [Chicory](https://github.com/dylibso/chicory), on which this
project ran until 03/11/2026.

**Status:** proof of concept (01/11/2026). ooRexx trunk r13877 with Endive 1.3.0
(since 08/12/2026; r13856 and r13843 on 07/12/2026, r13807 from 04/12/2026, r13704 from 29/11/2026, r13690 from 27/11/2026, r13550 from 19/11/2026, r13545 from 18/11/2026, r13535 from 17/11/2026, r13532 earlier that day, r13514 from 15/11/2026, r13398 from 06/11/2026, r13389 earlier that day; r13381 from 05/11/2026, r13358 from 03/11/2026 and r13346 before, which the figures
below were measured on unless they say otherwise), built
for `wasm32-wasip1-threads` with wasi-sdk 34, runs on OpenJDK 21 with
Endive 1.2.0 (Chicory 1.7.5 until 03/11/2026): multithreading (`START`, `GUARD ON WHEN`, `REPLY`),
conditions, streams, the queue, `SysFileTree`, `INTERPRET` and
`rxregexp` behave as in native ooRexx, and the Rexx Parser parsing its
own sources produces an element dump byte-for-byte identical to
native, about 3.4 times slower. External commands (`ADDRESS SYSTEM`,
`ADDRESS PATH`, `ADDRESS ... WITH` redirection) run as processes of the
host through Java's `ProcessBuilder`. The Rexx API server (external
data queues, registrations, the macrospace) is shared between processes,
as natively, through a daemon that is the launcher itself (see *The shared
API server* below). rxunixsys (`SysStat`, `SysSymlink`...) is not there since r14188 (20/12/2026): a
package loads only if all of it works. rxsock's IPv4 sockets (TCP and UDP) work through the launcher's java.nio.
Local time (`TIME()`, `DATE()`, the streams' and RexxUtil's file times) is the
host's: wasi-libc has no time zones, so the launcher gives the zone, read from
`TZ` as glibc reads it (a tz database name, or a POSIX zone without rules; of one
with rules, only its standard offset), and the JVM's default zone, the host's,
when `TZ` is unset (`tests/timezone/run.sh` compares with native rexx).
SIGINT (Ctrl-C), SIGTERM and SIGHUP raise HALT in the running program, as
natively; a second one while the program has not yet seen the first HALT (a
program hung where it never looks, waiting on a semaphore, say) ends the
process, 128 + the signal's number, where natively only SIGKILL would
(`tests/halt.sh`). Ctrl-C in a terminal while a command runs: the HALT comes before the
next clause, however the command ends, as natively (Linux, with or without a warm JVM, since
16/12/2026; before, most of the times, the program ran some clauses more, or the HALT came inside
one of them and was not trapped). The JVM gives a signal later than the system does, so after each
command the launcher sends itself a SIGURG, which goes through the same queue, and waits for it
(`Host.awaitSignals()`: some 0.35 ms per command; `tests/server/command-ctrl-c.py`). On
Windows a command that Ctrl+C ended says so (0xC000013A), and the launcher then waits for its own
Ctrl+C, since 17/12/2026 (before, 1 of 300 ran a clause more; a command that traps Ctrl+C and ends
at once is not covered, and was not seen failing: `tests/windows/getkey/ctrlc.py`). Native r14118 on
Windows gives no HALT there: Ctrl+C while a command runs ends `rexx.exe` itself with 0xC000013A
(200 of 200). When no more threads can be created (a process limit, memory),
`START` and the like fail with Rexx's Error 48.1, as natively; an
`OutOfMemoryError` or another `VirtualMachineError` that kills any thread ends
the process at once with 70, instead of leaving the other threads waiting for it. A Java program can host the interpreter (see *Rexx from Java* below, and JSR-223), and Rexx can use Java through BSF4ooRexx, unchanged. ooRexx's official test suite (test/trunk
r13347), run with `dist-test/` (`build-test.sh`, the variant with the
suite's native libraries) by a user other than root: **401 of 405** test
groups pass (`results/suite-jvm-r13346-sockets.csv`). The four failures depend
on timing and pass when run again: `RexxContext`, `TRACE`,
`TRACE_TraceObject`, and `MutexSemaphore`, whose `test_exclusion` can leave a
thread waiting for ever when the main thread wins the last acquisition (the
test's race; it shows here because threads are scheduled more slowly).
After the embedded mode (`suite-jvm-r13346-embedded.csv`): 404 of 405, only
`TRACE` failing. After the mini-JNI (`suite-jvm-r13346-jni.csv`): 404 of
405, only `BEEP` failing (timing); `MutexSemaphore` passed its tests but
hung at exit (the race above) and had to be killed. With BSF4ooRexx linked
in (`suite-jvm-r13346-bsf.csv`): 404 of 405, only `GUARD` failing (timing).
With the threads' C stack at 256 KB (`suite-jvm-r13346-threadstack.csv`):
402 of 405; `TRACE_TraceObject` and `scclient` failed and pass when run
again, and `ProcessInvocation` went over the 300 s limit (253 s on the run
before), on a machine slower than usual at the time (rexxcps 10-15% below
its own earlier figure); the slow groups, run alone, take the same with
8 MB and with 256 KB. On Endive 1.2.0, through the warm JVM (`REXXJ_SERVER`,
`suite-jvm-r13346-endive-server.csv`, 03/11/2026): 404 of 405, only
`rxsubcom` failing, which fails through the warm JVM with Chicory too
(`rxsubcom` not found as a command) and passes without it.
On ooRexx r13358 with test/trunk r13359 (03/11/2026, Endive, through the warm
JVM, `suite-jvm-r13358-server.csv`): 404 of 405 in 3 min 20 s, 24,440 tests,
again only `rxsubcom`; it and `ProcessInvocation` (60 tests, with the six new
`Terminate()` cases of #2107, `testbinaries/detach_root_terminate`, one more
tool of `dist-test`'s `rexx.wasm`) pass without the warm JVM
(`suite-jvm-r13358-alone-rxsubcom-processinvocation.csv`). With BSF4ooRexx
r1131 and commands looked up in their own `PATH` (the warm JVM had looked them
up in its own, that of whoever started it: hence `rxsubcom`), through the warm
JVM (`suite-jvm-r13358-bsf1131-server.csv`, 03/11/2026): **405 of 405** in
4 min 4 s, 24,440 tests, 0 failures, 0 errors. On ooRexx r13381 with test/trunk
r13381 (05/11/2026, through the warm JVM, `suite-jvm-r13381-server.csv`):
**406 of 406** in 4 min, 24,469 tests, 0 failures, 0 errors (the new group is
`BuiltinArgumentErrors`: since r13363, #2136, built-in functions raise their
own 40.xxx errors where they raised the String methods' 93.xxx).
On ooRexx r13389 with test/trunk r13388 (06/11/2026, through the warm JVM,
`suite-jvm-r13389-server.csv`): **406 of 406** in 3 min 16 s, 24,515 tests,
0 failures, 0 errors. On ooRexx r13398 with test/trunk r13397 (06/11/2026,
`suite-jvm-r13398-server.csv`): 405 of 406 in 3 min 16 s, 24,524 tests; the
one group that failed, `ProcessInvocation` (`testContextHaltExit`,
`testContextIOExitDebug`), took 18 s there instead of 8 and passes alone
(three runs out of three) and in a second full run: load-sensitive, as the
timing groups. On ooRexx r13514 with test/trunk r13515 (15/11/2026,
`suite-jvm-r13514-server.csv`): 405 of 409 in about 10 min, 24,769 tests. Two of the
four were ours and are fixed (`Stream` and `SysFileXXX`, #1940's tests: a name
that ends with a separator names a directory, and our `stat` took `file/` for
the file; `suite-jvm-r13514-server-rerun.csv`). The other two are new tests:
`CALL`'s `test_stacksize_start_thread` and `test_stacksize_reply_thread`
expect a recursion depth of at least 5,000 on a thread other than the main
one, and with the threads' 256 KB stacks it was 2,661: their default is
512 KB since then ("Threads and their stacks"; 5,938); and `SysGetMessage`'s seven tests of damaged
catalogs ask the host whether its C library is glibc (`getconf`), while the
interpreter's is wasi-libc, which does not open them ("Message catalog not
found" where the tests expect "Invalid message catalog"; sent to ooRexx's
test suite as a finding). With both fixes
(`suite-jvm-r13514-threadstack512-server.csv`, 600 s for a group): **408 of
409**, 24,769 tests, 7 failures, 0 errors, only `SysGetMessage`. Two groups
are slow now: `CALL` (493 s with two groups at once, 158 s alone:
`test_stacksize_main_thread` recurses until the stack ends, a depth of
104,233 on the main thread's 8 MB, 22,546 natively, and the time grows with
the square of the depth) and `TRACE` (128 s, was under a second).
On ooRexx r13532 with test/trunk r13533 (17/11/2026,
`suite-jvm-r13532-server.csv`): **411 of 412** in 5 min, 24,956 tests, 1
failure, 0 errors: `SysSleep` (`SysSleep(0.5)` took 0.541 s, 0.526 allowed),
timing, which passes alone. `SysGetMessage` passes (#2172: its damaged-catalog
tests skip under WASI), and `CALL` and `TRACE` are fast again (20 s and 2 s:
r13527, a condition that nothing traps for many internal calls no longer
costs the square of their number to unwind).
On ooRexx r13535 with test/trunk r13536 (17/11/2026,
`suite-jvm-r13535-server.csv`): **412 of 412** in 5 min, 25,000 tests, no
failures (r13535: FINALLY's three later rules, with their tests).
On ooRexx r13545 with test/trunk r13544 (18/11/2026,
`suite-jvm-r13545-server.csv`): **413 of 413** in 3 min, 25,075 tests (r13541:
the THROW instruction, with `THROW.testGroup`; r13540: TRACE's tests no longer
depend on thread timing). `tilde` failed in the run because the user's `HOME`
was not writable (its `SysFileCopy` to `~/`); with a writable `HOME` it passes
(`suite-jvm-r13545-server-rerun-tilde.csv`).
On ooRexx r13550 with test/trunk r13551 (19/11/2026,
`suite-jvm-r13550-server.csv`): **413 of 413** in 3 min, 25,090 tests (r13546: the
`Throw()` API, with its tests in `API/oo/METHOD` and `FUNCTION`; r13550: error 4.901
for an uncaught thrown condition with a description).
On ooRexx r13690 with test/trunk r13690 and Endive 1.3.0 (27/11/2026,
`suite-jvm-r13690-server.csv`): **429 of 429**, 25,921 tests, with the Rexx
Parser's groups (`extensions/parser`, in ooRexx since r13570-r13573).
On ooRexx r13704 with test/trunk r13682 (29/11/2026, the family's revision,
`suite-jvm-r13704-server.csv`): **429 of 429**, 25,921 tests, in 3 minutes.
On ooRexx r13807 with test/trunk r13810 (04/12/2026, the family's revision,
`suite-jvm-r13807-server.csv`): **430 of 440**, 25,982 tests, 0 failures, in 3
minutes. The ten groups that do not pass are ooSockets' (`extensions/sockets`, in
ooRexx since r13722, RFE #889): `oosockets.cls` is not in `dist/`, because its
native library has no WASI build here (rxsock is ours, over java.nio). The new
tests of rxsock's classes (`socketClass`, from 23 to 30 tests, and
`streamSocketClass`) found that `getSockName` and `getPeerName` gave the family as
`AF_LOCAL`: wasi-libc's `AF_INET` is 1, which `socket.cls` reads with the native
numbers (2 is `AF_INET` on every platform ooRexx runs on). Our WASI patch now gives
and accepts 2 in rxsock's stems (`rxsock.cpp`, `__wasi__`); both groups pass.
A build configured from scratch on r13807 also found `tm_gmtoff` in wasi-libc's
`struct tm` (`HAVE_TM_GMTOFF`), so `TIME('O')` read it, and our `localtime_r` left
it at 0: `TIME('O')` was 0 in every zone (caught by `tests/windows/run.ps1`'s
`TZ=America/New_York`). `compat/orx_wasi_stubs.c` (now trunk's `common/platform/java/SysWasiCompatJava.cpp`, `patches/0003`) fills it, as natively.
On ooRexx r13843 with test/trunk r13844 (07/12/2026, `suite-jvm-r13843-server.csv`):
**430 of 440**, 25,930 tests, 0 failures; ooSockets' ten groups, as before. Since this
revision `PARSE SOURCE` and `.RexxInfo~platform` say **`JAVA`** (they said `WASI`): the
interpreter asks its host for the name (`orxWasmPlatformName()`, oorexxwasm's 0001;
ours is in `common/platform/java/SysWasmHostJava.cpp`). test/trunk r13844 knows `JAVA` as a hosted
system and leaves it out of `restrictOS("UNIX")`, so four groups that passed here no
longer run (`SysUnix` 30 tests, `SysGetMessage` 19, `rxapi` 4, `tilde` 1).
On ooRexx r13856 with test/trunk r13856 (07/12/2026, `suite-jvm-r13856-server.csv`):
**430 of 442**, 25,930 tests, 0 failures. Only `extensions/sockets` changed in ooRexx,
and ooSockets has two new groups (`Certificates`, `Lookup`): its twelve are the ones
that fail (not in `dist/`); every other group as on r13843.
On ooRexx r13877 with test/trunk r13877 (08/12/2026, `suite-jvm-r13877-server.csv`), with
oorexxwasm's 0001 as it goes to ooRexx's SVN (`platform/hosted`): **430 of 443**, 25,933
tests, 0 failures; ooSockets' thirteen groups are the ones that fail.
On ooRexx r13881 with test/trunk r13881 (09/12/2026, `suite-jvm-r13881-server.csv`), the
first trunk with the generic WebAssembly layer, and nothing of oorexxwasm's: **430 of
443**, 25,933 tests, 0 failures, every group as on r13877; the names probe as native
line for line. On Windows (Java 25, run 48266075620,
`suite-jvm-r13881-windows-java25.csv`) **417 of 443**, every group as on r13877; the names
probe (run 48266079980) as on r13877, line for line.

Up to test/trunk r13381 that count included, as passed with no tests, the
groups the suite restricts to Unix (`SysUnix`, `tilde`, `SysGetMessage`,
`ncurses`, `utilities/rxapi`): its framework did not know the OS "WASI" and
skipped them. Since test/trunk r13382 it knows it (RFE #879), and since
r13386 those groups skip by name only the tests that cannot pass under WASI:
on r13388 they run 45 tests and pass (`SysUnix` 30, `SysGetMessage` 11,
`utilities/rxapi` 3, `tilde` 1; `ncurses` is skipped as a whole). Before,
a copy of the suite whose framework knew WASI (`scripts/suite-with-wasi.sh`,
dropped on r13389) gave **396 of 405** (`suite-jvm-r13346-sockets-wasi-os.csv`):
`tilde` passes; `SysUnix` fails `crypt`'s `$3$` and six `SysStat` of the
native rxapi's socket (ours is named differently); there are no message
catalogs (`SysGetMessage`), no ncurses, and `utilities/rxapi` tests the
native daemon; the rest of the failures are the timing ones (`BEEP`, `GUARD`
among them on that run). Earlier: 398 before sockets
(`suite-jvm-r13346-rxunixsys.csv`), 396 before rxunixsys
(`suite-jvm-r13346-fs.csv`).
Run as root, 395 (`suite-jvm-r13346-fs-root.csv`): `File`, `Stream` and
`SysFileXXX` then fail as they would natively, because root may write to
read-only files. Before the file system calls went through the launcher
(permissions, rename, symbolic links, times, `chdir`): 388, run as root
(`suite-jvm-r13346-rxapi.csv`); 384 with the native libraries but without
the shared API server (`suite-jvm-r13346-api.csv`), 379 with commands
(`suite-jvm-r13346-cmd.csv`), 353 before commands (`suite-jvm-r13346.csv`).
The full report is in [`docs/poc-20261101.md`](docs/poc-20261101.md)
(written on r13289).

## Building

```bash
./build.sh [work-directory]      # default: ~/oorexx-jvm
```

Needs `svn`, `git`, `cmake`, `make`, Java 11 or later (22 or later for the jar's fallback without `Unsafe`) and Maven, and network
access (wasi-sdk 34, ooRexx trunk r14015 from SourceForge, which has the
generic WebAssembly layer, `platform/hosted`, since r13881, and the host's end of
line since r13889,
BSF4ooRexx's SVN `branches/850` at the revision `BSF_REV` from SourceForge,
Maven Central).
The result is `dist/`, self-contained: `dist/rexxj program.rex` runs a
Rexx program.

| In `dist/` | What |
|---|---|
| `rexxj` | The launcher script. Java classes that Rexx code uses are found through `CLASSPATH`. |
| `bsf4oorexx.jar`, `BSF.CLS`, `BSF_OnTheFly.cls`, `rgf_util2.rex` | BSF4ooRexx (Apache 2.0): its Java side and its Rexx packages. Its native library is in `rexx.wasm`. |
| `rexx`, `rexxc`, `rxqueue`, `rxsubcom` | The usual names, as commands: `rexx` is `rexxj`; the utilities are in the interpreter's binary (`rexxj --orx-wasm-rexxc` ...). |
| `rexxj.jar` | The Java launcher with `rexx.wasm` translated to JVM bytecode at build time (Endive's build-time compiler): about 0.6 s to run `hello.rex`, against about 3 s when the wasm is translated at start-up. |
| `rexx.wasm` | The interpreter as WebAssembly. Not needed by `rexxj`; `java -jar rexxj.jar rexx.wasm program.rex` translates it at start-up instead. |
| `rexx.img` | The interpreter's image. |
| `rxregexp.cls` | The Rexx side of `rxregexp` (the native side, like `rxmath` and `hostemu`, is embedded in the interpreter). |
| `json.cls`, `yaml.cls`, `logicalwrapper.cls`, `dateparser.cls`, `csvStream.cls` | The extensions written in Rexx alone. |
| `parser.cls`, `parser/`, `highlight.rex`, `fencedcode.rex`, `rexxcheck.rex` | The Rexx Parser and Highlighter (part of ooRexx since r13570, RFE #878), as ooRexx installs it: `::requires "parser.cls"` works. |
| `samples/` | ooRexx's samples (the test suite looks for them at `.RexxInfo~executable/../samples`). |

Running `build.sh` again over the same work directory reuses the
downloads and the patched sources.

### The variant for the test suite

```bash
./build-test.sh [work-directory]
```

after `build.sh`, builds `dist-test/`: `dist/` with the test suite's native
libraries (`testbinaries/`: `orxfunction`, `orxmethod`, `orxclassic`,
`orxclassic1`, `orxexits`, `orxinvocation`) linked into `rexx.wasm`, since
WebAssembly has no `dlopen`, and `testbinaries/rexxinstance` as one more tool
(`dist-test/rexxinstance`, that is, `rexxj --orx-wasm-rexxinstance`). It is
`oorexxwasm`'s `wasm/build-test.sh` (its patch 0007) for WASI, and it is for
the API test groups only: run the suite with `dist-test/rexxj`. It also
carries the mini-JNI's test (`dist-test/jnitest`, see `tests/jni/`).

### The saved build

The branch `saved-build` holds the last build (binaries, not sources: one
orphan commit, replaced each time), so that a fresh checkout need not
compile:

```bash
scripts/saved-build.sh fetch [work-directory]   # default: /home/claude/work
```

restores `dist/`, `dist-test/` and the build tree when its `MANIFEST` (the hashes of
`build.sh`, `build-test.sh`, the patches, `compat/` and `host/`) matches
the checkout, and fails otherwise; `build.sh` over the same directory is
then incremental. The build tree holds absolute paths: it is only reusable
at the directory it was built in. After a build, `scripts/saved-build.sh
save` and `publish` replace it.

## The shared API server

As natively, the first interpreter that needs the Rexx API server (an
external queue, a registration, the macrospace) starts it, and it outlives
the session: it is the launcher run as `rexx --orx-wasm-rxapi` (the same
Java, the same jar), detached, in a session of its own if `setsid` is
there. Interpreters reach it over a Unix domain socket in `java.io.tmpdir`,
`.ooRexx-jvm-<user>-rxapi-<version>`, that only the user can open, with a
`.lock` beside it that keeps a second daemon from starting. The C side is
in the WASI patch (`rexxapi/common/platform/unix/SysHostConnection.cpp`),
the Java side in `host/.../RxApi.java`; the server keys sessions by
process id, so `getpid()` and `getppid()` give the real ones.

If the JVM is older than 16 (no Unix domain sockets), the daemon cannot
be started or reached, or `ORX_WASM_RXAPI=inprocess` is set, each
interpreter uses a server of its own, inside the process, as `oorexxwasm`
does in the browser: queues are then not shared with other processes.
To stop the daemon, kill the process (`pkill -f orx-wasm-rxapi`); after a
rebuild, do so, or it goes on running the old jar.

## Rexx from Java (the embedded mode)

A Java program can host the interpreter with `rexxj.jar` on its class path
(class `rexxjvm.Rexx`; the interpreter's files are looked for beside the
jar, or in `-Drexxjvm.home`):

```java
try (Rexx rexx = Rexx.start();
     Rexx.Interpreter in = rexx.newInterpreter()) {
    String r = in.callProgram("prog.rex", "a", "b");   // one Rexx argument each
    String s = in.eval("return 6*7");                    // code run as a routine
}
```

Each call runs on the calling Java thread, from any number of threads at
once; a result is a string (`null`: none), and a condition, normally a
SYNTAX error, is thrown as `Rexx.RexxException` (code, error text, program,
line). A condition that a `THROW` (ooRexx 5.3.0, r13541) leaves uncaught goes
from caller to caller out of the program and arrives as it is, not as the error
4.1 or 4.901 that `rexxj` shows for it: `condition()` (`USER BADCONFIG`),
`description()`, `additional()` (the items of its `ADDITIONAL`, as strings) and
`thrown()`; its message is the name and the description. Several interpreter instances can be open at once, each with its own
`.local`. The module runs as `rexx --orx-wasm-embedded`, which waits for
calls; how calls enter it (a pthread per call, handed by `thread-spawn` to
the calling Java thread, attached to the instance) is in
[`docs/java-from-rexx-design.md`](docs/java-from-rexx-design.md). Endive's
frames live on the calling thread's Java stack: give the JVM `-Xss16m` or
more (`dist/rexxj` does), or call from a thread made with a large stack
(`new Thread(null, task, name, 16L << 20)`). Not only deep recursion needs it:
with a thread's default 1 MB, ordinary programs end in Error 11 (the
interpreter's own check keeps 1 MB in reserve; `.File~temporaryPath` alone
needs more than 2 MB), so a call from a thread with less than 4 MB left throws
`IllegalStateException` and runs nothing (`-Drexxjvm.callstack=SIZE`, 0: no
check). Strings only: Java objects cross through BSF4ooRexx (below).
Each `Rexx.start()` is a module of its own, with its own memory, in the same
JVM (see "Several runs in one JVM"). Tests: `tests/embed/`.

## Java from Rexx: BSF4ooRexx

[BSF4ooRexx](https://sourceforge.net/projects/bsf4oorexx/), Rony G.
Flatscher's bridge between ooRexx and Java, is part of `dist/`, unchanged:
its native library compiled into `rexx.wasm`, its Java side in
`bsf4oorexx.jar`, `BSF.CLS` beside them. No native library, no `libjvm`: the
JVM is the one running the interpreter.

```rexx
sb = .bsf~new("java.lang.StringBuilder")
say sb~append("x")~append(42)~toString     -- x42
::requires "BSF.CLS"
```

Java classes of your own go on the `CLASSPATH`. Java code can call Rexx
objects back (listeners, comparators), from any Java thread: the Rexx code
then runs on that thread. Underneath there is a JNI inside the module (the
mini-JNI: `jobject`, `jclass`, `jmethodID` are handles of an object table
kept by the launcher; each `JNIEnv` function is a call to the launcher,
about 0.5 µs), and `rexxj.jar` doubles as a Java agent that sends
BSF4ooRexx's `native` methods to the module. BSF4ooRexx's own tests pass
(`rgf`, `lex`, `java6`, `java8`, and `rgf_multithreading`, up to 10,201
threads).
Design and limits in [`docs/java-from-rexx-design.md`](docs/java-from-rexx-design.md);
tests in `tests/bsf/` and `tests/jni/`. A Java program that hosts the
interpreter (`rexxjvm.Rexx`) and uses BSF4ooRexx needs `-javaagent:rexxj.jar`
too.

The other direction works as well: a Java program can run Rexx through
JSR-223 (`javax.script`), with BSF4ooRexx's own script engine, without naming
any class of ours. It needs `rexxj.jar` as a Java agent and on the class path,
`bsf4oorexx.jar` on the class path, and `-Xss16m`; the module starts by itself
the first time BSF4ooRexx needs it, and finds `BSF.CLS` beside `rexx.img`.

```java
ScriptEngine rexx = new ScriptEngineManager().getEngineByName("rexx");
Object r = rexx.eval("return reverse('hi!')");    // "!ih"
```

```bash
java -Xss16m -javaagent:dist/rexxj.jar -cp dist/rexxj.jar:dist/bsf4oorexx.jar:. MyHost
```

Test and its notes in `tests/jsr223/` (about 20 ms per `invokeFunction` for
now, 1 ms natively: mostly the interpreter's speed).

## Several runs in one JVM

The launcher keeps everything a program needs in a run (`host/.../Run.java`):
its arguments, environment, current directory, standard streams, linear
memory, threads, signals, and what it opens; the module translated to JVM
bytecode is shared, so the code the JIT compiled for one run serves the next.
`rexxj` is one run that owns the JVM, as before. A Java host can run many
programs in one JVM, one after another or at once, and end any of them; run
again in a warm JVM, `say "hi"` takes 40–90 ms instead of about a second, and
the Rexx Parser checking one of its files 4.4 s instead of 11.2. The design,
and what a server for `rexx` still needs, are in
[`docs/java-from-rexx-design.md`](docs/java-from-rexx-design.md) ("Runs:
several in one JVM"); the test is `tests/multirun/`. `Run` is not public yet.

## A warm JVM: `rexxjs`

With `REXXJ_SERVER` set, `rexxj` (and so `rexx`, `rexxc`, `rxqueue`,
`rxsubcom`, which run it) hands the program to `rexxjs`, a small native client
(`client/rexxjs.c`, Linux, built by `build.sh` when there is a C compiler;
on Windows `rexxjs.exe`, below).
`rexxjs` sends its arguments, environment, current directory and pid to
`rexxjvm.Server`, a JVM that keeps the module warm and runs each program as a
run of its own (above); the server opens the client's standard streams itself
(`/proc/PID/fd/0`, `1`, `2`), the client sends its signals on (a HALT, as
natively) and exits with the program's exit code. Where there is no `/proc`
(macOS, Windows), or on Linux when the client has a terminal (`/dev/tty`) or
`REXXJ_SERVER_RELAY` is set, the streams are
relayed through the socket instead, and the client itself runs the commands
the program issues, with its own standard streams, so they get its terminal,
pipes and files as natively (`host/.../Relay.java`). A terminal is read by the client
alone since 16/12/2026: a server that read it went on reading while the client was stopped
(Ctrl-Z) or in the background, and took about half of what was typed in the shell; its
commands could not open `/dev/tty` either (`tests/server/terminal.py`). Since 20/12/2026 so it is
when the client has a terminal and its standard input is a pipe or a file: the commands could not open
`/dev/tty` there, nor did Ctrl-C or Ctrl-Z reach them. It costs nothing but in a long output to a file
(300,000 lines, 1.6 s for 1.1); 200 commands take 0.28 s for 0.49. The first `rexxjs` starts the
server, detached (`$TMPDIR/.ooRexx-jvm-USER-server-KEY`, one per user and
build, its output in `….log`); it ends after 15 minutes with nothing running
(`-Drexxjvm.server.idle`, seconds, in `REXXJ_JAVA_OPTIONS`). When it cannot do
that (no server can start, a standard stream that is closed, or a socket
unless relayed), `rexxjs` runs `rexxj` as usual. The server needs Java 16 or
later (Unix domain sockets); on Java 11 to 15 it ends at once, and `rexxjs`,
which watches the server it started (a pipe on Unix, its process on Windows),
runs `rexxj` without waiting for a socket that will not come. The suite on Java 11 (one JVM per
group, 25 min): 398/405; the seven that fail share the API server between
processes (`ProcessInvocation`, `ProcessRexxStart`, `RexxQueue`, `rxQueue`,
`rxsubcom`, `Macrospace`), and `TRACE_TraceObject`, timing
(`results/suite-jvm-r13358-java11.csv`).

```bash
export REXXJ_SERVER=1
rexx program.rex        # the first time ~2 s (the server starts); then ~0.1 s
```

For now it is meant for running many short programs, ooRexx's test suite above
all: through it the suite takes 4 minutes and a half instead of about 21
(405/405 groups pass; natively 2 min 24 s: about twice as fast), and the Rexx Parser checking one of its files about
4 s instead of 9 (natively 2.4); a program with BSF4ooRexx, 0.2–0.3 s instead
of 2.3. Each program has a class loader of its own for BSF4ooRexx and the
client's `CLASSPATH`, so its Java classes and their statics start afresh;
Java's `System.out`, `System.err` and `System.in` are the client's. What
differs from `rexxj`: programs share one JVM, so a crash, an
`OutOfMemoryError` or Java code that calls `System.exit` affects all of them;
and Java code sees the server's environment and current directory (`/`), not
the client's (`docs/java-from-rexx-design.md`, "The warm JVM and its client").
In the server a program's linear memory is at most 1 GB, not the module's 2 GB
(`-Drexxjvm.maxmemory`, a size, in `REXXJ_JAVA_OPTIONS`: `2G` gives back the
2 GB): past it the program gets error 5, as when memory runs out natively,
instead of the server outgrowing the machine with every program in it. No
program in the test suite needs half of it. Once in a few full suites (18/11/2026,
during `expressions/SPECIAL`, not reproduced alone) the server grew to 5–6 GB and
was killed; the cause is not known yet. `-Drexxjvm.memwatch=512M` reports each
time a program's memory grows past a multiple of that size, with the Java stack
(the wasm functions that asked for it), to standard error or to the file
`-Drexxjvm.memwatch.log` names; a growth past `rexxjvm.maxmemory` is reported the
same way, always.

```bash
rexxjs --orx-server-stop    # ends this build's server and the programs it runs
```

## Windows

`dist/` runs on Windows as it is, with Java 11 or later: `rexx.cmd`, `rexxj.cmd`
and the tools' `.cmd` (`launchers/windows/`, which `build.sh` copies into
`dist/`). Build on Linux; the jar and `rexx.wasm` are the same everywhere.
`.github/workflows/windows.yml` runs `tests/windows/run.ps1` on a Windows runner
with Java 21 and 25, over the saved build's `rexx.wasm`.

Since 08/12/2026 the interpreter has Windows' file names on Windows, as native
ooRexx: `C:\dir\file` in `directory()`, `qualify()`, `PARSE SOURCE`, stream names, the
`File` class, `SysFileTree` and `.RexxInfo`; a program may give a name with either
slash, `C:file` or `\dir`; `PATH` is Windows' (`;`), `~` is a name like any other (as
natively, since r13952: `qualify('~')` is `<cwd>\~`; until then it was `USERPROFILE`),
a name ending in a period or a space loses them as Windows' own (r13942), `NUL`, `CON`,
`COM1`... are the devices (r13948), the
temporary directory is `TEMP`'s, and the environment's names do not differ by case.
The rules are not ours: they are oorexxwasm's patch 0001 (`platform/hosted`,
`windowsHostFileNames()` and `windowsHostShell()`, the ones Node on Windows uses),
which `common/platform/java/SysHostedJava.cpp` gives the interpreter when the JVM runs on
Windows. Underneath, WASI has no drives: the launcher preopens each one as a
directory (`/c`, `/d`: `host/.../WinPath.java`), and `common/platform/java/SysFileCallsJava.cpp` is the one
place where a name of the interpreter's becomes the one WASI knows (wasi-libc's
resolution of every name, wrapped at link time) and back (`getcwd`, `realpath`).
Before that date the interpreter saw Windows as MSYS does (`C:\Users\x` was
`/c/Users/x`), and the launcher translated at the borders.

Commands: the default environment is `CMD`; `ADDRESS CMD`, `SYSTEM`, `COMMAND` and
`""` run through `%ComSpec%` (`cmd.exe /d /s /c`), the command as it is, as natively
on Windows; `ADDRESS BASH` and the other shells are looked up in `PATH` (Git Bash's
`bash`, say); `ADDRESS PATH` looks the command up with `PATHEXT`.

The end of line is Windows' too (9/12/2026): what `lineout` writes, `.endOfLine`,
`.RexxInfo~endOfLine`, `Array~makeString`'s and `toString`'s default separator and the
lines `ADDRESS ... WITH INPUT` sends are CR LF, as natively. The host answers
(`orxWasmLineEnd()`, `common/platform/java/SysHostedJava.cpp`) and the core asks it where the
unix code had a fixed `"\n"` (our proposal, in trunk since r13889); `.endOfLine` and `.RexxInfo~endOfLine` are kept in the
image, so they are asked at start-up and at run time. Reading needs nothing: unix's
`SysFile::gets` already takes CR LF as one line end. The suite on Windows
(`suite-jvm-r13881-windows-java25-crlf.csv`, run 48272670761): **416 of 443**, every
group as before but `environmentEntries`, which expects LF because the suite takes
`JAVA` for a Unix; Linux unchanged (`suite-jvm-r13881-crlf-server.csv`, 430 of 443).
On trunk r13890 with nothing of ours but rxsock (test/trunk r13890, which adds
`UnixSocket`, one more of ooSockets'): Linux **430 of 444**, 25,939 tests
(`suite-jvm-r13890-server.csv`); Windows **416 of 444** (run 48311558937,
`suite-jvm-r13890-windows-java25.csv`); every other group as with our patch, and the
names probe on Windows the same line for line (run 48311564115).

What still differs from native ooRexx on Windows (`tests/probe/names.rex`,
`results/names/`: 64 of 586 lines, from 85 before CR LF and 376 before Windows' names):
`~` (native Windows does not expand it); names
that end with a period or a space, a drive alone (`C:`), a share's root and device
names (`NUL`, `CON`), which Windows' own functions treat specially; the case of an
existing file's name as given, not as stored; and the return codes of `SysMkDir`,
`SysFileDelete` and the like, which are errno's and not Windows'.

ooRexx's test suite (test/trunk r13359) on Windows, Java 25, one JVM per group
(`.github/workflows/windows-suite.yml`, on demand; `dist-test/` with its tools'
`.cmd`, run from Git Bash with `oorexxwasm`'s `tests/run-suite.sh`,
04/11/2026, `results/suite-jvm-r13358-windows-java25-final.csv`): **394 of
405** in about 19 minutes, 24,440 tests, 23 failures, 1 error; through the warm JVM
(`rexxjs.exe`, the workflow's default since 04/11/2026,
`results/suite-jvm-r13358-windows-java25-server.csv`) the same 394 in 6 minutes. The interpreter
under Node on Windows (`oorexxwasm`) has 393. What fails is a Unix-flavoured
interpreter on a Windows host, by design: the suite takes WASI for a Unix and
expects `sh` (`ADDRESS`, `OPTIONS`, `SysSearchPath`, `File~searchPath`), `id -u`
for its root check (`STREAM`, `Stream`), `rexx` as the executable's name
(`RexxInfo`, here `rexx.cmd`) and case-sensitive file names (`CALL`); read-only
directories stay writable on Windows (`File`), and `SysFileTree` of `TEMP` meets
a file whose attributes it does not expect. `TRACE` and `SysSleep` are timing
(Windows' timer). The first run had 377 (`suite-jvm-r13358-windows-java25.csv`),
before commands got drives' paths in Windows' form, `HOME` and `TMPDIR`, and the
test tools' `.cmd`.

On ooRexx r13389 with test/trunk r13388 (06/11/2026, through the warm JVM,
`results/suite-jvm-r13389-windows-java25-server.csv`): **394 of 406**, 24,515
tests, 31 failures, 2 errors. The same ten groups as above fail (`TRACE` now
passes; `OPTIONS` has an error instead of a failure), and two more, again the
Windows host: `SysUnix`, which runs under WASI since test/trunk r13382, fails
the services (`SysGetServByName`/`Port`: no services database) and six
`SysStat` tests on `/dev/null`; `rexx_command`'s two tests of #1317
(test/trunk r13370) skip on `WINDOWS`, but here the OS is WASI and `cmd.exe`
cannot pass a command line of 20,000 characters. On ooRexx r13398 with
test/trunk r13397 (`results/suite-jvm-r13398-windows-java25-server.csv`): the
same 394 of 406, the same failures, 24,524 tests (the new ones pass). On ooRexx
r13514 with test/trunk r13515 (15/11/2026,
`results/suite-jvm-r13514-windows-java25-server.csv`, before the threads' stack
went to 512 KB): 394 of 409, 24,769 tests, 36 failures, 2 errors. `SysSleep`
passes; `CALL` also failed the two stack-depth tests on threads; and the four
socket samples' groups (`scclient`, `scserver`, `sfclient`, `sfserver`) failed
with `EADDRINUSE`: they use the same port and two groups run at once; one at a
time they pass (`suite-jvm-r13514-windows-java25-server-samples.csv`). With the
512 KB stacks (`suite-jvm-r13514-threadstack512-windows-java25-server.csv`):
**397 of 409**, 31 failures, 2 errors: the twelve groups of r13398 (`SysSleep`
again, timing; `CALL` only its case-sensitive file names), the samples passing.
On ooRexx r13532 with test/trunk r13533 (17/11/2026,
`results/suite-jvm-r13532-windows-java25-server.csv`): **400 of 412**, 24,956
tests, 31 failures, 2 errors, the same twelve groups.
On ooRexx r13535 with test/trunk r13536 (17/11/2026,
`results/suite-jvm-r13535-windows-java25-server.csv`): **400 of 412**, 25,000
tests, 31 failures, 2 errors, the same twelve groups.
On ooRexx r13545 with test/trunk r13544 (18/11/2026,
`results/suite-jvm-r13545-windows-java25-server.csv`, run 44354282581):
**401 of 413**, 25,075 tests, 31 failures, 3 errors: eleven of the twelve
(`SysSleep` passes) and `TRACE`, whose `TEST_TRACE_LABEL_WITH_FORWARD` (new in
test/trunk r13540) meets a TraceObject without `TRACELINE` (98.973) in two runs
of two; `TEST_TRACE_REPLY` then gets its late lines. `TraceObject~new` appends
the object to the collector before `RexxActivation::createTraceObject` fills
it, and the test reads the collector while REPLY's threads still trace. On
Linux it passes (seven runs of seven).
On ooRexx r13550 with test/trunk r13551 (19/11/2026,
`results/suite-jvm-r13550-windows-java25-server.csv`, run 44553328293):
**401 of 413**, 25,090 tests, 31 failures, 2 errors: the usual twelve groups
(`TRACE` passed this time; `SysSleep` failed again, timing).
test/trunk r13553 (19/11/2026, the bugs Claude) fixes `TRACE`'s race: the test
reads the trace through `.TraceObject~notify`, which gets each object complete;
`TRACE` alone on Windows passes (run 44562554943), and on Linux three of three.
`windows-suite.yml` defaults to it.
On ooRexx r13690 with test/trunk r13690 and Endive 1.3.0, without `WinWasi` (27/11/2026,
`results/suite-jvm-r13690-windows-java25-server.csv`, run 46003159444): **416 of 429**,
25,921 tests, 33 failures, 2 errors: the usual twelve and `QUALIFY`, whose new
`TEST_QUALIFY_TILDE_HOME_UNSET` (test/trunk r13617; also `ADDRESS`'s new
`TEST_COMMAND_CD_TILDE_HOME_UNSET`) is for Unix and runs here because the module is a
Unix to Rexx: on Windows the launcher sets the module's `HOME` from `USERPROFILE`, and
`cd ~` goes to cmd.exe.
On ooRexx r13704 with test/trunk r13682 (29/11/2026,
`results/suite-jvm-r13704-windows-java25-server.csv`, run 46265813245): the same
**416 of 429**, 25,921 tests, 33 failures, 2 errors, the same thirteen groups.
On ooRexx r13807 with test/trunk r13810 (04/12/2026,
`results/suite-jvm-r13807-windows-java25-server.csv`, run 47377673417): **417 of 440**,
25,982 tests, 33 failures, 12 errors: the same thirteen groups, and ooSockets' ten
(not in `dist/`, as on Linux).
On ooRexx r13843 with test/trunk r13844 (07/12/2026,
`results/suite-jvm-r13843-windows-java25-server.csv`, run 47801488164): **418 of 440**,
25,930 tests, 25 failures, 12 errors: twelve of the thirteen groups (`SysUnix`, a Unix
group, no longer runs under `JAVA`) and ooSockets' ten.
On ooRexx r13856 with test/trunk r13856 (07/12/2026,
`results/suite-jvm-r13856-windows-java25-server.csv`, run 47850542494): **418 of 442**,
25,930 tests, 25 failures, 14 errors: the same twelve groups and ooSockets' twelve (two
new); every other group as on r13843.
On ooRexx r13877 with test/trunk r13877 (08/12/2026,
`results/suite-jvm-r13877-windows-java25-server.csv`, run 48100712372): **418 of 443**,
25,933 tests, 25 failures, 15 errors: the same twelve groups and ooSockets' thirteen.
With Windows' names (08/12/2026, `results/suite-jvm-r13877-windows-java25-names.csv`,
run 48108072012): **417 of 443**, 32 failures, 15 errors. `CALL` passes now; `ADDRESS`
(the function) and `rxQueue` fail: the suite takes a platform that is not named Windows
for a Unix (it expects `sh` as the default environment, `pwd`, case-sensitive names).
The same, group for group, with 0001 at `9d3957a` (our asks in it; run 48113231267).

Endive 1.2.0's WASI read files' attributes through a view Windows does not have
(`"unix:*"`), and every `stat` failed there; until Endive 1.3.0, which has the fix
(reported as bytecodealliance/endive#280, fixed by #282), the launcher replaced its
three functions that need it on Windows (`WinWasi`, gone with 1.3.0).
The warm JVM works on Windows too: `rexxjs.exe` (`client/rexxjs_win.c`, built
with MinGW-w64: `x86_64-w64-mingw32-gcc -O2 -municode -o rexxjs.exe
client/rexxjs_win.c -lws2_32 -static`; not built by `build.sh` yet, the
workflows build it), next to the `.cmd` launchers, which run it when
`REXXJ_SERVER` is set. It needs Windows 10 1803 or later (`AF_UNIX` sockets);
the streams are always relayed (no `/proc`), the server's socket is in `%TEMP%`,
Ctrl+C and Ctrl+Break are a HALT (with `rexxj.cmd`, Ctrl+Break is Java's thread
dump), and when it cannot run the program it runs `rexxj.cmd`. `say 'hi'` takes
60–80 ms instead of 0.5–0.9 s on the runner; `tests/windows` passes both ways,
and the suite takes 6 minutes instead of 19 (below). `REXXJS_DEBUG` set: why it
runs `rexxj.cmd`, or cannot start a command, to standard error.
The server frees each program's memory as it ends: on Windows `malloc` commits
the whole 2 GB reservation, and blocks left to the garbage collector kept other
JVMs from starting. `Unsafe`:
on Java 23 and later the launchers pass `--sun-misc-unsafe-memory-access=allow`,
so that JDK 24 and later do not warn on every run (the version is read from the
`release` file of the `java` in `PATH`; without one, as behind Oracle's
`javapath` shim, the option is not passed and the warning shows). On Windows
there is no fallback without `Unsafe` (a mapped file there cannot be deleted
while open).

## Speed

`rexxcps`, 2 cores, Java 21: about 2.6 M clauses/s as it is (4 s, with the
JVM's warm-up in it), 4.1–4.2 M over 26 s (`averaging=800`; Java 25: about 10%
more); natively, ooRexx r13346 runs it at 9.7–10.7 M on the same machine.
Four things got it there from 0.56 M (02–04/11/2026):

- **The compiler's indirect-call dispatch in smaller methods** (our patch to
  Chicory 1.7.5's and Endive 1.2.0's compiler until Endive 1.3.0, which does it itself:
  bytecodealliance/endive#277). The runtime translates
  the module to JVM bytecode, and HotSpot never JIT-compiles a method over
  8,000 bytes of bytecode. Chicory 1.7.5 and Endive 1.2.0 dispatch indirect calls (every C++
  virtual call) through one `switch` per function signature with up to 1,024
  cases, over that limit: those methods ran interpreted for ever. The patch
  lowered two constants of the compiler (1,024 to 128, 4,096 to 512): 0.63 to
  1.88 M (with Chicory). Reported to Endive (bytecodealliance/endive#273); since
  1.3.0 Endive sizes the dispatch from its `hugeMethodLimit`, and the patch is gone.
- **`FlatMemory`**: the linear memory as one flat block outside the heap (see
  "Threads and their stacks"), with `sun.misc.Unsafe`. JDK 24 and later warn
  about it on its first use (JEP 498), unless the JVM is started with
  `--sun-misc-unsafe-memory-access=allow`, which the launchers pass on Java 23
  and later (the version read from the `release` file of the `java` in `PATH`;
  `rexxjs` gets them from the launcher, in `REXXJ_JVM_FLAGS`, for the server's
  JVM). On Java 27 and later the launchers also pass
  `-XX:+UnlockDiagnosticVMOptions -XX:+DelayAfterInliningCutoff`, so that C2 goes on
  inlining past its node limit in the interpreter's huge methods instead of
  giving up (suggested by Jorn Vernee on panama-dev; `rexxcps`, JDK 27: +3% with
  `Unsafe`, +16% with `java.lang.foreign`, `prototypes/memory-bench`). It is a
  diagnostic flag: if a later JDK drops it, the launchers stop passing it there.
  On every version they also pass `-XX:-ClipInlining`: without it, C2 stops
  inlining into a method once 8,000 bytes of bytecode are inlined
  (`DesiredMethodLimit`), and the module's memory accesses past that point stay
  calls (`rexxcps` +7–11% on JDK 21, 25 and 27, with no more code cache,
  compilation time or start-up: `prototypes/wasm-bench/README.md`).
  A JVM that refuses it (`=deny`, a later JDK's default) gets,
  on Java 22 and later, the same memory through `java.lang.foreign` instead,
  by itself, about a third slower (`docs/java-from-rexx-design.md`): a
  `MemorySegment` over the operating system's own lazy reservation (`mmap`, or
  `VirtualAlloc` on Windows) when the JVM grants native access, which the
  launchers do on Java 22 and later (`--enable-native-access=ALL-UNNAMED`, as
  Maurizio Cimadamore advised on panama-dev; `-Drexxjvm.memory=native` asks for
  it); without native access, a private mapping of a deleted temp file, not on
  Windows (`-Drexxjvm.memory=mapped` asks for it). The two segments are equally
  fast (`prototypes/wasm-bench`). Build with Maven on JDK 22 or later for
  that: `scripts/mvn22.sh`, which `build.sh` uses, finds one if there is.
- **The relaxed bounds check** (04/11/2026): for a module whose memory may
  reach the runtime's 2 GB (`rexx.wasm`), a plain access checks only that its
  address is below 2 GB, a test of the sign, with a guard reserved past the end
  of the block; the check against the current size, a field the JIT must read
  again after every call, was about a fifth of the time (26 s run: 3.1 to 3.9 M;
  no check at all, 4.0 M). An access between the current size and 2 GB, which
  only a wild pointer makes, reads or writes the reserve instead of trapping;
  blocks and atomics are checked as before. `-Drexxjvm.memcheck=strict` checks
  every access against the current size, as the specification says (`FlatMemory`,
  `tests/memory/`). ooRexx's suite with it: 405/405 (r13358, test/trunk r13359,
  through the warm JVM, `results/suite-jvm-r13358-bsf1131-server-relaxed.csv`).
- **`call_indirect` resolved at build time** (04/11/2026, `host/static-table/`):
  `rexx.wasm`'s table never changes, so the function behind each table index is
  known when the module is translated; a step after Endive's compiler switches
  on the index straight to the function, instead of looking the table up on
  every C++ virtual call (half of the dispatch's 18%). Anything else (an empty
  entry, a wrong signature, another table) goes to Endive's own code, unchanged
  (`tests/static-table/`). 26 s run: 3.80 to 4.17 M (+10%, medians of five);
  the 4 s run hardly changes (more to compile while warming up). The suite:
  405/405 (`results/suite-jvm-r13358-bsf1131-server-static-table.csv`).

Profile of the 26 s run before the last two (async-profiler, 04/11/2026): 49% of the
time in memory accesses, much of it the interpreter's
own loads; 18% in `call_indirect`'s dispatch (the table looked up on every C++
virtual call); 6% in `Thread.isInterrupted`, checked on every call; 4% in
globals (the C stack pointer, through Endive's `Instance.global`). JDK 21's JFR
walks the module's stacks badly (a few hundred samples in 27 s); JDK 25's
samples at safepoints, which charges `call_indirect` with twice its share.
Binaryen's `wasm-opt -O3` (the C++ is already `-O3`): 3.4 times slower, as its
inlining takes `RexxActivation::run` over HotSpot's limit; without inlining,
about 10% faster, not worth Node and Binaryen in the build.

`-XX:-DontCompileHugeMethods`, which lifts HotSpot's limit for every method,
no longer helps (1.75 M) and makes start-up slower; `REXXJ_JAVA_OPTIONS`
passes options like it to the JVM if wanted:

```bash
REXXJ_JAVA_OPTIONS=-Xmx4g rexxj program.rex
```

## Threads and their stacks

Every Rexx thread (`START`, `REPLY`, a Java thread calling Rexx) is a wasm
thread: a Java thread of its own, with a C stack taken from the module's
linear memory. The main thread has 2 MB (8 MB until 18/11/2026: its levels nest on
the Java stack too, and with 8 MB that ran out before error 11, `FORWARD`); the others **512 KB** by default
(256 KB until 15/11/2026),
enough for about 5,900 levels of Rexx recursion (natively, with 8 MB, about
22,500; ooRexx's suite expects at least 5,000) and for about 4,000 live threads: the linear memory is 2 GB at most,
and the stacks of the threads alive at once must fit in it.
The linear memory is not Java heap: it is one block outside it
(`FlatMemory`), reserved at its maximum size, whose pages the operating
system provides only when they are first touched; so a stack costs what it
uses, not its size (200 live threads with 8 MB stacks: 245 MB of resident
memory in all).
Recursion deeper than the stack ends in error 11, as natively. To change it,
`REXXJVM_THREADSTACK` in the environment, or `-Drexxjvm.threadstack` for a
Java host (bytes, or with `K` or `M`: `2M` gives about 25,000 levels;
from 128K to 256M):

```bash
REXXJVM_THREADSTACK=2M rexxj deep.rex
```

Under each level of Rexx there are also about ten Java frames (Endive's), 2.5 to
3 KB of the thread's Java stack: every thread that runs wasm code has 256 MB of it,
reserved, not committed. A deeper C stack may need more: `-Drexxjvm.stack` in
`REXXJ_JAVA_OPTIONS` (bytes, or with `K`, `M` or `G`: `512M`, `1G`).

Nestings that push no Rexx levels (a parenthesised expression, an expression's
parse) can still run the Java stack out before the C stack: `((((...1...))))` at
about 500,000 levels ended in the JVM's `StackOverflowError` (Endive's "call stack
exhausted"), which ends the process. Since 9/12/2026 the module asks the host,
`orxWasmNativeStackLow()` (trunk's, since r13889), every few levels, and the host
answers by probing the calling thread (`StackProbe`: a recursion that must fit 1 MB
of Java stack, `-Drexxjvm.stackreserve`); when it does not, Error 11, which `SIGNAL ON
SYNTAX` traps, as natively. A question costs about 50 µs; recursion pays it only when
it goes deeper than ever before, a parse every 8 levels of nesting.
`tests/probe/deep.rex` shows what each case ends in (natively all are Error 11 or
work). Two cases were the core's, not the host's: nested function calls'
arguments (`f(f(f(...)))`) and unary operators (`\\\\...1`) checked no stack
while they were evaluated, and past about 65,400 levels of `f(` the module's C
stack wrapped (out of bounds memory access, exit 1). Since trunk r13905
(`bugs:#2216`) every term knows its depth and checks every 32 levels: `f(` at
100,000 and 1,000,000 levels is Error 11, `\\\\` at 2,000,000 works, on Linux and
on Windows (run 48346636324). A very long chain of prefix operators now pays a
question every 8 of them in the parse (`\\\\` at 1,000,000: 13 s, from 1.4 s);
ordinary code does not change. Suite on test/trunk r13906: Linux **430 of 444**,
25,946 tests (`suite-jvm-r13906-server.csv`); Windows **416 of 444**
(`suite-jvm-r13906-windows-java25.csv`, run 48346494283), every group as before
but `SysSleep`, which comes and goes.

On trunk r13933 (10/12/2026; test/trunk r13931): Linux **430 of 444**, 25,969 tests
(`suite-jvm-r13933-server.csv`), every group as before. Windows **416 of 444** (run
48562274334, `suite-jvm-r13933-windows-java25.csv`): `environmentEntries` passes
(test/trunk r13922 accepts either line end on a hosted platform), `File` has one
failure less (r13933's Windows host names), and `DateTime` fails one new test:
`setStartOfWeek('Locale')` (RFE 894, r13908) asks the Windows registry only when
`parse source` says `WINDOWSNT`, and otherwise runs `locale first_weekday`, which a
Windows host does not have (Error 48.2). The names probe on Windows differs from
native in **48 of 586** lines, from 64 (`windows-java-r13933.out`, run 48562283463):
`\\server\share`, `\\.\NUL`, `C:` and `//abs//x` are native's now.

On trunk r13957 (11/12/2026; test/trunk r13958), with oorexxwasm's r13942 (a period or a
space at the end of a name), r13948 (device names), r13952 (`~` is a name on a Windows
host, as natively) and r13956 (FILESPEC's drive up to the first colon, as natively; #2220,
r13954, natively): Linux **430 of 446**, 25,979 tests, 0 failures
(`suite-jvm-r13957-server.csv`; the same on r13954, `suite-jvm-r13954-server.csv`); the 16 are ooSockets' (test/trunk added `Handles` and
`Urgent`). Windows **416 of 446** (run 48760470502, and run 48763490933 for `GUARD`,
`LOOP` and `SPECIAL`, which timed out or failed on time there and pass;
`suite-jvm-r13957-windows-java25.csv`; the same on r13954, run 48758265695): the groups of
r13933 and ooSockets' two new ones; `STREAM` loses its error
(`TEST_SEEK_CLOSEDFILE_2787994`); new failures are tests that choose by the platform's
name and take a Windows host down their Unix branch: `TEST_QUALIFY_ARG_WINDOWS_DRIVE`
and `TEST_COMMAND_CD` (they expect `~` = `HOME`), and test/trunk r13947's
`TEST_COMMAND_EXPORT_LONG_NAMES`, `_LONG_VALUE` and `TEST_COMMAND_UNSET` (#2218's, `export`
and `unset` for a Unix shell). The names probe on Windows differs from native in **13
of 586** lines, from 48 (`windows-java-r13957.out`, run 48760480037), none of them our
host's: the platform's code that every hosted build runs (the case of a name on disk,
`isHidden`, `*.*` in `SysFileTree`, RexxUtil's return codes). oorexxwasm's four Windows
probes under rexxj print what native prints (FILESPEC, `~`, trailing periods, and
since `d71c93e` the devices: `NUL`, `CON`, `COM1`... exist, and `NUL` takes writes, as
natively; `common/platform/java/SysFileCallsJava.cpp` keeps them out of WASI, whose path_open asks java.nio
for attributes a device does not have; Windows suite with it 416/446, the same failures,
run 48772061261). Details in
[`results/names/README.md`](results/names/README.md).

On trunk r13961 (11/12/2026; test/trunk r13962): r13959 has a command that could not be
started come back as `WASM_CMD_NOT_STARTED` (`Host.java`'s `UNKNOWN_COMMAND`, -100001,
was 127; on a Windows host now FAILURE RC 1 as natively, and 127 a command's own exit
status) and runs `CD`, `CHDIR`, a drive and `SET` in process on a Windows host; r13960
has four test groups say Windows by the file separator. Linux **430 of 447**, 25,979
tests, 0 failures (`suite-jvm-r13961-server.csv`; the 17 are ooSockets',
`UnixDatagramSocket` new). Windows **418 of 447** (run 48776792026, `File` again in run
48778672890; `suite-jvm-r13961-windows-java25.csv`): `bif/ADDRESS` and `QUALIFY` pass,
`keyword/ADDRESS` has 1 failure of 9, `File` 2 of 6 (a read-only directory is no longer
writable, `FileSys.access`). Left there: `OPTIONS`' `TEST_FAILURE_SYNTAX_OVERRIDE`
expects Unix's 127 by the platform's name (we give native Windows' 1 now);
`keyword/ADDRESS`'s `TEST_COMMAND_DRIVE_WINDOWS_ONLY` changes to `\\localhost\C$\`,
which our host cannot (only drives are preopened); `File`'s `fsutil` test
(`WindowsFileNames::isCaseSensitive()` is always false; left so by the user's decision)
and the temporary path (oorexxwasm's, on its way).

On trunk r13964 (the same day; test/trunk r13962): a Windows host's temporary path is
native's (TMP, TEMP, USERPROFILE). Linux **430 of 447**, 0 failures
(`suite-jvm-r13964-server.csv`); Windows **419 of 447** (run 48780711377,
`suite-jvm-r13964-windows-java25.csv`): `File` has only the `fsutil` test left.

On trunk r13979 (12/12/2026; test/trunk r13979): r13968 has a Windows host give names
as the file system stores them, take only the hidden attribute as hidden, match
SysFileTree's patterns as native Windows and return Windows' error codes from RexxUtil.
It asks the host two new questions, which `common/platform/java/SysFileCallsJava.cpp` answers through
`FileSys.java`: `orxWasmStoredName()` (an 8.3 name's long name, `toRealPath` without
following links) and `orxWasmFileHidden()` (`dos:hidden`). The names probe on Windows
now prints what native prints, **line for line** (`windows-java-r13979.out`, run
48951878795; 13 lines before). r13970 (#2222) has rxsock convert addresses outside its
resolver lock, and wasi-libc's `inet_ntoa()` has one buffer for every thread:
`common/platform/java/SysWasiSockets.h` gives rxsock one per thread, as glibc's. Linux **430 of 447**,
25,987 tests, 0 failures (`suite-jvm-r13979-server.csv`; the 17 are ooSockets').
Windows **423 of 447** (runs 48952606208 and, for `SPECIAL`'s timeout, 48953871067;
`suite-jvm-r13979-windows-java25.csv`): with test/trunk r13969 and r13979 `OPTIONS`,
`STREAM`, `SysSearchPath`, `rexx_command` and `rxQueue` take Windows' way and pass, and
`Stream` has 1 failure left of 7. Left: ooSockets' 17; `Stream`'s `TEST_STATE_ERROR` (sharing
modes never reach a Windows host: native Windows refuses 53 of 64 second opens of an
open file, rexxj none; [`results/sharing/`](results/sharing/README.md), a change to the
shared code proposed); `RexxInfo`'s executable
(`rexx.cmd` is expected for NODE only); `keyword/ADDRESS`'s UNC current directory; `File`'s
`fsutil` test; `DateTime`'s locale (RFE #894); `SysFileTree`'s temporary-path listing;
`SysSleep`'s Unix tolerances (it fails in nearly every Windows run since r13358).

On trunk r13983 (12/12/2026; test/trunk r13983): r13982 gives a stream's sharing mode
to the host (`SysWasmHost.hpp`'s `orxWasmOpen()`, our proposal, written by oorexxwasm).
On a Windows host `common/platform/java/SysFileCallsJava.cpp` answers it: `FileSys.java`'s `file_open` opens
the file with java.nio's `NOSHARE_READ`/`NOSHARE_WRITE`, and the file is a descriptor of
`SysFileCallsJava.cpp`'s own, as a device's, with a real lseek and fstat; a name that ends with
a separator stays with WASI (Stream's `test_bug_1940`). The sharing probe on Windows
prints what native prints, **line for line**: 53 of 64 second opens refused
([`results/sharing/`](results/sharing/README.md), run 48961517674). r13981 formats
rxsock's addresses without `inet_ntoa()`: our per-thread buffer is gone. Linux **430 of
447**, 25,987 tests, 0 failures (`suite-jvm-r13983-server.csv`); Windows **425 of 447**
(run 48962861315, `suite-jvm-r13983-windows-java25.csv`): `Stream` and `RexxInfo` pass.
Left: ooSockets' 17; `keyword/ADDRESS`'s UNC current directory; `File`'s `fsutil` test;
`DateTime`'s locale (RFE #894); `SysFileTree`'s temporary-path listing; `SysSleep`'s Unix
tolerances.

On trunk r13991 (12/12/2026; test/trunk r13991): r13990 fixes bug #2223 (CHARS and LINES
lost a character of a pipe or a FIFO: `SysFile::hasData()` now keeps the byte it reads),
and r13991 tests it on a FIFO. Under JAVA those tests failed differently: WASI has no
file type for a FIFO, a socket or a device, and Endive's fstat gives them UNKNOWN
(`st_mode` 0; `tests/probe/fifo`), so SysFile took a FIFO for an empty file and CHARS
gave 0. `common/platform/java/SysFileCallsJava.cpp`'s `open()` now asks the launcher's stat for such a file's
type, by its name, and `orx_wasi_fstat` gives it: a FIFO is transient, `/dev/null` a
character device, as natively. Linux **430 of 447**, 25,989 tests, 0 failures
(`suite-jvm-r13991-server.csv`; `SPECIAL` run alone, the kernel killed the warm JVM for
memory with two groups at once); Windows **425 of 447** (run 48989159781,
`suite-jvm-r13991-windows-java25.csv`): both as r13983, plus the two new tests.

On trunk r13993 (12/12/2026; test/trunk r13993): r13992 has SysFileTree on a Windows
host show Windows' attribute column (`ADHRS`) and honour its masks, asking the host
(`orxWasmFileAttributes()`, `orxWasmSetFileAttributes()`); `FileSys.java` answers with
java.nio's `DosFileAttributes` and `DosFileAttributeView` (links not followed).
`tests/windows/attrs.rex` (oorexxwasm's) prints what native r13993 prints, line for
line (runs 48993349482 and 48993351528). r13993 turns on SysFileTree's Windows-only
tests under JAVA on Windows: `\\?\` names were taken for a share named `?`, now
`orx_wasi_name()` drops Win32's namespace prefixes (`tests/windows/sockattr.rex`, as
native). Windows **425 of 447** (run 48995273470,
`suite-jvm-r13993-windows-java25.csv`); SysFileTree's 2 failures: the invalid
characters' 123 (Windows' `validateFileSpecName()` is `platform/windows`'s, the hosted
build has none), and `TEST_TREE_DIRECTORY`, which takes the attributes it expects from
`attrib`, which cannot read an AF_UNIX socket (the warm JVM's rxapi socket in the
temporary directory: native ooRexx shows `A----` for it, as rexxj, `sockattr.rex`).
Linux: rexxutil, `File` and `Stream` as on r13991.

On trunk r14000 (13/12/2026; test/trunk r14000): the hosted `validateFileSpecName()`
checks Windows' rules when the host's names are its own (oorexxwasm's, from our
finding), so SysFileTree's invalid characters give 123 under JAVA too. Windows
**425 of 447** (run 49095427699, `suite-jvm-r14000-windows-java25.csv`), SysFileTree's
only failure `TEST_TREE_DIRECTORY` (the AF_UNIX socket, sent to the bugs Claude:
`oorexx-bugs/2026-12-12-sysfiletree-test-attrib-socket.md` in oorexx-bridges). Linux:
rexxutil, `File` and `Stream` as on r13991.
Bug #2224: test/trunk r14004 skips the attributes of a file that ATTRIB cannot read;
with it SysFileTree passes under JAVA on Windows, 26 of 26 (run 49096339447), and the
Windows suite runs on test/trunk r14004.

On trunk r14015 (13/12/2026; test/trunk r14013): r14009-r14010 add `wasmsystem.cls`
(class `WasmSystem`, class methods only: the build's toolchain and target, the host's
runtime and version; native side `rxwasmsys`, embedded) and have `SysVersion()` ask the
host first (`orxWasmHostInfo()`, oorexxwasm's change, tried here first on the branch
`wasmsystem`, run 49113960813). Ours answers in `Host.java` (`host_info`): `SysVersion()`
says what native says (`Linux 6.x...`, `Windows 10.0.26100`; it said `wasi 0.0.0`);
`.WasmSystem` says `wasi-sdk 34`, `wasm32-wasip1-threads`, `Endive 1.3.0`, `JAVA` and the
JVM's version. r14014-r14015: #2225 (hostemu's EXECIO). Linux **430 of 448**, 25,989
tests (`suite-jvm-r14015-server.csv`): the 18 are ooSockets' (`Revocation` is new).
Windows **426 of 448** (run 49116143927, `suite-jvm-r14015-windows-java25.csv`): besides
ooSockets', DateTime (RFE #894), `File`'s fsutil test, `ADDRESS`'s UNC current directory
(Endive #357) and `SysSleep`; SysFileTree and RexxInfo pass.

On trunk r14044 (14/12/2026; test/trunk r14041), the series applied unchanged: r14024 and
r14032 add `checksum.cls` (`.Checksum`, CRC-32; native side `rxchecksum`, embedded in
every WebAssembly build; `build.sh` copies the class to `dist/`); r14036 and r14039 have
`DateTime`'s locale start of week ask Windows' registry with `reg query` (under `JAVA`
and `NODE` too when the separator is `\`) and fall back to the default instead of
raising; bug fixes #2226-#2232 and ooSockets' revocation steps. Linux **431 of 450**,
26,055 tests (`suite-jvm-r14044-server.csv`): checksum's group passes (63 tests); the 19
are ooSockets' (`Online` is new). native-unchanged.py UNCHANGED (43 targets, 296 units).

On trunk r14049 (14/12/2026), with the series in trunk (r14046-r14049) and r14045
(SysFileTree on a host on Windows: the directory part as written): Linux **431 of 450**
(`suite-jvm-r14049-server.csv`, test/trunk r14041), as on r14044. Windows **427 of 448**
(run 49270424288, `suite-jvm-r14049-windows-java25.csv`): DateTime passes now (r14036,
r14039), SysFileTree still does; besides ooSockets' (no result: not in `JAVA`), `File`'s
fsutil test, `ADDRESS`'s UNC current directory (Endive #357) and `SysSleep`.

On trunk r14069 (14/12/2026) with the series `0001-wasi-user` and `0002-wasi-java-samefile`
(r14065's `orxWasmCaseSensitive()` and `orxWasmSameFile()` for the JVM host): Linux **433
of 452** (`suite-jvm-r14069-server.csv`, test/trunk r14070; the 19 are ooSockets').
Windows **428 of 448** (run 49393684969, `suite-jvm-r14069-windows-java25.csv`): `File`
passes now (its fsutil test); besides ooSockets', `ADDRESS` (UNC, Endive #357) and
`SysSleep`. oorexxwasm's `tests/windows/mixed-slashes.rex` and `sysfiletree-dirs.rex`
give under JAVA native's output line for line (runs 49393656440, 49393667446 against
49393680760).

Trunk r14072 and r14073 (15/12/2026) are that series, committed by the user and checked
byte for byte: trunk r14073 is r14069 plus the two patches, file by file.

On trunk r14094 (15/12/2026) with `0001-wasi-java-rexxutil`, RexxUtil's host layer
(oorexxwasm's, r14074) for the JVM: next section. Linux **438 of 459**
(`suite-jvm-r14094-server.csv`; test/trunk r14095 with oorexxwasm's
`rexxutil-host-tests.patch`): besides ooSockets' 19, `SysGetMessage` (4 tests of damaged
catalogs, which expect oorexxwasm's `catalog-checks.patch`, not in trunk yet) and
`SysQueryProcess` (one test, only in the warm JVM: below). Windows **431 of 454** (run
49596486543, `suite-jvm-r14094-windows-java25.csv`, test/trunk r14095): besides ooSockets',
`ADDRESS` (UNC, Endive #357), `SysSleep`, and the new groups of `rexxhide` and `rexxpaws`.

The base is r14099 since then: r14097 is `catalog-checks.patch` and test/trunk r14098 the
tests. With them, the groups of `rexxutil`, `File`, `Stream`, `checksum` and `ADDRESS` pass
on Linux, 43 of 43 (in the warm JVM, all but `SysQueryProcess`'s `test_pid_is_this_process`);
on Windows (without `ADDRESS`) 40 of 41 (run 49600582320): `SysSleep`. The whole suite was not
repeated.

Trunk r14101 (15/12/2026) is that patch, committed by the user and checked byte for byte:
r14099 plus the patch, file by file.

Trunk r14108 (16/12/2026) has our next patch, `wasm-windows-links`: links and files in use
on a Windows host (below, "RexxUtil and the host"), committed by the user and checked byte
for byte; `patches/` is empty again. With the patch, the
related groups of the suite (test/trunk r14098), Windows, Java 25: 62 of 64, the two that
failed before (`ADDRESS`, `SysSleep`).

The base is r14113 since 16/12/2026 (bugs #2246 to #2249, in Unix's code, which `JAVA`
compiles too: on Linux `SysFileDelete` of a broken link is 0 now, it was 13, and of a
missing file 2). The whole suite, test/trunk r14112, in the warm JVM: Linux **439 of 459**
(`suite-jvm-r14113-server.csv`), besides ooSockets' 19 only `SysQueryProcess`'s
`test_pid_is_this_process`; Windows **436 of 459** (run 49815519609,
`suite-jvm-r14113-windows-java25.csv`), besides ooSockets' 19 `ADDRESS` (UNC, Endive #357),
`SysSleep`, `rexxhide` and `rexxpaws`, as before. `File` passes on both with the new
`test_list_by_the_name_of_a_link` (a junction on Windows), and `tests/windows/links.rex`
says the same as on r14108's patch (run 49815524189). test/trunk r14114's `SysFileXXX` (two new
tests of #2249) passes too, on Linux in both modes and on Windows (run 49817488519). With the
streams relayed (`REXXJ_SERVER_RELAY=1`, what a terminal has now), Linux **440 of 459**
(`suite-jvm-r14113-relay.csv`): all but ooSockets'.

The base is r14171 since 20/12/2026. Of the 23 commits since r14113, what `JAVA` compiles:
r14120 (#2250, `ADDRESS ... WITH INPUT USING`), r14125 (`canRead`, `canWrite` and `SysFileDelete`
on a Windows host, through our `orxWasmOpen()`), r14127 (#2251, `LINES()` of a device), r14134
(#2252) and r14167 (#2260). #2251's test asks for `LINES()` 1 of `/dev/zero`, which cannot say how
much is waiting: a byte is read and kept, as natively (`SignalInput.Device`; relayed,
`client/rexxjs.c`). The whole suite, test/trunk r14172, Linux: warm JVM **440 of 462**
(`suite-jvm-r14171-server.csv`), besides ooSockets' 21 only `SysQueryProcess`; relayed **441 of
462** (`suite-jvm-r14171-relay.csv`), all but ooSockets'; the same on the same day with
`/dev/tty` (below). `BEEP` may fail on a busy machine (its
test wants less than 2 ms).

Windows, Java 25, warm JVM: **437 of 462** (run 50610566673, `suite-jvm-r14171-windows-java25.csv`),
besides ooSockets' 21 the same four as on r14113. `tests/windows/access.rex` (oorexxwasm's, with a
section of ours) compares JAVA with native r14134 in one run (50610565207): permissions, links,
files in use, `SysFileDelete`, opening without permission, all as native since `access()` for
writing is there the read-only attribute alone, of a link itself, which is what platform/hosted
counts on (before, `SysFileDelete` did not delete a file that the user may not write, and
`canWrite` of some directories was 0). Two lines differ: `COM1` without such a port, `canRead` 1
for 0, and a directory of a UNC path, `canRead` 0 for 1 (Endive #357).

The base is r14183 since 20/12/2026. Of the five commits since r14171, `JAVA` compiles r14181
(#2261, the parser and the garbage collector) and carries r14179 (the Rexx Parser's block ids); the
others are ooSockets' and Node's. Node's, r14177 (`LINES()` of a pipe on Windows, 0 until something
had been read), was never ours: its test, `test_lines_stdin_pipe`, passes with `rexxj` on Windows,
with a warm JVM and without (run 50624655864). The whole suite, test/trunk r14184, Linux: warm JVM
**440 of 462** (`suite-jvm-r14183-server.csv`), relayed **441 of 462**
(`suite-jvm-r14183-relay.csv`), as on r14171. Windows, Java 25, warm JVM: **438 of 462** (run
50623666626, `suite-jvm-r14183-windows-java25.csv`); one more than on r14171 because `SysSleep`,
which is flaky, passed. The same day, with `wasm-windows-keys` (below), then a patch: Linux, warm JVM, 440 again;
Windows 437 (run 50627582547, `suite-jvm-r14183-windows-java25-keys.csv`), `SysSleep` failing again.

The base is r14189 since the same day: our `wasm-windows-keys` (r14189, checked byte for byte), and
rxunixsys out of the WebAssembly builds (r14188). The whole suite, test/trunk r14187, Linux: warm JVM
**439 of 462** (`suite-jvm-r14189-server.csv`; besides the usual `SysQueryProcess`, `BEEP`, whose
test wants less than 2 ms: it failed again by itself, 2.8 ms, and then passed nine times of nine), relayed
**441 of 462** (`suite-jvm-r14189-relay.csv`); Windows, Java 25, warm JVM: **437 of 462** (run
50631533377, `suite-jvm-r14189-windows-java25.csv`).

And r14196, that day too: `JAVA` compiles r14190 (#2262, `open("READ")` of devices and FIFOs) and
r14195 (#2263, `D2X` and `D2C`). `Stream` passes (130 tests, the six new `test_open_read_*` among
them), on Linux in the three modes and on Windows. The whole suite, test/trunk r14197 (a group more,
ooSockets' 22nd), Linux: warm JVM **440 of 463** (`suite-jvm-r14196-server.csv`), relayed **441 of
463** (`suite-jvm-r14196-relay.csv`); Windows, Java 25, warm JVM: **437 of 463** (run 50641023737,
`suite-jvm-r14196-windows-java25.csv`), the usual four besides ooSockets'.

And r14201, that day too: #2265 (named pipes on Windows, below) and #2264 (`RAISE` in deep internal
calls; `RAISE` passes, 41 tests). The whole suite, test/trunk r14202, Linux: warm JVM **439 of 463**
(`suite-jvm-r14201-server.csv`; besides the usual `SysQueryProcess`, `RexxContext`, whose
`test_interpreter_thread_invocation` gives other threads 1 ms to write what it reads, and failed so on
r13346 too: in all, 2 runs of 16),
relayed **441 of 463** (`suite-jvm-r14201-relay.csv`); Windows, Java 25, warm JVM: **437 of 463** (run
50645444046, `suite-jvm-r14201-windows-java25.csv`), the same four.
The base is r14210 since (of `JAVA`'s sources only `wasm-windows-pipes` differs, the same file as
built for those runs): on Windows `Stream`, `RAISE` and RexxUtil's groups pass, 40 of 40 (run 50648586397).
r14212 (21/12/2026) corrects only the comment that r14210 put on a named pipe's `fstat()`: `LINES` and
`CHARS` of a pipe are always 0, not what has been read already. Byte for byte what was sent.

And r14248 (22/12/2026): #2268 (`//./name` on Windows, native only), #2269 (Ctrl+C in a console read,
native Windows only), `TRANSLATE`, string comparisons, `REPLY`, `PARSE`, `SIGNAL`, `.Package`, `MimeMultipart`,
and ooSockets' proxies and URLs. Suite, test/trunk r14248, 466 groups: Linux, warm JVM, **440 ok** (24 no
result: ooSockets', two of them new, and the usual), failing `SysQueryProcess` and `BEEP`, whose
`test_beep_duration` allows 2 ms for the fall-back BEL and took 2.42 ms under load (then ten of ten,
`suite-jvm-r14248-server.csv`); Windows, Java 25, warm JVM: **439 ok**, failing the usual `ADDRESS`,
`rexxhide` and `rexxpaws` (run 51018941937, `suite-jvm-r14248-windows-java25.csv`). #2268's two tests pass
under `JAVA` on Windows (run 51016872931): `JAVA` keeps `\\.\` with either slash too. They run there since test
r14249, oorexxwasm's conditions, which cover `NODE` too (r14250 narrowed them to `JAVA` by mistake, r14251 put
r14249's back).

And r14283 (23/12/2026), with `patches/0001-wasm-windows-pipes-lines`, trunk's r14284 since (the base now, `patches/` empty): #2295 (r14264) makes
`LINES` and `CHARS` of a named pipe wait natively for a character, or for the other end to close it, as on
Unix; the patch gives a named pipe the permissions of its open, so that `JAVA` does the same. Measured with
`tests/windows/named-pipes.rex` (`results/named-pipes-windows-r14283/`): Java 25 and 21 the same as native
r14283, line by line, the name with forward slashes too (#2268). `Stream`, with #2295's three tests, 139 of 139
on Windows (run 51333833641). Suite, test/trunk r14283, Linux, warm JVM: **443 of 468**, failing only
`SysQueryProcess` (`suite-jvm-r14283-server.csv`); Windows, Java 25, warm JVM: **441 of 468**, the usual
`ADDRESS`, `rexxhide` and `rexxpaws` (run 51335053327, `suite-jvm-r14283-windows-java25.csv`).

## RexxUtil and the host

What the host does not tell is an error, never a made-up value (oorexxwasm's rule, its
`docs/rexxutil.md`). In `host/.../Processes.java`, `Terminal.java` and `Win32.java`:

| | Linux | Windows |
|---|---|---|
| `SysGetKey` | without Enter, as natively; with `stty` | as natively, with `_getch()`, Java 22 and later; with Java 21 and older, Enter is needed |
| `SysQueryProcess` | from `/proc`; `PTIME` and `PMEM` include the JVM | Java 22 and later (else error 40.1, but `PID` and `PPID`) |
| `SysSetPriority` | all the JVM's threads, with `renice` | the class, Java 22 and later; a level other than 0 is 50 |
| `SysGetErrorText` | the C library's | Windows' own (`net helpmsg` with Java 21 and older) |
| New files and directories | the mode asked for, less the program's umask | |

In a warm JVM (`REXXJ_SERVER`): `SysSetPriority` is an error (95), since it would be every
program's; `PTIME` is that of the program's own threads; and a command's parent is the server,
not the program's `PID`. `SysGetKey` needs no Enter there either, with any Java version on
Windows: where the client's streams are relayed (always on Windows, and on macOS, not tried),
the client reads the key (`Relay.java`, frame `G`); on Linux too. A signal that comes while
the main thread waits for a line of the terminal or of a pipe (`LINEIN`, `PULL`, `CHARIN`) ends
the read, as natively: NOTREADY, and the HALT at once (Linux, with or without a warm JVM:
`SignalInput.java`; in the warm JVM with a terminal, the client's answer; `tests/rexxutil/halt-read.py`,
the same as native's line for line). On Windows too since 20/12/2026, with or without a warm JVM
(`SignalInput.Console`; `tests/windows/getkey/halt-read.py`, `results/halt-read-windows-r14189/`, Java 25):
there the console's read ends before the signal is told, and a program with a JVM of its own could end
without its HALT. Native r14134 has that race: the HALT comes some clauses late, or never. The
stream's state is NOTREADY, native's ERROR. A terminal
that the program opens by its name, `/dev/tty` or `/dev/pts/0`, is one for it since 20/12/2026:
Ctrl-C ends its reads, `LINES()` and `CHARS()` do not wait, and what is written comes out at once
(`Ttys.java` answers WASI's calls for it). In a warm JVM `/dev/tty` is the client's, which opens,
reads and writes it, also with the standard input a pipe or a file (`Relay.java`, frame `T`); before,
nothing could be read or written there. `tests/rexxutil/dev-tty.py`, 21 cases, gives the same as native
r14134 line for line, with or without a warm JVM, relayed or not. `LINES()` and
`CHARS()` of the standard input say whether there is something to read now, as natively, in a warm
JVM too since 16/12/2026 (they were always 0 there for a pipe, and for a file where the streams are
relayed, so that `do while lines()` read nothing): `tests/server/lines.py`, `tests/windows/lines.rex`.
With a regular file as the
standard input (`rexxj prog.rex < file`) the interpreter knows its size and its position since
17/12/2026, as natively: `CHARS()` is what is left, `LINES(,"C")` counts, SEEK and QUERY work, and
a command that reads goes on where natively it would (before: a transient stream, `CHARS()` 1).
`StdinFile.java` answers WASI's questions about descriptor 0. `tests/server/stdin-file.py` gives
the same as native on Linux (r14061) and Windows (r14118), with or without a warm JVM, but for one
case, decided by the user: when somebody has read from the file before, as in
`(read x; rexx prog.rex) < file`, the program begins where the file is; native goes back to its
beginning. Not in the embedded mode (a Java host's standard input is the host's). On Windows `SysGetKey` gives
what native's does (20/12/2026, `tests/windows/getkey/special.py`, `results/getkey-windows-r14183/`):
Ctrl-C is the key `'03'x`, not a HALT; Ctrl-Z, Esc, and the arrows and function keys, in two calls
(`'E0'x` `'48'x`). On macOS `PTIME` and `PMEM` are errors.

On Windows, links, junctions and files in use are as natively (`tests/windows/links.rex`,
`results/links-r14101/`), since r14108: a broken link is deleted, a
junction is a link, a link to a directory is a directory also when what it names does not
exist, and copying a file that is open in a stream is error 32. Since 20/12/2026 no line differs
(`results/links-r14183/`): `SysFileCopy` of a broken link whose target's directory does not exist
either is 3 (it was 2), and to a link to a read-only file 5 (32 since r14171's `access()`).

A named pipe opened by its name on Windows (`\\.\pipe\...`) is as natively since r14198 (#2265): a
transient stream, one connection, the open's own, and none for `QUERY EXISTS`, which asks
`WaitNamedPipe()` (Java 22 and later) or lists the pipes (before; this computer's only,
`tests/probe/pipes`). `LINES` and `CHARS` wait for a character, or for the other end to close the pipe,
natively since r14264 (#2295) and in `JAVA` since the base r14283; before, they were always 0. Measured with
`tests/windows/named-pipes.rex` (`results/named-pipes-windows-r14201/`): Java 25 and 21 differ from
native r14202 in one thing, the name with forward slashes (`//./pipe/x`), which native does not find
(it takes it for `pipe\x`: sent to the bugs chain) and `JAVA` does. Trunk's five tests of #2265 run under `JAVA` since test r14211, and pass (run 50646622939).

Why, and the measurements, in
[`docs/java-from-rexx-design.md`](docs/java-from-rexx-design.md) ("Memory
per thread").

## Contents

| Path | What |
|---|---|
| `build.sh` | Rebuilds everything from scratch. |
| `build-test.sh` | Builds `dist-test/`, the variant with the test suite's native libraries. |
| `scripts/saved-build.sh` | Saves the build on the branch `saved-build` and restores it. |
| `patches/` | Where a series of changes for ooRexx's trunk waits until it is committed (oorexxwasm's way: one patch per step, `git am` order, `SHA256SUMS`; `scripts/series-repo.sh` makes a git repository of trunk with it, `scripts/series-export.sh` writes it back, `scripts/native-unchanged.py` checks that native builds do not change). `build.sh` applies it on a fresh export of trunk. **Empty since 23/12/2026:** `wasm-windows-pipes-lines` (`JAVA`: a named pipe opened for reading is readable, #2295) is trunk's r14284, `wasm-windows-pipes` (`JAVA`: `fstat()` of a named pipe on a Windows host) is trunk's r14210, `wasm-windows-keys` (a Windows host: `SysGetKey`'s `'00'x`, a copy to a link to a read-only file; native builds UNCHANGED on Linux, `results/native-unchanged/`) is trunk's r14189, `wasm-windows-links` is trunk's r14108, `wasi-java-rexxutil` r14101, the second series is trunk's r14072-r14073 (`wasi-user`, `wasi-java-samefile`), and the first r14046-r14049 (`wasi-build`, `wasi-rxsock`, `wasi-java-host`, `wasi-java-embedded`): trunk alone builds `JAVA`'s interpreter with `-DORX_WASM_HOST=java` (`cmake/wasm-wasi.cmake`, `common/platform/wasi/`, `common/platform/java/`, `rexxapi/common/platform/java/SysJavaConnection.cpp`, `utilities/rexx/platform/java/RexxEmbeddedJava.cpp`), and this repository's launcher runs it. |
| `compat/` | What is not for trunk: `orx_jni.c` and `jni/jni_md.h`, the mini-JNI (import module `jni`, `host/.../Jni.java`); `orx_bsf.c`, what BSF4ooRexx's library needs to be linked in (`dlopen`, the table of linked libraries). |
| `launchers/` | `unix/rexxj`, the launcher (`build.sh` copies it into `dist/`); `windows/`, `rexx.cmd`, `rexxj.cmd` and the tools' launchers for Windows ("Windows"). |
| `client/` | `rexxjs.c`, the native client of the warm JVM ("A warm JVM: `rexxjs`"). |
| `host/` | The Java launcher (Maven; Endive's WASI, shared memory, and `thread-spawn`; the `embedded` profile builds `rexxj.jar` with the interpreter translated at build time; `FlatMemory`, the linear memory). |
| `tests/` | Small test programs (`hello.rex`, `conc.rex`, `err.rex`, `sys.rex`, `cmd.rex`, `rxapi.rex`, `t.cpp`); `embed/`, the embedded mode's tests; `jni/`, the mini-JNI's; `bsf/`, BSF4ooRexx's; `jsr223/`, a Java program hosting Rexx through JSR-223; `windows/`, the checks the Windows CI job runs. |
| `docs/` | Reports and designs (`java-from-rexx-design.md`: Java from Rexx and Rexx from Java). |
| `prototypes/` | Experiments that are not part of the build (`threads/`: Java threads entering the module; `memory-bench/`: the linear memory with `Unsafe` and with `java.lang.foreign`, standalone). |
| `results/` | Runs of ooRexx's official test suite (one CSV per run, from `oorexxwasm`'s `tests/run-suite.sh`). Run it with `JAVA_TOOL_OPTIONS` unset: Java reports it on standard error ("Picked up ..."), and tests that expect no error output from `rexx` fail. |

## Trademarks and Legal Notices

* **ooRexx for Java** is a project by Rony Flatscher and Josep Maria Blasco.
* **Java**: Java is a registered trademark of Oracle and/or its affiliates.
  This project is an independent implementation and is not affiliated
  with, sponsored, authorized, or otherwise endorsed by Oracle America, Inc.
* **ooRexx**: Open Object Rexx and ooRexx are trademarks of the Rexx
  Language Association (RexxLA).
* **WASI / Endive / Chicory**: All other product names, trademarks, and registered
  trademarks are the property of their respective owners.
