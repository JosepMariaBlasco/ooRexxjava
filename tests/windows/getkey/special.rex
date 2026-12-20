/* special.rex -- run by special.py: one key with SysGetKey (the second part of an extended */
/* key too), then, if asked, a line, where Ctrl+C is a HALT                                 */
parse arg echo after
signal on halt
call charout , "READY1"; a = SysGetKey(echo)
if a == "00"x | a == "E0"x then a = a || SysGetKey(echo)
say; say "key" c2x(a)
if after \== "" then do; call charout , "READY2"; say "line" linein(); end
say "DONE"; exit
halt: say; say "HALT" sigl; say "DONE"; exit 7
