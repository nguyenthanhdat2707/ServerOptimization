FROM alpine:latest

RUN apk add --no-cache coreutils bash

# Tạo script backup với controllable write rate
RUN cat > /backup.sh << 'SCRIPT'
#!/bin/bash
echo "=== Backup Simulator Started ==="
echo "Generating continuous write load..."

mkdir -p /data

while true; do
    timestamp=$(date +%Y%m%d_%H%M%S)
    echo "[$(date +%H:%M:%S)] Writing backup file: backup_${timestamp}.dat (1GB)"
    
    # Write 1GB in 10MB chunks (nhiều I/O nhỏ, kích hoạt IOPS & throughput)
    dd if=/dev/zero of=/data/backup_${timestamp}.dat bs=10M count=100 oflag=direct 2>&1 | \
        grep -v "records in" | grep -v "records out"
    
    echo "[$(date +%H:%M:%S)] Backup complete (1GB written)"
    
    # Cleanup old files (giữ disk không đầy)
    find /data -type f -name "backup_*.dat" -mmin +10 -delete
    
    sleep 5
done
SCRIPT

RUN chmod +x /backup.sh

CMD ["/backup.sh"]
