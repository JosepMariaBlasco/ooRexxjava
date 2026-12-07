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
