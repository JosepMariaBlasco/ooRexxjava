/* wasmsystem.rex: SysVersion() and what wasmsystem.cls says, one fact per */
/* line.  Only reads: safe to run anywhere.  Natively there is no          */
/* wasmsystem.cls, and only SysVersion() and the platform are printed.     */
parse source sys .
say "platform:" sys .RexxInfo~platform
say "SysVersion:" SysVersion()
do
  p = .context~package~loadPackage("wasmsystem.cls")
catch syntax
  say "wasmsystem.cls: not found"
  exit
end
w = .WasmSystem
say "toolchain:" w~toolchain w~toolchainVersion
say "target:" w~target
say "runtime:" w~runtime w~runtimeVersion
say "host:" w~host w~hostVersion
