/* Windows' names in the interpreter (README.md, "Windows"): "~" is a name like any
   other, as natively (since r13952: qualify('~') is <cwd>\~), USERPROFILE a drive's, the
   temporary directory, a path in a command line, the interpreter itself as a command */
home = value('USERPROFILE', , 'ENVIRONMENT')
say (home \== '') (qualify('~') == directory()'\~') (substr(home, 2, 2) == ':\')
tmp = .File~temporaryPath
f = SysTempFileName(tmp'\rexxj-????.tmp')
do
  call lineout f, 'temp'; call lineout f
  say (substr(tmp, 2, 2) == ':\') (linein(f, 1) == 'temp')
  call stream f, 'C', 'close'
  /* a path in a command line, quoted and redirected; the interpreter itself as a command */
  'type "'f'" > NUL'; a = rc
  'type' f '> NUL'; b = rc
  '"'.RexxInfo~executable'" -e "exit 3"'; c = rc
  say a b c
finally
  call SysFileDelete f
end
