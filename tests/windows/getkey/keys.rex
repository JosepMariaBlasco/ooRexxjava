/* keys.rex -- run by getkey.py: two keys without Enter, Enter, then a line */
call charout , "READY1"; a = SysGetKey("NOECHO")
call charout , "READY2"; b = SysGetKey("ECHO")
call charout , "READY3"; c = SysGetKey("NOECHO")
say; say "keys" c2x(a) c2x(b) c2x(c)
call charout , "READY4"; say "line" linein()
say "SysCls" SysCls()
say "DONE"
