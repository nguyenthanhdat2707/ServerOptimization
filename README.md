# Linux Server & Kernel Performance Optimization Engine

An automated telemetry-driven performance auto-tuner and empirical benchmarking suite for Linux servers, focusing on network stack throughput, high-concurrency scaling, and containerized database workloads.

---

## 📊 Key Benchmark & Empirical Results

| Workload / Metric | Baseline (Default Kernel) | Auto-Tuned (Optimized) | Performance Improvement |
| :--- | :--- | :--- | :--- |
| **Network Throughput** (High-Throughput) | **~530 Mbps** | **~7.0 Gbps** | 🚀 **13.2x Throughput Increase** |
| **Max Concurrent Connections** (Web/API) | **~500 conns** (Socket drops) | **>30,000 conns** (0% drop) | 🚀 **60x Concurrency Capacity** |
| **Dead Connection Retention** | 7,200s (2 hours default) | **180s (~3.5 mins at Level 5)** | ⚡ **97.5% Fast Memory/FD Reclaim** |
| **Ephemeral Port Range** | 28,231 ports (`32768-60999`) | **64,511 ports (`1024-65535`)** | 🛡️ **Zero Port Exhaustion (>100K req/min)** |
| **Listen Queue Backlog (`somaxconn`)** | 4,096 | **65,535 (Max Kernel limit)** | 📈 **Eliminated SYN/Listen Queue Drops** |

---

## 🏗️ Architecture & Core Components

```text
.
├── docker-kichban3/          # Scenario 3: Docker-based PostgreSQL Benchmarking
│   ├── docker-compose-baseline.yml
│   ├── docker-compose-optimized.yml
│   ├── scripts/
│   │   ├── benchmark_database.py     # PostgreSQL pgbench test harness (TPS & Latency)
│   │   ├── experiment_monitor.py     # System telemetry during test runs
│   │   ├── monitor.py                # Real-time Disk I/O & resource monitor
│   │   ├── run_baseline_experiment.sh # End-to-end experiment pipeline
│   │   └── system_info.py            # Hardware & OS configuration capture
│   ├── logs/
│   └── results/
├── network-kichban1/         # Scenario 1: High-Throughput Network Auto-Tuning
│   ├── configs/
│   │   └── thresholds.conf           # Telemetry thresholds (Retransmits, Drops, Time-Squeeze)
│   ├── logs/
│   └── scripts/
│       ├── auto-tuner.sh             # Dynamic sysctl & BBR auto-tuning engine
│       ├── monitor.sh                # /proc/net/snmp & /proc/net/softnet_stat collector
│       └── simulate-load.sh          # iperf3 traffic generator
└── network-kichban2/         # Scenario 2: High-Concurrency Adaptive 5-Level Tuning
    ├── configs/
    │   └── thresholds.conf           # 5-Level scaling limits & hysteresis config
    ├── logs/
    └── scripts/
        ├── auto-tuner.sh             # 5-Level state-machine auto-tuner
        ├── monitor.sh                # Socket state collector (ss -ant, ESTAB, TIME_WAIT)
        └── simulate-load.sh          # High-concurrency traffic simulator (wrk / client pool)
```

---

## ⚡ Dynamic Tuning Workflows

### 1. High-Throughput Workload (Scenario 1)
* **Problem:** Large file transfers, backups, and inter-datacenter replication experience severe packet loss and drop down to ~530 Mbps due to small socket buffers and Cubic congestion algorithms.
* **Kernel Telemetry Monitored:**
  * TCP Retransmissions: `cat /proc/net/snmp | grep "Tcp:"`
  * Packet Drops & Time Squeeze: `cat /proc/net/softnet_stat`
* **Auto-Tuned Parameters:**
  * Switch congestion control to Google BBR (`net.ipv4.tcp_congestion_control=bbr`)
  * Expand socket buffers up to 64MB (`net.core.rmem_max=67108864`, `net.core.wmem_max=67108864`)
  * Increase network device backlog queue to 250,000 packets (`net.core.netdev_max_backlog=250000`)

---

### 2. High-Concurrency Adaptive 5-Level Tuning (Scenario 2)

To handle massive connection spikes (Nginx, API Gateways, WebSockets) without manual intervention or memory exhaustion, the engine uses a **5-Level Adaptive Scaling State Machine**:

| Level | Active Conns | `somaxconn` | `tcp_max_syn_backlog` | `tcp_fin_timeout` | `tcp_keepalive_time` | Ephemeral Ports | `tcp_max_tw_buckets` |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **1** | `< 500` | 4,096 | 2,048 | 60s | 7,200s (~2h) | `32768 - 60999` | 262,144 |
| **2** | `500 - 5K` | 16,384 | 8,192 | 45s | 1,800s (~30m) | `1024 - 65535` | 524,288 |
| **3** | `5K - 15K` | 32,768 | 16,384 | 30s | 600s (~10m) | `1024 - 65535` | 1,048,576 |
| **4** | `15K - 25K` | 49,152 | 32,768 | 20s | 300s (~5m) | `1024 - 65535` | 2,097,152 |
| **5** | `> 25K` | 65,535 | 65,535 | 15s | 180s (~3m) | `1024 - 65535` | 4,194,304 |

#### 🛡️ Hysteresis & Anti-Flapping Protection
To prevent parameter oscillation (flapping) during erratic traffic:
* `STABLE_THRESHOLD=0.7`: Scale-down is only allowed if current load is **< 70%** of the lower level threshold.
* `STABLE_CYCLES=6`: Traffic must remain stably low for **6 consecutive cycles (30 seconds)** before triggering a scale-down.

---

### 3. Containerized Database Benchmarking (Scenario 3)
* **Goal:** Measure Docker virtualization overhead on PostgreSQL TPS, latency, and Disk I/O.
* **Harness:** Automated `pgbench` test runner with real-time host/container metric logging.

---

## 🚀 Quick Start

### Prerequisites
* Linux (tested on Fedora, Rocky Linux, Ubuntu/Debian)
* Root / sudo privileges for kernel sysctl modification
* Required packages: `iperf3`, `sysstat`, `wrk`, `docker`, `docker-compose`, `python3`

### Running Scenario 1 (Throughput Auto-Tuner)
```bash
cd network-kichban1
# Terminal 1: Start auto-tuner daemon
sudo ./scripts/auto-tuner.sh

# Terminal 2: Generate test traffic
./scripts/simulate-load.sh

# Terminal 3: Inspect tuning events
tail -f logs/tuning.log
```

### Running Scenario 2 (Concurrency Auto-Tuner)
```bash
cd network-kichban2
# Terminal 1: Start adaptive state-machine tuner
sudo ./scripts/auto-tuner.sh

# Terminal 2: Generate concurrent connection load
./scripts/simulate-load.sh

# Terminal 3: Real-time socket state tracking
watch -n 1 'ss -s'
```

---

## 📜 Citation & Academic Background
This research was conducted as part of **Major Project: Optimize Server Performance on Linux**, Faculty of Computer and Electronic Engineering, Vietnam - Korea University of Information and Communication Technology (VKU).
* **Author:** Nguyen Thanh Dat (23NS016)
* **Supervisor:** Dr. Dang Quang Hien

## 📄 License
Academic and open research use under MIT License.
