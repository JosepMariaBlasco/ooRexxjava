/* Links, junctions and files in use on Windows, what rexxutil.rex leaves out. */
/* Run it with native ooRexx (windows-native.yml, "program") and with rexxj    */
/* (windows-probe.yml, "script"), and compare.                                 */
call RxFuncAdd "SysLoadFuncs", "RexxUtil", "SysLoadFuncs"; call SysLoadFuncs
d = "links-scratch" || .RexxInfo~platform~word(1)                    -- a new directory, left behind at the end
if SysFileExists(d) then do; say d "exists: remove it first"; exit 1; end
call SysMkDir d; home = directory(); call directory d

call put "A", "hello"; call put "ro", "read-only"; address system "attrib +r ro"
call SysMkDir "dir"; call put "dir\inside", "x"; call SysMkDir "gone"
address system "mklink link A >nul"; address system "mklink tofile ro >nul"
address system "mklink broken none >nul"; address system "mklink /d dirlink dir >nul"
address system "mklink /d dirbroken nodir >nul"
address system "mklink /j junction dir >nul"; address system "mklink /j deadj gone >nul"
call SysRmDir "gone"

say "## what each one is: exists, file, directory, link; .File"
do n over "A", "ro", "dir", "link", "tofile", "broken", "dirlink", "dirbroken", "junction", "deadj", "junction\inside"
  f = .File~new(n)
  say left(n, 16) SysFileExists(n) SysIsFile(n) SysIsFileDirectory(n) SysIsFileLink(n) "-" f~exists f~isFile f~isDirectory
end
say "## trees"
do o over "BO", "FO", "DO", "BSO", "FSO", "DSO"
  call SysFileTree "*", "t.", o
  l = ""; do i = 1 to t.0; l = l substr(t.i, length(directory()) + 2); end
  say left(o, 4) t.0":"l
end

say "## copies of links"
say "link" SysFileCopy("link", "c1") "broken" SysFileCopy("broken", "c2") "to broken" SysFileCopy("A", "broken") "junction" SysFileCopy("junction", "c3") "none now" SysFileExists("none")
call SysFileDelete "none"
address system "mklink farlink no\x >nul"
say "broken, no directory" SysFileCopy("farlink", "c4") "directory link, broken" SysFileCopy("dirbroken", "c5") "over read-only" SysFileCopy("A", "ro") "via a link" SysFileCopy("A", "tofile") "farlink deleted" SysFileDelete("farlink")
address system "mklink far1 no\x >nul"; address system "mklink far2 far1 >nul"; address system "mklink far3 A\x >nul"
address system 'mklink far4 "'directory()'\no\x" >nul'; address system "mklink near1 broken >nul"; address system "mklink near2 dir\none >nul"
say "to a link to no directory" SysFileCopy("far2", "c6") "a file as a directory" SysFileCopy("far3", "c6") "absolute" SysFileCopy("far4", "c6") "to a broken link" SysFileCopy("near1", "c6") "in a directory" SysFileCopy("near2", "c6") "onto them" SysFileCopy("A", "far1") SysFileCopy("A", "far2")
do n over "far1", "far2", "far3", "far4", "near1", "near2"; call SysFileDelete n; end
say "move" SysFileMove("dirbroken", "dirbroken2") SysFileMove("dirbroken2", "dirbroken") "chdir [" || directory("dirbroken") || "] [" || directory("deadj") || "]"
call directory home"\"d

say "## files in use"
s = .stream~new("A"); say "reading:" s~open("read")
say "copy from" SysFileCopy("A", "u1") "copy over" SysFileCopy("ro", "A") "via link" SysFileCopy("link", "u2") "delete" SysFileDelete("A") "delete the link" SysFileDelete("link")
s~close; say "closed: size" chars("A"); call charout "A"; call stream "A", "c", "close"
s = .stream~new("w"); say "writing:" s~open("write replace"); s~lineout("y")
say "copy from" SysFileCopy("w", "u3") "copy over" SysFileCopy("A", "w") "delete" SysFileDelete("w")
s~close; say "closed: delete" SysFileDelete("w")

say "## deletion"
do n over "broken", "broken", "tofile", "dirbroken", "deadj", "dirlink", "junction", "ro"
  say left(n, 10) SysFileDelete(n)
end
say "what they named:" SysFileExists("ro") SysFileExists("dir\inside")
say "rmdir" SysRmDir("junction") SysRmDir("dirlink") SysRmDir("deadj") SysRmDir("dirbroken") "target" SysFileExists("dir\inside")

address system "mklink f1 A >nul"; address system "mklink f2 none >nul"; address system "mklink /j j dir >nul"
say ".File~delete" .File~new("f1")~delete .File~new("f2")~delete .File~new("j")~delete "target" SysFileExists("dir\inside") SysFileExists("A")
call directory home
exit 0

put: procedure
  call charout arg(1), arg(2); call charout arg(1)
  return
