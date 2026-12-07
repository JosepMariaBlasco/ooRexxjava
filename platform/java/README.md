# JAVA's own platform files

ooRexx chooses its platform code by directory (`platform/unix`,
`platform/windows`). This build uses a third, `platform/java`
(`ORX_PLATFORM_DIR`, set in our patch for the WASI build), which
`scripts/platform-java.sh` makes in the source tree: a copy of
`platform/unix`, made again on every build, and then the files of this
directory in their place, with the same paths from the tree's root
(`interpreter/platform/java/SysFileSystem.cpp`, say).

Taken so far (`docs/platform-java-paths-design.md`):

- `common/platform/java/SysJavaHost.hpp` (new): the host's facts, asked of
  the launcher (`host/.../Platform.java`) when the process starts.
- `interpreter/platform/java/SysFileSystem.cpp`: unix's of r13856 with the
  separators and the end of line asked of the host, and the rules of names
  asked of it too (`host/.../Names.java`): the full name of a file, `~`, the
  searches, case, hidden files, the roots, the temporary directory. The
  operations on files (exists, delete, copy, dates...) are still unix's code
  over WASI and `compat/`.

A file taken no longer follows trunk's: when the base revision moves,
compare unix's old and new versions of each file here and carry the
changes over.
