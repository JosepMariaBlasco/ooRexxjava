/* warm.rex -- getkey.rex under JAVA in a JVM of its own and in a warm one
 * (REXXJ_SERVER, rexxjs.exe), and Ctrl+C during the wait (halt.py).
 * For a CI runner: it installs pywinpty.
 */
parse source . . me; call directory filespec("L", me)
address system "python -m pip install -q pywinpty"
rexx = .RexxInfo~executable
do server over "", "1"
  call value "REXXJ_SERVER", server, "ENVIRONMENT"
  say "== REXXJ_SERVER=["server"]"
  do test over "getkey.py", "halt.py"
    say "--" test
    address system 'python' test '"'rexx'"'
  end
end
address system '"'filespec("L", rexx)'rexxjs.exe" --orx-server-stop'   -- "server stopped": one ran them
