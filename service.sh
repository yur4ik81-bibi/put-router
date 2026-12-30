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

# Запуск ядра при загрузке, если модуль не выключен
if [ ! -f "$MODDIR/disable" ]; then
    "$CTL" start
fi

# Мгновенная реакция на тумблер модуля в Magisk (без перезагрузки!)
cat << 'INOTIFY' > /dev/put_inotify.sh
#!/system/bin/sh
EVENT="$1"
FILE="$3"
MODDIR="/data/adb/modules/put_router"
if [ "$FILE" = "disable" ]; then
    case "$EVENT" in
        n|c|y) "$MODDIR/scripts/put_ctl.sh" stop ;;
        d) "$MODDIR/scripts/put_ctl.sh" start ;;
    esac
fi
INOTIFY
chmod 0755 /dev/put_inotify.sh
busybox inotifyd /dev/put_inotify.sh "$MODDIR":dnc >/dev/null 2>&1 &
