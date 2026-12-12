/* another drive, through TEMP (on C: in GitHub's runners, the checkout on D:), by its Windows name */
temp = value('TEMP', , 'ENVIRONMENT')
parse var temp d ':' .
f = temp'\rexxj-drive-test.txt'
do
  call lineout f, 'on' d; call lineout f
  /* as native: the name as stored, so TEMP's short name (RUNNER~1) comes back long */
  e = stream(f, 'C', 'query exists')
  say linein(f) (e \== '' & pos('~', e) == 0 & e~caselessEquals(qualify(e)))
finally
  call stream f, 'C', 'close'
  call SysFileDelete f
end
say SysFileTree('*.rex', 'st.', 'FO') (st.0 >= 5)
old = directory()
do
  say directory(temp) \== ''   /* TEMP has a short name (RUNNER~1): chdir gives the real one */
finally
  call directory old
end
say directory() == old
