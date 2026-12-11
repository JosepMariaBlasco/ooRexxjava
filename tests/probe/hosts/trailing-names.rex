/* trailing-names.rex -- names that end in a period or a space, on Windows.
 *
 * Safe anywhere: it only qualifies names, and creates, lists and deletes a
 * few files inside a new directory of its own under the current directory.
 *
 * Windows trims a period or a space at the end of a name when it normalizes
 * a path (GetFullPathName and every API that opens a file), unless the name
 * starts with \\?\.  The output is one fact per line, with the current
 * directory as <cwd>, so that native ooRexx and the hosted builds can be
 * compared line by line.
 */
parse source . . me
cwd = directory()
say "#" me
parse version v; say "# version" v
say "# platform" .RexxInfo~platform

drive = left(cwd, 2)
names = .array~of(-
  "noext.", "a ", "a. ", "a .", "a..", "a...", "...", "a. . .", "a.b.", " a", ".a", -
  "a b", "d.\x", "d..\x", "d...\x", "d \x", "d. \x", "d .\x", -
  "x\a.\", "x\a \", "x\a .\", "x\a\.", "x\a\..", "x\a\ ", "x\a\ .", "x\a\. ", -
  "a.\..\b", "a .\..", ".\a.", "a/b./c.", -
  drive"\t\a.", drive"\t\a ", "\t\a.", "\\server\share\a.", "\\server\share\d.\a ", -
  "\\?\"drive"\t\a.", "\\?\"drive"\t\a ")

say "## qualify"
do n over names
  say show(n) "->" show(qualify(n))
end

say "## .File"
do n over names
  f = .File~new(n)
  say show(n) "->" show(f~absolutePath) "name" show(f~name)
end

say "## filespec (D P N E)"
do n over names
  say show(n) "->" show(filespec("D", n)) show(filespec("P", n)) -
    show(filespec("N", n)) show(filespec("E", n))
end

/* files: written with the trailing characters, then listed as they are */
dir = "trailing-names-scratch"
if .File~new(dir)~exists then do
  say "STOP:" dir "already exists here"
  exit 1
end
call SysMkDir dir
created = .array~of("f1.", "f2 ", "f3. .", "f4..", "d5.\f5")
call SysMkDir dir"\d5."
say "## created (SysMkDir" show("d5.") "rc" result")"
do n over created
  p = dir"\"n
  call charout p, "x"
  say show(n) "stream state" stream(p, "c", "close") -
    "query exists" show(stream(p, "c", "query exists"))
end
say "## listed"
call listDir dir
say "## lookup by the plain names"
do n over .array~of("f1", "f2", "f3", "f4", "d5\f5")
  p = dir"\"n
  say show(n) "exists" .File~new(p)~exists "query exists" show(stream(p, "c", "query exists"))
end
say "## deleted by the names they were created with"
do n over created
  say show(n) "SysFileDelete" SysFileDelete(dir"\"n)
end
say "SysRmDir" show("d5.") SysRmDir(dir"\d5.")
call listDir dir
say "SysRmDir scratch" SysRmDir(dir)
exit 0

listDir: procedure
  use arg dir
  rc = SysFileTree(dir"\*", "f.", "BO")
  list = .array~new
  do i = 1 to f.0
    list~append(show(changestr(directory()"\"dir"\", f.i, "")))
  end
  say "files:" list~sort~makeString("L", " ")
  return

show: procedure expose cwd
  use arg s
  return "["changestr(cwd, s, "<cwd>")"]"
