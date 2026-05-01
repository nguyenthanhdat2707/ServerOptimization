#!/usr/bin/env python3
"""
PostgreSQL benchmark script using pgbench
"""

import subprocess
import time
import json
import argparse
import os
from datetime import datetime

class DatabaseBenchmark:
    def __init__(self, container_name='baseline_database'):
        self.container_name = container_name
    
    def wait_for_db(self, timeout=30):
        """Wait for database to be ready"""
        print("Waiting for database to be ready...")
        start_time = time.time()
        
        while time.time() - start_time < timeout:
            try:
                result = subprocess.run(
                    ['docker', 'exec', self.container_name, 
                     'pg_isready', '-U', 'postgres'],
                    capture_output=True,
                    timeout=5
                )
                if result.returncode == 0:
                    print("✅ Database is ready!")
                    return True
            except:
                pass
            
            time.sleep(2)
        
        print("❌ Database not ready after timeout")
        return False
    
    def initialize_pgbench(self, scale_factor=50):
        """
        Initialize pgbench database
        scale_factor: 50 = ~750MB database
        """
        print(f"\n📊 Initializing pgbench (scale factor: {scale_factor})...")
        print("This will create ~750MB of test data...")
        
        result = subprocess.run(
            ['docker', 'exec', self.container_name,
             'pgbench', '-i', '-s', str(scale_factor), '-U', 'postgres'],
            capture_output=True,
            text=True
        )
        
        if result.returncode == 0:
            print("✅ Initialization complete!")
            return True
        else:
            print(f"❌ Initialization failed: {result.stderr}")
            return False
    
    def run_benchmark(self, duration=300, clients=10, threads=2):
        """
        Run pgbench benchmark
        
        Args:
            duration: Test duration in seconds (default 300 = 5 minutes)
            clients: Number of concurrent clients (default 10)
            threads: Number of worker threads (default 2)
        """
        print(f"\n🚀 Running benchmark...")
        print(f"   Duration: {duration} seconds ({duration//60} minutes)")
        print(f"   Clients: {clients}")
        print(f"   Threads: {threads}")
        print("\nThis will take a while, please wait...")
        
        result = subprocess.run(
            ['docker', 'exec', self.container_name,
             'pgbench',
             '-c', str(clients),        # clients
             '-j', str(threads),        # threads
             '-T', str(duration),       # duration
             '-r',                      # report latencies
             '-P', '10',                # progress every 10s
             '-U', 'postgres'],
            capture_output=True,
            text=True
        )
        
        return self.parse_results(result.stdout)
    
    def parse_results(self, output):
        """Parse pgbench output"""
        results = {
            'timestamp': datetime.now().isoformat(),
            'tps': 0,
            'latency_avg': 0,
            'latency_stddev': 0,
            'raw_output': output
        }
        
        for line in output.split('\n'):
            if 'tps =' in line:
                # Format: "tps = 1234.567890 (including connections establishing)"
                parts = line.split('=')
                if len(parts) > 1:
                    tps_str = parts[1].split('(')[0].strip()
                    try:
                        results['tps'] = float(tps_str)
                    except:
                        pass
            
            elif 'latency average' in line:
                # Format: "latency average = 12.345 ms"
                parts = line.split('=')
                if len(parts) > 1:
                    latency_str = parts[1].replace('ms', '').strip()
                    try:
                        results['latency_avg'] = float(latency_str)
                    except:
                        pass
            
            elif 'latency stddev' in line:
                # Format: "latency stddev = 5.678 ms"
                parts = line.split('=')
                if len(parts) > 1:
                    stddev_str = parts[1].replace('ms', '').strip()
                    try:
                        results['latency_stddev'] = float(stddev_str)
                    except:
                        pass
        
        return results
    
    def print_results(self, results):
        """Print formatted results"""
        print("\n" + "="*60)
        print("BENCHMARK RESULTS")
        print("="*60)
        print(f"Timestamp: {results['timestamp']}")
        print(f"TPS (Transactions/sec): {results['tps']:.2f}")
        print(f"Average Latency: {results['latency_avg']:.2f} ms")
        print(f"Latency Std Dev: {results['latency_stddev']:.2f} ms")
        print("="*60)
    
    def save_results(self, results, filename):
        """Save results to JSON file"""
        with open(filename, 'w') as f:
            json.dump(results, f, indent=2)
        print(f"\n💾 Results saved to: {filename}")

def main():
    parser = argparse.ArgumentParser(description='PostgreSQL pgbench benchmark script')
    parser.add_argument('--container', '-c', default='baseline_database',
                       help='Docker container name (default: baseline_database)')
    parser.add_argument('--duration', '-d', type=int, default=300,
                       help='Benchmark duration in seconds (default: 300)')
    parser.add_argument('--clients', '-C', type=int, default=10,
                       help='Number of concurrent clients (default: 10)')
    parser.add_argument('--threads', '-j', type=int, default=2,
                       help='Number of worker threads (default: 2)')
    parser.add_argument('--scale-factor', '-s', type=int, default=50,
                       help='pgbench scale factor (default: 50)')
    parser.add_argument('--output-dir', '-o', default='results',
                       help='Output directory for results (default: results)')
    parser.add_argument('--init-db', action='store_true',
                       help='Initialize pgbench database before benchmark')
    parser.add_argument('--no-wait', action='store_true',
                       help='Skip waiting for database to be ready')
    
    args = parser.parse_args()
    
    # Create output directory
    os.makedirs(args.output_dir, exist_ok=True)
    
    bench = DatabaseBenchmark(args.container)
    
    # Wait for DB
    if not args.no_wait:
        if not bench.wait_for_db():
            print("❌ Cannot connect to database")
            return 1
    
    # Initialize (if requested)
    if args.init_db:
        if not bench.initialize_pgbench(scale_factor=args.scale_factor):
            print("❌ Initialization failed")
            return 1
    
    # Run benchmark
    results = bench.run_benchmark(duration=args.duration, 
                                clients=args.clients, 
                                threads=args.threads)
    
    # Display results
    bench.print_results(results)
    
    # Save results
    timestamp = datetime.now().strftime('%Y%m%d_%H%M%S')
    filename = f"{args.output_dir}/benchmark_{timestamp}.json"
    bench.save_results(results, filename)
    
    return 0

if __name__ == '__main__':
    exit(main())
