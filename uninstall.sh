#!/system/bin/sh
MODDIR=${0%/*}
"$MODDIR/scripts/put_ctl.sh" stop 2>/dev/null
rm -f /data/local/tmp/put_singbox.pid
