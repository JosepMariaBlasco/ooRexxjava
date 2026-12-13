/* names.rex -- Windows' names as the interpreter takes them: relative, absolute, on
   another drive, with / for \, Win32's \\?\ and \\.\ prefixes; directory() and back.
   A measurement, not a test: embed.ps1 runs it with rexx.cmd and in the embedded mode
   (rexxjvm.Rexx) and compares the two */
start = directory()
temp = value('TEMP', , 'ENVIRONMENT')
say 'start drive' left(start, 2) 'temp drive' left(temp, 2)
say 'qualify' (qualify('x.txt') == start'\x.txt') (qualify('..\x') == filespec('l', start)'x') ,
    (qualify('\x') == left(start, 2)'\x')
f = temp'\rexxj-names-'random(1, 99999)'.txt'
call lineout f, 'one'; call lineout f
call stream f, 'C', 'close'
do n over .array~of(f, changestr('\', f, '/'), '\\?\'f, '\\.\'f)
  e = stream(n, 'C', 'query exists')
  say 'exists' (e \== '') (e~caselessEquals(f) | e~caselessEquals('\\?\'f)) ,
      'size' stream(n, 'C', 'query size') 'linein' linein(n, 1)
  call stream n, 'C', 'close'
end
say 'File' .File~new('\\?\'f)~exists .File~new(f)~isFile .File~new(left(f, 3))~isDirectory
call SysFileTree '\\?\'f, s., 'FO'
say 'SysFileTree \\?\' s.0 (s.0 > 0)~?(s.1~caselessEquals('\\?\'f) | s.1~caselessEquals(f), '')
call SysFileDelete f
say 'deleted' (stream(f, 'C', 'query exists') == '')
d = temp'\rexxj-names-dir-'random(1, 99999)
say 'SysMkDir \\?\' SysMkDir('\\?\'d) SysMkDir('\\?\'d'\sub')
say 'directory \\?\' (directory('\\?\'d) \== '') ,
    (directory()~caselessEquals(d) | directory()~caselessEquals('\\?\'d))
call lineout 'rel.txt', 'here'; call lineout 'rel.txt'
say 'relative' SysFileExists(d'\rel.txt') linein('rel.txt', 1)
call stream 'rel.txt', 'C', 'close'
call directory start
say 'back' (directory() == start)
call SysFileDelete d'\rel.txt'
say 'SysRmDir \\?\' SysRmDir('\\?\'d'\sub') SysRmDir('\\?\'d) SysIsFileDirectory(d)
say 'NUL' lineout('NUL', 'x') lineout('\\.\NUL', 'x')
say 'executable' .RexxInfo~executable
