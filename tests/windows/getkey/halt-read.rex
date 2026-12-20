/* halt-read.rex -- halt-read.py, three times each case, with the Rexx that runs this: native ooRexx,
 * or JAVA (Java 23 or later) in a JVM of its own and then in a warm one.
 * For a CI runner (windows-probe.yml): it installs pywinpty. */
parse source . . me; call directory filespec("L", me)
address system "python -m pip install -q pywinpty"
rexx = .RexxInfo~executable; d = filespec("L", rexx)
if .RexxInfo~platform \== "JAVA" then do; address system 'python halt-read.py 3 "'rexx'"'; exit; end
-- java itself, as rexxj.cmd runs it: cmd.exe would ask "Terminate batch job?" after a Ctrl+C
call value "REXXJ_SERVER", "", "ENVIRONMENT"
say "== a JVM of its own"
address system 'python halt-read.py 3 java -Xss16m --enable-native-access=ALL-UNNAMED --sun-misc-unsafe-memory-access=allow',
  '"-Drexxjvm.executable='rexx'" "-Drexxjvm.home='d'." "-javaagent:'d'rexxj.jar" -cp "'d'rexxj.jar;'d'bsf4oorexx.jar" rexxjvm.RunWasm'
say "== warm"
address system 'python halt-read.py 3 "'d'rexxjs.exe"'
address system '"'d'rexxjs.exe" --orx-server-stop'
