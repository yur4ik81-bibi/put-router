#!/system/bin/sh
# П.У.Т.Ь. v2.1 - Контроллер гибридного роутера (TPROXY + Шторка VPN + DIVERT)
MODDIR="/data/adb/modules/put_router"
PROFILE_DIR="/sdcard/PUT_Profile"
BIN="$MODDIR/system/bin/sing-box"
PID_FILE="/dev/put_singbox.pid"
LOG_FILE="$PROFILE_DIR/put.log"

TPROXY_PORT=12345
FWMARK="0x100000"
ROUTE_TABLE=100

log() {
    echo "[$(date)] $1" >> "$LOG_FILE"
}

init_profile() {
    while [ ! -d "/sdcard/Android" ]; do
        sleep 1
    done
    if [ ! -d "$PROFILE_DIR" ]; then
        mkdir -p "$PROFILE_DIR"
        cp -rf "$MODDIR/profile/"* "$PROFILE_DIR/"
    fi
}

setup_dummy_tun() {
    if ! ip link show tun0 >/dev/null 2>&1; then
        ip tuntap add mode tun dev tun0 2>/dev/null || true
        ip addr add 10.255.255.1/30 dev tun0 2>/dev/null || true
        ip link set tun0 up 2>/dev/null || true
    fi
}

remove_dummy_tun() {
    ip link set tun0 down 2>/dev/null || true
    ip tuntap del mode tun dev tun0 2>/dev/null || true
}

setup_iptables() {
    ip rule del fwmark "$FWMARK/$FWMARK" table "$ROUTE_TABLE" 2>/dev/null || true
    ip route flush table "$ROUTE_TABLE" 2>/dev/null || true
    ip rule add fwmark "$FWMARK/$FWMARK" table "$ROUTE_TABLE" pref 15000
    ip route add local 0.0.0.0/0 dev lo table "$ROUTE_TABLE"

    iptables -t mangle -N PUT_DIVERT 2>/dev/null || iptables -t mangle -F PUT_DIVERT
    iptables -t mangle -A PUT_DIVERT -j MARK --set-xmark "$FWMARK/$FWMARK"
    iptables -t mangle -A PUT_DIVERT -j ACCEPT

    iptables -t mangle -N PUT_PREROUTING 2>/dev/null || iptables -t mangle -F PUT_PREROUTING
    iptables -t mangle -N PUT_OUTPUT 2>/dev/null || iptables -t mangle -F PUT_OUTPUT
    iptables -t mangle -A PUT_OUTPUT -o lo -j RETURN
    for uid in 0 1000 2000; do
        iptables -t mangle -A PUT_OUTPUT -m owner --uid-owner "$uid" -j RETURN
    done

    iptables -t mangle -A PUT_PREROUTING -m addrtype --dst-type LOCAL -j RETURN
    for net in 0.0.0.0/8 10.0.0.0/8 127.0.0.0/8 169.254.0.0/16 172.16.0.0/12 192.168.0.0/16 224.0.0.0/4 240.0.0.0/4; do
        iptables -t mangle -A PUT_PREROUTING -s "$net" -j RETURN
        iptables -t mangle -A PUT_PREROUTING -d "$net" -j RETURN
        iptables -t mangle -A PUT_OUTPUT -d "$net" -j RETURN
    done
    for p in 22 5555 8022 8765; do
        iptables -t mangle -A PUT_PREROUTING -p tcp --dport "$p" -j RETURN
        iptables -t mangle -A PUT_PREROUTING -p tcp --sport "$p" -j RETURN
        iptables -t mangle -A PUT_OUTPUT -p tcp --dport "$p" -j RETURN
        iptables -t mangle -A PUT_OUTPUT -p tcp --sport "$p" -j RETURN
    done

    iptables -t mangle -A PUT_PREROUTING -p tcp -m socket -j PUT_DIVERT
    iptables -t mangle -A PUT_OUTPUT -m mark --mark 0x200000/0x200000 -j RETURN

    iptables -t mangle -A PUT_OUTPUT -p tcp -j MARK --set-xmark "$FWMARK/$FWMARK"
    iptables -t mangle -A PUT_OUTPUT -p udp -j MARK --set-xmark "$FWMARK/$FWMARK"
    iptables -t mangle -A PUT_PREROUTING -p tcp -j TPROXY --on-port "$TPROXY_PORT" --tproxy-mark "$FWMARK/$FWMARK"
    iptables -t mangle -A PUT_PREROUTING -p udp -j TPROXY --on-port "$TPROXY_PORT" --tproxy-mark "$FWMARK/$FWMARK"

    iptables -t mangle -D PREROUTING -j PUT_PREROUTING 2>/dev/null || true
    iptables -t mangle -D OUTPUT -j PUT_OUTPUT 2>/dev/null || true
    iptables -t mangle -I PREROUTING 1 -j PUT_PREROUTING
    iptables -t mangle -I OUTPUT 1 -j PUT_OUTPUT

    ip -6 rule del fwmark "$FWMARK/$FWMARK" table "$ROUTE_TABLE" 2>/dev/null || true
    ip -6 route flush table "$ROUTE_TABLE" 2>/dev/null || true
    ip -6 rule add fwmark "$FWMARK/$FWMARK" table "$ROUTE_TABLE" pref 15000 2>/dev/null || true
    ip -6 route add local ::/0 dev lo table "$ROUTE_TABLE" 2>/dev/null || true

    ip6tables -t mangle -N PUT_DIVERT 2>/dev/null || ip6tables -t mangle -F PUT_DIVERT
    ip6tables -t mangle -A PUT_DIVERT -j MARK --set-xmark "$FWMARK/$FWMARK"
    ip6tables -t mangle -A PUT_DIVERT -j ACCEPT

    ip6tables -t mangle -N PUT_PREROUTING 2>/dev/null || ip6tables -t mangle -F PUT_PREROUTING
    ip6tables -t mangle -N PUT_OUTPUT 2>/dev/null || ip6tables -t mangle -F PUT_OUTPUT
    ip6tables -t mangle -A PUT_OUTPUT -o lo -j RETURN
    for uid in 0 1000 2000; do
        ip6tables -t mangle -A PUT_OUTPUT -m owner --uid-owner "$uid" -j RETURN
    done

    ip6tables -t mangle -A PUT_PREROUTING -m addrtype --dst-type LOCAL -j RETURN
    for net6 in ::1/128 fe80::/10 fc00::/7 ff00::/8; do
        ip6tables -t mangle -A PUT_PREROUTING -d "$net6" -j RETURN
        ip6tables -t mangle -A PUT_OUTPUT -d "$net6" -j RETURN
    done
    ip6tables -t mangle -A PUT_PREROUTING -p tcp -m socket -j PUT_DIVERT
    ip6tables -t mangle -A PUT_OUTPUT -m mark --mark 0x200000/0x200000 -j RETURN
    ip6tables -t mangle -A PUT_OUTPUT -p tcp -j MARK --set-xmark "$FWMARK/$FWMARK"
    ip6tables -t mangle -A PUT_OUTPUT -p udp -j MARK --set-xmark "$FWMARK/$FWMARK"
    ip6tables -t mangle -A PUT_PREROUTING -p tcp -j TPROXY --on-port "$TPROXY_PORT" --tproxy-mark "$FWMARK/$FWMARK"
    ip6tables -t mangle -A PUT_PREROUTING -p udp -j TPROXY --on-port "$TPROXY_PORT" --tproxy-mark "$FWMARK/$FWMARK"

    ip6tables -t mangle -D PREROUTING -j PUT_PREROUTING 2>/dev/null || true
    ip6tables -t mangle -D OUTPUT -j PUT_OUTPUT 2>/dev/null || true
    ip6tables -t mangle -I PREROUTING 1 -j PUT_PREROUTING
    ip6tables -t mangle -I OUTPUT 1 -j PUT_OUTPUT
}

clean_iptables() {
    iptables -t mangle -D PREROUTING -j PUT_PREROUTING 2>/dev/null || true
    iptables -t mangle -D OUTPUT -j PUT_OUTPUT 2>/dev/null || true
    iptables -t mangle -F PUT_PREROUTING 2>/dev/null || true
    iptables -t mangle -F PUT_OUTPUT 2>/dev/null || true
    iptables -t mangle -F PUT_DIVERT 2>/dev/null || true
    iptables -t mangle -X PUT_PREROUTING 2>/dev/null || true
    iptables -t mangle -X PUT_OUTPUT 2>/dev/null || true
    iptables -t mangle -X PUT_DIVERT 2>/dev/null || true
    ip rule del fwmark "$FWMARK/$FWMARK" table "$ROUTE_TABLE" 2>/dev/null || true
    ip route flush table "$ROUTE_TABLE" 2>/dev/null || true

    ip6tables -t mangle -D PREROUTING -j PUT_PREROUTING 2>/dev/null || true
    ip6tables -t mangle -D OUTPUT -j PUT_OUTPUT 2>/dev/null || true
    ip6tables -t mangle -F PUT_PREROUTING 2>/dev/null || true
    ip6tables -t mangle -F PUT_OUTPUT 2>/dev/null || true
    ip6tables -t mangle -F PUT_DIVERT 2>/dev/null || true
    ip6tables -t mangle -X PUT_PREROUTING 2>/dev/null || true
    ip6tables -t mangle -X PUT_OUTPUT 2>/dev/null || true
    ip6tables -t mangle -X PUT_DIVERT 2>/dev/null || true
    ip -6 rule del fwmark "$FWMARK/$FWMARK" table "$ROUTE_TABLE" 2>/dev/null || true
    ip -6 route flush table "$ROUTE_TABLE" 2>/dev/null || true
}

start_put() {
    init_profile
    stop_put >/dev/null 2>&1 || true
    if ! "$BIN" check -c "$PROFILE_DIR/config.json" >>"$LOG_FILE" 2>&1; then
        log "ERROR: config check failed"
        exit 1
    fi
    setup_iptables
        nohup "$BIN" run -c "$PROFILE_DIR/config.json" >>"$LOG_FILE" 2>&1 &
    NEW_PID=$!
    sleep 2
    if kill -0 "$NEW_PID" 2>/dev/null; then
        echo "$NEW_PID" > "$PID_FILE"
        log "STARTED PID $NEW_PID"
    else
        clean_iptables
        log "ERROR: sing-box exited early, iptables rolled back"
        exit 1
    fi
}

stop_put() {
    if [ -f "$PID_FILE" ]; then
        kill "$(cat "$PID_FILE")" 2>/dev/null || true
        rm -f "$PID_FILE"
    fi
    killall -9 sing-box 2>/dev/null || true
    clean_iptables
    log "STOPPED"
}

watch_tile() {
    ip monitor link | while read -r line; do
        case "$line" in
            *"tun0"*"DOWN"*|*"Deleted"*"tun0"*)
                if [ -f "$PID_FILE" ]; then
                    log "Tile VPN disabled by user -> stopping PUT"
                    stop_put
                fi
                ;;
        esac
    done
}

self_test() {
    echo "=== P.U.T. v2.1 Self-Test ==="
    if [ -x "$BIN" ]; then echo "[OK] Binary: $BIN"; else echo "[FAIL] Binary missing: $BIN"; return 1; fi
    if [ -f "$PROFILE_DIR/config.json" ]; then echo "[OK] Config: $PROFILE_DIR/config.json"; else echo "[FAIL] Config missing"; return 1; fi
    for f in geosite-ru.srs geoip-ru.srs geosite-foreign.srs white-domains.json slow-domains.json custom-domains.json; do
        if [ -s "$PROFILE_DIR/$f" ]; then echo "[OK] RuleSet: $f"; else echo "[WARN] Missing or empty: $f"; fi
    done
    if "$BIN" check -c "$PROFILE_DIR/config.json"; then echo "[OK] sing-box check passed"; else echo "[FAIL] sing-box check failed"; return 1; fi
}

case "$1" in
    start) start_put ;;
    stop) stop_put ;;
    restart) start_put ;;
    watch) watch_tile ;;
    test|self-test) self_test ;;
    toggle)
        if [ -f "$PID_FILE" ] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
            stop_put
        else
            start_put
        fi
        ;;
    status)
        if [ -f "$PID_FILE" ] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
            echo "RUNNING (PID $(cat "$PID_FILE"))"
        else
            echo "STOPPED"
        fi
        ;;
    *) echo "Usage: $0 {start|stop|restart|toggle|status|test|watch}" ;;
esac
