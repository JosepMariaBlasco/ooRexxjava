parse source s; say s; say SysVersion()
names = "SysBootDrive SysCurPos SysCurState SysDriveInfo SysDriveMap SysGetLongPathName SysGetShortPathName",
        "SysIni SysSystemDirectory SysTextScreenRead SysTextScreenSize SysToUnicode SysFromUnicode SysWinVer",
        "SysWinGetPrinters SysWinGetDefaultPrinter SysWinSetDefaultPrinter SysWinEncryptFile SysWinDecryptFile",
        "SysShutDownSystem SysSwitchSession SysWaitNamedPipe SysVolumeLabel SysFileSystemType SysIsFileDirectory",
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
