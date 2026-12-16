# Ctrl-C while LINEIN, PULL, CHARIN... wait for a line of the terminal, and what comes
# after.  Native's output is halt-read.out: halt-read.py REXX... | diff halt-read.out -
# (CASE=text: only the cases whose name has it)
import pty, os, sys, time, select, tempfile, signal
progs = {
 "linein, trapped": ('signal on halt; say "go"; l = linein(); say "no"; exit\nhalt: say "HA"||"LT rc=<"stream("stdin")"> l="symbol("l"); exit 3\n', b"\x03"),
 "linein, not trapped": ('say "go"; l = linein(); say "no"\n', b"\x03"),
 "pull": ('signal on halt; say "go"; pull l; say "no"; exit\nhalt: say "HA"||"LT"; exit 3\n', b"\x03"),
 "parse linein": ('signal on halt; say "go"; parse linein l; say "no"; exit\nhalt: say "HA"||"LT"; exit 3\n', b"\x03"),
 "charin": ('signal on halt; say "go"; l = charin(); say "no"; exit\nhalt: say "HA"||"LT"; exit 3\n', b"\x03"),
 ".input~linein": ('signal on halt; say "go"; l = .stdin~linein; say "no"; exit\nhalt: say "HA"||"LT"; exit 3\n', b"\x03"),
 "lines()": ('signal on halt; say "go"; l = lines(); say "lines" l; exit\nhalt: say "HA"||"LT"; exit 3\n', b"\x03"),
 "half a line, then a new one": ('signal on halt; say "go"; l = linein(); say "no"; exit\nhalt: say "HA"||"LT"; say "state" stream("stdin"); m = linein(); say "m=<"m">"; exit 3\n', b"ab\x03", b"new\n"),
 "then a command reads": ('signal on halt; say "go"; l = linein(); say "no"; exit\nhalt: say "HA"||"LT"; "read x; echo x=$x"; m = linein(); say "m=<"m">"; exit 3\n', b"\x03", b"uno\n", b"dos\n"),
 "call on halt": ('call on halt; say "go"; l = linein(); say "l=<"l">" stream("stdin"); m = linein(); say "m=<"m">"; exit 3\nhalt: say "HA"||"LT"; return\n', b"\x03", b"uno\n", b"dos\n"),
 "two threads": ('signal on halt; say "go"; .t~new~start("r"); call SysSleep 60; exit\nhalt: say "HA"||"LT"; exit 3\n::class t\n::method r\n  l = linein(); say "l=<"l">"\n', b"\x03", b"uno\n"),
 "notready trapped": ('signal on notready; signal on halt; say "go"; l = linein(); say "no"; exit\nnotready: say "NOT"||"READY"; exit 4\nhalt: say "HA"||"LT"; exit 3\n', b"\x03"),
 "state": ('call on halt; say "go"; l = linein(); say stream("stdin")"|"stream("stdin","d")"|"; m = charin(); say "m=<"m">" stream("stdin","d"); exit 3\nhalt: return\n', b"\x03", b"uno\n"),
 "twice": ('call on halt; say "go"; l = linein(); l = linein(); l = linein(); say "l=<"l">" stream("stdin","d"); exit 3\nhalt: say "HA"||"LT"; return\n', b"\x03", b"\x03", b"uno\n"),
 "pulls": ('call on halt; say "go"; do 3; pull l; say "l=<"l">"; end; exit 3\nhalt: say "HA"||"LT"; return\n', b"\x03", b"uno\n", b"dos\n", b"tres\n"),
}
sel = os.environ.get("CASE")
for name, (text, *keys) in progs.items():
    if sel and sel not in name: continue
    f = tempfile.NamedTemporaryFile("w", suffix=".rex", delete=False, dir="/tmp"); f.write(text); f.close()
    pid, fd = pty.fork()
    if pid == 0: os.execvp(sys.argv[1], sys.argv[1:] + [f.name])
    out = b""; done = None
    def go(sec, want=None):
        global out, done
        end = time.time() + sec
        while time.time() < end:
            if select.select([fd], [], [], .05)[0]:
                try: out += os.read(fd, 4096)
                except OSError: pass
            if done is None:
                p, st = os.waitpid(pid, os.WNOHANG)
                if p: done = os.waitstatus_to_exitcode(st); end = min(end, time.time() + .2)
            if want and want in out: return
    go(30, b"go\r"); go(.7)
    for k in keys: os.write(fd, k); go(1.2)
    if done is None: os.kill(pid, 9); os.waitpid(pid, 0); done = "still waiting"
    os.close(fd); os.unlink(f.name)
    print("%-28s %s  %s" % (name, done, out.decode(errors="replace").replace(f.name, "PROG").split("go\r\n", 1)[-1].replace("\r\n", "|")))
