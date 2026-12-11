/* filespec.rex -- FILESPEC's parts of names with a colon (and without), on
 * Windows.  Safe anywhere: it touches no file.
 *
 * One line per name: the name, then each part D, P, N, L and E in brackets,
 * so that native ooRexx and the hosted builds can be compared line by line.
 * Natively each name runs in a process of its own (`.RexxInfo~executable`):
 * native FILESPEC ends the process on a colon after the last delimiter.
 */
parse source . . me
say "#" me
parse version v; say "# version" v
say "# platform" .RexxInfo~platform

names = .array~of( -
  "C:\dir\file.ext", "C:file.ext", "C:", "c:\", "x:", "1:\x", "::", ":x", -
  "\\?\C:\x", "\\?\C:\dir\file.ext", "\\?\C:", "\\?\UNC\server\share\x", -
  "\\.\NUL", "\\.\C:\x", "\\server\share\dir\file.ext", "\\server\share", -
  "NUL:", "NUL", "CON:", "COM1:", "nul:\x", "LPT1:x.y", -
  "dir\file.ext", "dir/file.ext", "/dir/file.ext", "file.ext", "file", ".x", -
  "a:b:c", "C:\a:b", "ab:\x\y.z", -
  "a\b:c", "a/b:c", "\x\y:z.e" -
)

signal on syntax
parse arg one
if one \== "" then do                  -- a child: one name, by its index
  call parts names[one]
  exit 0
end
exe = .RexxInfo~executable
say "# executable" exe
do i = 1 to names~items
  -- natively each name in a process of its own: one that ends the process
  -- (FILESPEC of a colon after the last delimiter) does not end the probe
  if .RexxInfo~platform~caselessStartsWith("Windows") then do
    address cmd exe me i                -- CI's paths have no spaces
    if rc \== 0 then say "["names[i]"] ends the process, rc" rc
  end
  else call parts names[i]
end
say "# end"
exit 0

parts: procedure
  use arg n
  say "["n"]" -
      "D["filespec("D", n)"]" "P["filespec("P", n)"]" "N["filespec("N", n)"]" -
      "L["filespec("L", n)"]" "E["filespec("E", n)"]"
  return

syntax:
  say "SYNTAX" condition("o")~code condition("o")~message
  exit 1
