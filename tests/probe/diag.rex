/* diag.rex: a few facts about the host, to look at (not a test) */
call fact '.RexxInfo~executable'
call fact '.RexxInfo~libraryPath'
call fact 'address()'
do n over .array~of('PWD', 'HOME', 'USERPROFILE', 'TEMP', 'TMPDIR', 'ComSpec', 'COMSPEC', 'PATHEXT', 'OS')
  say 'env' n '= ['value(n, , 'ENVIRONMENT')']'
end
path = value('PATH', , 'ENVIRONMENT')
say 'PATH has' path~makeArray(.File~pathSeparator)~items 'entries; the first: ['path~makeArray(.File~pathSeparator)[1]']'
call fact '.File~searchPath("cmd.exe")'
call fact 'SysSearchPath("PATH", "cmd.exe")'
call fact '.File~temporaryPath'
call fact '.File~listRoots~items'
call fact 'stream("C:\Windows\System32\cmd.exe", "C", "QUERY EXISTS")'
call fact 'SysFileTree("C:\Windows\*.exe", "t.", "FO")'
call fact 'directory("C:\Windows")'
call fact 'directory()'
call fact 'qualify("D:")'
call fact 'qualify("system32\..\x")'
call fact 'directory("D:")'
call fact 'directory()'
'echo hello from the shell'
say 'rc' rc
'cd'
say 'rc' rc
address system 'echo %OS% %CD%' with output stem o.
say 'rc' rc 'lines' o.0 '['o.1']'
'nosuchcommand_xyz'
say 'rc' rc
address path 'cmd.exe /c echo by path'
say 'rc' rc
'set ORXDIAG=1'
say 'rc' rc
exit 0
fact:
  parse arg e
  signal on syntax
  interpret 'v =' e
  say e '= ['v~string']'
  return
syntax:
  say e 'raises' condition('O')~code
  return
