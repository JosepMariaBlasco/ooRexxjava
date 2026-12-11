/* tilde.rex -- what a name that starts with ~ means on Windows.
 *
 * Safe anywhere: it qualifies names and asks whether they exist; it changes
 * directory only into a new directory of its own under the current directory
 * (and to whatever `directory('~')` and `cd ~` choose, from where it comes
 * back at once), and makes there a directory named ~, which it removes.
 *
 * The output is one fact per line, with the current directory as <cwd>, the
 * scratch directory as <scratch>, USERPROFILE as <profile> and HOME as <home>,
 * so that native ooRexx and the hosted builds can be compared line by line.
 */
parse source . . me
cwd = directory()
profile = value("USERPROFILE", , "ENVIRONMENT")
home = value("HOME", , "ENVIRONMENT")
scratch = "\\none"
say "#" me
parse version v; say "# version" v
say "# platform" .RexxInfo~platform
say "# USERPROFILE set:" (profile \== "") "HOME set:" (home \== "") -
  "HOME = USERPROFILE:" (home == profile)

names = .array~of("~", "~\x", "~/x", "~x", "~user", "~user\x", "a\~", "~.", "~\")

call facts "before a directory named ~ exists"

dir = "tilde-scratch"
if .File~new(dir)~exists then do
  say "STOP:" dir "already exists here"
  exit 1
end
call SysMkDir dir
call directory dir
scratch = directory()

call changes "in <scratch>, no ~ there"
say "SysMkDir ~" SysMkDir("~")
call facts "in <scratch>, with a directory ~"
call changes "in <scratch>, with a directory ~"
say "SysRmDir ~" SysRmDir(scratch"\~")
call directory cwd
say "SysRmDir scratch" SysRmDir(dir)
exit 0

facts: procedure expose names cwd scratch profile home
  use arg title
  say "## qualify," title
  do n over names
    say show(n) "->" show(qualify(n))
  end
  say "## .File (absolutePath, exists, isDirectory)," title
  do n over names
    f = .File~new(n)
    say show(n) "->" show(f~absolutePath) f~exists f~isDirectory
  end
  say "## stream query exists, SysFileExists, SysIsFileDirectory," title
  do n over names
    say show(n) "->" show(stream(n, "c", "query exists")) SysFileExists(n) SysIsFileDirectory(n)
  end
  say "## filespec (D P N)," title
  do n over names
    say show(n) "->" show(filespec("D", n)) show(filespec("P", n)) show(filespec("N", n))
  end
  return

/* where directory('~') and the commands cd ~ go, coming back each time */
changes: procedure expose cwd scratch profile home
  use arg title
  say "## directory and cd," title
  here = directory()
  say "directory('~') ->" show(directory("~")) "now" show(directory())
  call directory here
  say "directory('~\') ->" show(directory("~\")) "now" show(directory())
  call directory here
  do c over .array~of("cd ~", "cd ~\", "cd ~/")
    address cmd c
    say show(c) "rc" rc "now" show(directory())
    call directory here
  end
  return

show: procedure expose cwd scratch profile home
  use arg s
  if scratch \== "\\none" then s = changestr(scratch, s, "<scratch>")
  s = changestr(cwd, s, "<cwd>")
  if profile \== "" then s = changestr(profile, s, "<profile>")
  if home \== "" then s = changestr(home, s, "<home>")
  return "["s"]"
