/* sockets.rex -- the socket samples' port (50010) on Windows: who holds it, and
   scserver.rex started twice in a row, as samples/scserver.testGroup does; a
   measurement, not a test */
exe = .RexxInfo~executable
samples = filespec('L', exe)'samples\scserver.rex'
say 'executable' exe
say 'sample' samples SysFileExists(samples)
say '-- netstat before'
'netstat -ano | findstr :50010'
do k = 1 to 3
  say '-- run' k
  address command '"'exe'" "'samples'"' with input using (.array~of('')) output stem out. error stem err.
  say 'rc' rc
  do i = 1 to out.0; say '  out:' out.i; end
  do i = 1 to err.0; say '  err:' err.i; end
  '"'exe'" -e "say stream(''NUL'', ''c'', ''query exists'')"'
end
say '-- netstat after'
'netstat -ano | findstr :50010'
