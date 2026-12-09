# JAVA's own platform files

ooRexx chooses its platform code by directory (`platform/unix`,
`platform/windows`). This build uses a third, `platform/java`
(`ORX_PLATFORM_DIR`, set in our patch for the WASI build), which
`scripts/platform-java.sh` makes in the source tree: a copy of
`platform/unix`, made again on every build, and then the files of this
directory in their place, with the same paths from the tree's root
(`interpreter/platform/java/SysFileSystem.cpp`, say).

Its own files today (`docs/platform-java-paths-design.md`):

- `rexxapi/common/platform/java/SysHostConnection.cpp`, `.hpp` (new): the
  Rexx API server shared between processes over the host's connections, and
  the `HostApiDaemon` that `platform/hosted` asks for it.
- `common/platform/java/SysJavaHost.hpp` (new): the host's facts, asked of
  the launcher (`host/.../Platform.java`). Nothing includes it since 8/12/2026.

It has no file taken from `platform/unix`: since 8/12/2026 (r13877) what
differs between hosts is asked by unix's own code of `platform/hosted`
(in ooRexx's trunk since r13881; until then, oorexxwasm's 0001), and JAVA
answers there.

A file taken no longer follows trunk's: when the base revision moves,
compare unix's old and new versions of each file here and carry the
changes over.
