#!/system/bin/sh
MODDIR="/data/adb/modules/put_router"
BIN="$MODDIR/system/bin/sing-box"
PROF_DIR="/sdcard/PUT_Profile"
CONF="$PROF_DIR/config.json"
PID_FILE="/data/local/tmp/put_singbox.pid"
LOG_FILE="$PROF_DIR/put.log"

TPROXY_PORT=12345
FWMARK="0x100000"
BYPASS_MARK="0x200000"
TABLE_ID=100

setup_tun() {
    if ! ip link show tun0 >/dev/null 2>&1; then
        ip tuntap add dev tun0 mode tun 2>/dev/null
    fi
    ip link set tun0 up 2>/dev/null
}

clean_rules() {
    ip rule del fwmark ${FWMARK}/${FWMARK} table ${TABLE_ID} 2>/dev/null
    ip route del local 0.0.0.0/0 dev lo table ${TABLE_ID} 2>/dev/null
    ip -6 rule del fwmark ${FWMARK}/${FWMARK} table ${TABLE_ID} 2>/dev/null
    ip -6 route del local ::/0 dev lo table ${TABLE_ID} 2>/dev/null

    iptables -t mangle -D PREROUTING -j PUT_PREROUTING 2>/dev/null
    iptables -t mangle -D OUTPUT -j PUT_OUTPUT 2>/dev/null
    iptables -t mangle -F PUT_PREROUTING 2>/dev/null
    iptables -t mangle -X PUT_PREROUTING 2>/dev/null
    iptables -t mangle -F PUT_OUTPUT 2>/dev/null
    iptables -t mangle -X PUT_OUTPUT 2>/dev/null

    ip6tables -t mangle -D PREROUTING -j PUT_PREROUTING 2>/dev/null
    ip6tables -t mangle -D OUTPUT -j PUT_OUTPUT 2>/dev/null
    ip6tables -t mangle -F PUT_PREROUTING 2>/dev/null
    ip6tables -t mangle -X PUT_PREROUTING 2>/dev/null
    ip6tables -t mangle -F PUT_OUTPUT 2>/dev/null
    ip6tables -t mangle -X PUT_OUTPUT 2>/dev/null
}

apply_rules() {
    clean_rules

    ip rule add fwmark ${FWMARK}/${FWMARK} table ${TABLE_ID} pref 100
    ip route add local 0.0.0.0/0 dev lo table ${TABLE_ID}
    ip -6 rule add fwmark ${FWMARK}/${FWMARK} table ${TABLE_ID} pref 100
    ip -6 route add local ::/0 dev lo table ${TABLE_ID}

    # --- IPv4 mangle ---
    iptables -t mangle -N PUT_PREROUTING
    iptables -t mangle -A PUT_PREROUTING -i lo -j RETURN
    iptables -t mangle -A PUT_PREROUTING -i tun0 -j RETURN
    for net in 127.0.0.0/8 10.0.0.0/8 172.16.0.0/12 192.168.0.0/16 224.0.0.0/4 255.255.255.255/32; do
        iptables -t mangle -A PUT_PREROUTING -d "$net" -j RETURN
    done
    iptables -t mangle -A PUT_PREROUTING -p tcp --dport 8765 -j RETURN
    iptables -t mangle -A PUT_PREROUTING -p tcp --sport 8765 -j RETURN
    iptables -t mangle -A PUT_PREROUTING -p tcp -j TPROXY --on-port ${TPROXY_PORT} --tproxy-mark ${FWMARK}/${FWMARK}
    iptables -t mangle -A PUT_PREROUTING -p udp -j TPROXY --on-port ${TPROXY_PORT} --tproxy-mark ${FWMARK}/${FWMARK}
    iptables -t mangle -I PREROUTING 1 -j PUT_PREROUTING

    iptables -t mangle -N PUT_OUTPUT
    iptables -t mangle -A PUT_OUTPUT -o lo -j RETURN
    iptables -t mangle -A PUT_OUTPUT -o tun0 -j RETURN
    iptables -t mangle -A PUT_OUTPUT -m mark --mark ${BYPASS_MARK}/${BYPASS_MARK} -j RETURN
    for net in 127.0.0.0/8 10.0.0.0/8 172.16.0.0/12 192.168.0.0/16 224.0.0.0/4 255.255.255.255/32; do
        iptables -t mangle -A PUT_OUTPUT -d "$net" -j RETURN
    done
    iptables -t mangle -A PUT_OUTPUT -p tcp --dport 8765 -j RETURN
    iptables -t mangle -A PUT_OUTPUT -p tcp --sport 8765 -j RETURN
    iptables -t mangle -A PUT_OUTPUT -p tcp -j MARK --set-xmark ${FWMARK}/${FWMARK}
    iptables -t mangle -A PUT_OUTPUT -p udp -j MARK --set-xmark ${FWMARK}/${FWMARK}
    iptables -t mangle -I OUTPUT 1 -j PUT_OUTPUT

    # --- IPv6 mangle ---
    ip6tables -t mangle -N PUT_PREROUTING
    ip6tables -t mangle -A PUT_PREROUTING -i lo -j RETURN
    ip6tables -t mangle -A PUT_PREROUTING -i tun0 -j RETURN
    for net in ::1/128 fc00::/7 fe80::/10 ff00::/8; do
        ip6tables -t mangle -A PUT_PREROUTING -d "$net" -j RETURN
    done
    ip6tables -t mangle -A PUT_PREROUTING -p tcp --dport 8765 -j RETURN
    ip6tables -t mangle -A PUT_PREROUTING -p tcp -j TPROXY --on-port ${TPROXY_PORT} --tproxy-mark ${FWMARK}/${FWMARK}
    ip6tables -t mangle -A PUT_PREROUTING -p udp -j TPROXY --on-port ${TPROXY_PORT} --tproxy-mark ${FWMARK}/${FWMARK}
    ip6tables -t mangle -I PREROUTING 1 -j PUT_PREROUTING

    ip6tables -t mangle -N PUT_OUTPUT
    ip6tables -t mangle -A PUT_OUTPUT -o lo -j RETURN
    ip6tables -t mangle -A PUT_OUTPUT -o tun0 -j RETURN
    ip6tables -t mangle -A PUT_OUTPUT -m mark --mark ${BYPASS_MARK}/${BYPASS_MARK} -j RETURN
    for net in ::1/128 fc00::/7 fe80::/10 ff00::/8; do
        ip6tables -t mangle -A PUT_OUTPUT -d "$net" -j RETURN
    done
    ip6tables -t mangle -A PUT_OUTPUT -p tcp --dport 8765 -j RETURN
    ip6tables -t mangle -A PUT_OUTPUT -p tcp -j MARK --set-xmark ${FWMARK}/${FWMARK}
    ip6tables -t mangle -A PUT_OUTPUT -p udp -j MARK --set-xmark ${FWMARK}/${FWMARK}
    ip6tables -t mangle -I OUTPUT 1 -j PUT_OUTPUT
}

start_put() {
    [ ! -f "$CONF" ] && mkdir -p "$PROF_DIR" && cp -rn "$MODDIR/profile/"* "$PROF_DIR/"
    if ! "$BIN" check -c "$CONF" >> "$LOG_FILE" 2>&1; then
        echo "[$(date)] ERROR: config check failed" >> "$LOG_FILE"
        exit 1
    fi
    stop_put
    setup_tun
    nohup "$BIN" run -c "$CONF" -D "$PROF_DIR" >> "$LOG_FILE" 2>&1 &
    echo $! > "$PID_FILE"
    sleep 1
    apply_rules
    echo "[$(date)] P.U.T. started (PID $(cat $PID_FILE))" >> "$LOG_FILE"
}

stop_put() {
    clean_rules
    if [ -f "$PID_FILE" ]; then
        kill "$(cat "$PID_FILE")" 2>/dev/null
        rm -f "$PID_FILE"
    fi
    pkill -f "$BIN" 2>/dev/null
    ip link set tun0 down 2>/dev/null
    ip tuntap del dev tun0 mode tun 2>/dev/null
    echo "[$(date)] P.U.T. stopped and rules cleaned" >> "$LOG_FILE"
}

case "$1" in
    start) start_put ;;
    stop) stop_put ;;
    restart) stop_put; sleep 1; start_put ;;
    status)
        if [ -f "$PID_FILE" ] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
            echo "RUNNING (PID $(cat "$PID_FILE"))"
        else
            echo "STOPPED"
        fi
        ;;
    *) echo "Usage: $0 {start|stop|restart|status}" ;;
esac
