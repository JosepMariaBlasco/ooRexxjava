# RexxUtil and ADDRESS: JAVA against native, trunk r14049 (14/12/2026)

Probes: `tests/probe/rexxutil.rex` (long: RexxUtil's common, Unix and Windows functions,
then rxunixsys), `tests/probe/rexxutil-core.rex` and `tests/probe/address.rex`
(oorexxwasm's, from `oorexx-bridges` `topics/host-info-packages/`).

- Linux: native ooRexx r14049 built here (GCC, Release) and `dist/rexxj` (0001-wasi-user),
  same user (claude, uid 999), same clean environment (`env -i`, HOME=/tmp/ct,
  TMPDIR=/tmp, LANG=C.UTF-8), stdin /dev/null, no terminal.
- Windows: native r14049 (`windows-native.yml`, run 49320513268, MSVC) and rexxj on
  Java 25 (`windows-probe.yml`, runs 49320472363 long, 49320499962 address);
  windows-latest, runneradmin.
