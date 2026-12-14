/* From oorexxwasm's tests/windows/mixed-slashes.rex, as it is: native and JAVA should answer the same. */
/* File names with a mix of '/' and '\' on Windows: native ooRexx and a
   host such as Node should answer the same, line for line. */
parse source os .
say 'mixed-slashes:' os
tmp = value('TEMP',, 'ENVIRONMENT')
call SysMkDir tmp'\mixslash'
f1 = tmp'/mixslash/a.txt'
f2 = tmp'\mixslash/b.txt'
call lineout f1, 'one'; call stream f1, 'c', 'close'
call lineout f2, 'two'; call stream f2, 'c', 'close'
names = .array~of(f1, f2, tmp'/mixslash\a.txt', tmp'\mixslash\b.txt', 'C:/Windows/System32\drivers/etc\hosts')
do n over names
  q = qualify(n)
  l = linein(n); call stream n, 'c', 'close'
  say '  ['short(n)'] qualify' short(q) 'exists' SysFileExists(n) -
      'query' short(stream(n, 'c', 'query exists')) 'linein' l~left(5)
end
say '  .File:' .File~new(tmp'/mixslash\a.txt')~exists short(.File~new(tmp'/mixslash\a.txt')~absolutePath)
say '  directory:' short(directory(tmp'/mixslash'))
call SysFileTree tmp'/mixslash/*.txt', 'ft.', 'FO'
say '  SysFileTree' ft.0
do i = 1 to ft.0; say '   ' short(ft.i); end
say '  filespec:' filespec('P', 'C:/a\b/c.txt') filespec('N', 'C:/a\b/c.txt')
call directory tmp
say '  delete' SysFileDelete(tmp'/mixslash/a.txt') SysFileDelete(tmp'\mixslash/b.txt') 'rmdir' SysRmDir(tmp'/mixslash')
exit

short: procedure expose tmp
  return arg(1)~changeStr(tmp, '%TEMP%')
