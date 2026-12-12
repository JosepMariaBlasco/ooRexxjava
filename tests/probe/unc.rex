/* UNC names on Windows: the current directory and the operations on files under
   \\localhost\C$. A measurement, not a check: run it with native ooRexx and with
   rexxj (windows-probe.yml), with and without REXXJ_PREOPEN=\\localhost\C$\, and
   compare. Keyword/ADDRESS's test_command_drive_windows_only does its first steps. */
signal on syntax
say "start:" directory()
drive = filespec("drive", directory())
unc = "\\localhost\C$"

r = directory(unc"\")
say "directory(unc\):" r
say "directory():" directory()
say "drive:" "["filespec("drive", directory())"]"
say "qualify('Windows'):" qualify("Windows")
say "relative exists:" stream("Windows\win.ini", "c", "query exists")
say "absolute exists:" stream(unc"\Windows\win.ini", "c", "query exists")

r = directory("Windows")
say "directory('Windows'), relative:" r
say "directory() after:" directory()
r = directory("..")
say "directory('..'):" r

rc = SysFileTree(unc"\Windows\win.*", "f.", "FO")
say "SysFileTree absolute:" rc f.0 f.1
rc = SysFileTree("Windows\win.*", "g.", "FO")
say "SysFileTree relative:" rc g.0 g.1

tmp = value("TEMP", , "ENVIRONMENT")
if tmp~left(2)~upper == "C:" then tmp = unc || tmp~substr(3)
d = tmp"\orx-unc-probe"
say "dir:" d
say "SysMkDir:" SysMkDir(d)
say "SysIsFileDirectory:" SysIsFileDirectory(d)
f = d"\a.txt"
say "lineout:" lineout(f, "hello") stream(f, "c", "close")
say "linein:" linein(f) stream(f, "c", "close")
say "SysFileMove:" SysFileMove(f, d"\b.txt")
say "b exists:" stream(d"\b.txt", "c", "query exists")
say "SysFileDelete:" SysFileDelete(d"\b.txt")
say "SysRmDir:" SysRmDir(d)

(drive)
say "command" drive": rc" rc
say "directory() after" drive":" directory()
say "drive:" filespec("drive", directory())
exit

syntax:
  say "SYNTAX" condition("o")~code "line" sigl":" condition("o")~message
  exit
