# The embedded mode (rexxjvm.Rexx) on Windows, against rexx.cmd: each program of this
# directory run both ways, from this directory, standard output compared line by line
# (standard error, and the result or exit code, only printed). Then EmbedTest.
#   pwsh tests/windows/embed.ps1 DIST CLASSES
# CLASSES: where EmbedRun and EmbedTest were compiled (javac -cp DIST\rexxj.jar)
param([string]$Dist = "dist", [string]$Classes = "out")
$ErrorActionPreference = "Continue"
$Dist = (Resolve-Path $Dist).Path
$Classes = (Resolve-Path $Classes).Path
$rexx = Join-Path $Dist "rexx.cmd"
$cp = "$Dist\rexxj.jar;$Classes"
Set-Location $PSScriptRoot
$differ = 0
$programs = @(
    @("files.rex"), @("drives.rex"), @("cmds.rex"), @("paths.rex"), @("nested.rex"),
    @("args.rex", "x  y"), @("names.rex"), @("info.rex"),
    @((Join-Path $PSScriptRoot "args.rex"), "abs")
)
foreach ($p in $programs) {
    $name = $p -join " "
    $a = & $rexx @p 2>$null
    $ac = $LASTEXITCODE
    $errFile = New-TemporaryFile
    # -Xss16m, as the README asks of a host (and the launchers give): Endive's frames
    # live on the calling thread's Java stack
    $b = & java -Xss16m -cp $cp EmbedRun @p 2>$errFile
    $bc = $LASTEXITCODE
    $be = Get-Content $errFile; Remove-Item $errFile
    $a = @($a); $b = @($b)
    "==== $name (rexx.cmd exit $ac; embedded exit $bc, $(($be | Where-Object { $_ -like '(*' }) -join ' '))"
    $n = [Math]::Max($a.Count, $b.Count)
    $same = $true
    for ($i = 0; $i -lt $n; $i++) {
        $x = if ($i -lt $a.Count) { $a[$i] } else { "<none>" }
        $y = if ($i -lt $b.Count) { $b[$i] } else { "<none>" }
        if ("$x" -ceq "$y") { "  =  $x" }
        else { "  P  $x"; "  E  $y"; $same = $false }
    }
    $other = $be | Where-Object { $_ -notlike '(*' }
    if ($other) { $other | Select-Object -First 10 | ForEach-Object { "  err $_" } }
    if (-not $same) { $differ++ }
}
"==== EmbedTest"
Set-Location (Split-Path (Split-Path $PSScriptRoot))
& java -Xss16m "-Dtest.dir=tests/embed" -cp $cp EmbedTest 2>&1 | Select-Object -Last 15
$et = $LASTEXITCODE
""
"programs that differ: $differ; EmbedTest exit $et"
