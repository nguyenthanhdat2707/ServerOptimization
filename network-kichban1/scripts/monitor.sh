#!/bin/bash


get_metrics() {
    # Retransmits: số segments phải gửi lại
    local retrans=$(cat /proc/net/snmp | grep "Tcp:" | tail -1 | awk '{print $13}')
    # --- Softnet Statistics ---
    # Đọc /proc/net/softnet_stat (hex values)
    # Cột 1: packets processed
    # Cột 2: packets dropped (backlog overflow)
    # Cột 3: time_squeeze (CPU không đủ time xử lý)
    local drops=$(awk '{sum += strtonum("0x"$2)} END {print sum}' /proc/net/softnet_stat)
    local squeeze=$(awk '{sum += strtonum("0x"$3)} END {print sum}' /proc/net/softnet_stat)
    # --- Current Configuration ---
    local cc=$(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null)
    local rmem_max=$(sysctl -n net.core.rmem_max 2>/dev/null)
    local wmem_max=$(sysctl -n net.core.wmem_max 2>/dev/null)
    local backlog=$(sysctl -n net.core.netdev_max_backlog 2>/dev/null)
    # --- Output JSON ---
    cat << METRICS

    "timestamp": "$(date -Iseconds)",
    "retransmits": ${retrans:-0},
    "drops": ${drops:-0},
    "time_squeeze": ${squeeze:-0},
    "congestion_control": "${cc:-unknown}",
    "rmem_max": ${rmem_max:-0},
    "wmem_max": ${wmem_max:-0},
    "backlog": ${backlog:-0}
}
METRICS
}

# Chạy function
get_metrics
