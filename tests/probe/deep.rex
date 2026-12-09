/* Deep nesting: what each case ends in (9/12/2026, orxWasmNativeStackLow()).
   Natively every case below ends in Error 11 or works; on a WebAssembly host a
   case that the host does not watch ends the process (the last line printed
   says which). */
say "recursion:" recursion()
do c over .array~of("parens 100000", "parens 1000000", "not 100000", "not 1000000", "calls 10000", "calls 50000", "calls 100000")
  call charout , c": "
  say one(c)
end
exit

recursion: procedure
  signal on syntax name deepest
  depth = 0; outcome = "ok"
  call r
  return outcome
deepest: outcome = "Error" rc "at depth" depth; return
r: depth = depth + 1; call r; return

one: procedure
  signal on syntax
  parse arg which n
  select
    when which = "parens" then interpret "x =" "("~copies(n)"1" || ")"~copies(n)
    when which = "not" then interpret "x =" "\"~copies(n)"1"
    when which = "calls" then interpret "x =" "f("~copies(n)"1" || ")"~copies(n)
  end
  return "ok"
syntax: return "Error" rc
f: return arg(1)
