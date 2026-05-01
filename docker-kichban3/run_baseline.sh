#!/usr/bin/env bash
set -euo pipefail

# Stop mọi thứ đang chạy (best-effort)
docker-compose down 2>/dev/null || true
docker-compose -f docker-compose-baseline.yml down 2>/dev/null || true
docker-compose -f docker-compose-optimized.yml down 2>/dev/null || true

# Start BASELINE
docker-compose -f docker-compose-baseline.yml up -d

# Chờ containers khởi động
sleep 30

# Initialize database
docker exec baseline_database pgbench -i -s 50 -U postgres -d postgres

# Check backup containers hoạt động
docker logs baseline_backup1 --tail 3
docker logs baseline_backup2 --tail 3

# Run benchmark
docker exec baseline_database pgbench \
  -c 100 -j 8 -T 300 -r -P 10 \
  -U postgres -d postgres 
