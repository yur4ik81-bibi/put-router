#!/system/bin/sh
MODDIR=${0%/*}
PROF_DIR="/sdcard/PUT_Profile"
CTL="$MODDIR/scripts/put_ctl.sh"

while [ "$(getprop sys.boot_completed)" != "1" ]; do
    sleep 2
done

while [ ! -d "/sdcard/Android" ]; do
    sleep 2
done

if [ ! -d "$PROF_DIR" ]; then
    mkdir -p "$PROF_DIR"
    cp -rf "$MODDIR/profile/"* "$PROF_DIR/"
fi

"$CTL" start
