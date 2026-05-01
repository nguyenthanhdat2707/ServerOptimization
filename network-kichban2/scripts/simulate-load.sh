#!/bin/bash
# ============================================
# SIMULATE LOAD - HIGH CONNECTION
# Auto parse latency, RPS, socket errors
# Auto adjust FD when auto-tuner is running
# ============================================

set -e

FAST_MODE=0
while [ "$#" -gt 0 ]; do
    case "$1" in
        --fast|-f)
            FAST_MODE=1
            shift
            ;;
        *)
            echo "Usage: $0 [--fast]"
            exit 1
            ;;
    esac
done

AUTO_TUNER_NAME="auto-tuner.sh"

# ---------------------------------------------
# Detect auto-tuner and adjust FD
# ---------------------------------------------
echo "=========================================="
echo "[INFO] Checking auto-tuner status..."
echo "=========================================="

CURRENT_FD=$(ulimit -n)

if pgrep "$AUTO_TUNER_NAME" >/dev/null 2>&1; then
    echo "[INFO] auto-tuner.sh is running "
    TARGET_FD=200000
    ulimit -n "$TARGET_FD"

else
    echo "[INFO] auto-tuner not detected "
    TARGET_FD=1024
    ulimit -n "$TARGET_FD"

fi

# ---------------------------------------------
# Function: RUN WRK + Parse Metrics
# ---------------------------------------------
run_wrk() {
    local THREADS="$1"
    local CONNS="$2"
    local DURATION="$3"

    echo "[*] Running wrk: -t$THREADS -c$CONNS -d$DURATION ..."
    echo ""

    local OUTPUT
    OUTPUT=$(wrk -t"$THREADS" -c"$CONNS" -d"$DURATION" http://localhost/ 2>&1)


    local LAT_AVG=$(echo "$OUTPUT" | grep "Latency" | awk '{print $2}')
    local LAT_STDEV=$(echo "$OUTPUT" | grep "Latency" | awk '{print $3}')
    local LAT_MAX=$(echo "$OUTPUT" | grep "Latency" | awk '{print $4}')
    local REQ_SEC=$(echo "$OUTPUT" | grep "Requests/sec" | awk '{print $2}')
    local TRANSFER_SEC=$(echo "$OUTPUT" | grep "Transfer/sec" | awk '{print $2, $3}')
    local SOCKET_ERR=$(echo "$OUTPUT" | grep -i "Socket errors" | sed 's/Socket errors: //')

    echo "-----------------------------------------"
    echo "  Latency Avg     : $LAT_AVG"
    echo "  Latency Stdev   : $LAT_STDEV"
    echo "  Latency Max     : $LAT_MAX"
    echo "  Requests/sec    : $REQ_SEC"
    echo "  Transfer/sec    : $TRANSFER_SEC"
    echo "  Socket Errors   : ${SOCKET_ERR:-0}"
    echo "-----------------------------------------"
    echo ""
}

# ---------------------------------------------
# Check & start simple HTTP server if needed
# ---------------------------------------------
check_server() {
    if curl -s http://localhost > /dev/null 2>&1; then
        echo "[OK] Server is running on localhost"
        return 0
    else
        echo "[WARN] No server → starting Python HTTP server..."
        mkdir -p /tmp/test-server
        echo "OK" > /tmp/test-server/index.html
        cd /tmp/test-server
        python3 -m http.server 80 &
        SERVER_PID=$!
        sleep 2
        echo "[OK] Python server started (PID: $SERVER_PID)"
    fi
}

# ---------------------------------------------
# Cleanup on exit
# ---------------------------------------------
cleanup() {
    echo ""
    echo "[*] Cleaning up..."
    [ ! -z "$SERVER_PID" ] && kill $SERVER_PID 2>/dev/null
    echo "[*] Done!"
}
trap cleanup EXIT


echo "=========================================="
echo "  HIGH CONNECTION LOAD SIMULATOR"
echo "=========================================="
echo ""

# Ensure wrk installed
if ! command -v wrk &> /dev/null; then
    echo "wrk not found. Installing..."
    sudo dnf install -y wrk 2>/dev/null || sudo apt install -y wrk 2>/dev/null
fi

check_server

echo ""
if [ "$FAST_MODE" -eq 1 ]; then
    echo "Load test phases: FAST mode"
    echo "  Phase 1: Warm-up (200 connections, 10s)"
    echo "  Phase 2: Medium (1000 connections, 10s)"
    echo "  Phase 3: High (2500 connections, 12s)"
    echo "  Phase 4: Very High (5000 connections, 12s)"
    echo "  Phase 5: Peak (8000 connections, 15s)"
    echo "  Phase 6: Cool-down"
    echo ""
    echo "Press Ctrl+C to stop"
    echo ""

    echo "--- Phase 1: Warm-up (200 connections, 10s) ---"
    run_wrk 4 200 10s
    sleep 2

    echo "--- Phase 2: Medium (1000 connections, 10s) ---"
    run_wrk 8 1000 10s
    sleep 2

    echo "--- Phase 3: High (2500 connections, 12s) ---"
    run_wrk 8 2500 12s
    sleep 2

    echo "--- Phase 4: Very High (5000 connections, 12s) ---"
    run_wrk 12 5000 12s
    sleep 2

    echo "--- Phase 5: Peak (8000 connections, 15s) ---"
    run_wrk 12 8000 15s
    sleep 2

    echo "--- Phase 6: Cool-down ---"
    echo ""
    echo "Reducing to 5000 connections..."
    run_wrk 8 5000 10s
    sleep 2

    echo "Reducing to 2000 connections..."
    run_wrk 4 2000 10s
    sleep 2

    echo "Reducing to 200 connections..."
    run_wrk 2 200 10s
else
    echo "Load test phases:"
    echo "  Phase 1: Warm-up (500 connections)"
    echo "  Phase 2: Medium (2000 connections)"
    echo "  Phase 3: High (5000 connections)"
    echo "  Phase 4: Very High (10000 connections)"
    echo "  Phase 5: Peak (15000 connections)"
    echo "  Phase 6: Cool-down"
    echo ""
    echo "Press Ctrl+C to stop"
    echo ""

    echo "--- Phase 1: Warm-up (500 connections, 30s) ---"
    run_wrk 4 500 30s
    sleep 5

    echo "--- Phase 2: Medium (2000 connections, 30s) ---"
    run_wrk 8 2000 30s
    sleep 5

    echo "--- Phase 3: High (5000 connections, 30s) ---"
    run_wrk 8 5000 30s
    sleep 5

    echo "--- Phase 4: Very High (10000 connections, 30s) ---"
    run_wrk 12 10000 30s
    sleep 5

    echo "--- Phase 5: Peak (15000 connections, 30s) ---"
    run_wrk 12 15000 30s
    sleep 5

    echo "--- Phase 6: Cool-down ---"
    echo ""
    echo "Reducing to 8000 connections..."
    run_wrk 8 8000 20s
    sleep 5

    echo "Reducing to 3000 connections..."
    run_wrk 4 3000 20s
    sleep 5

    echo "Reducing to 500 connections..."
    run_wrk 2 500 20s
fi

echo ""
echo "=========================================="
echo "  LOAD TEST COMPLETED"
echo "=========================================="
echo ""
echo "Check auto-tuner logs (if enabled):"
echo "  cat logs/tuning.log"
EOF

chmod +x scripts/simulate-load.sh

