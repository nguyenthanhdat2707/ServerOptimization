# Infrastructure Operating System Scripts

This repository contains scripts for benchmarking and optimizing infrastructure performance, focusing on Docker containerization and network tuning.

## Project Structure

```
.
├── docker-kichban3/          # Docker-based PostgreSQL benchmarking
│   ├── docker-compose-baseline.yml
│   ├── docker-compose-optimized.yml
│   ├── scripts/
│   │   ├── benchmark_database.py    # PostgreSQL pgbench benchmark
│   │   ├── experiment_monitor.py    # System monitoring during experiments
│   │   ├── monitor.py               # Real-time IO monitoring
│   │   ├── run_baseline_experiment.sh # Full baseline experiment workflow
│   │   └── system_info.py           # Display system configuration
│   ├── containers/
│   ├── logs/
│   └── results/
├── network-kichban1/         # Network auto-tuning for high throughput
│   ├── configs/
│   │   └── thresholds.conf
│   ├── logs/
│   └── scripts/
│       ├── auto-tuner.sh     # Auto-tuning based on retransmits/drops
│       ├── monitor.sh        # Network metrics collection
│       └── simulate-load.sh  # Load simulation for testing
└── network-kichban2/         # Network auto-tuning for high connections
    ├── configs/
    │   └── thresholds.conf
    ├── logs/
    └── scripts/
        ├── auto-tuner.sh     # Level-based tuning for connections
        ├── monitor.sh        # Connection metrics collection
        └── simulate-load.sh  # Load simulation for testing
```

## Prerequisites

- Linux (tested on Fedora)
- Docker and Docker Compose
- Python 3.6+
- iperf3 (for network testing)
- sudo access for system tuning

## Usage

### Docker Benchmarking (docker-kichban3)

1. **Baseline Experiment:**
   ```bash
   cd docker-kichban3
   chmod +x scripts/run_baseline_experiment.sh
   ./scripts/run_baseline_experiment.sh
   ```

2. **Manual Benchmark:**
   ```bash
   python scripts/benchmark_database.py [duration_seconds]
   ```

3. **System Monitoring:**
   ```bash
   python scripts/monitor.py [duration] [interval]
   ```

### Network Tuning (network-kichban1/network-kichban2)

1. **Configure thresholds in `configs/thresholds.conf`**

2. **Run auto-tuner:**
   ```bash
   sudo ./scripts/auto-tuner.sh
   ```

3. **Simulate load for testing:**
   ```bash
   ./scripts/simulate-load.sh
   ```

## Tuned Metrics and Parameters

This project observes infrastructure performance metrics and applies tuning actions based on predefined thresholds.

### Docker and PostgreSQL Benchmarking

In `docker-kichban3`, the main goal is to compare baseline and optimized Docker-based PostgreSQL environments.

Monitored metrics include:

- PostgreSQL benchmark throughput, especially transactions per second (TPS)
- Query and transaction latency during benchmark execution
- CPU usage during database workload
- Memory usage of the host and Docker containers
- Disk IO activity, including read/write behavior
- Docker container resource usage
- System load and VM statistics during experiments

These metrics are used to evaluate whether an optimized configuration performs better than the baseline configuration.

### Network Tuning for High Throughput

In `network-kichban1`, the tuning logic focuses on network performance under high-throughput workloads.

Monitored indicators include:

- Network throughput
- TCP retransmissions
- Packet drops
- Interface-level errors
- Network receive/transmit behavior
- System response under generated traffic load

The auto-tuner uses these metrics to decide whether the system requires network parameter adjustments.

### Network Tuning for High Connection Count

In `network-kichban2`, the tuning logic focuses on workloads with a high number of concurrent connections.

Monitored indicators include:

- Number of active connections
- Connection growth under load
- TCP connection states
- Connection handling pressure
- Possible connection queue or backlog pressure
- System behavior when many clients connect at the same time

This scenario is useful for testing systems that need to handle many simultaneous network connections.

### Threshold-based Tuning

Both network scenarios use threshold configuration files located in:

```text
network-kichban1/configs/thresholds.conf
network-kichban2/configs/thresholds.conf
```

## Results

- Benchmark results saved in `results/` as JSON/CSV
- Logs saved in `logs/` directories
- System configurations captured before/after tuning

## Contributing

1. Create feature branch from `main`
2. Make changes with clear commit messages
3. Test on Linux environment
4. Submit pull request

## License

Academic/research use only.