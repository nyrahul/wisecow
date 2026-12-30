#!/bin/bash

CPU_THRESHOLD=80
MEMORY_THRESHOLD=80
DISK_THRESHOLD=80

echo "=================================="
echo "       SYSTEM HEALTH REPORT"
echo "=================================="

# CPU Monitoring
echo ""
echo "CPU Usage:"

CPU_IDLE=$(LC_ALL=C top -bn1 | awk -F'[, ]+' '/Cpu\(s\)/ {
    for (i=1; i<=NF; i++) {
        if ($i == "id") {
            print $(i-1)
            exit
        }
    }
}')

CPU_USAGE=$(awk -v idle="$CPU_IDLE" 'BEGIN {printf "%.0f", 100-idle}')

echo "CPU Usage: ${CPU_USAGE}%"

if [ "$CPU_USAGE" -gt "$CPU_THRESHOLD" ]; then
    echo -e "\e[31mWARNING: CPU usage is above ${CPU_THRESHOLD}%!\e[0m"
else
    echo "CPU Status: Normal"
fi

# Memory Monitoring
echo ""
echo "Memory Usage:"

free -h

MEMORY_USAGE=$(free | awk '/Mem:/ {printf "%.0f", (($2-$7)/$2)*100}')

echo "Memory Usage: ${MEMORY_USAGE}%"

if [ "$MEMORY_USAGE" -gt "$MEMORY_THRESHOLD" ]; then
    echo -e "\e[31mWARNING: Memory usage is above ${MEMORY_THRESHOLD}%!\e[0m"
else
    echo "Memory Status: Normal"
fi

# Disk Monitoring
echo ""
echo "Disk Usage:"

df -h /

DISK_USAGE=$(df -P / | awk 'NR==2 {gsub("%","",$5); print $5}')

echo "Disk Usage: ${DISK_USAGE}%"

if [ "$DISK_USAGE" -gt "$DISK_THRESHOLD" ]; then
    echo -e "\e[31mWARNING: Disk usage is above ${DISK_THRESHOLD}%!\e[0m"
else
    echo "Disk Status: Normal"
fi

# Top 5 Processes
echo ""
echo "Top 5 Processes by CPU:"

ps -eo pid,comm,%cpu,%mem --sort=-%cpu | head -6

echo ""
echo "=================================="
echo "       HEALTH CHECK COMPLETED"
echo "=================================="