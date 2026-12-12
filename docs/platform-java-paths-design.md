# The JAVA platform, step 2: names of files (design, 7/12/2026)

> **8 December 2026: superseded in its means, not in its aim.** oorexxwasm's
> patch 0001 (r13877, on its way to ooRexx's SVN) has the same thing as
> shared code: `platform/unix` asks `platform/hosted` where hosts differ, and
> a host answers with objects (`HostFileNames`, `HostShell`, `HostApiDaemon`).
> What a Windows host answers is there too (`windowsHostFileNames()`,
> `windowsHostShell()`), measured with the suite under Node on Windows. The
> user decided that JAVA uses it: on a JVM on Windows we give those objects,
> instead of rules of our own in Java. `rexxjvm.Names` and JAVA's own
> `SysFileSystem.cpp` (7 December, `ea677a2`) are removed, and on 12 December
> `SysJavaHost.hpp` and `rexxjvm.Platform` (unused since 8 December). The aim below
> (paths as native ooRexx's on each system) and the baseline
> (`tests/probe/names.rex`, `results/names/`) stand.
>
> Done the same day (`compat/orx_wasi_hosted.cpp`, `compat/orx_wasi_fs.c`): the
> probe on Windows differs from native in 85 of 586 lines, from 376; what is left
> is listed in `results/names/README.md` and is 0001's to decide, or the end of
> line (CR LF), which is still to do.

**Status: agreed by the user (7/12/2026): the thin C++ with the JVM
deciding, and CRLF on a Windows host. Done so far (order 1, in part):
`SysJavaHost.hpp` and `rexxjvm.Platform` (the host's facts), JAVA's own
`SysFileSystem.cpp` asking them for the two separators and the end of
line, and `.File~separator`/`~pathSeparator` as methods. Every answer is
still Unix's, so nothing changes yet (the suite on Linux: the same
groups, tests and failures). Not done: `.endOfLine` (kept in the image)
and the end of line that streams write (`SysFile`'s `putLine`): they go
together, with CRLF, when `SysFile` is taken. The baseline is taken
(`tests/probe/names.rex`, `results/names/`): on Linux rexxj and native
ooRexx answer the same, line for line; on Windows 376 of 586 lines
differ. The rules of names are asked of the host (`rexxjvm.Names`, the
host functions `names_*`): the full name of a file (`qualify`), `~`, the
searches for a program and along a path, case, hidden files, the roots and
the temporary directory. They are native ooRexx's on Unix to the letter
(ports of `platform/unix`'s code, not `Path`'s rules), on Windows too for
now: the probe and the suite on Linux are line for line and group for
group as before, and the suite takes the same time. Left as they are: the
operations on files (exists, delete, copy, move, dates), which are unix's
code over WASI and `compat/` and need only the name turned into WASI's at
their door when names become Windows'; and the functions that only cut a
name (`hasExtension`, `extractFile`...), to be decided with Windows' names
in view.** It follows
`docs/platform-java-inventory.md` (step 1 is done: the build goes through
`platform/java`). The aim (the user, 7/12/2026): on a Windows host, paths
indistinguishable from native ooRexx's on Windows, as far as possible; on
Linux, as today.

## What was read (main/trunk r13843)

- **The interpreter asks the platform about names through one class**,
  `SysFileSystem` (`interpreter/platform/*/SysFileSystem.hpp`): about 50
  static functions, nearly the same list in `unix` and in `windows`
  (qualify a name, search a path, split a name, exists, is a directory,
  dates, delete, copy, move, roots, case, separators, the current and the
  temporary directory). That is the whole surface of this step.
- **Four facts of the platform are frozen at build time**, two of them in
  the image, which is made on the build machine (Linux) and is the same
  for every host:

  | Fact | Where it is fixed | Seen by a program as |
  |---|---|---|
  | the directory separator | `SysFileSystem::PathDelimiter` (a constant); `::constant separator` in `StreamClasses.orx` (the image) | `.File~separator` |
  | the path separator | `::constant pathSeparator` in `StreamClasses.orx` (the image) | `.File~pathSeparator`, `.RexxInfo~pathSeparator` |
  | the end of line | `SysFileSystem::EOL_Marker`; `.endOfLine`, put in the environment when the image is made | `.endOfLine`, what `LINEOUT` writes |
  | the initial environment | `SYSINITIALADDRESS`, a global name (the image) | `address()` |

  oorexxwasm met the two separators for Node on Windows (its patch 0009:
  the constants became methods).
- The macros `delimiter` and `line_end` of `PlatformDefinitions.h` hardly
  matter outside the platform: `delimiter` is not used; `line_end` is used
  31 times, 30 of them in diagnostic `printf`s (memory statistics), which
  can keep `"\n"`, and once in `ArrayClass.cpp` (the default separator of
  an array turned into a string).

## 1. How the platform asks Java

**Proposed: the C++ of `platform/java` is thin and has one behaviour; the
JVM decides.** `java.nio.file.Path` is Windows' on Windows and Unix's on
Linux: roots, drives, UNC names, absolute and relative, normalising, case.
So `SysFileSystem`'s functions become calls to the host, and the Java side
answers with `Path`, `Files` and the system properties, written once.

The other way, the platform's C++ carrying Windows' and Unix's logic and
choosing at run time (what oorexxwasm's 0009 does inside `unix`), is the
same logic twice in our hands, and none of it is the JVM's.

- **The interface**: one import module for the platform (`rexxjvm.fs`,
  say), a function for each `SysFileSystem` operation that touches the
  system or depends on its rules. Names go as UTF-8 text in the host's own
  form (`D:\a\x` on Windows); results come back the same way.
- **What stays in C++**: nothing that knows a rule of either system. The
  pure text functions (`hasExtension`, `hasDirectory`, `extractFile`...)
  can be C++ over two facts asked once (the separators a name may use;
  whether names have drives), if calling Java for them shows in the
  measurements; otherwise they call Java too.
- **Where Java and native ooRexx disagree, native ooRexx wins**, and the
  Java side is corrected: `Path` is the starting point, not the
  definition. Expected places: `C:file`, trailing dots and spaces, device
  names (`NUL`, `CON`), `\\?\` names, `~`.
- **Opening a file** stays with WASI (descriptors are the runtime's): the
  platform turns the host's name into the name WASI knows (`/d/a/x`, the
  preopened drives of today) in that one place, inside the platform. No
  program sees that form any more.
- **The current directory**: the JVM cannot change its own. As today, the
  platform keeps it (the host function behind `chdir`); Windows' current
  directory for each drive is not kept (to be seen whether anything asks).

## 2. The four facts, at run time

- `PathDelimiter`, `EOL_Marker`: variables of `platform/java`'s
  `SysFileSystem`, set from the host before anything uses them.
- `.File~separator`, `.File~pathSeparator`: methods, not constants
  (two lines of `StreamClasses.orx`, as oorexxwasm's 0009). This is a
  change outside the platform; it changes nothing natively, and would be
  right in trunk.
- `.endOfLine`: set when the interpreter starts, not when the image is
  made (`Setup.cpp`, outside the platform too).
- `address()`: with the commands (`SystemCommands`), the step after this
  one. Until then a Windows host still says `sh`.

**To decide (the user): the end of line on a Windows host.** Native
ooRexx on Windows writes CRLF and `.endOfLine` is CRLF. That is not a
path, so it is outside what was said today; but files written by `LINEOUT`
are read by Windows' programs, and "what would native do" is CRLF. We
would do it in this step, since it is one of the four facts.

## 3. How it is tested

- **Against native, on the same machine.** A probe of names (qualify,
  `FILESPEC`, `.File`'s methods, `SysFileTree`, search, roots, case, the
  temporary directory, relative and odd names) run with `rexxj`
  (`windows-probe.yml`) and with native ooRexx (`windows-native.yml`,
  `program`) on `windows-latest`; and both on Linux. The two outputs
  should be the same but for the lines that say who runs. Each difference
  is a bug or a line in a list of known differences, with its reason.
- **The suite**, Linux and Windows, at each sub-step, as now. On Windows
  the count will move: tests that expect Unix names (the suite takes
  `JAVA` for neither system) will start to fail, others to pass; each
  change read, not counted.
- **The suite's Windows-only groups for names** (`restrictOS("WINDOWS")`:
  `FILESPEC`, `SysFileTree`, `File`'s Windows tests) run by hand with the
  restriction lifted, as a measure, not as a result to publish.
- rexxcps and the suite's time before and after: every name operation
  becomes a call to the host.

## 4. Order

1. The interface and the four facts, **behaviour unchanged**: on Linux
   the suite and the probe exactly as before; on Windows still `/d/x`.
   This takes `SysFileSystem` (and the sources that include its header).
2. **Windows' names on a Windows host**: arguments, the current
   directory, `PATH`, the environment as they are; `WinPath`'s
   translation at the borders and the guess in a command's text removed.
   The probe against native; the suite on Windows.
3. What step 2 leaves in `compat/` for names (`orx_wasi_fs.c`'s
   redirected calls) folded into the platform.

Then commands (`SystemCommands`: `CMD`, the environments), then RexxUtil.

## Not known yet

- How much `Path` and native ooRexx on Windows differ: the probe says.
- The cost of the host calls.
- Whether `SysFile.cpp` (the streams) has to be taken in this step
  because of the header trap (a `unix` source finds `unix`'s header
  first) or can wait.
- Names in the shared API server and the warm JVM (`rexxjs`), which pass
  paths between processes.
