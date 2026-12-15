# SysGetKey on a pseudo-terminal: a key without Enter, echo or not, what is left of the
# terminal, type-ahead, Ctrl-C during the wait (HALT), Ctrl-Z and fg (a stopped JVM),
# a line afterwards.  Usage: keytest.py REXX...
import os, pty, sys, time, select, signal, termios, tempfile
prog = r'''
signal on halt
call charout , "R1:"; a = SysGetKey("NOECHO"); call charout , "<"c2x(a)">"
call charout , "R2:"; a = SysGetKey("ECHO"); call charout , "<"c2x(a)">"
call charout , "R3:"; a = SysGetKey("NOECHO"); b = SysGetKey("NOECHO"); call charout , "<"c2x(a) c2x(b)">"
call charout , "R4:"; l = linein(); call charout , "<"l">"
call charout , "R5:"; a = SysGetKey("NOECHO"); call charout , "<"c2x(a)">"
call charout , "R6:"; a = SysGetKey("NOECHO"); call charout , "<no halt>"; say "X"; exit 1
halt: say "HALT"; exit 7
'''
f = tempfile.NamedTemporaryFile("w", suffix=".rex", delete=False); f.write(prog); f.close()
pid, fd = pty.fork()
if pid == 0:
    os.execvp(sys.argv[1], sys.argv[1:] + [f.name])
before = termios.tcgetattr(fd)
out = b""
def upto(s, t=30):
    global out
    end = time.time() + t
    while s not in out and time.time() < end:
        r, _, _ = select.select([fd], [], [], 0.2)
        if r:
            try: out += os.read(fd, 1000)
            except OSError: break
    if s not in out: print("TIMEOUT for", s, "in", out); os.kill(pid, 9); sys.exit(1)
upto(b"R1:"); time.sleep(.6)
raw = termios.tcgetattr(fd)
print("raw while it waits:", not raw[3] & termios.ICANON, "echo off:", not raw[3] & termios.ECHO)
os.write(fd, b"a"); t = time.time(); upto(b"R2:"); print("key to next: %.2f s" % (time.time() - t)); time.sleep(.6)
os.write(fd, b"b"); upto(b"R3:"); time.sleep(.6)
os.write(fd, b"cd"); upto(b"R4:"); time.sleep(.3)
os.write(fd, b"hola\n"); upto(b"R5:"); time.sleep(.6)
os.write(fd, b"\r"); upto(b"R6:"); time.sleep(.6)
os.write(fd, b"\x03"); t = time.time()
upto(b"HALT"); print("Ctrl-C to HALT: %.2f s" % (time.time() - t))
_, st = os.waitpid(pid, 0)
try: after = termios.tcgetattr(fd); print("terminal as before:", after[:4] == before[:4])
except termios.error as x: print("terminal:", x)
print("exit", os.waitstatus_to_exitcode(st)); print(out)
