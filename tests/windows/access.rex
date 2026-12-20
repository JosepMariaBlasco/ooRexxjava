/* What .File~canRead and ~canWrite say on Windows, and SysFileDelete, which  */
/* asks about writing on some platforms: attributes, permissions, links,      */
/* devices and files in use.  Run it with native ooRexx (windows-native.yml,  */
/* "program") and under Node (suite.yml, "program"), and compare.             */
/* It runs itself again without the privileges to back up and restore files:  */
/* Git Bash enables them for an administrator, and with them an open with      */
/* FILE_FLAG_BACKUP_SEMANTICS (ooRexx's, libuv's) passes over permissions.     */
if .File~separator \== "\" then do; say "only for Windows, or a host on Windows"; exit 1; end
parse source . . me
if arg(1) \== "again" then exit again(me)
address system 'whoami /priv | findstr /i "Backup Restore"'
call RxFuncAdd "SysLoadFuncs", "RexxUtil", "SysLoadFuncs"; call SysLoadFuncs
d = "access-scratch-".RexxInfo~platform    -- a new directory, left behind at the end (ours: one each)
if SysFileExists(d) then do; say d "exists: remove it first"; exit 1; end
call SysMkDir d; home = directory(); call directory d
address system "whoami > who.txt"; who = linein("who.txt"); call stream "who.txt", "c", "close"

do n over "file", "ro", "hidden", "noread", "nowrite", "nothing"; call put n, "text"; end
do n over "dir", "dirro", "dirnoread", "dirnowrite", "gone"; call SysMkDir n; end
call put "dirnoread\in", "text"; call put "dirnowrite\in", "text"
address system "attrib +r ro"; address system "attrib +h +s hidden"; address system "attrib +r dirro"
call deny "noread", "(R)"; call deny "nowrite", "(W)"; call deny "nothing", "(F)"
call deny "dirnoread", "(R)"; call deny "dirnowrite", "(W)"
do n over "file", "ro", "noread", "nowrite", "nothing", "none"
  address system "mklink l-"n n ">nul"
end
do n over "dir", "dirro", "dirnowrite", "nodir"; address system "mklink /d l-"n n ">nul"; end
address system "mklink /j j-dir dir >nul"; address system "mklink /j j-dirro dirro >nul"
address system "mklink /j j-gone gone >nul"; call SysRmDir "gone"
address system "mklink loop loop >nul"
address system "mklink l-rolink file >nul"; address system "attrib +r l-rolink /l"

say "## attributes, permissions, links"
do n over "file", "ro", "hidden", "noread", "nowrite", "nothing", "dir", "dirro", "dirnoread", "dirnowrite", -
          "dirnoread\in", "dirnowrite\in", "l-file", "l-ro", "l-noread", "l-nowrite", "l-nothing", "l-none", -
          "l-rolink", "l-dir", "l-dirro", "l-dirnowrite", "l-nodir", "j-dir", "j-dirro", "j-gone", "loop", -
          "none", "none\x", "file\x", "file\", "dir\", "FILE", "file.", "file "
  call show n
end
say "## the system's, devices"
do n over "C:\", "C:\Windows", "C:\Windows\System32\kernel32.dll", "C:\Windows\System32\config\SAM", -
          "C:\System Volume Information", "C:\pagefile.sys", "NUL", "CON", "COM1", "\\.\NUL", "\\localhost\C$\Windows"
  call show n
end

say "## files in use (a stream of this program)"
do how over "READ", "READ SHARED", "READ SHAREREAD", "READ SHAREWRITE", "WRITE APPEND", "WRITE APPEND SHARED", -
            "WRITE APPEND SHAREREAD", "WRITE APPEND SHAREWRITE", "BOTH", "BOTH SHARED", "BOTH SHAREREAD", "BOTH SHAREWRITE"
  call put "used", "text"
  s = .stream~new("used"); r = s~open(how)
  t = .stream~new("used"); r2 = t~open("READ SHARED"); t~close
  t = .stream~new("used"); r3 = t~open("BOTH SHARED"); t~close
  say left(how, 24) left(r, 7) "then READ SHARED" left(r2, 8) "BOTH SHARED" left(r3, 8) "canRead" .File~new("used")~canRead "canWrite" .File~new("used")~canWrite -
      "delete" SysFileDelete("used") "exists" SysFileExists("used")
  s~close; call SysFileDelete "used"
end

say "## setReadOnly, setWritable, through links too"
do n over "file", "l-file", "dir", "l-dir", "j-dir"
  f = .File~new(n); f~setReadOnly; b = f~canWrite; t = .File~new(strip(substr(n, pos("-", n) + 1)))~canWrite
  f~setWritable
  say left(n, 8) "setReadOnly: canWrite" b "its target" t "setWritable: canWrite" f~canWrite
end

say "## opening without permission, and a read-only file (ours)"
do n over "noread", "nowrite", "nothing", "ro", "dirnowrite\in", "dirnowrite\new", "dir", "none\x"
  say left(n, 14) "READ" open(n, "READ") "WRITE" open(n, "WRITE APPEND") "BOTH SHARED" open(n, "BOTH SHARED")
end

say "## SysFileDelete"
do n over "ro", "nowrite", "noread", "nothing", "hidden", "dirnowrite\in", "l-ro", "none"
  say left(n, 14) SysFileDelete(n) "exists" SysFileExists(n)
end
call directory home
exit 0

again: procedure
  ps = "access-again.ps1"; call SysFileDelete ps
  call lineout ps, 'Add-Type -TypeDefinition @"'
  call lineout ps, 'using System; using System.Runtime.InteropServices;'
  call lineout ps, 'public class P { [StructLayout(LayoutKind.Sequential, Pack = 4)] struct T { public int Count; public long Luid; public int Attr; }'
  call lineout ps, '[DllImport("kernel32.dll")] static extern IntPtr GetCurrentProcess();'
  call lineout ps, '[DllImport("advapi32.dll", SetLastError = true)] static extern bool OpenProcessToken(IntPtr p, int access, out IntPtr token);'
  call lineout ps, '[DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)] static extern bool LookupPrivilegeValue(string s, string name, out long luid);'
  call lineout ps, '[DllImport("advapi32.dll", SetLastError = true)] static extern bool AdjustTokenPrivileges(IntPtr token, bool all, ref T state, int n, IntPtr a, IntPtr b);'
  call lineout ps, 'public static void Off(string name) { IntPtr token; OpenProcessToken(GetCurrentProcess(), 0x28, out token); T t = new T(); t.Count = 1;'
  call lineout ps, 'LookupPrivilegeValue(null, name, out t.Luid); AdjustTokenPrivileges(token, false, ref t, 0, IntPtr.Zero, IntPtr.Zero); } }'
  call lineout ps, '"@'
  call lineout ps, '[P]::Off("SeBackupPrivilege"); [P]::Off("SeRestorePrivilege")'
  call lineout ps, '& "'.RexxInfo~executable'" "'arg(1)'" again; exit $LASTEXITCODE'
  call lineout ps
  address system "powershell -NoProfile -ExecutionPolicy Bypass -File" ps
  return rc
open: procedure
  s = .stream~new(arg(1)); r = s~open(arg(2)); s~close
  return left(r, 12)
show: procedure
  f = .File~new(arg(1))
  say left("["arg(1)"]", 36) "exists" f~exists "file" f~isFile "dir" f~isDirectory "canRead" f~canRead "canWrite" f~canWrite
  return
put: procedure
  call charout arg(1), arg(2); call charout arg(1)
  return
deny: procedure expose who
  address system 'icacls' arg(1) '/deny "'who':'arg(2)'" >nul'
  if rc \== 0 then say "icacls" arg(1) "rc" rc
  return
