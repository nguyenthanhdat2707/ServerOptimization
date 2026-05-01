# Docker Benchmarking Scripts

Scripts for benchmarking PostgreSQL performance in Docker containers with system monitoring.

## Scripts Overview

### benchmark_database.py
PostgreSQL pgbench benchmark runner with Docker integration.

**Usage:**
```bash
python benchmark_database.py [options]

Options:
  --container, -c    Docker container name (default: baseline_database)
  --duration, -d     Benchmark duration in seconds (default: 300)
  --clients, -C      Number of concurrent clients (default: 10)
  --threads, -j      Number of worker threads (default: 2)
  --scale-factor, -s pgbench scale factor (default: 50)
  --output-dir, -o   Output directory (default: results)
  --init-db          Initialize pgbench database before benchmark
  --no-wait          Skip waiting for database readiness
```

**Example:**
```bash
# Run 10-minute benchmark with 20 clients
python benchmark_database.py --duration 600 --clients 20 --init-db

# Run benchmark on optimized container
python benchmark_database.py --container optimized_database --output-dir results/optimized
```

### experiment_monitor.py
Comprehensive system monitoring during experiments.

**Usage:**
```bash
python experiment_monitor.py [options]

Options:
  --duration, -d       Monitoring duration in seconds (default: 300)
  --interval, -i       Sampling interval in seconds (default: 5)
  --device             Disk device to monitor (default: nvme0n1)
  --output-dir, -o     Output directory (default: results)
  --experiment-name, -n Experiment name for output files (default: baseline)
```

**Collected Metrics:**
- Disk IO statistics (iostat)
- VM dirty page statistics
- Docker container statistics (CPU, memory, IO)
- System configuration snapshot

### monitor.py
Real-time system monitoring with console output.

**Usage:**
```bash
python monitor.py [options]

Options:
  --duration, -d   Monitoring duration in seconds (default: 60)
  --interval, -i   Sampling interval in seconds (default: 5)
  --output, -o     Output log file (optional)
  --device         Disk device to monitor (auto-detect if not specified)
```

### run_baseline_experiment.sh
Complete baseline experiment workflow.

**Workflow:**
1. Start Docker containers
2. Wait for stabilization
3. Check container status
4. Initialize database (optional)
5. Display system config
6. Start background monitoring
7. Run benchmark
8. Wait for monitoring completion
9. Collect final statistics

**Usage:**
```bash
chmod +x run_baseline_experiment.sh
./run_baseline_experiment.sh
```

### system_info.py
Display current system configuration.

**Usage:**
```bash
python system_info.py [options]

Options:
  --device, -d    Disk device to check (auto-detect if not specified)
```

**Displays:**
- IO scheduler
- Kernel VM parameters
- Read-ahead settings

## Dependencies

- Python 3.6+
- Docker and Docker Compose
- sysstat (for iostat)
- procps (for vmstat)

## Output Files

Results are saved in `../results/` directory:
- `benchmark_*.json`: Benchmark results with TPS, latency
- `baseline_monitor_*.json`: Detailed monitoring data
- `baseline_monitor_*.csv`: CSV format for analysis

Logs are saved in `../logs/` directory:
- `baseline_monitor.log`: Console output from monitoring