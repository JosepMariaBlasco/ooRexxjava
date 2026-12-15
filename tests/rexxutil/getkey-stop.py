# Ctrl-Z during SysGetKey and fg, from an interactive bash: the key after fg needs no
# Enter, and the terminal is put back ("icanon", without "-").  Usage: getkey-stop.py REXX...
import pty, os, sys, time, select, tempfile
f = tempfile.NamedTemporaryFile("w", suffix=".rex", delete=False)
f.write('call charout , "R1"":"; a = SysGetKey("NOECHO"); say "<"c2x(a)">"; "stty -a | grep -o -- -*icanon"\n'); f.close()
pid, fd = pty.fork()
if pid == 0: os.execvp("bash", ["bash", "--norc", "-i"])
out = b""
def go(sec):
    global out
    end = time.time() + sec
    while time.time() < end:
        r, _, _ = select.select([fd], [], [], .1)
        if r:
            try: out += os.read(fd, 1000)
            except OSError: return
os.write(fd, (" ".join(sys.argv[1:]) + " " + f.name + "\n").encode()); go(4)
os.write(fd, b"\x1a"); go(2.5)
os.write(fd, b"fg\n"); go(2)
os.write(fd, b"k"); go(2)
os.write(fd, b"echo end\n"); go(1); print(out.decode()); os.write(fd, b"exit\nexit\n")
