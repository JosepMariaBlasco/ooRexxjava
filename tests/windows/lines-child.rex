/* lines.rex's child: what LINES() and CHARS() say first, and the usual loop */
first = lines() chars(); n = 0; last = ""
do while lines() > 0; last = linein(); n += 1; end
say "first" first "read" n "last ["last"] then" lines()
