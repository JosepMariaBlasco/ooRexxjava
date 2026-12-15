/* rexxutil-core.rex: oorexxwasm's wasm-rexxutil-probe.rex (oorexx-bridges, topics/host-info-packages/), without SysGetKey (native Windows waits for the console there), and, under JAVA, without
   the named event semaphore: RexxUtil's semaphore functions are deprecated (rexxref C.2.1;
   .EventSemaphore and .MutexSemaphore replace them), and JAVA does not support their names
   (no sem_open in WASI): the user's decision, 15/12/2026. */
/* ruprobe.rex: what the core RexxUtil functions that cannot be taken for   */
/* granted on a host answer.  One fact per line; every probe on its own.    */
parse source s; say "source                |" s
call p "SysVersion",            "return SysVersion()"
call p "SysUtilVersion",        "return SysUtilVersion()"
call p "SysLinVer",             "return SysLinVer()"
call p "SysQueryProcess PID",   "return SysQueryProcess('PID')"
call p "SysQueryProcess PPID",  "return SysQueryProcess('PPID')"
call p "SysQueryProcess TID",   "return SysQueryProcess('TID')"
call p "SysQueryProcess PGID",  "return SysQueryProcess('PGID')"
call p "SysQueryProcess PPRIO", "return SysQueryProcess('PPRIO')"
call p "SysQueryProcess PTIME", "return SysQueryProcess('PTIME')"
call p "SysQueryProcess PMEM",  "return SysQueryProcess('PMEM')"
call p "SysQueryProcess RMEM",  "return SysQueryProcess('RMEM')"
call p "SysQueryProcess PSWAPS","return SysQueryProcess('PSWAPS')"
call p "SysSetPriority 0,0",    "return SysSetPriority(0, 0)"
call p "SysSetPriority 0,5",    "return SysSetPriority(0, 5)"
call p "SysFork",               "pid = SysFork(); if pid == 0 then exit 0; return pid"
call p "SysWait",               "return SysWait()"
call p "SysCreatePipe",         "return SysCreatePipe()"
call p "SysCreatePipe write/read", "parse value SysCreatePipe() with r w; s = .stream~new('HANDLE:'w); return r w"
call p "SysGetErrorText 2",     "return SysGetErrorText(2)"
call p "SysGetErrorText 13",    "return SysGetErrorText(13)"
call p "SysGetMessage",         "return SysGetMessage(1)"
call p "SysGetMessageX",        "return SysGetMessageX(1, 1)"
call p "SysFormatMessage",      "return SysFormatMessage('a %1 b', .array~of('x'))"
call p "SysSleep 0.2",          "t = time('E'); call SysSleep 0.2; return format(time('E') - t, , 1)"
call p "SysCls",                "return SysCls()"
call p "SysTempFileName",       "return SysTempFileName('orx???.tmp')"
call p "SysSearchPath PATH sh", "return SysSearchPath('PATH', 'sh')"
call p "SysMkDir/SysRmDir",     "return SysMkDir('ru-d') SysRmDir('ru-d')"
call p "SysFile set/get time",  "call lineout 'ru-f', 'x'; call lineout 'ru-f'; r = SysSetFileDateTime('ru-f', '2020-01-02', '03:04:06') SysGetFileDateTime('ru-f', 'W'); call SysFileDelete 'ru-f'; return r"
call p "SysIsFileLink",         "return SysIsFileLink('/proc/self/exe') SysIsFileLink('.')"
call p "SysFileTree attrs",     "call SysFileTree '.', 'f.', 'D'; return f.0 f.1"
call p "event sem (unnamed)",   "h = SysCreateEventSem(); r = SysPostEventSem(h) SysWaitEventSem(h, 100) SysResetEventSem(h) SysWaitEventSem(h, 100) SysCloseEventSem(h); return (h \== '') r"
if s~word(1) == "JAVA" then say "event sem (named)"~left(22)"| skipped under JAVA: deprecated (rexxref C.2.1), not supported"
else call p "event sem (named)",     "h = SysCreateEventSem('ruprobe'); h2 = SysOpenEventSem('ruprobe'); r = (h \== '') (h2 \== '') (h == h2); call SysCloseEventSem h; return r"
call p "mutex sem (unnamed)",   "h = SysCreateMutexSem(); r = SysRequestMutexSem(h, 100) SysReleaseMutexSem(h) SysCloseMutexSem(h); return (h \== '') r"
call p "macrospace",            "call lineout 'ru-m.rex', 'return 42'; call lineout 'ru-m.rex'; r = SysAddRexxMacro('RUM', 'ru-m.rex') SysQueryRexxMacro('RUM') rum() SysDropRexxMacro('RUM'); call SysFileDelete 'ru-m.rex'; return r"
call p "SysLoadFuncs",          "return '['SysLoadFuncs()']' '['SysDropFuncs()']'"
call p "SysDumpVariables",      "return SysDumpVariables('ru-v.txt') SysFileExists('ru-v.txt') SysFileDelete('ru-v.txt')"
call p "RxFuncAdd rxunixsys",   "return RxFuncAdd('SysGetpid', 'rxunixsys', 'SysGetpid')"
call p "loadLibrary rxunixsys", "return .context~package~loadLibrary('rxunixsys')"
call p "value env HOME",        "return value('HOME', , 'ENVIRONMENT')"
call p "userid()",              "return userid()"
call p "time zone offset",      "return time('O')"
exit
p: procedure
  use arg name, code
  signal on syntax name bad
  signal on notready name bad
  interpret "r = pp()"
  say name~left(22)"|" r
  return
  pp: interpret code
bad:
  o = condition("O")
  if o == .nil then say name~left(22)"!!" condition("C") condition("D")
  else say name~left(22)"!!" o~code o~message~left(70)
  return
