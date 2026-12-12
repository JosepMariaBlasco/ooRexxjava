/* sockattr.rex -- the attributes of an AF_UNIX socket file (the warm JVM's rxapi
   socket in the temporary directory, SysFileTree's TEST_TREE_DIRECTORY), of a file
   and of a directory, as SysFileTree, attrib and dir show them; and SysMkDir and
   SysFileTree with a \\?\ name (TEST_LONG_PATHS_WINDOWSONLY). A measurement, not a
   test: run natively and with rexxj, and compare */
say 'platform:' .RexxInfo~platform
d = .File~new(.File~temporaryPath)~absolutePath'\orx-sockattr-'random(1, 99999)
call SysMkDir d
/* the socket file, made by PowerShell 7 (.NET's UnixDomainSocketEndPoint), kept bound
   for 30 seconds in the background (closing it deletes the file) */
ps = '$s = [Net.Sockets.Socket]::new([Net.Sockets.AddressFamily]::Unix,' ,
     '[Net.Sockets.SocketType]::Stream, [Net.Sockets.ProtocolType]::Unspecified);' ,
     "$s.Bind([Net.Sockets.UnixDomainSocketEndPoint]::new('"d"\sock')); Start-Sleep 30"
'start "" /b pwsh -NoProfile -Command "'ps'"'
say 'start rc' rc
do 20 while \.File~new(d'\sock')~exists & \SysFileExists(d'\sock'); call SysSleep 0.5; end
call lineout d'\file.txt', 'x'; call lineout d'\file.txt'
call SysMkDir d'\dir'
do n over .array~of('sock', 'file.txt', 'dir')
  f = d'\'n
  say '==' n
  call SysFileTree f, s., 'B'
  do i = 1 to s.0; say '  SysFileTree:' s.i; end
  address path 'attrib "'f'"' with output stem a.
  do i = 1 to a.0; say '  attrib     :' a.i; end
  say '  isHidden' .File~new(f)~isHidden 'isFile' .File~new(f)~isFile 'exists' .File~new(f)~exists
end
address path 'cmd /c dir /a "'d'"' with output stem a.
do i = 1 to a.0; if a.i~pos('sock') > 0 then say '  dir        :' a.i; end
say '== \\?\'
long = '\\?\'d'\long'
say '  SysMkDir' SysMkDir(long) SysMkDir(long'\sub')
call SysFileTree long'\*', s., 'BO'
say '  SysFileTree' s.0 (s.0 > 0)~?(s.1, '')
call SysFileTree d'\long\*', s., 'BO'
say '  (without \\?\)' s.0 (s.0 > 0)~?(s.1, '')
say '  SysRmDir' SysRmDir(long'\sub') SysRmDir(long)
call SysSleep 30; call SysFileDelete d'\sock'; call SysFileDelete d'\file.txt'
call SysRmDir d'\dir'; call SysRmDir d
