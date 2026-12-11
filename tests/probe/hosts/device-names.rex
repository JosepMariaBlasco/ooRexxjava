/* device-names.rex -- Windows device names (NUL, CON, COM1...) as file names.
 *
 * Safe anywhere: it qualifies names and asks whether they exist; it writes
 * only to NUL-like names, inside a new directory of its own under the current
 * directory, and lists that directory afterwards (a file named NUL there means
 * that a write meant for the device made a file).  It never opens CON, AUX,
 * PRN, COMn or LPTn.
 *
 * The output is one fact per line, with the current directory as <cwd>, so
 * that native ooRexx and the hosted builds can be compared line by line.
 */
parse source . . me
cwd = directory()
say "#" me
parse version v; say "# version" v
say "# platform" .RexxInfo~platform

drive = left(cwd, 2)
names = .array~of(-
  "NUL", "nul", "Nul", "NUL:", "nul:", "NUL.", "NUL ", "NUL .", "nul.txt", "nul.tar.gz", -
  "NUL\x", "dir\NUL", "dir\nul.txt", drive"\dir\NUL", "\\server\share\NUL", -
  "CON", "AUX", "PRN", "COM1", "COM9", "COM0", "COM10", "LPT1", "LPT9", "LPT0", -
  "CONIN$", "CONOUT$", "CLOCK$", "NULL", "xNUL", "NULx", -
  "\\.\NUL", "\\.\COM1", "\\?\"drive"\dir\NUL")

say "## qualify"
do n over names
  say show(n) "->" show(qualify(n))
end

say "## .File (absolutePath, name, exists, isFile, isDirectory)"
do n over names
  f = .File~new(n)
  say show(n) "->" show(f~absolutePath) show(f~name) f~exists f~isFile f~isDirectory
end

say "## stream query exists"
do n over names
  say show(n) "->" show(stream(n, "c", "query exists"))
end

say "## filespec (D P N E)"
do n over names
  say show(n) "->" show(filespec("D", n)) show(filespec("P", n)) -
    show(filespec("N", n)) show(filespec("E", n))
end

/* writes to NUL-like names, from inside a scratch directory */
dir = "device-names-scratch"
if .File~new(dir)~exists then do
  say "STOP:" dir "already exists here"
  exit 1
end
call SysMkDir dir
call directory dir
scratch = directory()
call SysMkDir "sub"
say "## written (charout, then stream close)"
do n over .array~of("NUL", "nul", "NUL:", "NUL.", "NUL ", "nul.txt", "sub\NUL", "sub\nul.txt")
  rc = charout(n, "x")
  say show(n) "charout" rc "state" stream(n, "s") "close" stream(n, "c", "close")
end
say "## lineout to NUL"
say show("NUL") "lineout" lineout("NUL", "a line") "close" stream("NUL", "c", "close")
say "## listed (a file named NUL here was made by a write meant for the device)"
call listDir scratch
say "## deleted"
rc = SysFileTree(scratch"\*", "f.", "FSO")
do i = 1 to f.0
  say show(changestr(scratch"\", f.i, "")) "SysFileDelete" SysFileDelete(f.i)
end
say "SysRmDir sub" SysRmDir(scratch"\sub")
call listDir scratch
call directory cwd
say "SysRmDir scratch" SysRmDir(dir)
exit 0

listDir: procedure
  use arg scratch
  rc = SysFileTree(scratch"\*", "f.", "BSO")
  list = .array~new
  do i = 1 to f.0
    list~append("["changestr(scratch"\", f.i, "")"]")
  end
  say "files:" list~sort~makeString("L", " ")
  return

show: procedure expose cwd
  use arg s
  return "["changestr(cwd, s, "<cwd>")"]"
