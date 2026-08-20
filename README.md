# Linux Server & Kernel Performance Optimization Engine

An automated telemetry-driven performance auto-tuner and empirical benchmarking suite for Linux, focusing on network stack throughput, high-concurrency connection scaling, and containerized database workloads.

---

## Scope and Environment Disclaimer

This project is an experimental prototype conducted within a local testing environment (personal PC and local homelab setup) as part of an academic research project. 

Important considerations:
- The benchmarks, thresholds, and performance gains documented below reflect local testbed conditions and synthetic workloads.
- This setup is not designed for production or multi-tenant environments out of the box. Production deployment would require additional hardening, such as kernel memory ceiling enforcement, cgroup/namespace isolation, distributed telemetry, and advanced fault-tolerance mechanisms that are intentionally out of scope for this local research lab.

---

## Key Benchmark & Experimental Results (Local Lab)

| Workload / Metric | Baseline (Default Kernel) | Auto-Tuned (Optimized) | Observed Improvement |
| :--- | :--- | :--- | :--- |
| Network Throughput (High-Throughput) | ~530 Mbps | ~7.0 Gbps | 13.2x Throughput Increase |
| Max Concurrent Connections (Web/API) | ~500 conns (Socket drops) | >30,000 conns (0% drop) | 60x Concurrency Capacity |
| Dead Connection Retention | 7,200s (2 hours default) | 180s (~3.5 mins at Level 5) | 97.5% Fast Resource Reclaim |
| Ephemeral Port Range | 28,231 ports (32768-60999) | 64,511 ports (1024-65535) | Zero Port Exhaustion |
| Listen Queue Backlog (somaxconn) | 4,096 | 65,535 (Max Kernel limit) | Eliminated Listen Queue Drops |

---

## Architecture and Structure

```text
.
├── docker-kichban3/          # Scenario 3: Docker-based PostgreSQL Benchmarking
│   ├── docker-compose-baseline.yml
│   ├── docker-compose-optimized.yml
│   ├── scripts/
│   │   ├── benchmark_database.py     # PostgreSQL pgbench test harness
│   │   ├── experiment_monitor.py     # Telemetry collection during runs
│   │   ├── monitor.py                # Real-time Disk I/O & resource monitor
│   │   ├── run_baseline_experiment.sh # Baseline test pipeline
│   │   └── system_info.py            # System configuration snapshot
│   ├── logs/
│   └── results/
├── network-kichban1/         # Scenario 1: High-Throughput Network Auto-Tuning
│   ├── configs/
│   │   └── thresholds.conf           # Telemetry thresholds (Retransmits, Drops, Time-Squeeze)
│   ├── logs/
│   └── scripts/
│       ├── auto-tuner.sh             # Dynamic sysctl & BBR auto-tuning engine
│       ├── monitor.sh                # /proc/net/snmp & /proc/net/softnet_stat reader
│       └── simulate-load.sh          # iperf3 traffic generator
└── network-kichban2/         # Scenario 2: High-Concurrency Adaptive 5-Level Tuning
    ├── configs/
    │   └── thresholds.conf           # 5-Level scaling limits & hysteresis parameters
    ├── logs/
    └── scripts/
        ├── auto-tuner.sh             # 5-Level state-machine auto-tuner
        ├── monitor.sh                # Socket state collector (ss -ant)
        └── simulate-load.sh          # High-concurrency traffic generator
```

---

## Dynamic Tuning Workflows

### 1. High-Throughput Workload (Scenario 1)
- Problem: Large file transfers, backups, and inter-node data transfers suffer packet loss and throttle down to ~530 Mbps due to small socket buffer defaults and standard congestion control.
- Telemetry Monitored:
  - TCP Retransmissions via `/proc/net/snmp`
  - Packet Drops and Time Squeeze via `/proc/net/softnet_stat`
- Tuned Parameters:
  - Congestion control switched to BBR (`net.ipv4.tcp_congestion_control=bbr`)
  - Socket buffers expanded to 64MB (`net.core.rmem_max=67108864`, `net.core.wmem_max=67108864`)
  - Network device backlog queue expanded (`net.core.netdev_max_backlog=250000`)

---

### 2. High-Concurrency Adaptive 5-Level Tuning (Scenario 2)

To manage sudden connection surges under synthetic testing without manual intervention, the engine implements a 5-level adaptive scaling state machine:

| Level | Active Conns | somaxconn | tcp_max_syn_backlog | tcp_fin_timeout | tcp_keepalive_time | Ephemeral Ports | tcp_max_tw_buckets |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| 1 | < 500 | 4,096 | 2,048 | 60s | 7,200s (~2h) | 32768 - 60999 | 262,144 |
| 2 | 500 - 5K | 16,384 | 8,192 | 45s | 1,800s (~30m) | 1024 - 65535 | 524,288 |
| 3 | 5K - 15K | 32,768 | 16,384 | 30s | 600s (~10m) | 1024 - 65535 | 1,048,576 |
| 4 | 15K - 25K | 49,152 | 32,768 | 20s | 300s (~5m) | 1024 - 65535 | 2,097,152 |
| 5 | > 25K | 65,535 | 65,535 | 15s | 180s (~3m) | 1024 - 65535 | 4,194,304 |

#### Hysteresis & Anti-Flapping Logic
To prevent rapid parameter flapping during oscillating traffic:
- `STABLE_THRESHOLD=0.7`: Scale-down triggers only when active connections drop below 70% of the lower level threshold.
- `STABLE_CYCLES=6`: Traffic must remain stably below the threshold for 6 consecutive sampling cycles (30 seconds) before executing a scale-down.

---

### 3. Containerized Database Benchmarking (Scenario 3)
- Purpose: Quantify baseline vs. optimized PostgreSQL transaction throughput (TPS), latency percentiles, and Disk I/O when running inside Docker.
- Pipeline: Automated `pgbench` test runner with synchronized resource logging.

---

## Usage

### Prerequisites
- Linux OS (tested on local Fedora installation)
- Root / sudo access for sysctl tuning
- Tools: `iperf3`, `sysstat`, `wrk`, `docker`, `docker-compose`, `python3`

### High-Throughput Test
```bash
cd network-kichban1
sudo ./scripts/auto-tuner.sh
./scripts/simulate-load.sh
tail -f logs/tuning.log
```

### High-Concurrency Test
```bash
cd network-kichban2
sudo ./scripts/auto-tuner.sh
./scripts/simulate-load.sh
watch -n 1 'ss -s'
```

---

## Academic Context
This research was conducted as part of Major Project: Optimize Server Performance on Linux, Faculty of Computer and Electronic Engineering, Vietnam - Korea University of Information and Communication Technology (VKU).
- Author: Nguyen Thanh Dat (23NS016)
- Instructor: Dr. Dang Quang Hien

## License
Academic and educational research use.
