#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BASE_DIR="$(dirname "$SCRIPT_DIR")"
CONFIG_FILE="$BASE_DIR/configs/thresholds.conf"
LOG_FILE="$BASE_DIR/logs/tuning.log"
MONITOR_SCRIPT="$SCRIPT_DIR/monitor.sh"

mkdir -p "$(dirname "$LOG_FILE")"

if [ ! -f "$CONFIG_FILE" ]; then
  echo "ERROR: Config not found: $CONFIG_FILE"
  exit 1
fi
# shellcheck disable=SC1090
source "$CONFIG_FILE"

CURRENT_LEVEL=1
STABLE_COUNT=0
PREV_CONNECTIONS=0

PREV_LISTEN_OVERFLOWS=0
PREV_LISTEN_DROPS=0

log_msg() {
  local level=$1 msg=$2
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] [$level] $msg" | tee -a "$LOG_FILE"
}

get_json_value() {
  local json="$1" key="$2"
  local compact val
  compact=$(echo "$json" | tr -d '\n\r\t ')
  val=$(echo "$compact" | sed -n 's/.*"'"$key"'":[[:space:]]*\([0-9]\+\).*/\1/p' | head -1)
  echo "${val:-0}"
}

sysctl_set() { sysctl -w "$1" >/dev/null; }

apply_level() {
  local level=$1 reason=$2
  log_msg "TUNING" "Applying Level $level ($reason)"

  case $level in
    1)
      sysctl_set "net.core.somaxconn=$L1_SOMAXCONN"
      sysctl_set "net.ipv4.tcp_max_syn_backlog=$L1_SYN_BACKLOG"
      sysctl_set "net.ipv4.tcp_fin_timeout=$L1_FIN_TIMEOUT"
      sysctl_set "net.ipv4.tcp_tw_reuse=$L1_TW_REUSE"
      sysctl_set "net.ipv4.tcp_keepalive_time=$L1_KEEPALIVE_TIME"
      sysctl_set "net.ipv4.tcp_keepalive_intvl=$L1_KEEPALIVE_INTVL"
      sysctl_set "net.ipv4.tcp_keepalive_probes=$L1_KEEPALIVE_PROBES"
      sysctl_set "net.ipv4.ip_local_port_range=$L1_PORT_RANGE"
      sysctl_set "net.ipv4.tcp_max_tw_buckets=$L1_TW_BUCKETS"
      ;;
    2)
      sysctl_set "net.core.somaxconn=$L2_SOMAXCONN"
      sysctl_set "net.ipv4.tcp_max_syn_backlog=$L2_SYN_BACKLOG"
      sysctl_set "net.ipv4.tcp_fin_timeout=$L2_FIN_TIMEOUT"
      sysctl_set "net.ipv4.tcp_tw_reuse=$L2_TW_REUSE"
      sysctl_set "net.ipv4.tcp_keepalive_time=$L2_KEEPALIVE_TIME"
      sysctl_set "net.ipv4.tcp_keepalive_intvl=$L2_KEEPALIVE_INTVL"
      sysctl_set "net.ipv4.tcp_keepalive_probes=$L2_KEEPALIVE_PROBES"
      sysctl_set "net.ipv4.ip_local_port_range=$L2_PORT_RANGE"
      sysctl_set "net.ipv4.tcp_max_tw_buckets=$L2_TW_BUCKETS"
      ;;
    3)
      sysctl_set "net.core.somaxconn=$L3_SOMAXCONN"
      sysctl_set "net.ipv4.tcp_max_syn_backlog=$L3_SYN_BACKLOG"
      sysctl_set "net.ipv4.tcp_fin_timeout=$L3_FIN_TIMEOUT"
      sysctl_set "net.ipv4.tcp_tw_reuse=$L3_TW_REUSE"
      sysctl_set "net.ipv4.tcp_keepalive_time=$L3_KEEPALIVE_TIME"
      sysctl_set "net.ipv4.tcp_keepalive_intvl=$L3_KEEPALIVE_INTVL"
      sysctl_set "net.ipv4.tcp_keepalive_probes=$L3_KEEPALIVE_PROBES"
      sysctl_set "net.ipv4.ip_local_port_range=$L3_PORT_RANGE"
      sysctl_set "net.ipv4.tcp_max_tw_buckets=$L3_TW_BUCKETS"
      ;;
    4)
      sysctl_set "net.core.somaxconn=$L4_SOMAXCONN"
      sysctl_set "net.ipv4.tcp_max_syn_backlog=$L4_SYN_BACKLOG"
      sysctl_set "net.ipv4.tcp_fin_timeout=$L4_FIN_TIMEOUT"
      sysctl_set "net.ipv4.tcp_tw_reuse=$L4_TW_REUSE"
      sysctl_set "net.ipv4.tcp_keepalive_time=$L4_KEEPALIVE_TIME"
      sysctl_set "net.ipv4.tcp_keepalive_intvl=$L4_KEEPALIVE_INTVL"
      sysctl_set "net.ipv4.tcp_keepalive_probes=$L4_KEEPALIVE_PROBES"
      sysctl_set "net.ipv4.ip_local_port_range=$L4_PORT_RANGE"
      sysctl_set "net.ipv4.tcp_max_tw_buckets=$L4_TW_BUCKETS"
      ;;
    5)
      sysctl_set "net.core.somaxconn=$L5_SOMAXCONN"
      sysctl_set "net.ipv4.tcp_max_syn_backlog=$L5_SYN_BACKLOG"
      sysctl_set "net.ipv4.tcp_fin_timeout=$L5_FIN_TIMEOUT"
      sysctl_set "net.ipv4.tcp_tw_reuse=$L5_TW_REUSE"
      sysctl_set "net.ipv4.tcp_keepalive_time=$L5_KEEPALIVE_TIME"
      sysctl_set "net.ipv4.tcp_keepalive_intvl=$L5_KEEPALIVE_INTVL"
      sysctl_set "net.ipv4.tcp_keepalive_probes=$L5_KEEPALIVE_PROBES"
      sysctl_set "net.ipv4.ip_local_port_range=$L5_PORT_RANGE"
      sysctl_set "net.ipv4.tcp_max_tw_buckets=$L5_TW_BUCKETS"
      ;;
    *) log_msg "ERROR" "Unknown level: $level"; return 0 ;;
  esac

  log_msg "SUCCESS" "Level $level applied - somaxconn=$(sysctl -n net.core.somaxconn), fin_timeout=$(sysctl -n net.ipv4.tcp_fin_timeout)"
}

calculate_target_level() {
  local connections=$1
  if   [ "$connections" -ge "$CONN_LEVEL_4" ]; then echo 5
  elif [ "$connections" -ge "$CONN_LEVEL_3" ]; then echo 4
  elif [ "$connections" -ge "$CONN_LEVEL_2" ]; then echo 3
  elif [ "$connections" -ge "$CONN_LEVEL_1" ]; then echo 2
  else echo 1
  fi
}

get_scale_down_threshold() {
  local level=$1
  case $level in
    2) echo $((CONN_LEVEL_1 * SCALE_DOWN_THRESHOLD_PERCENT / 100)) ;;
    3) echo $((CONN_LEVEL_2 * SCALE_DOWN_THRESHOLD_PERCENT / 100)) ;;
    4) echo $((CONN_LEVEL_3 * SCALE_DOWN_THRESHOLD_PERCENT / 100)) ;;
    5) echo $((CONN_LEVEL_4 * SCALE_DOWN_THRESHOLD_PERCENT / 100)) ;;
    *) echo 0 ;;
  esac
}

init_counters() {
  local metrics
  metrics=$(bash "$MONITOR_SCRIPT")
  PREV_LISTEN_OVERFLOWS=$(get_json_value "$metrics" "listen_overflows")
  PREV_LISTEN_DROPS=$(get_json_value "$metrics" "listen_drops")
  log_msg "INFO" "Init counters: listen_overflows=$PREV_LISTEN_OVERFLOWS listen_drops=$PREV_LISTEN_DROPS"
}

check_and_tune() {
  local metrics
  metrics=$(bash "$MONITOR_SCRIPT")

  local tcp_estab syn_recv time_wait tcp_inuse listen_overflows listen_drops
  tcp_estab=$(get_json_value "$metrics" "tcp_established")
  syn_recv=$(get_json_value "$metrics" "syn_recv")
  time_wait=$(get_json_value "$metrics" "time_wait")
  tcp_inuse=$(get_json_value "$metrics" "tcp_inuse")
  listen_overflows=$(get_json_value "$metrics" "listen_overflows")
  listen_drops=$(get_json_value "$metrics" "listen_drops")

  # LOGIC CŨ: conns = established + syn_recv
  local total_connections=$((tcp_estab + syn_recv))
  local target_level
  target_level=$(calculate_target_level "$total_connections")

  log_msg "MONITOR" "conns=$total_connections (estab=$tcp_estab, syn=$syn_recv, inuse=$tcp_inuse, tw=$time_wait) | Level: current=$CURRENT_LEVEL, target=$target_level"

  # SCALE UP: ngay lập tức
  if [ "$target_level" -gt "$CURRENT_LEVEL" ]; then
    log_msg "SCALE_UP" "Connections increased: $total_connections requires Level $target_level"
    CURRENT_LEVEL=$target_level
    apply_level "$CURRENT_LEVEL" "connections=$total_connections"
    STABLE_COUNT=0

  # SCALE DOWN: cần ổn định nhiều chu kỳ
  elif [ "$target_level" -lt "$CURRENT_LEVEL" ]; then
    local scale_down_threshold
    scale_down_threshold=$(get_scale_down_threshold "$CURRENT_LEVEL")

    if [ "$total_connections" -lt "$scale_down_threshold" ]; then
      STABLE_COUNT=$((STABLE_COUNT + 1))
      log_msg "STABLE" "Below threshold ($total_connections < $scale_down_threshold), stable_count=$STABLE_COUNT/$STABLE_CYCLES_TO_SCALE_DOWN"

      if [ "$STABLE_COUNT" -ge "$STABLE_CYCLES_TO_SCALE_DOWN" ]; then
        CURRENT_LEVEL=$((CURRENT_LEVEL - 1))
        log_msg "SCALE_DOWN" "Scaling down to Level $CURRENT_LEVEL"
        apply_level "$CURRENT_LEVEL" "stable for $STABLE_COUNT cycles"
        STABLE_COUNT=0
      fi
    else
      STABLE_COUNT=0
    fi
  else
    STABLE_COUNT=0
  fi

  # LISTEN queue counters: dùng DELTA (counter cumulative)
  local overflow_delta=$((listen_overflows - PREV_LISTEN_OVERFLOWS))
  local drops_delta=$((listen_drops - PREV_LISTEN_DROPS))
  if [ "$overflow_delta" -lt 0 ]; then overflow_delta=0; fi
  if [ "$drops_delta" -lt 0 ]; then drops_delta=0; fi

  PREV_LISTEN_OVERFLOWS=$listen_overflows
  PREV_LISTEN_DROPS=$listen_drops

  if { [ "$overflow_delta" -gt 0 ] || [ "$drops_delta" -gt 0 ]; } && [ "$CURRENT_LEVEL" -lt 5 ]; then
    log_msg "ALERT" "Listen queue issue: overflows+=$overflow_delta drops+=$drops_delta -> scale up"
    CURRENT_LEVEL=$((CURRENT_LEVEL + 1))
    apply_level "$CURRENT_LEVEL" "listen_overflows+=$overflow_delta listen_drops+=$drops_delta"
    STABLE_COUNT=0
  fi

  PREV_CONNECTIONS=$total_connections
}

show_status() {
  echo ""
  echo "=========================================="
  echo "  HIGH CONNECTION AUTO-TUNER"
  echo "=========================================="
  echo "Config file : $CONFIG_FILE"
  echo "Log file    : $LOG_FILE"
  echo "Interval    : ${CHECK_INTERVAL}s"
  echo ""
  echo "Connection Levels:"
  echo "  Level 1: 0 - $CONN_LEVEL_1"
  echo "  Level 2: $CONN_LEVEL_1 - $CONN_LEVEL_2"
  echo "  Level 3: $CONN_LEVEL_2 - $CONN_LEVEL_3"
  echo "  Level 4: $CONN_LEVEL_3 - $CONN_LEVEL_4"
  echo "  Level 5: $CONN_LEVEL_4+"
  echo ""
  echo "Scale down after: $STABLE_CYCLES_TO_SCALE_DOWN stable cycles"
  echo "Scale-down threshold percent: ${SCALE_DOWN_THRESHOLD_PERCENT}%"
  echo ""
  echo "Current kernel config:"
  echo "  somaxconn   : $(sysctl -n net.core.somaxconn)"
  echo "  syn_backlog : $(sysctl -n net.ipv4.tcp_max_syn_backlog)"
  echo "  fin_timeout : $(sysctl -n net.ipv4.tcp_fin_timeout)"
  echo "  tw_reuse    : $(sysctl -n net.ipv4.tcp_tw_reuse)"
  echo "  port_range  : $(sysctl -n net.ipv4.ip_local_port_range)"
  echo "=========================================="
  echo ""
}

cleanup() { log_msg "INFO" "Auto-tuner stopped"; exit 0; }

trap cleanup SIGINT SIGTERM

if [ "${EUID}" -ne 0 ]; then
  echo "ERROR: Cần chạy với sudo"
  echo "Usage: sudo $0"
  exit 1
fi

show_status
log_msg "INFO" "=== High Connection Auto-Tuner Started ==="
log_msg "INFO" "Starting at Level $CURRENT_LEVEL"

apply_level 1 "initial baseline"
init_counters

while true; do
  check_and_tune
  sleep "$CHECK_INTERVAL"
done
