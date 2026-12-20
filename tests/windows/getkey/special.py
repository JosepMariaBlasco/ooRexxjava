# What SysGetKey gives for the keys that are no letter, in a pseudo-console: one program per
# key.  pip install pywinpty.  Usage: python special.py REXX
import re, sys, threading, time
from winpty import PtyProcess

ansi = re.compile(r"\x1b\][^\x07]*(\x07|\x1b\\)|\x1b\[[0-9;?]*[ -/]*[@-~]|\x1b.")
keys = [("Ctrl+C", "\x03"), ("Ctrl+Z", "\x1a"), ("Ctrl+D", "\x04"), ("Tab", "\t"), ("Esc", "\x1b"), ("Backspace", "\x7f"),
        ("Enter", "\r"), ("Up", "\x1b[A"), ("F1", "\x1bOP"), ("F12", "\x1b[24~"), ("Delete", "\x1b[3~"),
        ("Alt+a", "\x1ba"), ("e acute", "\u00e9"), ("euro", "\u20ac")]
cases = [(n, k, "NOECHO", None) for n, k in keys]
cases += [(n + ", echo", k, "ECHO", None) for n, k in keys if n in ("Ctrl+C", "Tab", "Enter", "Up", "e acute")]
cases += [("Ctrl+C, then in LINEIN", "\x03", "NOECHO", "\x03"), ("Ctrl+C, then a line", "\x03", "NOECHO", "hola\r")]
for name, key, echo, after in cases:
    p = PtyProcess.spawn(["cmd.exe", "/c", sys.argv[1], "special.rex", echo] + (["after"] if after else []), dimensions=(50, 120))
    out = []
    def reader():
        try:
            while True: out.append(p.read(1024))
        except Exception: pass
    threading.Thread(target=reader, daemon=True).start()
    text = lambda: ansi.sub("", "".join(out))
    def upto(word, seconds):
        end = time.time() + seconds
        while word not in text() and time.time() < end: time.sleep(.02)
        return word in text()
    note = "" if upto("READY1", 60) else " NOT READY"
    time.sleep(.5); p.write(key)
    done = "READY2" if after else "DONE"
    if not upto(done, 4):
        note += " (no key; then z)"; p.write("z"); upto(done, 4)
    if after and "READY2" in text():
        time.sleep(.5); p.write(after); upto("DONE", 5)
    time.sleep(.3)
    print("%-24s%s %s" % (name, note, " | ".join(ascii(l.strip()) for l in text().splitlines() if l.strip())), flush=True)
    try: p.terminate(force=True)
    except OSError: pass
