# The warm JVM with a terminal as its standard input, from an interactive bash: what the
# program's commands and the shell's jobs do with it.  The same with rexxj alone.
# Usage: terminal.py REXX...
import pty, os, sys, time, select, tempfile
def program(text):
    f = tempfile.NamedTemporaryFile("w", suffix=".rex", delete=False); f.write(text); f.close(); return f.name
rexx = " ".join(sys.argv[1:]); fails = 0
def case(name, text, steps, *expected, after="", before=""):
    """steps: (what to wait for, what to type then); then what the output must have"""
    global fails
    pid, fd = pty.fork()
    if pid == 0: os.execvp("bash", ["bash", "--norc", "-i"])
    out = b""
    def upto(s, start, sec=25):
        nonlocal out
        end = time.time() + sec
        while s not in out[start:] and time.time() < end:
            if select.select([fd], [], [], .1)[0]:
                try: out += os.read(fd, 4096)
                except OSError: break
        return s in out[start:]
    os.write(fd, (before + rexx + " " + program(text) + after + "\n").encode())
    at = 0; ok = True
    for wait, keys in steps:
        ok = upto(wait, at) and ok
        at = len(out); time.sleep(.7)
        for c in keys: os.write(fd, bytes([c])); time.sleep(.04)
    for e in expected: ok = upto(e, 0, 8) and ok
    os.close(fd)
    try: os.kill(pid, 9)
    except OSError: pass
    os.waitpid(pid, 0)
    print("ok  " if ok else "FAIL", name)
    if not ok: fails += 1; print(out.decode(errors="replace"))
case("a command opens /dev/tty", 'say "go"; "read x < /dev/tty; echo got=$x"\n', [(b"go\r", b"abc\n")], b"got=abc\r")
case("a command reads the terminal", 'say "go"; "head -1 | tr a-z A-Z"; parse pull l; say "pull="l\n', [(b"go\r", b"abc\n"), (b"ABC\r", b"def\n")], b"pull=def\r")
case("Ctrl-Z in a command, the shell, fg", 'say "go"; "read x; echo got=$x"\n',
     [(b"go\r", b"\x1a"), (b"Stopped", b"echo she''ll\n"), (b"\rshell\r", b"fg\n"), (b"rex\r", b"abc\n")], b"got=abc\r")
case("Ctrl-C in a command: HALT", 'signal on halt; say "go"; "sleep 20"; say "no"; exit\nhalt: say "HA"||"LT"\n', [(b"go\r", b"\x03")], b"HALT\r")
case("Ctrl-C in LINEIN: HALT", 'signal on halt; say "go"; l = linein(); say "no"; exit\nhalt: say "HA"||"LT"\n', [(b"go\r", b"\x03")], b"HALT\r")
case("Ctrl-D: the end of the input", 'say "go"; l = linein(); say "lines="lines() "["l"]"\n', [(b"go\r", b"\x04")], b"lines=0 []\r")
case("in the background, reading: stopped, then fg", 'say "go"; l = linein(); say "got="l\n',
     [(b"go\r", b"\n"), (b"Stopped", b"echo she''ll\n"), (b"\rshell\r", b"fg\n"), (b"rex\r", b"abc\n")], b"got=abc\r", after=" &")
case("bg while it reads: stopped again, then fg", 'say "go"; l = linein(); say "got="l\n',
     [(b"go\r", b"\x1a"), (b"Stopped", b"bg\n"), (b"&", b"\n"), (b"Stopped", b"fg\n"), (b"rex\r", b"abc\n")], b"got=abc\r")
for how, before in ("", ""), (", the standard input a pipe", "echo x | "):
    case("/dev/tty: Ctrl-Z as it reads, the shell, fg" + how, 'say "go"; l = linein("/dev/tty"); say "got="l\n',
         [(b"go\r", b"\x1a"), (b"Stopped", b"echo she''ll\n"), (b"\rshell\r", b"fg\n"), (b"rex\r", b"abc\n")], b"got=abc\r", before=before)
    case("/dev/tty: bg while it reads, then fg" + how, 'say "go"; l = linein("/dev/tty"); say "got="l\n',
         [(b"go\r", b"\x1a"), (b"Stopped", b"bg\n"), (b"&", b"\n"), (b"Stopped", b"fg\n"), (b"rex\r", b"abc\n")], b"got=abc\r", before=before)
for how, before, after in (", the standard input a pipe", "echo x | ", ""), (", the standard input a file", "", " < /dev/null"):
    case("a command opens /dev/tty" + how, 'say "go"; "read x < /dev/tty; echo got=$x"\n', [(b"go\r", b"abc\n")], b"got=abc\r", before=before, after=after)
    case("Ctrl-C in a command: HALT" + how, 'signal on halt; say "go"; "sleep 20"; say "no"; exit\nhalt: say "HA"||"LT"\n', [(b"go\r", b"\x03")], b"HALT\r", before=before, after=after)
    case("Ctrl-Z in a command, the shell, fg" + how, 'say "go"; "read x < /dev/tty; echo got=$x"\n',
         [(b"go\r", b"\x1a"), (b"Stopped", b"echo she''ll\n"), (b"\rshell\r", b"fg\n"), (b"rex", b"abc\n")], b"got=abc\r", before=before, after=after)
case("type-ahead left for the shell", 'say "go"; "sleep 2"\n', [(b"go\r", b"echo she''ll\n")], b"\rshell\r")
case("a pipe after it", 'do i = 1 to 5; say "n"i; end; parse pull l; say "l="l\n', [(b"", b"abc\n")], b"N5\r", b"L=ABC\r", after=" | tr a-z A-Z")
case("the exit code", 'exit 7\n', [], b"rc=7\r", after='; echo r""c=$?')
print("FAILED" if fails else "ALL OK"); sys.exit(fails)
