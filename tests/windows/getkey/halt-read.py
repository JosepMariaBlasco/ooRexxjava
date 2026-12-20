# Ctrl+C while LINEIN, PULL, CHARIN... wait for a line of the console, and what comes after:
# tests/rexxutil/halt-read.py's cases on Windows, in a pseudo-console.  pip install pywinpty.
# Usage: python halt-read.py TIMES REXX...   (CASE=text: only the cases whose name has it)
import collections, os, re, sys, tempfile, threading, time
from winpty import PtyProcess

H = '\nhalt: say "HA"||"LT"; '
progs = {
 "linein, trapped": ('signal on halt; say "go"; l = linein(); say "no"; exit' + H + 'say "rc=<"stream("stdin")">" symbol("l"); exit 3', "\x03"),
 "linein, not trapped": ('say "go"; l = linein(); say "no"', "\x03"),
 "pull": ('signal on halt; say "go"; pull l; say "no"; exit' + H + 'exit 3', "\x03"),
 "parse linein": ('signal on halt; say "go"; parse linein l; say "no"; exit' + H + 'exit 3', "\x03"),
 "charin": ('signal on halt; say "go"; l = charin(); say "no"; exit' + H + 'exit 3', "\x03"),
 ".stdin~linein": ('signal on halt; say "go"; l = .stdin~linein; say "no"; exit' + H + 'exit 3', "\x03"),
 "half a line, then a new one": ('signal on halt; say "go"; l = linein(); say "no"; exit' + H + 'say "state" stream("stdin"); m = linein(); say "m=<"m">"; exit 3', "ab\x03", "new\r"),
 "then a command reads": ('signal on halt; say "go"; l = linein(); say "no"; exit' + H + '"set /p x=& call echo x=%%x%%"; m = linein(); say "m=<"m">"; exit 3', "\x03", "uno\r", "dos\r"),
 "then SysGetKey": ('signal on halt; say "go"; l = linein(); say "no"; exit' + H + 'say "key" c2x(SysGetKey("NOECHO")); m = linein(); say "m=<"m">"; exit 3', "\x03", "k", "uno\r"),
 "call on halt": ('call on halt; say "go"; l = linein(); say "l=<"l">" stream("stdin"); m = linein(); say "m=<"m">"; exit 3' + H + 'return', "\x03", "uno\r", "dos\r"),
 "notready trapped": ('signal on notready; signal on halt; say "go"; l = linein(); say "no"; exit\nnotready: say "NOT"||"READY"; exit 4' + H + 'exit 3', "\x03"),
 "state": ('call on halt; say "go"; l = linein(); say stream("stdin")"|"stream("stdin","d")"|"; m = charin(); say "m=<"m">" stream("stdin","d"); exit 3\nhalt: return', "\x03", "uno\r"),
 "twice": ('call on halt; say "go"; l = linein(); l = linein(); l = linein(); say "l=<"l">" stream("stdin","d"); exit 3' + H + 'return', "\x03", "\x03", "uno\r"),
 "pulls": ('call on halt; say "go"; do 3; pull l; say "l=<"l">"; end; exit 3' + H + 'return', "\x03", "uno\r", "dos\r", "tres\r"),
 "Ctrl+Z": ('signal on halt; say "go"; l = linein(); say "l=<"l">" stream("stdin","d"); m = linein(); say "m=<"m">" stream("stdin"); exit 3' + H + 'exit 3', "\x1a\r", "uno\r"),
}
ansi = re.compile(r"\x1b\][^\x07]*(\x07|\x1b\\)|\x1b\[[0-9;?]*[ -/]*[@-~]|\x1b.")
d = tempfile.mkdtemp()
parent = os.path.join(d, "parent.py")        # Ctrl+C does not end it: it tells the exit code
open(parent, "w").write("import signal, subprocess, sys\nsignal.signal(signal.SIGINT, lambda *a: None)\n"
                        "p = subprocess.Popen(sys.argv[1:])\nwhile p.poll() is None:\n  try: p.wait(.2)\n  except subprocess.TimeoutExpired: pass\n"
                        "print('EXIT', p.returncode, flush=True)\n")
times, rexx, sel = int(sys.argv[1]), sys.argv[2:], os.environ.get("CASE")
for name, (text, *keys) in progs.items():
    if sel and sel not in name: continue
    f = os.path.join(d, "p.rex"); open(f, "w").write(text + "\n")
    seen = collections.Counter()
    for i in range(times):
        p = PtyProcess.spawn([sys.executable, parent, *rexx, f], dimensions=(50, 200))
        out = []
        def reader(p=p, out=out):
            try:
                while True: out.append(p.read(4096))
            except Exception: pass
        threading.Thread(target=reader, daemon=True).start()
        t = lambda: ansi.sub("", "".join(out))
        def upto(word, seconds):
            end = time.time() + seconds
            while word not in t() and time.time() < end: time.sleep(.02)
        upto("go", 60); time.sleep(.6)
        try:
            for k in keys: p.write(k); upto("EXIT", 1.0)
        except EOFError: pass                   # it has ended already
        upto("EXIT", 3)
        s = t().split("go", 1)[-1].replace(f, "PROG")
        seen["|".join(l.strip() for l in s.splitlines() if l.strip()) + ("" if "EXIT" in s else "  STILL WAITING")] += 1
        try: p.terminate(force=True)
        except OSError: pass
    for k, n in seen.most_common(): print("%-28s %d  %s" % (name, n, ascii(k)), flush=True)
