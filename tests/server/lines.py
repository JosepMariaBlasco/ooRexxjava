# LINES() and CHARS() of the standard input, whatever it is (Linux):
#   lines.py REXX...     the same output with native ooRexx and with rexxj, also with
#                        REXXJ_SERVER=1, and with REXXJ_SERVER_RELAY=1 too
# (On Windows, tests/windows/lines.rex.)  Its files stay in a new temporary directory.
import os, pty, select, subprocess, sys, tempfile, time

rexx = sys.argv[1:]
d = tempfile.mkdtemp(prefix="lines-")


def program(name, text):
    path = os.path.join(d, name)
    with open(path, "w") as f:
        f.write(text)
    return path


loop = program("loop.rex", '''first = lines() chars(); n = 0; last = ""
do while lines() > 0; last = linein(); n += 1; end
say "first" first "read" n "last ["last"] then" lines() chars()
''')
late = program("late.rex", '''say "at once" lines() chars(); call SysSleep 2
say "later" lines() chars(); say linein() lines(); say linein() lines()
''')
shared = program("shared.rex", '''say linein() lines(); "head -c 4"; say lines() linein()
''')
typed = program("typed.rex", '''call SysSleep 3; say "typed" lines() chars()
do while lines() > 0; say "<"linein()">"; end
''')
big = program("in.txt", "".join("%d\n" % i for i in range(1, 50001)))


def show(name, out):
    print("%-12s %s" % (name, out.decode(errors="replace").replace("\r", "").replace("\n", "|")), flush=True)


def piped(prog, *parts):
    """parts: bytes to write, or seconds to wait"""
    r, w = os.pipe()
    if not isinstance(parts[0], bytes):            # the program starts first
        p = subprocess.Popen(rexx + [prog], stdin=r, stdout=subprocess.PIPE)
        os.close(r)
    else:
        os.write(w, parts[0])                      # its data are there already
        parts = parts[1:]
        p = subprocess.Popen(rexx + [prog], stdin=r, stdout=subprocess.PIPE)
        os.close(r)
    for x in parts:
        if isinstance(x, bytes):
            os.write(w, x)
        else:
            time.sleep(x)
    os.close(w)
    return p.communicate()[0]


with open(big) as f:
    show("file", subprocess.run(rexx + [loop], stdin=f, stdout=subprocess.PIPE).stdout)
show("empty", subprocess.run(rexx + [loop], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE).stdout)
show("small pipe", piped(loop, b"a\nb\nc"))
show("full pipe", piped(loop, b"0123456\n" * 8000))
show("late data", piped(late, 1.5, b"a\nb\n", 2))
show("a command", piped(shared, b"a\nb\nc\nd\n"))

fifo = os.path.join(d, "fifo")
os.mkfifo(fifo)
w = os.open(fifo, os.O_RDWR)
os.write(w, b"a\nb\n")
r = os.open(fifo, os.O_RDONLY)
os.close(w)
show("fifo", subprocess.run(rexx + [loop], stdin=r, stdout=subprocess.PIPE).stdout)

pid, fd = pty.fork()
if pid == 0:
    os.execvp(rexx[0], rexx + [typed])
time.sleep(1.5)
os.write(fd, b"uno\ndos\n")
out = b""
end = time.time() + 10
while time.time() < end and b"<dos>" not in out:
    if select.select([fd], [], [], .1)[0]:
        try:
            out += os.read(fd, 4096)
        except OSError:
            break
show("typed ahead", out[out.find(b"typed"):].rstrip())
