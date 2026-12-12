/* leak.rex: whether a file opened through file_open (a stream on a Windows host) stays
   held after the run that opened it ends, in the two modes where the JVM outlives a
   run: the warm JVM (rexxjvm.Server, through rexxjs.exe) and the embedded mode
   (rexxjvm.Rexx, LeakProbe.java). A measurement for Windows with rexxj
   (windows-probe.yml, script tests/probe/leak/leak.rex); natively the system closes a
   process's files when it ends. Run it without REXXJ_SERVER: it sets it for the
   commands it runs. */
parse source . . me
here = filespec("L", me)
dist = value("REXXJVM_DIST", , "ENVIRONMENT")    -- windows-probe.yml: rexxj's directory
f = .File~temporaryPath || .File~separator || "rexxj-leak-" || random(1, 99999) || ".txt"
say "file:" f
say "dist:" dist

call value "REXXJ_SERVER", "1", "ENVIRONMENT"
say "1. the warm JVM, a program that ends normally without closing it"
'rexx "'here'holder.rex"' f 0
'rexx "'here'opener.rex"' f

say "2. the warm JVM, a program killed while it holds it (its rexxjs.exe)"
'start "" /b cmd /c rexx "'here'holder.rex"' f 60
call SysSleep 10
'rexx "'here'opener.rex"' f
'taskkill /IM rexxjs.exe /F'
call SysSleep 3
'rexx "'here'opener.rex"' f
call SysSleep 3
'rexx "'here'opener.rex"' f
'"'dist'\rexxjs.exe" --orx-server-stop'
call value "REXXJ_SERVER", "", "ENVIRONMENT"
call SysSleep 3

say "3. after the warm JVM ended"
'rexx "'here'opener.rex"' f

say "4. the embedded mode"
'java --enable-native-access=ALL-UNNAMED --sun-misc-unsafe-memory-access=allow -Xss16m',
  '"-Drexxjvm.home='dist'" -cp "'dist'\rexxj.jar;'dist'\bsf4oorexx.jar"',
  '"'here'LeakProbe.java"' f
say "(java rc" rc")"
call SysFileDelete f
