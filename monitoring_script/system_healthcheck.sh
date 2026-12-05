#!/bin/bash
# simple system health check - cpu, memory, disk and processes
# run it like: ./system_health.sh

# limits, change these if you want
CPU_LIMIT=80
MEM_LIMIT=80
DISK_LIMIT=80
PROC_LIMIT=300

LOGFILE=/var/log/system_health.log
# if we can't write to /var/log, use the current folder
touch "$LOGFILE" 2>/dev/null || LOGFILE=./system_health.log

# print alert on screen and save in log file
alert() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') ALERT: $1" | tee -a "$LOGFILE"
}

# cpu usage = 100 - idle
IDLE=$(top -bn1 | grep "Cpu(s)" | sed 's/.*, *\([0-9.]*\) id.*/\1/' | cut -d. -f1)
CPU=$((100 - IDLE))

# memory usage in percent
MEM=$(free | awk '/Mem:/ {print int($3/$2*100)}')

# disk usage of / in percent
DISK=$(df / | awk 'NR==2 {print $5}' | tr -d '%')

# number of running processes
PROCS=$(ps -e --no-headers | wc -l)

echo "CPU: $CPU%  MEM: $MEM%  DISK: $DISK%  PROCESSES: $PROCS"

if [ "$CPU" -gt "$CPU_LIMIT" ]; then
    alert "CPU usage is high: $CPU%"
fi

if [ "$MEM" -gt "$MEM_LIMIT" ]; then
    alert "Memory usage is high: $MEM%"
fi

if [ "$DISK" -gt "$DISK_LIMIT" ]; then
    alert "Disk usage is high: $DISK%"
fi

if [ "$PROCS" -gt "$PROC_LIMIT" ]; then
    alert "Too many processes running: $PROCS"
fi
