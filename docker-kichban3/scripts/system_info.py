#!/usr/bin/env python3
"""
Display system information for thesis
"""

import subprocess
import os
import argparse

def detect_device():
    """Auto-detect primary disk device"""
    devices = ['nvme0n1', 'sda', 'vda']
    for dev in devices:
        if os.path.exists(f'/sys/block/{dev}'):
            return dev
    return 'sda'  # fallback

def get_scheduler(device):
    try:
        with open(f'/sys/block/{device}/queue/scheduler') as f:
            return f.read().strip()
    except:
        return "N/A"

def get_sysctl(param):
    try:
        result = subprocess.run(['sysctl', '-n', param], 
                              capture_output=True, text=True)
        return result.stdout.strip()
    except:
        return "N/A"

def main():
    parser = argparse.ArgumentParser(description='Display system configuration')
    parser.add_argument('--device', '-d', 
                       help='Disk device to check (auto-detect if not specified)')
    
    args = parser.parse_args()
    
    device = args.device or detect_device()
    
    print("=" * 60)
    print("SYSTEM CONFIGURATION")
    print("=" * 60)
    print(f"Device: {device}")
    print(f"IO Scheduler: {get_scheduler(device)}")
    print()
    print("Kernel Parameters:")
    print(f"  vm.dirty_ratio: {get_sysctl('vm.dirty_ratio')}")
    print(f"  vm.dirty_background_ratio: {get_sysctl('vm.dirty_background_ratio')}")
    print(f"  vm.dirty_writeback_centisecs: {get_sysctl('vm.dirty_writeback_centisecs')}")
    print(f"  vm.dirty_expire_centisecs: {get_sysctl('vm.dirty_expire_centisecs')}")
    print()
    
    # Read-ahead
    try:
        ra = subprocess.run(['blockdev', '--getra', f'/dev/{device}'],
                           capture_output=True, text=True)
        sectors = int(ra.stdout.strip())
        print(f"Read-ahead (sectors): {sectors}")
        print(f"Read-ahead (KB): {sectors // 2}")
    except:
        print("Read-ahead: N/A")
    
    print("=" * 60)
    
    return 0

if __name__ == '__main__':
    exit(main())
