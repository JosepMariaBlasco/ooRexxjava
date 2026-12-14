/* address.rex: oorexxwasm's wasm-address-probe.rex (oorexx-bridges, topics/host-info-packages/), as it is. */
parse source s
say "source      |" s
say "platform    |" .RexxInfo~platform
say "SysVersion  |" SysVersion()
say "address()   |" address()
say "dirSep      |" .RexxInfo~directorySeparator "  pathSep |" .RexxInfo~pathSeparator "  caseSens |" .File~isCaseSensitive
r = .File~listRoots; say "roots       |" r~items r[1]
signal on syntax name s1
address system 'echo hello' with output stem o. error stem e.
say "system echo | rc" rc "out" o.0 "err" e.0 (o.1)
s1:
if condition("C") == "SYNTAX" then say "system echo | SYNTAX" condition("O")~message
signal on syntax name s2
'echo plain'
say "plain echo  | rc" rc
s2:
if condition("C") == "SYNTAX" then say "plain echo  | SYNTAX" condition("O")~message
do env over "SYSTEM", "sh", "bash", "CMD", "PATH", "FETCH", "DOM", "JS", "NOSUCH"
  say "address" env~left(7) "|" try(env)
end
exit
try: procedure
  use arg env
  signal on syntax name bad
  signal on error name bad
  signal on failure name bad
  o. = ''; e. = ''
  interpret "address" env "'true' with output stem o. error stem e."
  return "rc" rc "out" o.0 "err" e.0 e.1~left(60)
bad:
  return condition("C") "rc" rc condition("D")~left(70)
