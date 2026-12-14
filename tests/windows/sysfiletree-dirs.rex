/* From oorexxwasm's tests/windows/sysfiletree-dirs.rex, as it is: native and JAVA should answer the same. */
/* SysFileTree's directory part on Windows: native ooRexx keeps it as it is
   written (_fullpath(): absolute, . and .. resolved, '/' to '\'), with the
   case and the 8.3 names given; a host should answer the same. */
parse source os .
say 'sysfiletree-dirs:' os
tmp = value('TEMP',, 'ENVIRONMENT')
say '  TEMP' tmp
call SysMkDir tmp'\SftDir'
call lineout tmp'\SftDir\File.TXT', 'x'; call stream tmp'\SftDir\File.TXT', 'c', 'close'
specs = .array~of('c:\windows\system32\drivers\etc\host*', 'C:\WINDOWS\System32\Drivers\Etc\HOSTS', -
  'c:/windows/./system32/../system32\drivers\etc\hosts', tmp'\sftdir\*.txt', tmp'\SFTDIR\file.txt')
do s over specs
  call SysFileTree s, 'ft.', 'FO'
  say '  ['s']' ft.0
  do i = 1 to ft.0; say '    ' ft.i; end
end
call directory 'c:\windows\system32'
call SysFileTree 'drivers\etc\hosts', 'ft.', 'FO'
say '  [relative, cwd' directory()']' ft.0 ft.1
call SysFileTree 'DRIVERS\ETC\', 'ft.', 'DO'
say '  [relative dir]' ft.0 ft.1
call directory tmp
call SysFileDelete tmp'\SftDir\File.TXT'; call SysRmDir tmp'\SftDir'
