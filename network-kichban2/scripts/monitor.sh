#!/bin/bash
set -euo pipefail

sockstat_tcp_get() {
  local key="$1"
  awk -v K="$key" '
    $1=="TCP:"{
      for(i=1;i<=NF;i++){
        if($i==K){ print $(i+1); exit }
      }
    }' /proc/net/sockstat 2>/dev/null || echo 0
}

tcpext_get() {
  local key="$1"
  awk -v K="$key" '
    $1=="TcpExt:"{
      if(!hdr){
        for(i=2;i<=NF;i++) if($i==K){col=i}
        hdr=1
      } else {
        print (col?$(col):0); exit
      }
    }' /proc/net/netstat 2>/dev/null || echo 0
}

# TCP states (IPv4+IPv6) via ss; -H: no header
tcp_established=$(ss -Htan state established 2>/dev/null | wc -l || echo 0)
syn_recv=$(ss -Htan state syn-recv 2>/dev/null | wc -l || echo 0)
time_wait=$(ss -Htan state time-wait 2>/dev/null | wc -l || echo 0)
close_wait=$(ss -Htan state close-wait 2>/dev/null | wc -l || echo 0)

# sockstat
tcp_inuse=$(sockstat_tcp_get "inuse"); tcp_inuse=${tcp_inuse:-0}
tcp_orphan=$(sockstat_tcp_get "orphan"); tcp_orphan=${tcp_orphan:-0}
tcp_tw=$(sockstat_tcp_get "tw"); tcp_tw=${tcp_tw:-0}

# current sysctl snapshot
somaxconn=$(sysctl -n net.core.somaxconn 2>/dev/null || echo 0)
syn_backlog=$(sysctl -n net.ipv4.tcp_max_syn_backlog 2>/dev/null || echo 0)
fin_timeout=$(sysctl -n net.ipv4.tcp_fin_timeout 2>/dev/null || echo 0)
tw_reuse=$(sysctl -n net.ipv4.tcp_tw_reuse 2>/dev/null || echo 0)

# cumulative counters since boot
listen_overflows=$(tcpext_get "ListenOverflows"); listen_overflows=${listen_overflows:-0}
listen_drops=$(tcpext_get "ListenDrops"); listen_drops=${listen_drops:-0}

# one-line JSON for easy parsing
printf '{"timestamp":"%s","tcp_established":%d,"tcp_inuse":%d,"syn_recv":%d,"time_wait":%d,"close_wait":%d,"tcp_orphan":%d,"tcp_tw":%d,"listen_overflows":%d,"listen_drops":%d,"current_somaxconn":%d,"current_syn_backlog":%d,"current_fin_timeout":%d,"current_tw_reuse":%d}\n' \
  "$(date -Iseconds)" \
  "${tcp_established:-0}" "${tcp_inuse:-0}" "${syn_recv:-0}" "${time_wait:-0}" "${close_wait:-0}" \
  "${tcp_orphan:-0}" "${tcp_tw:-0}" "${listen_overflows:-0}" "${listen_drops:-0}" \
  "${somaxconn:-0}" "${syn_backlog:-0}" "${fin_timeout:-0}" "${tw_reuse:-0}"
