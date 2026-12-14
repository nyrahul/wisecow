#!/usr/bin/env bash

# ==========================================
# Linux System Health Monitoring Script
# ==========================================

# Thresholds (in percentage/count)
CPU_THRESHOLD=80
MEMORY_THRESHOLD=80
DISK_THRESHOLD=80
PROCESS_THRESHOLD=300

# Monitoring interval in seconds
INTERVAL=60

# Log file
LOG_FILE="./system_health.log"

# ------------------------------------------
# Logging function
# ------------------------------------------
log_message() {
    local message="$1"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $message" | tee -a "$LOG_FILE"
}

# ------------------------------------------
# CPU Usage
# ------------------------------------------
get_cpu_usage() {

    read -r cpu user nice system idle iowait irq softirq steal _ < /proc/stat

    local idle1=$((idle + iowait))
    local total1=$((user + nice + system + idle + iowait + irq + softirq + steal))

    sleep 1

    read -r cpu user nice system idle iowait irq softirq steal _ < /proc/stat

    local idle2=$((idle + iowait))
    local total2=$((user + nice + system + idle + iowait + irq + softirq + steal))

    local total_diff=$((total2 - total1))
    local idle_diff=$((idle2 - idle1))

    if (( total_diff > 0 )); then
        echo $(( (100 * (total_diff - idle_diff)) / total_diff ))
    else
        echo 0
    fi
}

# ------------------------------------------
# Memory Usage
# ------------------------------------------
get_memory_usage() {

    awk '
    /MemTotal/ { total=$2 }
    /MemAvailable/ { available=$2 }
    END {
        if (total > 0)
            printf "%.0f\n", ((total-available)/total)*100
        else
            print 0
    }' /proc/meminfo
}

# ------------------------------------------
# Disk Usage
# ------------------------------------------
get_disk_usage() {

    df -P / | awk 'NR==2 {
        gsub(/%/, "", $5)
        print $5
    }'
}

# ------------------------------------------
# Running Processes
# ------------------------------------------
get_process_count() {

    ps -e --no-headers | wc -l | awk '{print $1}'
}

# ------------------------------------------
# Check system health
# ------------------------------------------
check_system_health() {

    log_message "========== System Health Check =========="

    # CPU
    CPU_USAGE=$(get_cpu_usage)
    log_message "CPU Usage: ${CPU_USAGE}%"

    if (( CPU_USAGE > CPU_THRESHOLD )); then
        log_message "ALERT: CPU usage is above ${CPU_THRESHOLD}%!"
    fi

    # Memory
    MEMORY_USAGE=$(get_memory_usage)
    log_message "Memory Usage: ${MEMORY_USAGE}%"

    if (( MEMORY_USAGE > MEMORY_THRESHOLD )); then
        log_message "ALERT: Memory usage is above ${MEMORY_THRESHOLD}%!"
    fi

    # Disk
    DISK_USAGE=$(get_disk_usage)

    if [[ "$DISK_USAGE" =~ ^[0-9]+$ ]]; then
        log_message "Disk Usage (/): ${DISK_USAGE}%"

        if (( DISK_USAGE > DISK_THRESHOLD )); then
            log_message "ALERT: Disk usage is above ${DISK_THRESHOLD}%!"
        fi
    else
        log_message "WARNING: Unable to retrieve disk usage."
    fi

    # Processes
    PROCESS_COUNT=$(get_process_count)
    log_message "Running Processes: ${PROCESS_COUNT}"

    if (( PROCESS_COUNT > PROCESS_THRESHOLD )); then
        log_message "ALERT: Running processes exceeded ${PROCESS_THRESHOLD}!"
    fi

    log_message "========== Health Check Completed =========="
    echo
}

# ------------------------------------------
# Main monitoring loop
# ------------------------------------------
log_message "Starting Linux System Health Monitor"

while true; do

    check_system_health

    sleep "$INTERVAL"

done
