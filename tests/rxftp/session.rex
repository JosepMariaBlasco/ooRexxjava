/* session.rex [host:port [user [password [dir]]]]: an rxftp session, passive then active:
   pwd, mkdir, chdir, put, ls, dir, get (contents checked), rename, delete, rmdir, logoff.
   Every step should say 0. run.sh starts a vsftpd for it. */
parse arg host user password dir .
if host = '' then host = '127.0.0.1:2122'
if user = '' then user = 'anonymous'
if password = '' then password = 'rexx@'
if dir = '' then dir = 'pub'
call lineout 'up.txt', 'line one'; call lineout 'up.txt', 'line two'; call lineout 'up.txt'
ftp = .rxftp~new
failed = 0
do mode over 'PASSIVE', 'ACTIVE'
  say mode
  call check 'setmode', ftp~FtpSetMode(mode)
  call check 'setuser', ftp~FtpSetUser(host, user, password)
  call check 'pwd', ftp~FtpPwd, ftp~response[1]
  call check 'chdir pub', ftp~FtpChDir(dir)
  call check 'mkdir', ftp~FtpMkDir('sub' || mode)
  call check 'chdir', ftp~FtpChDir('sub' || mode)
  call check 'put', ftp~FtpPut('up.txt', 'remote.txt', 'ASCII')
  call check 'ls', ftp~FtpLs, ftp~response~makeString('L', ',')
  call check 'dir', ftp~FtpDir, ftp~response~items 'line(s)'
  call check 'get', ftp~FtpGet('down' || mode || '.txt', 'remote.txt', 'ASCII'), charin('down' || mode || '.txt', 1, 100)~changestr('0a'x, '|')
  call check 'rename', ftp~FtpRename('remote.txt', 'r2.txt')
  call check 'delete', ftp~FtpDelete('r2.txt')
  call check 'ls empty', ftp~FtpLs, ftp~response~items 'item(s)'
  call check 'chdir ..', ftp~FtpChDir('..')
  call check 'rmdir', ftp~FtpRmDir('sub' || mode)
  call check 'logoff', ftp~FtpLogoff
end
say (failed = 1)~?('FAILED', 'ALL OK')
exit failed = 1

check: procedure expose ftp failed
  parse arg what, rc, extra
  err = ''; if rc \= 0 then do; err = ftp~FtpErrno; failed = 1; end
  say '  ' what~left(9) rc~left(3) extra err
  return
::requires 'rxftp.cls'
