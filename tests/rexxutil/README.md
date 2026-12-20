# RexxUtil's functions that the JVM's host answers

Run each with native ooRexx and with `dist/rexxj` (also with `REXXJ_SERVER=1`) and compare.

- `getkey.py REXX`: `SysGetKey` on a pseudo-terminal: no Enter, echo or not, type-ahead,
  Ctrl-C while it waits (HALT, exit 7), and the terminal put back.
- `getkey-stop.py REXX`: Ctrl-Z while it waits, then `fg`.
- `linein-stop.py REXX`: Ctrl-Z while `LINEIN` waits, a command in the shell, then `fg`.
- `halt-read.py REXX`: Ctrl-C while `LINEIN`, `PULL`, `CHARIN` wait for the terminal; native's
  output (r14061) is `halt-read.out`.
- `getkey-two.py REXX`: two terminals at once in one warm JVM (also with `REXXJ_SERVER_RELAY=1`,
  as the others).
- `process.rex`: `SysQueryProcess`, `SysSetPriority`, the modes of new files (the umask), the functions that are not there.
  As an ordinary user, with standard input from `/dev/null`.
- `catalog.rex`: `SysGetMessage(X)`; first `gencat m.cat m.msg`.
- On Windows: `../windows/rexxutil.rex` and `../windows/getkey/getkey.rex` (oorexxwasm's); in a warm JVM,
  `../windows/getkey/warm.rex`; `../windows/getkey/native.rex`: the keys that are no letter too, and
  with native ooRexx (`windows-probe.yml`, its input `native`).
