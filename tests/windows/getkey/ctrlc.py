# Ctrl+C in a console (a pseudo-console) while a command runs: does the HALT come before the
# next clause, as on Unix (tests/server/command-ctrl-c.py)?  pip install pywinpty
# Usage: python ctrlc.py TIMES REXX [CASE]   (REXXJ_SERVER=1 for the warm JVM; DELAY: seconds
# from the program's start to the Ctrl+C, for a loaded machine, where the command starts late)
import collections, os, re, sys, tempfile, threading, time
from winpty import PtyProcess

times, rexx = int(sys.argv[1]), sys.argv[2]
d = tempfile.mkdtemp()
py = sys.executable
def helper(name, text):
    p = os.path.join(d, name)
    open(p, "w").write(text)
    return '"%s" "%s"' % (py, p)
trap = "import os, signal, time\nsignal.signal(signal.SIGINT, lambda *a: os._exit(%d))\nwhile True: time.sleep(.05)\n"
commands = {
    "ended by Ctrl+C": "'ping -n 20 127.0.0.1 >nul'",
    "ended by Ctrl+C, output captured": "address system 'ping -n 20 127.0.0.1' with output stem o.",
    "trapped, exit 5": "'" + helper("five.py", trap % 5) + "'",
    "trapped, exit 0": "'" + helper("zero.py", trap % 0) + "'",
    "ignored": "'" + helper("ign.py", "import signal, time\nsignal.signal(signal.SIGINT, signal.SIG_IGN)\ntime.sleep(3.5)\n") + "'",
}
# the interpreter's own exit code, told by a parent that Ctrl+C does not end
parent = os.path.join(d, "parent.py")
open(parent, "w").write("import signal, subprocess, sys\nsignal.signal(signal.SIGINT, signal.SIG_IGN)\n"
                        "print('EXIT %#x' % (subprocess.call(sys.argv[1:]) & 0xffffffff), flush=True)\n")
ansi = re.compile(r"\x1b\][^\x07]*(\x07|\x1b\\)|\x1b\[[0-9;?]*[ -/]*[@-~]|\x1b.")
for name, command in commands.items():
    if len(sys.argv) > 3 and name != sys.argv[3]: continue
    prog = os.path.join(d, "p.rex")
    open(prog, "w").write("signal on halt\nsay 'go'\n" + command + "\nsay 'no rc='rc\nsay 'no2'\nsay 'END'\nexit\n"
                          "halt: say 'HALT' sigl 'rc='rc\nsay 'END'\n")
    seen = collections.Counter()
    for i in range(times):
        p = PtyProcess.spawn([py, parent, rexx, prog], dimensions=(50, 200))
        out = []
        def reader():
            try:
                while True: out.append(p.read(4096))
            except Exception: pass
        threading.Thread(target=reader, daemon=True).start()
        text = lambda: ansi.sub("", "".join(out))
        def upto(words, seconds):
            end = time.time() + seconds
            while time.time() < end:
                if any(w in text() for w in words): return True
                time.sleep(.02)
            return False
        started = upto(["go"], 60)
        time.sleep(float(os.environ.get("DELAY", "1.5")))
        p.write("\x03")
        upto(["END", "Error", "EXIT"], 15)
        time.sleep(.4)
        t = [l.strip() for l in text().replace("^C", "").splitlines() if l.strip()]
        seen[(" | ".join(t) if started else "NOT STARTED " + repr(t)).replace(d, "")] += 1
        try: p.terminate(force=True)
        except OSError: pass               # it has just ended
    print("==", name)
    for k, n in seen.most_common(): print("  %3d  %s" % (n, k))
    sys.stdout.flush()
