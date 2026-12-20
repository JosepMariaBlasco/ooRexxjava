# /dev/tty opened by its name: what is typed, Ctrl-C while it waits, what is written to it,
# with the terminal as the standard input or not.  Native's output is dev-tty.out:
# dev-tty.py REXX... | diff dev-tty.out -
# (CASE=text: only the cases whose name has it)
import pty, os, sys, time, select, tempfile, signal
HALT = '; exit\nhalt: say "HA"||"LT rc=<"stream("/dev/tty")">"; exit 3\n'
progs = {
 "linein": ('say "go"; l = linein("/dev/tty"); say "l=<"l">"\n', "", b"abc\n"),
 "charin": ('say "go"; l = charin("/dev/tty",,2); say "l=<"l">" linein("/dev/tty")\n', "", b"abc\n"),
 "two lines, two streams": ('say "go"; a = linein("/dev/tty"); say "a="a; b = linein(); say "b=" b; c = linein("/dev/tty"); say "c="c\n', "", b"uno\n", b"dos\n", b"tres\n"),
 "lines, chars, query": ('say "go"; t = "/dev/tty"; say stream(t,"C","OPEN READ") lines(t) chars(t) stream(t,"C","QUERY STREAMTYPE") stream(t); say "n"; l = linein(t); say "l="l lines(t) chars(t) stream(t) stream(t,"C","CLOSE")\n', "", b"", b"abc\n"),
 "lines with a line waiting": ('say "go"; t = "/dev/tty"; call stream t,"C","OPEN READ"; call SysSleep 2; say lines(t) chars(t); say "l="linein(t)\n', "", b"abc\n"),
 "Ctrl-D": ('say "go"; l = linein("/dev/tty"); say "l=<"l">" stream("/dev/tty")\n', "", b"\x04"),
 "Ctrl-C, trapped": ('signal on halt; say "go"; l = linein("/dev/tty"); say "no"' + HALT, "", b"\x03"),
 "Ctrl-C, not trapped": ('say "go"; l = linein("/dev/tty"); say "no"\n', "", b"\x03"),
 "Ctrl-C, charin": ('signal on halt; say "go"; l = charin("/dev/tty"); say "no"' + HALT, "", b"\x03"),
 "Ctrl-C, then a line": ('signal on halt; say "go"; l = linein("/dev/tty"); say "no"; exit\nhalt: say "HA"||"LT"; m = linein("/dev/tty"); say "m=<"m">"; exit 3\n', "", b"ab\x03", b"new\n"),
 "written": ('say "go"; t = "/dev/tty"; say lineout(t,"to the tty") stream(t) lineout(t); say stream(t,"C","OPEN WRITE") charout(t,"more") "." stream(t,"C","CLOSE")\n', ""),
 "both ways": ('say "go"; s = .stream~new("/dev/tty"); say s~open; s~charout("name? "); l = s~linein; s~lineout("hello" l); say s~close\n', "", b"ana\n"),
 "stdin is a pipe": ('say "go"; l = linein(); say "stdin="l; m = linein("/dev/tty"); say "tty="m; say "stdin="linein()\n', "printf 'p1\\np2\\n' | ", b"abc\n"),
 "stdin is a file": ('say "go"; l = linein(); say "stdin="l; m = linein("/dev/tty"); say "tty="m; say "stdin="linein()\n', "< /tmp/dev-tty.in ", b"abc\n"),
 "stdin is a pipe, Ctrl-C": ('signal on halt; say "go"; l = linein("/dev/tty"); say "no"' + HALT, "echo x | ", b"\x03"),
 "stdout is a file": ('call lineout "/dev/tty", "go"; l = linein("/dev/tty"); say l; call lineout "/dev/tty", "got" l\n', "> /tmp/dev-tty.out ", b"abc\n"),
 "stdin /dev/null, written": ('say "go"; call lineout "/dev/tty", "to the tty"; say "end"\n', "< /dev/null "),
 "then a command reads it": ('say "go"; l = linein("/dev/tty"); say "l="l; "read x < /dev/tty; echo x=$x"; say "m="linein("/dev/tty")\n', "", b"uno\n", b"dos\n", b"tres\n"),
 "a thread waits in it, the main one writes, then a line": ('t = "/dev/tty"; .r~new~start("go"); call SysSleep 1; do i = 1 to 3; call lineout t, "w"i; end; say "main"; exit 5\n::class r\n::method go\nreply\ns = .stream~new("/dev/tty"); call SysSleep .5; say "go"; say "thread:" s~linein\n', "", b"", b"abc\n"),
 "exists": ('say "go"; say stream("/dev/tty","C","QUERY EXISTS") SysFileExists("/dev/tty")\n', ""),
 "no terminal": ('say "go"; t = "/dev/tty"; say stream(t,"C","OPEN READ") "l=<"linein(t)">" stream(t,"D") lineout(t,"x") stream(t,"C","OPEN BOTH")\n', "setsid -w "),
}
open("/tmp/dev-tty.in", "w").write("p1\np2\n")
for name, (text, before, *keys) in progs.items():
    if os.environ.get("CASE", "") not in name: continue
    f = tempfile.NamedTemporaryFile("w", suffix=".rex", delete=False); f.write(text); f.close()
    pid, fd = pty.fork()
    if pid == 0: os.execvp("sh", ["sh", "-c", before + '"$@"', "sh"] + sys.argv[1:] + [f.name])
    out = b""
    def upto(done, sec):
        global out
        end = time.time() + sec
        while not done() and time.time() < end:
            if select.select([fd], [], [], .1)[0]:
                try: d = os.read(fd, 4096)
                except OSError: return
                if not d: return
                out += d
    upto(lambda: b"go\r" in out, 25)
    for k in keys:
        time.sleep(1); upto(lambda: False, .1)
        if k: os.write(fd, k)
    end = time.time() + 8; status = None
    while status is None and time.time() < end:
        upto(lambda: False, .1)
        w, st = os.waitpid(pid, os.WNOHANG)
        if w: status = os.waitstatus_to_exitcode(st)
    if status is None:
        status = "still waiting"
        os.kill(pid, signal.SIGKILL); os.waitpid(pid, 0)
    upto(lambda: False, .2); os.close(fd)
    print("==", name, "->", status); print(out.decode(errors="replace").replace("\r", "").replace(f.name, "PROG"), flush=True)
    os.unlink(f.name)
