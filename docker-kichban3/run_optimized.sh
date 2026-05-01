#!/usr/bin/env bash
set -euo pipefail



# Stop baseline
docker-compose -f docker-compose-baseline.yml down 2>/dev/null || true

# Start OPTIMIZED
docker-compose -f docker-compose-optimized.yml up -d

# Chờ containers khởi động
sleep 30

# Initialize database
docker exec optimized_database pgbench -i -s 50 -U postgres -d postgres

# Verify cgroup settings
echo "Database priority:"
docker inspect optimized_database | grep BlkioWeight || true

echo "Backup1 throttle:"
docker inspect optimized_backup1 | grep -A 2 BlkioDeviceWriteBps || true

# Run benchmark
docker exec optimized_database pgbench \
  -c 100 -j 8 -T 300 -r -P 10 \
  -U postgres -d postgres 
