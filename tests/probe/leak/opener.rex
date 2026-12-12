/* opener.rex FILE: whether FILE can be opened now (READ SHARED: refused only if another
   open holds it without sharing). */
parse arg f
s = .stream~new(f)
r = s~open("READ SHARED")
say "  opener: open READ SHARED" r s~description
s~close
