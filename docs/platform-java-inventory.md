# `JAVA` as a platform of ooRexx: inventory (7/12/2026)

**Status, 13/12/2026: superseded.** Step 1 (7/12/2026) made the build use
`platform/java`, a mirror of `platform/unix` (`scripts/platform-java.sh`);
from r13877 on (8/12/2026) unix's code asks `platform/hosted` where hosts
differ, the mirror never took a file, and on 13/12/2026 it was dropped:
`JAVA` builds on `platform/unix` as Node does, with its own files in
`platform/java/` by path. The way to ooRexx's trunk is now oorexxwasm's (a
series of patches, native builds unchanged); the user's direction below
stands, the shape (a full platform directory) does not. Kept as the
record of what a full platform would have taken. The user's direction
(7/12/2026): ooRexx on a JVM on Windows should be, for paths and as far as
possible, indistinguishable from native ooRexx on Windows (least
astonishment); and `JAVA` should be **a platform of ooRexx's, as `unix`
and `windows` are**, one for each host (`java`; oorexxwasm's hosts would
have theirs), so that it can implement what it needs. Today we are the
`unix` platform compiled for WASI, with conditionals (oorexxwasm's patch
0001, ours on top) and a layer that imitates POSIX (`compat/`).

Base: main/trunk r13843, oorexxwasm `1d12557`, oorexxjava `b55970b`.
Classified by each file's role and by what the two patches change in it,
not by reading every line: sizes are exact, the classes are a first
judgement to be checked when a file is taken.

## How the tree chooses a platform

`CMakeLists.txt` sets one variable, `ORX_PLATFORM_DIR` (`platform/windows`
or `platform/unix`, lines 215-218), and every platform directory comes
from it (`common/`, `interpreter/`, `rexxapi/client|common|server/`,
`api/`, `utilities/*/`). A third value, `platform/java`, is one branch
there. Today 3 lines name `platform/unix` directly and 6
`platform/windows`.

The `unix` platform is 56 files, 17,169 lines. The two patches touch 17
of them: 0001 changes 941 lines (three of the files are new), ours 123.

## What a platform decides at compile time, and `JAVA` must decide at run time

One module runs on Linux and on Windows, so these cannot be constants of
the build:

| Today (`interpreter/platform/unix/PlatformDefinitions.h`) | Windows' value | Used outside the platform directories |
|---|---|---|
| `delimiter` `'/'` | `'\\'` | to be counted |
| `line_end` `"\n"`, `line_end_size` 1 | `"\r\n"`, 2 | 31 lines |
| `SYSINITIALADDRESS` `"sh"` | `"CMD"` | through the platform's code |
| `SYSSHELLPATH` | none | the platform's code |

In `platform/java` they would be expressions that ask the host once
(`PlatformDefinitions.h` is the platform's own file). To check: uses that
need a constant (an array size, a literal joined to another).

## The files

**A. As `unix`'s, to be used and not copied** (threads, memory, the
interpreter's plumbing; nothing of the host's system in them). About
4,300 lines.

| File | Lines |
|---|---:|
| `common/.../SysSemaphore.cpp/.hpp` | 506 |
| `common/.../SysThread.cpp/.hpp` (0001: 72 lines, stack sizes) | 385 |
| `interpreter/.../MemorySupport.cpp` | 103 |
| `interpreter/.../SysActivity.cpp/.hpp` (ours: 9) | 334 |
| `interpreter/.../SysInterpreterInstance.cpp/.hpp` | 240 |
| `interpreter/.../SystemInitialization.cpp`, `RexxMain.cpp` | 171 |
| `interpreter/.../APIDefinitions.h`, `SysNativeFunctions.h`, `SysNativeMethods.h` | 203 |
| `interpreter/.../ExternalFunctions.cpp` | 363 |
| `api/platform/unix/*.h` | 186 |
| `rexxapi/.../SysLegacyAPI.cpp`, `SysAPIManager.cpp/.hpp`, `SysCSStream.cpp/.hpp`, `APIService.cpp` | 1,081 |
| `utilities/rexxc`, `rxqueue`, `rxsubcom` | 705 |

**B. The host's system: these ask Java** (the JVM does each system's
work: `java.nio.file`, `ProcessBuilder`, the system properties). About
9,000 lines today.

| File | Lines | What changes |
|---|---:|---|
| `interpreter/.../SysFileSystem.cpp/.hpp` | 2,273 | Names: qualify, search, roots, case, temporary files, attributes, dates. **Two behaviours**, Windows' and Unix's, decided by Java's `Path`. The largest piece. |
| `common/.../SysFile.cpp/.hpp` | 1,518 | Streams over descriptors. The I/O stays; opening a name, the end of line, the terminal and standard streams change. |
| `interpreter/.../SystemCommands.cpp` | 1,235 | The command environments and the initial one (`CMD`, `sh`), commands as they are, redirection. 0001 changes 118 lines here already. |
| `interpreter/.../SysRexxUtil.cpp`, `SysRexxUtilFunctions.h` | 1,837 | The platform's own RexxUtil table: what a JVM really gives, Windows-only functions on a Windows host. |
| `common/.../SysProcess.cpp/.hpp` | 800 | Process ids, the executable's path, the home directory. 0001 changes 282 lines. |
| `interpreter/.../TimeSupport.cpp` | 248 | Local time from the JVM (today: a shim for `localtime_r` in `compat/`). |
| `interpreter/.../UseridFunction.cpp`, `ValueFunction.cpp`, `MiscSystem.cpp` | 248 | `userid()` (today `wasi`), the environment, the platform's name. |
| `interpreter/.../SystemInterpreter.cpp/.hpp` | 348 | Signals and `HALT` from the host. |
| `interpreter/.../PlatformDefinitions.h` | 133 | The table above. |
| `common/.../SysLibrary.cpp/.hpp` | 312 | Native libraries: the embedded table (0001), BSF4ooRexx. |

**C. Already ours or oorexxwasm's in substance** (they would move, not
change): `SysWasmHost.hpp`, `SysLoopbackConnection.*` (0001, new files),
`SysLocalAPIManager.*` and our `SysHostConnection.cpp` (the shared API
server), `utilities/rexx/platform/unix/rexx.cpp` (the tools in one
module). About 900 lines.

**D. Out**: `rxunixsys` (1,907 lines; decided 06/11/2026), `hostemu`'s
platform file to be looked at (865).

## What it would take away

- The conditionals in the `unix` platform (ours and, for `JAVA`, 0001's):
  trunk's `unix` code is left as it is.
- Most of `compat/` (2,420 lines of C and headers): the invented users
  and groups (`pwd.h`, `grp.h`), `termios.h`, `spawn.h`, the time zone
  shim, the redirected `stat`/`chdir`/`rename`, which exist to make the
  `unix` code believe it is on a POSIX system. Sockets, JNI and BSF stay.
- On the Java side, `WinPath`'s translation at every border and the
  guess in a command's text.

## What it costs, and what is not known

- Group B is where the work is, and `SysFileSystem` first. How much of it
  is new code and how much is `unix`'s with the calls changed: not
  measured.
- Whatever is copied from `unix` stops getting trunk's fixes: group A
  must be compiled from `platform/unix` (CMake can name those files),
  not copied.
- Every file operation becomes a call to the host. `stat`, `access`,
  `chmod`, `rename`, `chdir` already are; the cost of the rest is to be
  measured (rexxcps, the suite's time).
- oorexxwasm's 0001 is written as changes to `platform/unix`. With a
  platform for each host, what the hosts share (the embedded libraries,
  the loopback connection, the stack sizes) needs a place that is not
  `platform/unix`: to be agreed with oorexxwasm.
- The order that keeps everything running: `platform/java` first as a
  directory that builds exactly today's interpreter (group A named from
  `unix`, the rest copied as it is), the suite unchanged; then one file
  of group B at a time, each with the suite on Linux and on Windows.
