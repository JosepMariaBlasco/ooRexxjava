# The names probe: baseline (7/12/2026)

`tests/probe/names.rex` (592 lines of output) run with rexxj and with native
ooRexx on the same machine, before the JAVA platform changes anything about
names (`docs/platform-java-paths-design.md`). The lines that begin `who:`
say who runs and always differ.

| Machine | rexxj | native | Other lines that differ |
|---|---|---|---|
| Linux (this container) | `linux-java-r13856.out` | `linux-native-r13857.out` (SourceForge's `.deb`) | **0** |
| Windows (`windows-latest`) | `windows-java-r13856.out` (windows-probe.yml, run 47852889693, Java 25) | `windows-native-r13856.out` (windows-native.yml `program`, built from SVN, run 47852896056) | **376 of 586** |

On Windows, by section (lines that differ, of the section's):

| Section | Differ | Of |
|---|---:|---:|
| facts (separators, end of line, case, roots, `address()`) | 12 | 13 |
| names: `qualify`, `FILESPEC`, `.File` | 248 | 359 |
| files (exists, is a file, size) | 18 | 60 |
| `SysFileTree`, `.File~list` | 50 | 67 |
| search | 11 | 13 |
| `directory()` | 23 | 24 |
| making, copying, moving, deleting | 9 | 24 |
| writing with a name | 4 | 5 |
| what is left | 1 | 1 |

To compare two outputs: `diff <(grep -v '^who:' a.out) <(grep -v '^who:' b.out)`.

## With Windows' names (8/12/2026)

On r13877 with oorexxwasm's 0001, the interpreter given `windowsHostFileNames()` and
`windowsHostShell()` on a Windows host (`windows-java-r13877-windows-names.out`,
windows-probe.yml run 48104986935, against the same native output): **85 of 586**
lines differ.

| Section | Differ | Of |
|---|---:|---:|
| facts | 3 | 13 |
| names: `qualify`, `FILESPEC`, `.File` | 49 | 359 |
| files | 18 | 60 |
| `SysFileTree`, `.File~list` | 2 | 67 |
| search | 2 | 13 |
| `directory()` | 1 | 24 |
| making, copying, moving, deleting | 6 | 24 |
| writing with a name | 4 | 5 |

By cause: the end of line, LF for CR LF (2 facts, the 18 of files, the 4 of writing);
`~` expanded where native Windows leaves it (12 names, 1 fact, 1 `directory()`); names
Windows' functions treat specially (37 lines: a final period or space, `C:` alone, a
share's root, `NUL`, `CON`, `COM1`, `\\?\`, `\\abs\\x`); the case of an existing
file's name, as given and not as stored (2 of search, and in files); `*.*` not matching
a name without a period (2); `.hidden` hidden by its name (in files); errno for
Windows' return codes (6).

## On r13881 (9/12/2026)

ooRexx's trunk r13881 has the generic layer that oorexxwasm's 0001 carried; built from it
with nothing of oorexxwasm's: Linux as native line for line; Windows
(`windows-java-r13881.out`, windows-probe.yml run 48266079980) the same as
`windows-java-r13877-windows-names.out`, line for line.

## With CR LF (9/12/2026)

On a Windows host the end of line is CR LF (`orxWasmLineEnd()`, crlf branch):
`windows-java-r13881-crlf.out` (windows-probe.yml run 48272673869) differs from native in
**64 of 586** lines, from 85: every line of the end of line is as native (the 2 facts, the
4 of writing, and the sizes in files); what remains is the rest of the list above.

## On r13890 (9/12/2026)

The end of line is trunk's since r13889 (our proposal); `windows-java-r13890.out`
(run 48311564115) is the same as `windows-java-r13881-crlf.out` line for line.

## On r13933 (10/12/2026)

r13933 canonicalizes a Windows host's names as natively in four more cases: the
16 lines of `\\server\share`, `\\.\NUL`, `C:` (the current drive) and `//abs//x` are
native's line for line. `windows-java-r13933.out` (run 48562283463) differs from
native in **48 of 586** lines, from 64: `~`, names that end in a dot or a space,
`\\?\C:\x`'s `filespec`, the device names (`NUL`, `CON`, `COM1`), and a few lines of
files, `SysFileTree`, search, `directory()` and moving/deleting.

## On r13954 and r13957 (11/12/2026)

r13942 (a period or a space at the end of a name), r13948 (device names), r13952 (`~`
is a name, as natively) and r13956 (FILESPEC's drive up to the first colon) are
oorexxwasm's, shared code. Native ooRexx on Windows prints what r13856 printed, line
for line, on r13954 and on r13957 (windows-native.yml runs 48758314847 and
48760519527, `program`), so `windows-native-r13856.out` is still the reference.
`windows-java-r13954.out` (windows-probe.yml run 48758270096) differs from it in **14
of 586** lines, from 48; `windows-java-r13957.out` (run 48760480037) in **13**. None
of them is our host's: they are decided by the platform's code that every hosted build
runs (`platform/unix`'s `SysRexxUtil.cpp` and `SysFileSystem.cpp`, which
`platform/java` copies, and `WindowsFileNames`), which Node on Windows runs too (not
measured here):

| What | Lines | Where |
|---|---:|---|
| the case of an existing name (`stream`, `SysSearchPath`, `searchPath` give it as asked, native as on disk) | 4 | `WindowsFileNames::canonicalize()` does not look at the disk |
| `.File~isHidden` of `.hidden` (native: not hidden; ours: a name starting with a period) | 1 | `SysFileSystem::isHidden()` |
| `SysFileTree('*.*', 'DO'/'BO')` misses the directory `dir` (Windows' `*.*` matches a name without a period) | 2 | `SysFileTree` (`RexxUtilCommon.cpp`, the platform's `TreeFinder`) |
| return codes of `SysMkDir`, `SysFileCopy`, `SysFileDelete`, `SysRmDir` (errno; native: Windows' error codes, 183, 5, 145...) | 6 | `SysRexxUtil.cpp` |

(r13954's fourteenth line was `filespec` of `\\?\C:\x`, native's since r13956.)

oorexxwasm's four Windows probes (`tests/probe/hosts/`, verbatim) on r13957, under
rexxj (`<name>-windows-java-r13957.out`, runs 48760489416, 48760497903, 48760507152,
48760515929) and natively (`<name>-windows-native-r13957.out`, run 48760519527):

- `filespec.rex`, `tilde.rex`: as native, line for line (`tilde.rex` but for the
  runner's `HOME`, set in native's Git Bash, not in rexxj's PowerShell).
- `trailing-names.rex`: as native but for one line with the current directory's name
  (the probes run from different directories).
- `device-names.rex`: as native, line for line, since `d71c93e` (run 48766368839). Before
  it (run 48760497903) `qualify()` and FILESPEC were native's, but our host said that a
  device (`NUL`, `CON`, `COM1`...) does not exist and could not write to `NUL`: java.nio
  opens a device with any path that ends in its name but cannot read its attributes,
  which Endive's path_open asks for first (`tests/probe/devices/`, run 48764650725).
  `compat/orx_wasi_fs.c` now keeps a device out of WASI (see its comment).

## On r13979 (12/12/2026): as native

`windows-java-r13979.out` (windows-probe.yml run 48951878795) differs from
`windows-native-r13856.out` in **0 of 586** lines. r13968 put the four rows above in the
platform code (names as stored, `isHidden` by the attribute, `*.*` as Windows' and
RexxUtil's Windows codes); our host answers its two new questions,
`orxWasmStoredName()` and `orxWasmFileHidden()` (`compat/orx_wasi_fs.c`, `FileSys.java`).
