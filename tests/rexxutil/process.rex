parse source s .; say "source" s
do o over "PID","PPID","PGID","PPRIO","PTIME","PMEM","PSWAPS","PRCVDSIG","TID","x"
  say o q(o)
end
say "ps:" ; "ps -o pid,ppid,pgid,ni -p" SysQueryProcess("PID")
say "prio -5:" SysSetPriority(0,-5) q("PPRIO") " 0:" SysSetPriority(0,0) q("PPRIO") " 5:" SysSetPriority(,5) q("PPRIO") " 99:" SysSetPriority(,-99) q("PPRIO")
t=time("E"); do while time("E")<2; end; say "after 2 s busy" q("PTIME")
say "key on no terminal" "["c2x(SysGetKey("NOECHO"))"]"
call RxFuncAdd 'SysUmask','rxunixsys','SysUmask'; say "umask" SysUmask(18)
call SysMkDir "d1"; call lineout "f1","x"; call lineout "f1"; "stat -c '%a %n' d1 f1; rm -r d1 f1"
do f over "SysFork", "SysWait", "SysLinVer", "SysCreatePipe"; say f rxfuncquery(f); end
say SysGetErrorText(2) "|" SysGetErrorText(13)
exit
q: signal on syntax; return SysQueryProcess(arg(1)); syntax: return "SYNTAX" condition("O")~code
