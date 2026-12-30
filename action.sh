#!/system/bin/sh
MODDIR=${0%/*}
CTL="$MODDIR/scripts/put_ctl.sh"
echo "- Перезапуск П.У.Т.Ь. v2.1..."
"$CTL" restart
"$CTL" status
