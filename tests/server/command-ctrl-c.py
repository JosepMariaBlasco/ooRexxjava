# Ctrl-C in a terminal while a command runs: the HALT comes before the next clause, however
# the command ends (by the signal, or with an exit code of its own), as natively.
# Usage: command-ctrl-c.py TIMES REXX...   (REXXJ_SERVER=1 for the warm JVM)
import os, pty, select, sys, tempfile, time
times, rexx, bad = int(sys.argv[1]), sys.argv[2:], 0
commands = {
    "ended by the signal": '"sleep 20"',
    "trapped, exit 5": '''"trap 'exit 5' INT; sleep 20 & wait"''',
    "trapped, exit 0": '''"trap 'exit 0' INT; sleep 20 & wait"''',
    "trapped, exit 5 later": '''"trap 'sleep .3; exit 5' INT; sleep 20 & wait"''',
    "ignored": '''"trap '' INT; sleep 1.5"''',
}
for name, command in commands.items():
    f = tempfile.NamedTemporaryFile("w", suffix=".rex", delete=False)
    f.write('signal on halt\nsay "go"\n' + command + '\nsay "no"\nexit\nhalt: say "HALT" sigl\n'); f.close()
    good = 0; other = None
    for i in range(times):
        pid, fd = pty.fork()
        if pid == 0: os.execvp(rexx[0], rexx + [f.name])
        out, sent, end = b"", False, time.time() + 30
        while time.time() < end:
            if select.select([fd], [], [], .05)[0]:
                try: d = os.read(fd, 4096)
                except OSError: break
                if not d: break
                out += d
            if not sent and b"go\r" in out:
                time.sleep(.5); os.write(fd, b"\x03"); sent = True
        os.close(fd); os.waitpid(pid, 0)
        if out.replace(b"^C", b"") == b"go\r\nHALT 3\r\n": good += 1
        else: other = out
    os.unlink(f.name)
    print("ok  " if good == times else "FAIL", name, f"{good}/{times}")
    if other is not None: bad += 1; print(other.decode(errors="replace"))
print("FAILED" if bad else "ALL OK"); sys.exit(bad != 0)
