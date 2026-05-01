# Network Auto-Tuning Scripts (High Connections)

Scripts for automatic network parameter tuning based on connection counts and listen queue metrics.

## Scripts Overview

### auto-tuner.sh
Level-based auto-tuning for high connection scenarios.

**Features:**
- Monitors established + SYN_RECV connections
- Applies 5 optimization levels based on connection thresholds
- Tracks listen queue overflows and drops
- Scales down when connections decrease

**Configuration (thresholds.conf):**
```bash
# Connection thresholds for levels
CONN_LEVEL_1=1000
CONN_LEVEL_2=5000
CONN_LEVEL_3=10000
CONN_LEVEL_4=25000

# Level configurations
L1_SOMAXCONN=1024
L1_SYN_BACKLOG=2048
L1_FIN_TIMEOUT=30
L1_TW_REUSE=0
L1_KEEPALIVE_TIME=7200
L1_KEEPALIVE_INTVL=75
L1_KEEPALIVE_PROBES=9
L1_PORT_RANGE="32768 60999"
L1_TW_BUCKETS=32768

# ... L2-L5 configurations

# Scale-down settings
STABLE_CYCLES_TO_SCALE_DOWN=3
SCALE_DOWN_THRESHOLD_PERCENT=70

# Monitoring
CHECK_INTERVAL=5
```

**Tuning Levels:**
- **Level 1**: Baseline (default kernel settings)
- **Level 2-5**: Progressive optimization for higher connections

**Usage:**
```bash
sudo ./auto-tuner.sh
```

### monitor.sh
Connection and listen queue metrics collection.

**Collected Metrics:**
- TCP states: established, syn_recv, time_wait, close_wait
- Socket counts: inuse, orphan, tw
- Listen queue: overflows, drops (cumulative counters)
- Current sysctl values

**Output:**
JSON format with timestamp and all metrics.

**Usage:**
```bash
./monitor.sh
```

### simulate-load.sh
Load simulation for high connection scenarios.

**Features:**
- Uses tools like wrk or custom connection generators
- Creates thousands of concurrent connections
- Tests listen queue limits
- Triggers auto-tuner level changes

**Usage:**
```bash
./simulate-load.sh
```

**Fast test:**
```bash
./simulate-load.sh --fast
```

## Workflow

1. **Configure levels** in `../configs/thresholds.conf`
2. **Start auto-tuner**: `sudo ./auto-tuner.sh`
3. **Generate connection load** with simulation script
4. **Observe level changes** in logs
5. **Verify performance** improvements

## Log Analysis

Auto-tuner logs level changes:
```
[2024-01-01 10:00:00] [SCALE_UP] Connections increased: 5200 requires Level 3
[2024-01-01 10:00:00] [TUNING] Applying Level 3 (connections=5200)
[2024-01-01 10:00:05] [SUCCESS] Level 3 applied - somaxconn=4096, fin_timeout=15
```

## Key Metrics

- **Connection Count**: established + syn_recv
- **Listen Overflows**: Failed accept() calls
- **Listen Drops**: Connections dropped due to full queue
- **Time Wait**: Sockets in TIME_WAIT state

## Dependencies

- ss (socket statistics)
- sysctl
- sudo access
- Load testing tools (wrk, ab, etc.)

## Safety Features

- Delta-based overflow/drop detection
- Stable cycle counting for scale-down
- Configurable thresholds
- Comprehensive logging