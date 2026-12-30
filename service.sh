#!/system/bin/sh
MODDIR=${0%/*}
PROF_DIR="/sdcard/PUT_Profile"
CTL="$MODDIR/scripts/put_ctl.sh"

while [ "$(getprop sys.boot_completed)" != "1" ]; do
    sleep 2
done

# Ждём монтирования /sdcard
while [ ! -d "/sdcard/Android" ]; do
    sleep 2
done

if [ ! -d "$PROF_DIR" ]; then
    mkdir -p "$PROF_DIR"
    cp -r "$MODDIR/profile/"* "$PROF_DIR/"
fi

# Автозапуск при старте системы
"$CTL" start

# Слушатель штатной плитки VPN в шторке (события интерфейса tun0)
(
    ip monitor link dev tun0 2>/dev/null | while read -r line; do
        case "$line" in
            *"state DOWN"*|*"Deleted"*|*"NO-CARRIER"*)
                if [ -f "/data/local/tmp/put_singbox.pid" ]; then
                    "$CTL" stop
                fi
                ;;
        esac
    done
) &
