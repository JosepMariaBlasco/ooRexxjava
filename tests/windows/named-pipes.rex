/* A named pipe opened by its name (\\.\pipe\...): the type of the stream,    */
/* LINES(), CHARS(), reading and writing, one fact per line.  The server of   */
/* the pipes and the time limits are in named-pipes.js (Node, also for the    */
/* native run).  Run it with native ooRexx on Windows (windows-native.yml,    */
/* "program": "tests/windows tests/windows/named-pipes.rex") and under Node   */
/* (suite.yml, "program": "tests/windows/named-pipes.rex"), and compare.      */
if .File~separator \== "\" then do; say "only for Windows, or a host on Windows"; exit 1; end
call write "np-open.rex", 'parse arg p; s = .stream~new(p); say "open" s~open("READ") "type" s~query("STREAMTYPE");',
  'say "lines" s~lines "chars" s~chars; say "["s~linein"] ["s~linein"]"; say "lines" s~lines "chars" s~chars "["s~linein"]" s~state; say "close" s~close'
call write "np-bifs.rex", 'parse arg p; say "chars" chars(p) "lines" lines(p) "["linein(p)"] ["linein(p)"] lines" lines(p) "chars" chars(p)'
call write "np-linein.rex", 'parse arg p; say "["linein(p)"] ["linein(p)"] ["linein(p)"]" stream(p)'
call write "np-charin.rex", 'parse arg p; say c2x(charin(p,,3)) c2x(charin(p,,4)) c2x(charin(p,,20)) stream(p)'
call write "np-loop.rex", 'parse arg p; n = 0; do while lines(p) > 0; call linein p; n = n + 1; end; say n "lines"'
call write "np-lineout.rex", 'parse arg p; say lineout(p, "hello") lineout(p, "there") charout(p, "abc") stream(p) stream(p, "C", "QUERY STREAMTYPE"); say stream(p, "C", "CLOSE")'
call write "np-writeonly.rex", 'parse arg p; s = .stream~new(p); say "open" s~open("WRITE") "type" s~query("STREAMTYPE");',
  'say s~lineout("hello") s~lineout("there") s~charout("abc") s~state; say "close" s~close'
call write "np-both.rex", 'parse arg p; s = .stream~new(p); say "open" s~open("BOTH") "type" s~query("STREAMTYPE");',
  'say s~lineout("hello") "["s~linein"] ["s~linein"]" s~lineout("again") s~state; say "close" s~close'
call write "np-exists.rex", 'parse arg p; s = .stream~new(p); say "exists" (s~query("EXISTS") == p) "File" .File~new(p)~exists .File~new(p)~isFile .File~new(p)~isDirectory "SysFileExists" SysFileExists(p) "qualify" (qualify(p) == p);',
  'say "BIF" (stream(p, "C", "QUERY EXISTS") == p) "slashes" (stream(translate(p, "/", "\"), "C", "QUERY EXISTS") == p) "case" (stream(translate(p), "C", "QUERY EXISTS") \== "")'
call write "np-waited.rex", 'parse arg p; s = .stream~new(p); say "open" s~open("READ"); call SysSleep 1;',
  'say "lines" s~lines "chars" s~chars "["s~linein"] lines" s~lines "chars" s~chars "["s~linein"] lines" s~lines "chars" s~chars "["s~linein"]" s~state "lines" s~lines; say "close" s~close'
call write "np-size.rex", 'parse arg p; s = .stream~new(p); say "open" s~open("READ") "size ["s~query("SIZE")"] datetime ["s~query("DATETIME")"]" s~state "handle" (s~query("HANDLE") \== ""); say "close" s~close'
call write "np-fail.rex", 'parse arg p; s = .stream~new(p); say "exists ["s~query("EXISTS")"]" SysFileExists(p); do m over "READ", "WRITE", "BOTH"; say m s~open(m) s~state; s~close; end;',
  'say "linein ["linein(p)"]" stream(p); say "lineout" lineout(p, "x") stream(p); say "lines" lines(p) "chars" chars(p)'
call write "np-slashes.rex", 'parse arg p; q = translate(p, "/", "\"); x = substr(p, 10); say "qualify" changestr(x, qualify(q), "NAME") "exists ["changestr(x, stream(q, "C", "QUERY EXISTS"), "NAME")"]" .File~new(q)~exists;',
  's = .stream~new(q); say "open" s~open("READ") "type" s~query("STREAMTYPE") "["s~linein"]" s~state; say "close" s~close'
parse source . . me
address system 'node "'filespec("location", me)'named-pipes.js" "'.RexxInfo~executable'"'
exit 0
write: procedure
  parse arg name, text, more
  call SysFileDelete name
  call lineout name, text more
  call lineout name
  return
