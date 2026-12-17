# The standard input is a regular file: CHARS(), LINES(,"C"), SEEK, QUERY, CHARIN with a start,
# a command in between. The same output with native ooRexx and with rexxj, also with
# REXXJ_SERVER=1, and with REXXJ_SERVER_RELAY=1 too, but for the case "read before" (the
# user's decision: the program begins where the file was; natively, at its beginning).
# On Windows too (python stdin-file.py ...\\rexx.cmd).
# Usage: stdin-file.py REXX...
import os, subprocess, sys, tempfile
rexx = sys.argv[1:]
d = tempfile.mkdtemp(prefix="stdin-file-")
def command(code): return "'" + '"%s" -c "import os; %s"' % (sys.executable, code) + "'; "
head = command("os.read(0, 4)")
cat = command("os.write(1, os.read(0, 99))")
lines = "uno\ndos\ntres\n"
cases = {
    "counts": ('say chars() lines() lines(,"C") lines(,"N"); say linein() chars() lines(,"C"); say charin(,,2) chars()\n'
               'n = 0; do while chars() > 0; call charin; n += 1; end; say n chars() lines() "["linein()"]"', lines),
    "all at once": ('x = charin(,,chars()); say length(x) c2x(right(x, 2)) chars()', lines),
    "query": ('call linein; do q over "SIZE", "SEEK READ CHAR", "SEEK READ LINE", "STREAMTYPE", "EXISTS", "POSITION READ CHAR"\n'
              ' say q "["stream("STDIN", "C", "QUERY" q)"]"; end; say stream("STDIN")', lines),
    "seek": ('say linein(); say stream("STDIN", "C", "SEEK =1 READ CHAR"); say linein() chars()\n'
             'say stream("STDIN", "C", "SEEK =2 READ LINE"); say linein() chars(); say stream("STDIN", "C", "SEEK <2 READ CHAR"); say chars()', lines),
    "a start": ('say charin(, 5, 3) chars(); say linein(, 1) chars(); say linein(, 3) chars() lines()', lines),
    "objects": ('say .stdin~chars .input~lines("C"); a = .stdin~arrayIn; say a~items a~lastItem; say .stdin~chars .stdin~state', lines),
    "pull": ('parse pull a; say a chars(); parse linein b; say b chars(); parse pull c; parse pull d; say c"["d"]" chars()', lines),
    "a command first": (head + 'say chars(); say linein()', lines),
    "a command after": ('say linein(); ' + cat + 'say chars()', lines),
    "a command between": ('say linein(); ' + head + 'say chars(); say linein()', lines),
    "no last newline": ('say chars() lines(,"C"); do while lines() > 0; say "<"linein()">" chars(); end', "a\nbb"),
    "CRLF": ('do while lines() > 0; say c2x(linein()) chars(); end', "a\r\nbb\r\n"),
    "empty": ('say chars() lines() lines(,"C"); say "["linein()"]" stream("STDIN")', ""),
    "one byte": ('say chars(); say charin(,,5)"|" chars()', "x"),
    "large": ('n = 0; t = chars(); do while lines() > 0; n += length(linein()) + 1; end; say t n chars()', "0123456789\n" * 60000),
    "write": ('say lineout(, "x") chars()', lines),
}
def show(name, p, f):
    r = subprocess.run(rexx + [p], stdin=f, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    print("%-18s %s" % (name, r.stdout.decode(errors="replace").replace(d, "").replace("\r\n", "\n").replace("\n", "|")), "after", f.tell() if f.seekable() else "", flush=True)
prog, data = os.path.join(d, "p.rex"), os.path.join(d, "in.txt")
for name, (program, text) in cases.items():
    open(prog, "w").write(program + "\n")
    open(data, "w", newline="").write(text)
    with open(data, "rb", buffering=0) as f: show(name, prog, f)
open(prog, "w").write('say chars() lines(,"C"); say linein() stream("STDIN", "C", "SEEK =1 READ CHAR") linein()\n')
open(data, "w", newline="").write(lines)
with open(data, "rb", buffering=0) as f:
    f.read(4)
    show("read before", prog, f)
