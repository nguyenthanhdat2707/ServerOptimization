#!/bin/bash
# ============================================
# AUTO-TUNER SCRIPT
# Tự động phân tích metrics và apply tuning
# - Scale UP khi tải nặng (retrans/drops/squeeze_delta cao)
# - Cooldown / rollback về baseline khi tải đã hạ
# ============================================

set -e

# --- Functions ---
check_dependencies() {
    local missing=""
    
    if ! command -v sysctl >/dev/null 2>&1; then
        missing="$missing sysctl"
    fi
    
    if ! command -v modprobe >/dev/null 2>&1; then
        missing="$missing modprobe"
    fi
    
    if [ -n "$missing" ]; then
        echo "ERROR: Missing dependencies:$missing"
        echo "Please install required packages."
        exit 1
    fi
}

validate_config() {
    # Check required variables
    local required_vars="RETRANS_THRESHOLD DROPS_THRESHOLD SQUEEZE_THRESHOLD TARGET_RMEM_MAX TARGET_WMEM_MAX TARGET_TCP_RMEM TARGET_TCP_WMEM TARGET_BACKLOG TARGET_CC CHECK_INTERVAL COOLDOWN_STEPS LOW_RETRANS_THRESHOLD LOW_DROPS_THRESHOLD LOW_SQUEEZE_THRESHOLD"
    
    for var in $required_vars; do
        if [ -z "${!var}" ]; then
            echo "ERROR: Required config variable '$var' not defined in $CONFIG_FILE"
            exit 1
        fi
    done
    
    # Validate numeric values
    if ! [[ "$CHECK_INTERVAL" =~ ^[0-9]+$ ]] || [ "$CHECK_INTERVAL" -le 0 ]; then
        echo "ERROR: CHECK_INTERVAL must be a positive integer"
        exit 1
    fi
}

# --- Đường dẫn ---
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BASE_DIR="$(dirname "$SCRIPT_DIR")"
CONFIG_FILE="$BASE_DIR/configs/thresholds.conf"
LOG_FILE="$BASE_DIR/logs/tuning.log"
MONITOR_SCRIPT="$SCRIPT_DIR/monitor.sh"

# --- Load config ---
if [ ! -f "$CONFIG_FILE" ]; then
    echo "ERROR: Config file not found: $CONFIG_FILE"
    exit 1
fi

source "$CONFIG_FILE"

# --- Validate setup ---
check_dependencies
validate_config

# --- Biến theo dõi ---
PREV_RETRANS=0
PREV_DROPS=0
PREV_SQUEEZE=0
TUNING_APPLIED=false

# --- Lưu baseline để rollback (thường là kernel default tại thời điểm start) ---
BASE_RMEM_MAX=$(sysctl -n net.core.rmem_max)
BASE_WMEM_MAX=$(sysctl -n net.core.wmem_max)
BASE_TCP_RMEM=$(sysctl -n net.ipv4.tcp_rmem)
BASE_TCP_WMEM=$(sysctl -n net.ipv4.tcp_wmem)
BASE_CC=$(sysctl -n net.ipv4.tcp_congestion_control)
BASE_BACKLOG=$(sysctl -n net.core.netdev_max_backlog)
BASE_QDISC=$(sysctl -n net.core.default_qdisc)

# --- Biến theo dõi thời gian hệ thống "êm" ---
IDLE_COUNT=0

# ============================================
# FUNCTIONS
# ============================================

log_msg() {
    local level=$1
    local msg=$2
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [$level] $msg" | tee -a "$LOG_FILE"
}

apply_tuning() {
    local param=$1
    local value=$2
    local reason=$3

    log_msg "TUNING" "$param = $value (Reason: $reason)"

    if sudo sysctl -w "$param=$value" >> "$LOG_FILE" 2>&1; then
        log_msg "SUCCESS" "Applied $param"
    else
        log_msg "ERROR" "Failed to apply $param"
    fi
}

# Parser JSON đơn giản: lấy value theo key "key": value
get_json_value() {
    local json=$1
    local key=$2
    # cut -f2- để giữ cả chuỗi có khoảng trắng (VD: "4096 1048576 67108864")
    echo "$json" | grep -o "\"$key\": [^,}]*" | cut -d' ' -f2- | tr -d '"'
}

check_and_tune() {
    # --- Lấy metrics hiện tại từ monitor.sh ---
    local metrics
    metrics=$("$MONITOR_SCRIPT")

    local retrans drops squeeze current_cc current_rmem current_backlog
    retrans=$(get_json_value "$metrics" "retransmits")
    drops=$(get_json_value "$metrics" "drops")
    squeeze=$(get_json_value "$metrics" "time_squeeze")
    current_cc=$(get_json_value "$metrics" "congestion_control")
    current_rmem=$(get_json_value "$metrics" "rmem_max")
    current_backlog=$(get_json_value "$metrics" "backlog")

    # --- Tính delta (thay đổi từ lần check trước) ---
    local retrans_delta drops_delta squeeze_delta
    retrans_delta=$((retrans - PREV_RETRANS))
    drops_delta=$((drops - PREV_DROPS))
    squeeze_delta=$((squeeze - PREV_SQUEEZE))

    # Nếu counter bị reset / overflow → cho về 0
    if [ "$retrans_delta" -lt 0 ]; then retrans_delta=0; fi
    if [ "$drops_delta" -lt 0 ]; then drops_delta=0; fi
    if [ "$squeeze_delta" -lt 0 ]; then squeeze_delta=0; fi

    # Chỉ log khi có thay đổi đáng kể
    if [ "$retrans_delta" -gt 0 ] || [ "$drops_delta" -gt 0 ] || [ "$squeeze_delta" -gt 0 ]; then
        log_msg "MONITOR" "retrans_delta=$retrans_delta, drops_delta=$drops_delta, squeeze_delta=$squeeze_delta"
    fi

    # ============================================
    # SCALE UP: Khi tải nặng
    # ============================================

    # Rule 1: Retransmits cao → tăng buffer + đổi congestion control
    if [ "$retrans_delta" -gt "$RETRANS_THRESHOLD" ]; then
        log_msg "ALERT" "High retransmits: $retrans_delta (threshold: $RETRANS_THRESHOLD)"

        # Tăng buffer nếu chưa đạt target
        if [ "$current_rmem" -lt "$TARGET_RMEM_MAX" ]; then
            apply_tuning "net.core.rmem_max" "$TARGET_RMEM_MAX" "high retransmits"
            apply_tuning "net.core.wmem_max" "$TARGET_WMEM_MAX" "high retransmits"
            apply_tuning "net.ipv4.tcp_rmem" "$TARGET_TCP_RMEM" "high retransmits"
            apply_tuning "net.ipv4.tcp_wmem" "$TARGET_TCP_WMEM" "high retransmits"
        fi

        # Đổi congestion control sang TARGET_CC (VD: bbr) nếu đang khác
        if [ "$current_cc" != "$TARGET_CC" ]; then
            sudo modprobe tcp_bbr 2>/dev/null || true
            apply_tuning "net.core.default_qdisc" "fq" "BBR requirement"
            apply_tuning "net.ipv4.tcp_congestion_control" "$TARGET_CC" "high retransmits"
        fi

        TUNING_APPLIED=true
    fi

    # Rule 2: drops hoặc squeeze_delta cao → tăng netdev backlog
    if [ "$drops_delta" -gt "$DROPS_THRESHOLD" ] || [ "$squeeze_delta" -gt "$SQUEEZE_THRESHOLD" ]; then
        log_msg "ALERT" "Network bottleneck: drops_delta=$drops_delta, squeeze_delta=$squeeze_delta"

        if [ "$current_backlog" -lt "$TARGET_BACKLOG" ]; then
            apply_tuning "net.core.netdev_max_backlog" "$TARGET_BACKLOG" "high drops/squeeze"
        fi

        TUNING_APPLIED=true
    fi

    # ============================================
    # COOLDOWN: Khi tải đã hạ (rollback về baseline)
    # ============================================

    # Hệ thống "êm" nếu các delta & squeeze_delta đều nhỏ hơn ngưỡng thấp
    if [ "$retrans_delta" -lt "$LOW_RETRANS_THRESHOLD" ] && \
       [ "$drops_delta" -lt "$LOW_DROPS_THRESHOLD" ] && \
       [ "$squeeze_delta" -lt "$LOW_SQUEEZE_THRESHOLD" ]; then
        IDLE_COUNT=$((IDLE_COUNT + 1))
    else
        IDLE_COUNT=0
    fi

    # Nếu hệ thống êm liên tục đủ lâu và trước đó từng apply tuning
    if [ "$IDLE_COUNT" -ge "$COOLDOWN_STEPS" ] && [ "$TUNING_APPLIED" = true ]; then
        log_msg "INFO" "Low load for $IDLE_COUNT intervals -> rollback to baseline"

        # Bước 1: rollback backlog
        apply_tuning "net.core.netdev_max_backlog" "$BASE_BACKLOG" "cooldown"

        # Bước 2: rollback buffer sizes
        apply_tuning "net.core.rmem_max" "$BASE_RMEM_MAX" "cooldown"
        apply_tuning "net.core.wmem_max" "$BASE_WMEM_MAX" "cooldown"
        apply_tuning "net.ipv4.tcp_rmem" "$BASE_TCP_RMEM" "cooldown"
        apply_tuning "net.ipv4.tcp_wmem" "$BASE_TCP_WMEM" "cooldown"

        # Bước 3: rollback congestion control & qdisc
        apply_tuning "net.ipv4.tcp_congestion_control" "$BASE_CC" "cooldown"
        apply_tuning "net.core.default_qdisc" "$BASE_QDISC" "cooldown"

        # Reset state
        TUNING_APPLIED=false
        IDLE_COUNT=0
    fi

    # --- Cập nhật previous values cho vòng lặp sau ---
    PREV_RETRANS=$retrans
    PREV_DROPS=$drops
    PREV_SQUEEZE=$squeeze
}

show_status() {
    echo ""
    echo "=========================================="
    echo "  AUTO-TUNER STATUS"
    echo "=========================================="
    echo "Config file : $CONFIG_FILE"
    echo "Log file    : $LOG_FILE"
    echo "Interval    : ${CHECK_INTERVAL}s"
    echo ""
    echo "Thresholds (Scale UP):"
    echo "  - Retransmits delta : $RETRANS_THRESHOLD"
    echo "  - Drops delta       : $DROPS_THRESHOLD"
    echo "  - Squeeze delta     : $SQUEEZE_THRESHOLD"
    echo ""
    echo "Cooldown config (Scale DOWN):"
    echo "  - COOLDOWN_STEPS         : $COOLDOWN_STEPS"
    echo "  - LOW_RETRANS_THRESHOLD  : $LOW_RETRANS_THRESHOLD"
    echo "  - LOW_DROPS_THRESHOLD    : $LOW_DROPS_THRESHOLD"
    echo "  - LOW_SQUEEZE_THRESHOLD  : $LOW_SQUEEZE_THRESHOLD"
    echo ""
    echo "Current config:"
    sysctl net.ipv4.tcp_congestion_control
    sysctl net.core.rmem_max
    sysctl net.core.netdev_max_backlog
    echo "=========================================="
    echo ""
}

cleanup() {
    log_msg "INFO" "Auto-tuner stopped"
    exit 0
}

# ============================================
# MAIN
# ============================================

# Bắt signal để cleanup
trap cleanup SIGINT SIGTERM

# Cảnh báo nếu không chạy bằng root (tuning vẫn thử với sudo)
if [ "$EUID" -ne 0 ]; then
    echo "WARNING: Chạy với sudo để có thể apply tuning"
    echo "Usage: sudo $0"
fi

# Hiển thị status ban đầu
show_status

log_msg "INFO" "=== Auto-Tuner Started ==="

# Lấy metrics ban đầu làm baseline cho delta
initial_metrics=$("$MONITOR_SCRIPT")
PREV_RETRANS=$(get_json_value "$initial_metrics" "retransmits")
PREV_DROPS=$(get_json_value "$initial_metrics" "drops")
PREV_SQUEEZE=$(get_json_value "$initial_metrics" "time_squeeze")

log_msg "INFO" "Initial counters: retrans=$PREV_RETRANS, drops=$PREV_DROPS, squeeze=$PREV_SQUEEZE"

# Main loop
while true; do
    check_and_tune
    sleep "$CHECK_INTERVAL"
done

