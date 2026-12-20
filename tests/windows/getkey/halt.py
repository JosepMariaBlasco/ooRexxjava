# Runs halt.rex in a pseudo-console and types Ctrl+C while it waits for a key: it is the key
# '03'x, as natively. If that did not end the wait, a key (z) three seconds later.
import sys, time, threading
from winpty import PtyProcess

p = PtyProcess.spawn(["cmd.exe", "/c", sys.argv[1], "halt.rex"])
out = []

def reader():
    try:
        while True:
            out.append(p.read(1024))
    except EOFError:
        pass

def upto(text, seconds):
    end = time.time() + seconds
    while text not in "".join(out) and time.time() < end:
        time.sleep(0.05)
    return text in "".join(out)

threading.Thread(target=reader, daemon=True).start()
print("ready", upto("READY1", 60))
time.sleep(0.5)
p.write("\x03")
if not upto("READY2", 3):
    print("Ctrl+C alone did not end the wait; now a key")
    p.write("z")
if upto("READY2", 2):
    p.write("hola\r")
print("ended", upto("DONE", 10))
print(repr("".join(out)))
p.terminate(force=True)
