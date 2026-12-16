# SysGetKey on two terminals at once, in one warm JVM: a key in the second gets through while
# the first waits.  Usage: REXXJ_SERVER=1 getkey-two.py REXX
import os,pty,sys,time,select,tempfile
f=tempfile.NamedTemporaryFile("w",suffix=".rex",delete=False); f.write('call charout , "K:"; say "<"c2x(SysGetKey("NOECHO"))">"\n'); f.close()
def start():
    pid,fd=pty.fork()
    if pid==0: os.execvp(sys.argv[1],[sys.argv[1],f.name])
    return pid,fd
def upto(fd,s,t):
    out=b""; end=time.time()+t
    while s not in out and time.time()<end:
        if select.select([fd],[],[],.1)[0]:
            try: out+=os.read(fd,999)
            except OSError: break
    return s in out
a=start(); print("first ready",upto(a[1],b"K:",40)); time.sleep(.7)
b=start(); print("second ready",upto(b[1],b"K:",20)); time.sleep(.7)
os.write(b[1],b"x"); print("second answered while the first waits:",upto(b[1],b"<78>",4))
os.write(a[1],b"y"); print("first answered:",upto(a[1],b"<79>",8))
