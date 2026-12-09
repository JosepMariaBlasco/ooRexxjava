/* What a command's output becomes, as lines, when it ends in CR LF and its
   length is around 4K: ADDRESS.testGroup's TEST_WITH_ERROR_DATA_LENGTHS on a
   Windows host (crlf branch, 9/12/2026). */
do cmd over ("cat 1>&2", 'find /v "" 1>&2')
  say "==" cmd
  do n = 4092 to 4098
    s = "-"~copies(n - 2)"0d0a"x
    e = .array~new
    address "" cmd with input using (s) error replace using (e)
    t = ""
    do l over e; t = t l~length"("l~right(1)~c2x")"; end
    say n "items" e~items "lengths" t "toString" e~toString~length
  end
end
