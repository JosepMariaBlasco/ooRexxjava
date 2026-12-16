/* LINES() and CHARS() of the standard input: a file, a pipe, a pipe whose writer is   */
/* slow, nothing. Run it with native ooRexx (windows-native.yml, "program") and with   */
/* rexxj (windows-probe.yml): under JAVA each case goes through a JVM of its own, then */
/* a warm one (rexxjs.exe).                                                            */
parse source . . me; parse version v
dir = filespec("L", me); rexx = '"'.RexxInfo~executable'"'; child = '"'dir'lines-child.rex"'
in = "lines-in.txt"; call SysFileDelete in
do i = 1 to 2000; call lineout in, "line" i; end; call lineout in
modes = .array~of(""); if .RexxInfo~platform == "JAVA" then modes = .array~of("", "1")
do server over modes
  call value "REXXJ_SERVER", server, "ENVIRONMENT"
  if server \== "" then say "-- warm"
  call case "file",         rexx child '<' in
  call case "empty",        rexx child '< nul'
  call case "pipe",         'type' in '|' rexx child
  call case "slow pipe",    '(ping -n 4 127.0.0.1 >nul & type' in') |' rexx child
  call case "two parts",    '(echo one& ping -n 4 127.0.0.1 >nul & echo two) |' rexx child
  call case "silent pipe",  '(ping -n 2 127.0.0.1 >nul) |' rexx child
end
call SysFileDelete in
if modes~items = 2 then address system '"'filespec("L", .RexxInfo~executable)'rexxjs.exe" --orx-server-stop'
exit 0

case: parse arg name, command
  o = .array~new; e = .array~new
  address system command with output using (o) error using (e)
  say left(name, 12) o~makeString("L", " / ") e~makeString("L", " / ")
  return
