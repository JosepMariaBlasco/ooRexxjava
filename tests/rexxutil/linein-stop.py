# Ctrl-Z while LINEIN waits for a line of the terminal, a command in the shell, and fg:
# the shell gets all it is typed, and the line after fg is the program's.
# Usage: linein-stop.py REXX...
import pty, os, sys, time, select, tempfile
f = tempfile.NamedTemporaryFile("w", suffix=".rex", delete=False)
f.write('call charout , "R1"":"; a = linein(); say "<"a">"\n'); f.close()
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
def keys(b):                               # as typed, one at a time
    for c in b: os.write(fd, bytes([c])); time.sleep(.05)
os.write(fd, (" ".join(sys.argv[1:]) + " " + f.name + "\n").encode()); go(4)
os.write(fd, b"\x1a"); go(2)
keys(b"echo she''ll\n"); go(1)
keys(b"fg\n"); go(2)
keys(b"hola\n"); go(2)
ok = b"\rshell\r" in out and b"<hola>" in out
print(out.decode()); print("ok" if ok else "FAIL"); os.write(fd, b"exit\nexit\n")
sys.exit(0 if ok else 1)
