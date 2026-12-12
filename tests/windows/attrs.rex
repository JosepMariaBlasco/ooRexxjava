/* attrs.rex: SysFileTree's attribute column and its masks, and           */
/* .File~isHidden, for files and directories whose attributes attrib sets. */
/* To compare native Windows with a hosted build on Windows (Node, JAVA):  */
/* only the attribute column and the name are printed, line by line.       */
parse source sys .
say "platform:" sys .RexxInfo~platform "separator:" .File~separator
sep = .File~separator
d = .File~new(.File~temporaryPath)~absolutePath || sep || "orx-attrs-" || random(1, 99999)
call SysMkDir d
files = "plain hidden readonly system noarchive hiddenreadonly"
do n over files~makeArray(" ")
  call lineout d || sep || n".txt", "x"
  call lineout d || sep || n".txt"
end
call SysMkDir d || sep || "dir"
call SysMkDir d || sep || "hiddendir"
set = .array~of("+h hidden.txt", "+r readonly.txt", "+s system.txt", ,
                "-a noarchive.txt", "+h +r hiddenreadonly.txt", "+h hiddendir")
do s over set
  name = word(s, words(s)); flags = subword(s, 1, words(s) - 1)
  'attrib' flags '"'d || sep || name'"'
  if rc \= 0 then say "attrib" s "rc" rc
end

say "-- SysFileTree B (attribute, name)"
call show "B", "*****"
say "-- SysFileTree FL"
call show "FL", "*****"
masks = .array~of("**+**", "**-**", "***+*", "***-*", "****+", "+****", "-****", "*+***", "*-***")
do m over masks
  say "-- SysFileTree B mask" m
  call show "B", m
end

say "-- .File~isHidden, ~isDirectory"
do n over (files" dir hiddendir")~makeArray(" ")
  f = .File~new(d || sep || n || (n~pos("dir") = 0)~?(".txt", ""))
  say left(f~name, 20) f~isHidden f~isDirectory
end

-- clean up (attributes off first)
do n over files~makeArray(" ")
  'attrib -h -r -s "'d || sep || n'.txt"'
end
'attrib -h "'d || sep || 'hiddendir"'
do n over files~makeArray(" ")
  call SysFileDelete d || sep || n".txt"
end
call SysRmDir d || sep || "dir"
call SysRmDir d || sep || "hiddendir"
call SysRmDir d
exit

show: procedure expose d sep
  use arg options, mask
  rc = SysFileTree(d || sep || "*", "f.", options, mask)
  if rc \= 0 then say "  SysFileTree rc" rc
  lines = .array~new
  do i = 1 to f.0
    -- date time size attributes name: the last two
    parse var f.i . . . attr name
    lines~append(left(attr, 12) substr(name, lastpos(sep, name) + 1))
  end
  do l over lines~sort
    say "  "l
  end
  say "  ("f.0")"
  return
