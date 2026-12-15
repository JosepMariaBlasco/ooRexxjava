/* rexxutil.rex -- RexxUtil on a Windows host, one fact per line, so that
 * native ooRexx and the hosted builds can be compared line by line.
 *
 * Which of the 87 functions (Windows', Unix's and the common ones) exist, and
 * what those that depend on the system answer.  What changes from run to run
 * is shown as <cwd>, or as a check (1 or 0).  Safe: it works in a new
 * directory of its own under the current one, sets its own priority only, and
 * never calls SysShutDownSystem, SysSwitchSession, SysWinSetDefaultPrinter,
 * SysVolumeLabel's kin that write, or (natively, where it waits for the
 * console) SysGetKey.
 */
parse version v; say "# version" v
say "# platform" .RexxInfo~platform
hosted = wordpos(.RexxInfo~platform~upper, "NODE JAVA BROWSER") > 0
cwd = directory()

say "## registered"
names = "RxWinExec SysAddRexxMacro SysBootDrive SysClearRexxMacroSpace",
  "SysCloseEventSem SysCloseMutexSem SysCls SysCreateEventSem",
  "SysCreateMutexSem SysCreatePipe SysCurPos SysCurState SysDriveInfo",
  "SysDriveMap SysDropRexxMacro SysDumpVariables SysFileCopy SysFileDelete",
  "SysFileExists SysFileMove SysFileSearch SysFileSystemType SysFileTree",
  "SysFork SysFormatMessage SysFromUnicode SysGetErrorText",
  "SysGetFileDateTime SysGetKey SysGetLongPathName SysGetMessage",
  "SysGetMessageX SysGetShortPathName SysIni SysIsFile SysIsFileCompressed",
  "SysIsFileDirectory SysIsFileEncrypted SysIsFileLink",
  "SysIsFileNotContentIndexed SysIsFileOffline SysIsFileSparse",
  "SysIsFileTemporary SysLinVer SysLoadFuncs SysLoadRexxMacroSpace SysMkDir",
  "SysOpenEventSem SysOpenMutexSem SysPostEventSem SysPulseEventSem",
  "SysQueryProcess SysQueryRexxMacro SysReleaseMutexSem",
  "SysReorderRexxMacro SysRequestMutexSem SysResetEventSem SysRmDir",
  "SysSaveRexxMacroSpace SysSearchPath SysSetFileDateTime SysSetPriority",
  "SysShutDownSystem SysSleep SysStemCopy SysStemDelete SysStemInsert",
  "SysStemSort SysSwitchSession SysSystemDirectory SysTempFileName",
  "SysTextScreenRead SysTextScreenSize SysToUnicode SysUtilVersion",
  "SysVersion SysVolumeLabel SysWait SysWaitEventSem SysWaitNamedPipe",
  "SysWinDecryptFile SysWinEncryptFile SysWinGetDefaultPrinter",
  "SysWinGetPrinters SysWinSetDefaultPrinter SysWinVer SysDropFuncs"
do n over names~makeArray(" ")
  say n (rxfuncquery(n) == 0)
end

say "## process"
say "PID a number" datatype(SysQueryProcess("PID"), "W") "the default" (SysQueryProcess() == SysQueryProcess("PID"))
do o over "PPID", "TID", "PGID", "PPRIO", "TPRIO", "PSWAPS", "PRCVDSIG", "nonsense"
  call fact "SysQueryProcess", o
end
before = processTime()
call time "R"; do while time("E") < 2; end
after = processTime()
say "PTIME grows by about the 2 s of a busy loop" (after - before > 1 & after - before < 4)
say "TTIME registered option" query("TTIME")~word(1)
m = query("PMEM"); say "PMEM words" words(m) "first" word(m, 1) "a number over 1000" (datatype(m~word(words(m)), "W") & m~word(words(m)) > 1000)
m = query("RMEM"); say "RMEM words" words(m) "first" word(m, 1)
do p over .array~of(0, "normal"), .array~of(0, 5), .array~of("REGULAR", 0), .array~of("IDLE", -15), .array~of("REGULAR", "x"), .array~of("REGULAR", 0)
  call fact "SysSetPriority", p[1], p[2]
  say "  then PPRIO" query("PPRIO")
end

say "## system"
address system "ver" with output stem ver.
do i = 1 to ver.0; if ver.i \= "" then parse var ver.i "Version " number "]"; end
say "SysVersion holds VER's number" (pos(number~makeArray(".")~section(1, 3)~toString(, "."), SysVersion()) > 0) words(SysVersion())
say "SysVersion's first word" SysVersion()~word(1)
say "SysUtilVersion" SysUtilVersion()
say "userid is %USERNAME%" (userid()~upper == value("USERNAME", , "ENVIRONMENT")~upper)

say "## error texts"
do e = 0 to 40; say e SysGetErrorText(e); end
do e over 80, 87, 112, 123, 145, 183, 206, 267, 1314, 2, -1, 99999; say e SysGetErrorText(e); end

dir = "rexxutil-scratch"
if SysFileExists(dir) then do; say "STOP:" dir "already exists here"; exit 1; end
call SysMkDir dir; call directory dir; scratch = directory()

say "## directories"
say "SysMkDir new, again, no parent, bad name, reserved" SysMkDir("m") SysMkDir("m") SysMkDir("no\such") SysMkDir("a?b") SysMkDir("NUL")
call put "m\f", "x"
say "SysRmDir not empty, then empty, again, a file" SysRmDir("m") SysFileDelete("m\f") SysRmDir("m") SysRmDir("m")
call put "plain", "x"; say "SysRmDir a file" SysRmDir("plain") "SysMkDir over a file" SysMkDir("plain")
call SysMkDir "cur"; call directory "cur"; say "SysRmDir the current directory" SysRmDir("..\cur"); call directory ".."

say "## copy, move, delete"
call put "a", "hello"
say "copy" SysFileCopy("a", "b") "no source" SysFileCopy("none", "c") "itself" SysFileCopy("a", "a") "no directory" SysFileCopy("a", "no\x") "over a directory" SysFileCopy("a", "cur") "a directory" SysFileCopy("cur", "cur2") "wildcard" SysFileCopy("a*", "c") "over a file" SysFileCopy("a", "b")
say "move" SysFileMove("b", "c") "no source" SysFileMove("b", "c") "itself" SysFileMove("a", "a") "no directory" SysFileMove("a", "no\x") "over a file" SysFileMove("c", "plain") "into a directory's name" SysFileMove("a", "cur")
say "left:" listing()
call SysFileMove "c", "plain2"
say "move a to A" SysFileMove("a", "A") "left:" listing()
say "move a directory" SysFileMove("cur", "cur3") SysFileMove("cur3", "CUR3") "left:" listing()
say "delete" SysFileDelete("plain") "again" SysFileDelete("plain") "a directory" SysFileDelete("cur3") "bad name" SysFileDelete("a?b") "no directory" SysFileDelete("no\x")
call put "ro", "x"; address system "attrib +r ro"
say "read-only: delete" SysFileDelete("ro") "copy over" SysFileCopy("A", "ro") "move over" SysFileMove("plain2", "ro") "copy" SysFileCopy("ro", "ro2") attrs("ro2") "move" SysFileMove("ro", "ro3") attrs("ro3")
call put "open", "x"; s = .stream~new("open"); s~open("read"); s~charin
say "open for reading: delete" SysFileDelete("open") "move" SysFileMove("open", "open2") "copy" SysFileCopy("open2", "open3") SysFileCopy("open", "open3"); s~close

say "## what a file is"
address system "attrib +h +s ro2"
address system "mklink /j junction cur3 >nul"
address system "mklink link A >nul 2>&1"; address system "mklink /d dirlink cur3 >nul 2>&1"; address system "mklink broken none >nul 2>&1"
address system "mklink /h hard A >nul 2>&1"
do n over "A", "cur3", "junction", "link", "dirlink", "broken", "hard", "ro2", "none", "NUL", "a?b", ""
  say "'"n"' exists" try("SysFileExists", n) "file" try("SysIsFile", n) "dir" try("SysIsFileDirectory", n) "link" try("SysIsFileLink", n)
end
call SysFileTree "*", "t.", "B"
do i = 1 to t.0; say " " word(t.i, 3) word(t.i, 4) hide(subword(t.i, 5)); end
say "delete broken, link, dirlink, junction" SysFileDelete("broken") SysFileDelete("link") SysFileDelete("dirlink") SysFileDelete("junction") "rmdir junction" SysRmDir("junction") "its target" SysFileExists("cur3")
address system "attrib -h -s -r ro2"; address system "attrib -r ro3"; address system "attrib -r ro 2>nul"

say "## times"
say "set" SysSetFileDateTime("A", "2001-02-03", "04:05:06") SysGetFileDateTime("A") "W" SysGetFileDateTime("A", "W") "only date" SysSetFileDateTime("A", "2002-07-08") SysGetFileDateTime("A") "only time" SysSetFileDateTime("A", , "10:11:12") SysGetFileDateTime("A")
say "none" SysSetFileDateTime("none", "2001-02-03") SysGetFileDateTime("none") "bad date" SysSetFileDateTime("A", "2001-13-03") "1980" SysSetFileDateTime("A", "1979-12-31", "00:00:00") SysGetFileDateTime("A") "a directory" SysSetFileDateTime("cur3", "2001-02-03", "04:05:06") SysGetFileDateTime("cur3")
say "access, create" try("SysGetFileDateTime", "A", "A")~length try("SysGetFileDateTime", "A", "C")~length

say "## names and paths"
t = SysTempFileName("t????.x"); say "SysTempFileName" hide(t)~length (t~caselessPos(scratch) == 1) SysFileExists(t)
t = SysTempFileName("t????.x", "?"); say "  plain name" hide(SysTempFileName("plain"))
do n over "cmd.exe", "CMD.EXE", "cmd", "none.exe"
  say "SysSearchPath PATH" n "->" SysSearchPath("PATH", n)~upper
end
call put "here.txt", "x"
say "SysSearchPath here, C, N" hide(SysSearchPath("PATH", "here.txt")) "|" hide(SysSearchPath("PATH", "here.txt", "C")) "|" hide(SysSearchPath("PATH", "here.txt", "N")) "|" hide(SysSearchPath("NOSUCHVAR", "here.txt"))
call put "text", "one" || "0d0a"x || "Two needle" || "0d0a"x || "NEEDLE 3"
do o over "", "C", "N", "CN"
  r = SysFileSearch("needle", "text", "f.", o); say "SysFileSearch" o r f.0 "|" f.1 "|" f.2
end
say "SysFileSearch no file" SysFileSearch("x", "none", "f.")

say "## screen"
call charout , "SysCls ["; r = SysCls(); say "]" r

say "## semaphores"
h = SysCreateEventSem(); say "event" (h \== "") "wait" SysWaitEventSem(h, 200) "post" SysPostEventSem(h) "wait" SysWaitEventSem(h, 200) "again" SysWaitEventSem(h, 200) "reset" SysResetEventSem(h) "close" SysCloseEventSem(h)
h = SysCreateEventSem(, "M"); say "manual reset: post" SysPostEventSem(h) "wait" SysWaitEventSem(h, 200) SysWaitEventSem(h, 200) "close" SysCloseEventSem(h)
h = SysCreateMutexSem(); say "mutex" (h \== "") "request" SysRequestMutexSem(h, 200) SysRequestMutexSem(h, 200) "release" SysReleaseMutexSem(h) "close" SysCloseMutexSem(h)
say "open none" try("SysOpenEventSem", "w76-none") try("SysOpenMutexSem", "w76-none")

say "## Windows only"
if rxfuncquery("SysWinVer") == 0 then do
  say "SysWinVer is SysVersion" (SysWinVer() == SysVersion()) "SysBootDrive" SysBootDrive() "SysSystemDirectory" SysSystemDirectory()~upper
  say "SysFileSystemType" SysFileSystemType("C:") "SysDriveInfo words" words(SysDriveInfo("C:")) "SysDriveMap has C:" (SysDriveMap()~pos("C:") > 0)
end

call directory cwd
address system "rmdir /s /q" dir
say "scratch removed" (\SysFileExists(dir))

if hosted, rxfuncquery("SysGetKey") == 0 then do
  say "## key (hosted: empty standard input)"
  say "SysGetKey" c2x(SysGetKey("NOECHO"))
end
exit

/* a function's answer, or its error */
fact: procedure
  use arg name, a1, a2 = (.nil)
  if a2 == .nil then say name"("a1")" try(name, a1)
  else say name"("a1"," a2")" try(name, a1, a2)
  return

try: procedure
  use arg name, a1, a2 = (.nil)
  if rxfuncquery(name) \== 0 then return "(not registered)"
  signal on syntax
  if a2 == .nil then interpret "r =" name"(a1)"
  else interpret "r =" name"(a1, a2)"
  return r
syntax: return "SYNTAX" condition("O")~code

query: procedure
  return try("SysQueryProcess", arg(1))

/* seconds of processor time, from PTIME's "Kernel: h:mm:ss:mmm" and "User:" */
processTime: procedure
  parse value query("PTIME") with "Kernel:" k "User:" u
  return seconds(k) + seconds(u)

seconds: procedure
  parse value strip(arg(1)) with h ":" m ":" s ":" f
  if \datatype(h, "W") then return 0
  return h * 3600 + m * 60 + s + f / 1000

put: procedure
  call charout arg(1), arg(2); call stream arg(1), "C", "CLOSE"
  return

listing: procedure
  call SysFileTree "*", "t.", "BO"
  l = .array~new
  do i = 1 to t.0; l~append(filespec("N", t.i)); end
  return l~sort~toString(, " ")

attrs: procedure
  call SysFileTree arg(1), "t.", "B"
  if t.0 == 0 then return "(none)"
  return word(t.1, 4)

hide: procedure expose cwd
  return arg(1)~caselessChangeStr(cwd, "<cwd>")
