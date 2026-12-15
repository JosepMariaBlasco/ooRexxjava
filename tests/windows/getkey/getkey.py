# Runs keys.rex in a pseudo-console and types in it: each text goes when the
# program says that it is ready for it, and has waited a little.
import sys, time, threading
from winpty import PtyProcess

p = PtyProcess.spawn(["cmd.exe", "/c", sys.argv[1], "keys.rex"])
out = []

def reader():
    try:
        while True:
            out.append(p.read(1024))
    except EOFError:
        pass

threading.Thread(target=reader, daemon=True).start()
send = ["a", "b", "\r", "hola\r"]
start = time.time()
for n, text in enumerate(send, 1):
    while "READY%d" % n not in "".join(out) and time.time() - start < 60:
        time.sleep(0.1)
    if "READY%d" % n not in "".join(out):
        print("never ready for", n, repr(text))
        break
    time.sleep(0.5)
    p.write(text)
while "DONE" not in "".join(out) and time.time() - start < 60:
    time.sleep(0.1)
print(repr("".join(out)))
p.terminate(force=True)
