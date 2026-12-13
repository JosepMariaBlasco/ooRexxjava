# JAVA's own platform files

Since 13/12/2026 `JAVA` builds on `platform/unix` (`ORX_PLATFORM_DIR` is
trunk's default), as Node does: where the hosts differ, unix's code asks
`platform/hosted` (in ooRexx's trunk since r13881), and `JAVA` answers through
the host functions of `SysWasmHost.hpp` (`compat/`). What is `JAVA`'s alone
lives here, with the paths it would have in ooRexx's tree, and `build.sh`
names it by path:

- `rexxapi/common/platform/java/SysHostConnection.cpp`, `.hpp`: the Rexx API
  server shared between processes over the host's connections, and the
  `HostApiDaemon` that `platform/hosted` asks for it
  (`-DORX_WASM_REXXAPI_SOURCES`).

Until 13/12/2026 `scripts/platform-java.sh` made a `platform/java` beside each
`platform/unix` of the tree, a copy of unix's with these files added; since
8/12/2026 (r13877) the copy no longer differed from unix's but for them, so it
was dropped. This directory is the start of `JAVA`'s part of the series for
ooRexx's trunk, in oorexxwasm's way (`platform/node`, `platform/emscripten`).
