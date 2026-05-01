#!/bin/bash

echo "========================================"
echo "BASELINE EXPERIMENT - NO OPTIMIZATION"
echo "========================================"
echo ""

# Activate Python environment
source ../venv/bin/activate

# Step 1: Start containers
echo "📦 Step 1: Starting containers..."
cd ..
docker-compose -f docker-compose-baseline.yml up -d

echo "⏳ Waiting 30 seconds for containers to stabilize..."
sleep 30

# Step 2: Check containers
echo ""
echo "🔍 Step 2: Checking container status..."
docker ps --filter "name=baseline_"

# Step 3: Initialize database (only if needed)
echo ""
echo "📊 Step 3: Database initialization"
echo "⚠️  Need to initialize pgbench? (first time only)"
echo "Type 'yes' to initialize, or 'no' to skip:"
read -r init_response

if [ "$init_response" = "yes" ]; then
    echo "Initializing database..."
    docker exec baseline_database pgbench -i -s 50 -U postgres
    echo "✅ Database initialized!"
fi

# Step 4: Display current system config
echo ""
echo "📋 Step 4: Current System Configuration"
python scripts/system_info.py

# Step 5: Start monitoring in background
echo ""
echo "📊 Step 5: Starting system monitoring (5 minutes)..."
python scripts/experiment_monitor.py 300 5 > logs/baseline_monitor.log 2>&1 &
MONITOR_PID=$!
echo "Monitor PID: $MONITOR_PID"

# Wait a bit for monitor to start
sleep 5

# Step 6: Run database benchmark
echo ""
echo "🚀 Step 6: Running database benchmark (5 minutes)..."
echo "This will take about 5 minutes, please wait..."
echo ""
python scripts/benchmark_database.py 300

# Step 7: Wait for monitoring to finish
echo ""
echo "⏳ Step 7: Waiting for monitoring to complete..."
wait $MONITOR_PID

# Step 8: Collect final stats
echo ""
echo "📊 Step 8: Final statistics"
docker stats --no-stream --format "table {{.Name}}\t{{.CPUPerc}}\t{{.MemPerc}}\t{{.BlockIO}}"

echo ""
echo "✅ BASELINE EXPERIMENT COMPLETE!"
echo "Results saved in: results/"
echo "Logs saved in: logs/"
echo ""
echo "To stop containers:"
echo "  docker-compose -f docker-compose-baseline.yml down"
echo ""
