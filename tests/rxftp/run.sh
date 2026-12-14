#!/bin/sh
# run.sh REXXJ: rxftp against a local vsftpd (anonymous, writable pub/, 127.0.0.1:2122),
# passive and active. Needs root for vsftpd (apt-get install vsftpd). pyftpdlib does not
# serve rxftp: it connects at PORT, before rxftp listens, and does not expand NLST's ./*.
set -e
REXXJ=${1:?rexxj}
HERE=$(cd "$(dirname "$0")" && pwd)
sudo mkdir -p /srv/ftpanon/pub /var/run/vsftpd/empty
sudo chown ftp /srv/ftpanon/pub && sudo chmod 555 /srv/ftpanon
sudo /usr/sbin/vsftpd "$HERE/vsftpd.conf" &
sleep 1
W=$(mktemp -d); cd "$W"
"$REXXJ" "$HERE/session.rex"; rc=$?
sudo pkill -f "vsftpd $HERE/vsftpd.conf" || true
exit $rc
