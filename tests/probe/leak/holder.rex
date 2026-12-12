/* holder.rex FILE SECONDS: opens FILE with BOTH (no sharing: a second open is refused
   on Windows), writes a line, waits SECONDS, and ends without closing it. */
parse arg f secs
s = .stream~new(f)
say "  holder: open BOTH" s~open("BOTH")
s~lineout("held")
if secs > 0 then call SysSleep secs
say "  holder: ends without closing"
exit
