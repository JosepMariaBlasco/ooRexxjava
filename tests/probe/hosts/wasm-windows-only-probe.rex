/* wasm-windows-only-probe.rex: are RexxUtil's Windows-only functions there?  */
/* Calls each with no arguments.  FOR THE HOSTS ONLY: never natively on        */
/* Windows.  SysShutDownSystem and SysSwitchSession are left out since         */
/* 07/12/2026: the first, called natively, took a CI runner with it            */
/* (oorexxjava's run 47801787501).  Both are "not there" (43.1) on the hosts.  */
parse source s; say s; say SysVersion()
if s~word(1)~caselessStartsWith("Windows") then do
  say "not to be run natively on Windows"
  exit 1
end
names = "SysBootDrive SysCurPos SysCurState SysDriveInfo SysDriveMap SysGetLongPathName SysGetShortPathName",
        "SysIni SysSystemDirectory SysTextScreenRead SysTextScreenSize SysToUnicode SysFromUnicode SysWinVer",
        "SysWinGetPrinters SysWinGetDefaultPrinter SysWinSetDefaultPrinter SysWinEncryptFile SysWinDecryptFile",
        "SysWaitNamedPipe SysVolumeLabel SysFileSystemType SysIsFileDirectory",
        "SysIsFile SysIsFileLink SysGetFileDateTime SysTempFileName SysGetKey SysCls SysUtilVersion SysLinVer SysGetMessage"
do n over names~makeArray(" ")
  say n~left(26) "|" try(n)
end
exit
try: procedure
  use arg n
  signal on syntax name bad
  interpret "r =" n"()"
  return "returns" r~string~left(40)
bad:
  o = condition("O")
  return "error" o~code o~message~left(60)
