#!/usr/bin/env python3
"""
Real-time monitoring script for IO optimization thesis
"""

import subprocess
import time
import json
import os
from datetime import datetime
import argparse

class SystemMonitor:
    def __init__(self):
        self.device = self.detect_device()
        print(f"Monitoring device: {self.device}")
    
    def detect_device(self):
        """Auto-detect primary disk device"""
        # Fedora với NVMe
        if os.path.exists('/dev/nvme0n1'):
            return 'nvme0n1'
        elif os.path.exists('/dev/sda'):
            return 'sda'
        else:
            return 'sda'  # fallback
    
    def get_iostat(self):
        """Get disk IO statistics"""
        try:
            result = subprocess.run(
                ['iostat', '-x', '1', '2'],  # 2 samples để lấy average
                capture_output=True,
                text=True,
                timeout=5
            )
            
            lines = result.stdout.split('\n')
            for line in lines:
                if self.device in line:
                    fields = line.split()
                    if len(fields) >= 14:
                        return {
                            'device': fields[0],
                            'rrqm/s': float(fields[1]),
                            'wrqm/s': float(fields[2]),
                            'r/s': float(fields[3]),
                            'w/s': float(fields[4]),
                            'rkB/s': float(fields[5]),
                            'wkB/s': float(fields[6]),
                            'await': float(fields[9]),
                            'util': float(fields[-1]),
                        }
        except Exception as e:
            print(f"Error getting iostat: {e}")
        return None
    
    def get_docker_stats(self):
        """Get Docker container statistics"""
        try:
            result = subprocess.run(
                ['docker', 'stats', '--no-stream', '--format',
                 '{"name":"{{.Name}}","cpu":"{{.CPUPerc}}","mem":"{{.MemPerc}}","block_io":"{{.BlockIO}}"}'],
                capture_output=True,
                text=True,
                timeout=5
            )
            
            containers = []
            for line in result.stdout.strip().split('\n'):
                if line:
                    try:
                        containers.append(json.loads(line))
                    except:
                        pass
            return containers
        except Exception as e:
            print(f"Error getting docker stats: {e}")
        return []
    
    def get_vm_stats(self):
        """Get VM dirty page statistics"""
        try:
            with open('/proc/vmstat', 'r') as f:
                vmstat = f.read()
            
            nr_dirty = 0
            nr_writeback = 0
            
            for line in vmstat.split('\n'):
                if line.startswith('nr_dirty '):
                    nr_dirty = int(line.split()[1])
                elif line.startswith('nr_writeback '):
                    nr_writeback = int(line.split()[1])
            
            # Convert pages to MB (4KB per page)
            dirty_mb = (nr_dirty * 4) / 1024
            writeback_mb = (nr_writeback * 4) / 1024
            
            return {
                'dirty_mb': round(dirty_mb, 2),
                'writeback_mb': round(writeback_mb, 2)
            }
        except Exception as e:
            print(f"Error getting vmstat: {e}")
        return None
    
    def get_scheduler(self):
        """Get current IO scheduler"""
        try:
            path = f'/sys/block/{self.device}/queue/scheduler'
            with open(path, 'r') as f:
                line = f.read().strip()
                # Format: [none] mq-deadline kyber bfq
                import re
                match = re.search(r'\[(\w+)\]', line)
                if match:
                    return match.group(1)
        except:
            pass
        return None
    
    def print_header(self):
        """Print monitoring header"""
        print("=" * 100)
        print(f"{'Time':<20} {'Disk Util':<12} {'Await':<10} {'R/W (KB/s)':<25} {'Dirty (MB)':<12} {'Scheduler':<10}")
        print("=" * 100)
    
    def print_stats(self, iostat, vm_stats, scheduler):
        """Print formatted statistics"""
        timestamp = datetime.now().strftime('%Y-%m-%d %H:%M:%S')
        
        if iostat:
            disk_util = f"{iostat['util']:.1f}%"
            await_time = f"{iostat['await']:.1f}ms"
            rw_rate = f"R:{iostat['rkB/s']:.0f} W:{iostat['wkB/s']:.0f}"
        else:
            disk_util = "N/A"
            await_time = "N/A"
            rw_rate = "N/A"
        
        if vm_stats:
            dirty = f"{vm_stats['dirty_mb']:.1f}"
        else:
            dirty = "N/A"
        
        scheduler_name = scheduler or "N/A"
        
        print(f"{timestamp:<20} {disk_util:<12} {await_time:<10} {rw_rate:<25} {dirty:<12} {scheduler_name:<10}")
    
    def print_docker_stats(self, containers):
        """Print Docker container stats"""
        if not containers:
            return
        
        print("\nContainer Stats:")
        print(f"  {'Name':<20} {'CPU':<10} {'Memory':<10} {'Block I/O':<30}")
        print("  " + "-" * 70)
        
        for c in containers:
            name = c.get('name', 'unknown')[:20]
            cpu = c.get('cpu', 'N/A')[:10]
            mem = c.get('mem', 'N/A')[:10]
            block_io = c.get('block_io', 'N/A')[:30]
            print(f"  {name:<20} {cpu:<10} {mem:<10} {block_io:<30}")
    
    def monitor(self, duration=60, interval=5):
        """
        Monitor system for specified duration
        
        Args:
            duration: Total monitoring time in seconds
            interval: Time between samples in seconds
        """
        print(f"\n🔍 Starting monitoring for {duration} seconds (interval: {interval}s)")
        print(f"📊 Device: {self.device}")
        print()
        
        self.print_header()
        
        start_time = time.time()
        iteration = 0
        
        try:
            while time.time() - start_time < duration:
                iteration += 1
                
                # Collect metrics
                iostat = self.get_iostat()
                vm_stats = self.get_vm_stats()
                scheduler = self.get_scheduler()
                docker_stats = self.get_docker_stats()
                
                # Print system stats
                self.print_stats(iostat, vm_stats, scheduler)
                
                # Print Docker stats every 3 iterations (15s)
                if iteration % 3 == 0:
                    self.print_docker_stats(docker_stats)
                    print()
                
                time.sleep(interval)
        
        except KeyboardInterrupt:
            print("\n\n⚠️  Monitoring stopped by user")
        
        print("\n✅ Monitoring complete!")
        print("=" * 100)

def main():
    parser = argparse.ArgumentParser(description='Real-time system monitoring script')
    parser.add_argument('--duration', '-d', type=int, default=60,
                       help='Monitoring duration in seconds (default: 60)')
    parser.add_argument('--interval', '-i', type=int, default=5,
                       help='Sampling interval in seconds (default: 5)')
    parser.add_argument('--output', '-o', 
                       help='Output log file (optional)')
    parser.add_argument('--device', default=None,
                       help='Disk device to monitor (auto-detect if not specified)')
    
    args = parser.parse_args()
    
    # Override device if specified
    if args.device:
        monitor = SystemMonitor()
        monitor.device = args.device
    else:
        monitor = SystemMonitor()
    
    # Redirect output to file if specified
    if args.output:
        import sys
        from contextlib import redirect_stdout
        with open(args.output, 'w') as f:
            with redirect_stdout(f):
                monitor.monitor(args.duration, args.interval)
    else:
        monitor.monitor(args.duration, args.interval)
    
    return 0

if __name__ == '__main__':
    exit(main())
