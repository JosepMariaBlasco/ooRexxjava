/* halt.rex -- run by halt.py: Ctrl+C while SysGetKey waits, then a line */
signal on halt
call charout , "READY1"; a = SysGetKey("NOECHO")
say "key" c2x(a)
call charout , "READY2"; say "line" linein()
say "DONE"; exit
halt: say "HALT"; say "DONE"; exit 7
