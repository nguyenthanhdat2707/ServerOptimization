# Network Auto-Tuning Scripts (High Throughput)

Scripts for automatic network parameter tuning based on retransmits, drops, and time squeeze metrics.

## Scripts Overview

### auto-tuner.sh
Main auto-tuning script that monitors network metrics and applies optimizations.

**Features:**
- Monitors retransmits, packet drops, and time squeeze
- Scales up buffer sizes and congestion control when load is high
- Rolls back to baseline when load decreases
- Configurable thresholds and targets

**Configuration (thresholds.conf):**
```bash
# Scale-up thresholds
RETRANS_THRESHOLD=100      # Retransmit delta threshold
DROPS_THRESHOLD=50         # Packet drops delta threshold
SQUEEZE_THRESHOLD=1000     # Time squeeze delta threshold

# Target values for optimization
TARGET_RMEM_MAX=4194304   # 4MB receive buffer
TARGET_WMEM_MAX=4194304   # 4MB send buffer
TARGET_TCP_RMEM="4096 1048576 4194304"  # TCP receive buffer
TARGET_TCP_WMEM="4096 1048576 4194304"  # TCP send buffer
TARGET_BACKLOG=5000       # Netdev backlog
TARGET_CC=bbr             # Congestion control

# Monitoring
CHECK_INTERVAL=10          # Check every 10 seconds

# Scale-down (cooldown)
COOLDOWN_STEPS=6           # Stable cycles before rollback
LOW_RETRANS_THRESHOLD=10   # Low retransmit threshold
LOW_DROPS_THRESHOLD=5      # Low drops threshold
LOW_SQUEEZE_THRESHOLD=100  # Low squeeze threshold
```

**Usage:**
```bash
sudo ./auto-tuner.sh
```

**Dependencies:**
- sysctl
- modprobe
- sudo access

### monitor.sh
Network metrics collection script.

**Collected Metrics:**
- Retransmits (from /proc/net/snmp)
- Packet drops (from /proc/net/softnet_stat)
- Time squeeze (CPU scheduling delays)
- Current congestion control
- Buffer sizes (rmem_max, wmem_max, backlog)

**Output:**
JSON format for easy parsing by auto-tuner.

**Usage:**
```bash
./monitor.sh
```

### simulate-load.sh
Load simulation script to test auto-tuner.

**Features:**
- Resets to baseline configuration
- Adds network impairment (latency + packet loss)
- Runs iperf3 load tests
- Triggers auto-tuner scaling

**Usage:**
```bash
./simulate-load.sh
```

**Dependencies:**
- iperf3
- tc (traffic control)
- sudo access

## Workflow

1. **Configure thresholds** in `../configs/thresholds.conf`
2. **Start auto-tuner** in background: `sudo ./auto-tuner.sh &`
3. **Generate load** with: `./simulate-load.sh`
4. **Monitor logs** in `../logs/tuning.log`
5. **Stop auto-tuner** with Ctrl+C

## Log Analysis

Auto-tuner logs actions in `../logs/tuning.log`:
```
[2024-01-01 10:00:00] [ALERT] High retransmits: 150 (threshold: 100)
[2024-01-01 10:00:00] [TUNING] net.core.rmem_max = 4194304 (Reason: high retransmits)
[2024-01-01 10:00:05] [SUCCESS] Applied net.core.rmem_max
```

## Troubleshooting

- Ensure sudo access for sysctl changes
- Check that BBR is available: `modprobe tcp_bbr`
- Verify iperf3 is installed for load simulation
- Monitor system logs for any errors

## Safety

- Saves baseline values for rollback
- Only applies tuning when metrics exceed thresholds
- Automatic cooldown when load decreases
- All changes are logged for audit