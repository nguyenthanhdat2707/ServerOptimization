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

## Key Features

- **Automated Benchmarking:** PostgreSQL pgbench with Docker containers
- **Real-time Monitoring:** System IO, VM stats, Docker metrics
- **Network Auto-tuning:** Adaptive parameter adjustment based on load
- **Comprehensive Logging:** JSON/CSV results and system logs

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