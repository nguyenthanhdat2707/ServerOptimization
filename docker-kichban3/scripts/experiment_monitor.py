#!/usr/bin/env python3
"""
Comprehensive monitoring for baseline experiment
Collects metrics while benchmark is running
"""

import subprocess
import time
import json
import csv
from datetime import datetime
import os
import argparse

class ExperimentMonitor:
    def __init__(self, output_dir='results', device='nvme0n1'):
        self.output_dir = output_dir
        self.device = device
        self.metrics_history = []
        
        os.makedirs(output_dir, exist_ok=True)
    
    def collect_iostat(self):
        """Collect disk IO statistics"""
        try:
            result = subprocess.run(
                ['iostat', '-x', '1', '2'],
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
                            'rrqm_s': float(fields[1]),
                            'wrqm_s': float(fields[2]),
                            'r_s': float(fields[3]),
                            'w_s': float(fields[4]),
                            'rkB_s': float(fields[5]),
                            'wkB_s': float(fields[6]),
                            'await': float(fields[9]),
                            'r_await': float(fields[10]),
                            'w_await': float(fields[11]),
                            'util': float(fields[-1]),
                        }
        except Exception as e:
            print(f"Error collecting iostat: {e}")
        return {}
    
    def collect_vmstat(self):
        """Collect VM statistics"""
        try:
            with open('/proc/vmstat', 'r') as f:
                vmstat = f.read()
            
            stats = {}
            for line in vmstat.split('\n'):
                if line.startswith('nr_dirty '):
                    stats['dirty_pages'] = int(line.split()[1])
                elif line.startswith('nr_writeback '):
                    stats['writeback_pages'] = int(line.split()[1])
            
            # Convert pages to MB
            stats['dirty_mb'] = (stats.get('dirty_pages', 0) * 4) / 1024
            stats['writeback_mb'] = (stats.get('writeback_pages', 0) * 4) / 1024
            
            return stats
        except Exception as e:
            print(f"Error collecting vmstat: {e}")
        return {}
    
    def collect_docker_stats(self):
        """Collect Docker container statistics"""
        try:
            result = subprocess.run(
                ['docker', 'stats', '--no-stream', '--format',
                 '{"name":"{{.Name}}","cpu":"{{.CPUPerc}}","mem":"{{.MemPerc}}","block":"{{.BlockIO}}","net":"{{.NetIO}}"}'],
                capture_output=True,
                text=True,
                timeout=5
            )
            
            containers = {}
            for line in result.stdout.strip().split('\n'):
                if line:
                    try:
                        data = json.loads(line)
                        containers[data['name']] = data
                    except:
                        pass
            
            return containers
        except Exception as e:
            print(f"Error collecting docker stats: {e}")
        return {}
    
    def collect_system_config(self):
        """Collect current system configuration"""
        config = {}
        
        try:
            # IO Scheduler
            with open(f'/sys/block/{self.device}/queue/scheduler', 'r') as f:
                line = f.read().strip()
                import re
                match = re.search(r'\[(\w+)\]', line)
                if match:
                    config['scheduler'] = match.group(1)
        except:
            pass
        
        # Sysctl parameters
        params = [
            'vm.dirty_ratio',
            'vm.dirty_background_ratio',
            'vm.dirty_writeback_centisecs',
            'vm.dirty_expire_centisecs'
        ]
        
        for param in params:
            try:
                result = subprocess.run(
                    ['sysctl', '-n', param],
                    capture_output=True,
                    text=True
                )
                config[param] = result.stdout.strip()
            except:
                pass
        
        # Read-ahead
        try:
            result = subprocess.run(
                ['blockdev', '--getra', f'/dev/{self.device}'],
                capture_output=True,
                text=True
            )
            config['read_ahead_sectors'] = result.stdout.strip()
            config['read_ahead_kb'] = int(result.stdout.strip()) // 2
        except:
            pass
        
        return config
    
    def collect_all_metrics(self):
        """Collect all metrics at once"""
        timestamp = datetime.now().isoformat()
        
        metrics = {
            'timestamp': timestamp,
            'iostat': self.collect_iostat(),
            'vmstat': self.collect_vmstat(),
            'docker': self.collect_docker_stats(),
        }
        
        return metrics
    
    def monitor(self, duration, interval=5):
        """
        Monitor system for duration seconds
        
        Args:
            duration: Total monitoring time in seconds
            interval: Time between samples in seconds
        """
        print(f"\n📊 Starting experiment monitoring")
        print(f"Duration: {duration} seconds ({duration//60} minutes)")
        print(f"Interval: {interval} seconds")
        print(f"Device: {self.device}\n")
        
        # Collect initial system config
        print("📋 System Configuration:")
        config = self.collect_system_config()
        for key, value in config.items():
            print(f"   {key}: {value}")
        print()
        
        start_time = time.time()
        sample_count = 0
        
        print("Starting data collection...")
        print("-" * 80)
        
        try:
            while time.time() - start_time < duration:
                sample_count += 1
                metrics = self.collect_all_metrics()
                self.metrics_history.append(metrics)
                
                # Print summary
                iostat = metrics['iostat']
                if iostat:
                    print(f"[Sample {sample_count}] "
                          f"Time: {metrics['timestamp'].split('T')[1][:8]} | "
                          f"Disk Util: {iostat['util']:.1f}% | "
                          f"Await: {iostat['await']:.1f}ms | "
                          f"R/W: {iostat['rkB_s']:.0f}/{iostat['wkB_s']:.0f} KB/s")
                
                time.sleep(interval)
        
        except KeyboardInterrupt:
            print("\n⚠️  Monitoring stopped by user")
        
        print("\n✅ Monitoring complete!")
        print(f"Collected {len(self.metrics_history)} samples")
        
        return {
            'config': config,
            'metrics': self.metrics_history,
            'duration': duration,
            'samples': len(self.metrics_history)
        }
    
    def save_results(self, results, experiment_name='baseline'):
        """Save monitoring results"""
        timestamp = datetime.now().strftime('%Y%m%d_%H%M%S')
        
        # Save as JSON
        json_file = f'{self.output_dir}/{experiment_name}_monitor_{timestamp}.json'
        with open(json_file, 'w') as f:
            json.dump(results, f, indent=2)
        print(f"\n💾 Results saved to: {json_file}")
        
        # Save as CSV for easier analysis
        csv_file = f'{self.output_dir}/{experiment_name}_monitor_{timestamp}.csv'
        with open(csv_file, 'w', newline='') as f:
            if results['metrics']:
                # Get all possible fields
                sample = results['metrics'][0]
                iostat_fields = list(sample.get('iostat', {}).keys())
                vmstat_fields = list(sample.get('vmstat', {}).keys())
                
                fieldnames = ['timestamp'] + \
                           [f'iostat_{f}' for f in iostat_fields] + \
                           [f'vmstat_{f}' for f in vmstat_fields]
                
                writer = csv.DictWriter(f, fieldnames=fieldnames)
                writer.writeheader()
                
                for metric in results['metrics']:
                    row = {'timestamp': metric['timestamp']}
                    
                    for field in iostat_fields:
                        row[f'iostat_{field}'] = metric['iostat'].get(field, '')
                    
                    for field in vmstat_fields:
                        row[f'vmstat_{field}'] = metric['vmstat'].get(field, '')
                    
                    writer.writerow(row)
        
        print(f"💾 CSV saved to: {csv_file}")

def main():
    parser = argparse.ArgumentParser(description='Experiment monitoring script')
    parser.add_argument('--duration', '-d', type=int, default=300,
                       help='Monitoring duration in seconds (default: 300)')
    parser.add_argument('--interval', '-i', type=int, default=5,
                       help='Sampling interval in seconds (default: 5)')
    parser.add_argument('--device', default='nvme0n1',
                       help='Disk device to monitor (default: nvme0n1)')
    parser.add_argument('--output-dir', '-o', default='results',
                       help='Output directory (default: results)')
    parser.add_argument('--experiment-name', '-n', default='baseline',
                       help='Experiment name for output files (default: baseline)')
    
    args = parser.parse_args()
    
    monitor = ExperimentMonitor(output_dir=args.output_dir, device=args.device)
    results = monitor.monitor(args.duration, args.interval)
    monitor.save_results(results, experiment_name=args.experiment_name)
    
    return 0

if __name__ == '__main__':
    exit(main())
