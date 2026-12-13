# Checks of rexxj on Windows (README.md, "Windows"), run by .github/workflows/windows.yml:
#   pwsh tests/windows/run.ps1 DIST
# Checks that must pass are "ok"/"FAIL"; "info" ones print what they got (the port
# is in progress, step 3 of the warm JVM's plan: docs/java-from-rexx-design.md).
param([string]$Dist = "dist")
$ErrorActionPreference = "Continue"
$rexx = Join-Path (Resolve-Path $Dist) "rexx.cmd"
Set-Location $PSScriptRoot
$fails = 0
function Check($name, $expected, $actual) {
    # a failure shows its first lines only (a Java stack trace is long)
    $actual = (("$actual" -split '\|') | Select-Object -First 4) -join "|"
    if ("$expected" -ceq "$actual") { "ok   $name" }
    else { "FAIL ${name}: expected [$expected], got [$actual]"; $script:fails++ }
}
function Info($name, $file) {
    "---- info: $name"
    & $rexx $file 2>&1 | Select-Object -First 25 | ForEach-Object { "     $_" }
    "     (exit $LASTEXITCODE)"
}
# the checks read standard output only (JDK 24+ warn on standard error about Unsafe, JEP 498)
$out = & $rexx -e "say 'hi'" 2>$null
Check "say" "hi" ($out -join "|")
# nothing on standard error: no "Picked up", no Unsafe warning (rexxj.cmd allows it on Java 23+)
$err = & $rexx -e "say 'hi'" 2>&1 1>$null
Check "no warnings" "" ($err -join "|")
$out = & $rexx args.rex "x  y" 2>$null
Check "argument" "[x  y]" ($out -join "|")
Check "exit code" 7 $LASTEXITCODE
$out = & $rexx files.rex 2>$null
Check "relative file" "2 line one / line two|0 1" ($out -join "|")
$out = & $rexx drives.rex 2>$null
Check "another drive, SysFileTree, directory()" "on C 1|0 1|1|1" ($out -join "|")
$out = & $rexx cmds.rex 2>$null
Check "commands" "3|1 o|""a b""|1" ($out -join "|")
$out = & $rexx paths.rex 2>$null
Check "~, the temporary directory, paths in commands" "1 1 1|1 1|0 0 3" ($out -join "|")
$out = "line1" | & $rexx io.rex 2>&1
Check "standard input, a command's input and error" "[line1]|1 banana|1 oops" ($out -join "|")
$out = & $rexx nested.rex 2>$null
Check "a nested rexx, its exit code -1" "0 42|43|0|-1" ($out -join "|")
$out = & $rexx (Join-Path $PSScriptRoot "args.rex") "abs" 2>$null
Check "program by absolute Windows path" "[abs]" ($out -join "|")
# SysVersion() as native says it (Host.java, orxWasmHostInfo: "Windows major.minor.build")
# and wasmsystem.cls (since r14009); .NET's OSVersion is RtlGetVersion's, as native's
$v = [Environment]::OSVersion.Version
$out = @(& $rexx wasmsystem.rex 2>$null)
Check "SysVersion(), as native" "SysVersion: Windows $($v.Major).$($v.Minor).$($v.Build)" $out[1]
Check "wasmsystem.cls: toolchain, target, runtime" "toolchain: wasi-sdk 34|target: wasm32-wasip1-threads|runtime: Endive" (($out[2..3] + ($out[4] -replace ' [^ ]*$', '')) -join "|")
# the local time zone (TimeZones.java): the host's without TZ, else TZ's (as .NET sees them)
$now = [DateTime]::UtcNow
$out = & $rexx -e "say time('O') / 3600000000" 2>$null
Check "local time, the host's zone" ([TimeZoneInfo]::Local.GetUtcOffset($now).TotalHours) ($out -join "|")
$env:TZ = "America/New_York"
$out = & $rexx -e "say time('O') / 3600000000" 2>$null
$env:TZ = $null
Check "local time, TZ=America/New_York" ([TimeZoneInfo]::FindSystemTimeZoneById("America/New_York").GetUtcOffset($now).TotalHours) ($out -join "|")
# the memory without Unsafe (OsReservation: VirtualAlloc, with native access, Java 22+);
# on Java 23+ also with Unsafe denied, the JVM's choice a later JDK will make
$jv = 0
$rel = if ($env:JAVA_HOME) { Join-Path $env:JAVA_HOME "release" } else { "" }
if ($rel -and (Test-Path $rel)) {
    $m = Select-String -Path $rel -Pattern '^JAVA_VERSION="(\d+)' | Select-Object -First 1
    if ($m) { $jv = [int]$m.Matches[0].Groups[1].Value }
}
if ($jv -ge 22) {
    # added to the caller's options, and
    # those put back afterwards: the checks below run with them too
    $opts = $env:REXXJ_JAVA_OPTIONS
    $env:REXXJ_JAVA_OPTIONS = "$opts -Drexxjvm.memory=native".Trim()
    $out = & $rexx -e "s = copies('x', 1000000); say length(s)" 2>&1
    Check "memory from VirtualAlloc (-Drexxjvm.memory=native)" "1000000" ($out -join "|")
    if ($jv -ge 23) {
        $env:REXXJ_JAVA_OPTIONS = "$opts --sun-misc-unsafe-memory-access=deny".Trim()
        $out = & $rexx -e "s = copies('x', 1000000); say length(s)" 2>&1
        Check "Unsafe denied: the memory from VirtualAlloc" "1000000" ($out -join "|")
    }
    $env:REXXJ_JAVA_OPTIONS = $opts
}
# through rexxjs.exe only: Ctrl+Break, sent on as SIGINT, is a HALT (ctrlbreak.c, built by
# windows.yml as test-ctrlbreak.exe; Java takes Ctrl+Break for a thread dump)
$cb = Join-Path (Split-Path $rexx) "test-ctrlbreak.exe"
$rjs = Join-Path (Split-Path $rexx) "rexxjs.exe"
if ($env:REXXJ_SERVER -and (Test-Path $cb) -and (Test-Path $rjs)) {
    $out = & $cb 4000 $rjs halt.rex 2>$null
    Check "Ctrl+Break, a HALT" "halted" ($out -join "|")
    Check "Ctrl+Break, exit code" 5 $LASTEXITCODE
}
Info "what it sees" info.rex
Info "commands" cmd.rex
Info "BSF4ooRexx" ..\bsf\basics.rex
if ($fails) {
    # what the module asked of WASI (Endive's log), for the first failures
    "---- trace: WASI calls of rexx -e ""say 'hi'"" (Endive's log; paths and fds)"
    $opts = $env:REXXJ_JAVA_OPTIONS
    $env:REXXJ_JAVA_OPTIONS = "$opts -Drexxjvm.wasi.log=true".Trim()
    & $rexx -e "say 'hi'" 2>&1 | Select-String -Pattern "prestat|path_|fd_filestat|fd_open|errno|Error|error" |
        Select-Object -First 80 | ForEach-Object { "     $_" }
    $env:REXXJ_JAVA_OPTIONS = $opts
    "$fails check(s) failed"; exit 1
}
"all checks passed"
