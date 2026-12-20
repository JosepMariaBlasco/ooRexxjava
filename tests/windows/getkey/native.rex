/* native.rex -- the keys that are no letter (special.py), getkey.py and halt.py, with the Rexx
 * that runs this: native ooRexx, or JAVA in a JVM of its own and then in a warm one (rexxjs.exe).
 * For a CI runner (windows-probe.yml, with "native"): it installs pywinpty.
 */
parse source . . me; call directory filespec("L", me)
address system "python -m pip install -q pywinpty"
rexx = .RexxInfo~executable
modes = .array~of(""); if .RexxInfo~platform == "JAVA" then modes = .array~of("", "1")
do server over modes
  if modes~items = 2 then call value "REXXJ_SERVER", server, "ENVIRONMENT"
  say "== REXXJ_SERVER=["server"]"
  do test over "special.py", "getkey.py", "halt.py"
    say "--" test
    address system 'python' test '"'rexx'"'
  end
end
if modes~items = 2 then address system '"'filespec("L", rexx)'rexxjs.exe" --orx-server-stop'
