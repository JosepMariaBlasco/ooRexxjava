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

## On r13954 (11/12/2026)

r13942 (a period or a space at the end of a name), r13948 (device names) and r13952
(`~` is a name, as natively) are oorexxwasm's, shared code. Native ooRexx r13954 on
Windows (windows-native.yml run 48758314847, `program`) prints what r13856 printed,
line for line, so `windows-native-r13856.out` is still the reference.
`windows-java-r13954.out` (windows-probe.yml run 48758270096) differs from it in **14
of 586** lines, from 48:

| What | Lines | Whose |
|---|---:|---|
| `filespec` of `\\?\C:\x` (the drive) | 1 | the shared code: oorexxwasm's FILESPEC change, not in trunk |
| the case of an existing name (`stream`, `SysSearchPath`, `searchPath` give it as asked, native as on disk) | 4 | ours (the host) |
| `.File~isHidden` of a file natively not hidden | 1 | ours (the host) |
| `SysFileTree('*.*', 'DO'/'BO')` misses the directory `dir` | 2 | ours (the host) |
| return codes of `SysMkDir`, `SysFileCopy`, `SysFileDelete`, `SysRmDir` (WASI's errno, native Windows' error codes) | 6 | ours (the host) |

oorexxwasm's four Windows probes (`tests/probe/hosts/`, verbatim), run the same way
(`<name>-windows-java-r13954.out`, runs 48758279089, 48758287856, 48758297492,
48758306122; `<name>-windows-native-r13954.out`, run 48758314847):

- `tilde.rex`: as native, line for line (but for the runner's `HOME`, set in native's
  Git Bash, not in rexxj's PowerShell).
- `trailing-names.rex`: as native but for FILESPEC of two `\\?\` names (the shared
  code, as above) and one line with the current directory's name (the probes run
  from different directories).
- `device-names.rex`: `qualify()` as native; ours: `.File`, `stream(…, 'C', 'QUERY
  EXISTS')` and `SysFileExists` say that a device (`NUL`, `CON`, `COM1`...) does not
  exist (native: it exists and is a file), and writing to `NUL` fails (`charout` 1,
  state ERROR; native: READY). The host hands the name to Java as written.
- `filespec.rex`: the drive of `1:\x`, `::`, `:x`, `\\?\C:\x`, `\\.\C:\x`, `NUL:`,
  `CON:`... is native's up to the first colon, ours only `X:` at the start: the
  shared code (oorexxwasm's proposal).
