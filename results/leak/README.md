# Files left open by a run that ends

`tests/probe/leak/leak.rex` on Windows (windows-probe.yml, Java 25): whether a
stream's file (opened by `file_open`, with Windows' sharing mode) stays held after
the run that opened it ends, in the warm JVM and in the embedded mode.

- `windows-java25-before.out` (run 48985098378, `6728666`): a program whose
  `rexxjs.exe` is killed left its file open until the server ended (`ERROR:13`).
- `windows-java25-after.out` (run 48985825384, `dfb1494`): `Run.end()` closes the
  files the run opened through the launcher; the file is free once the client dies.

In both, a program that ends normally, and a `Rexx` that is closed (embedded),
release their files: the interpreter closes its streams.
