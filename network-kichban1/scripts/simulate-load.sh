#!/bin/bash
# ============================================
# SIMULATE LOAD SCRIPT
# Tạo điều kiện mạng xấu để test auto-tuner
# ============================================

set -e

echo "=========================================="
echo "  NETWORK LOAD SIMULATOR"
echo "=========================================="

# --- Cleanup function ---
cleanup() {
    echo ""
    echo "[*] Cleaning up..."
    sudo tc qdisc del dev lo root 2>/dev/null || true
    pkill -f "iperf3 -s" 2>/dev/null || true
    echo "[*] Done!"
}

check_dependencies() {
    if ! command -v iperf3 >/dev/null 2>&1; then
        echo "ERROR: iperf3 not found. Install iperf3 to run load simulation."
        exit 1
    fi
}

check_dependencies

trap cleanup EXIT

# --- Step 1: Reset về baseline ---
echo ""
echo "[1] Resetting to baseline (CUBIC)..."
sudo sysctl -w net.ipv4.tcp_congestion_control=cubic > /dev/null
sudo sysctl -w net.core.rmem_max=212992 > /dev/null
sudo sysctl -w net.core.wmem_max=212992 > /dev/null
sudo sysctl -w net.core.netdev_max_backlog=1000 > /dev/null

echo "    Current config:"
echo "    - CC: $(sysctl -n net.ipv4.tcp_congestion_control)"
echo "    - rmem_max: $(sysctl -n net.core.rmem_max)"
echo "    - backlog: $(sysctl -n net.core.netdev_max_backlog)"

# --- Step 2: Add network impairment ---
echo ""
echo "[2] Adding network latency (50ms) and packet loss (1%)..."
sudo tc qdisc replace dev lo root netem delay 50ms loss 1%
echo "    Applied: 50ms delay + 1% loss"

# --- Step 3: Start iperf3 server ---
echo ""
echo "[3] Starting iperf3 server..."
pkill -f "iperf3 -s" 2>/dev/null || true
iperf3 -s -D
sleep 1
echo "    Server running on port 5201"

# --- Step 4: Run load tests ---
echo ""
echo "[4] Running load tests (this will trigger auto-tuner)..."
echo "    Press Ctrl+C to stop"
echo ""

for i in {1..10}; do
    echo "--- Test round $i/10 ---"
    iperf3 -c 127.0.0.1 -t 15 -P 6 2>/dev/null | grep -E "(SUM|sender|receiver)"
    echo ""
    sleep 3
done

echo ""
echo "[*] Load test completed!"
echo "[*] Check auto-tuner logs to see tuning actions"
