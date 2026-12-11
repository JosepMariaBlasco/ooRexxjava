/* devices.rex -- runs DevProbe.java (java.nio and Windows' device names) in a
   scratch directory with a subdirectory "sub"; a measurement, not a test */
parse source . . me
here = filespec('L', me)
scratch = .File~temporaryPath'\rexxj-devprobe-'random(1, 99999)
call SysMkDir scratch; call SysMkDir scratch'\sub'
old = directory(scratch)
'java "'here'DevProbe.java"'
say '(java rc' rc')'
call directory old
call SysRmDir scratch'\sub'; call SysRmDir scratch
