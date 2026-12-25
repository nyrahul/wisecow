#!/usr/bin/env bash

set -euo pipefail

CPU_THRESHOLD="${CPU_THRESHOLD:-80}"
MEMORY_THRESHOLD="${MEMORY_THRESHOLD:-80}"
DISK_THRESHOLD="${DISK_THRESHOLD:-80}"
PROCESS_THRESHOLD="${PROCESS_THRESHOLD:-300}"
MONITOR_PATH="${MONITOR_PATH:-/}"

validate_threshold() {
	local name="$1"
	local value="$2"
	if [[ ! "$value" =~ ^[0-9]+$ ]]; then
		printf '%s must be a non-negative integer (got "%s")\n' "$name" "$value" >&2
		exit 2
	fi
}

for threshold_name in CPU_THRESHOLD MEMORY_THRESHOLD DISK_THRESHOLD PROCESS_THRESHOLD; do
	validate_threshold "$threshold_name" "${!threshold_name}"
done

read_cpu_counters() {
	local cpu user nice system idle iowait irq softirq steal rest
	read -r cpu user nice system idle iowait irq softirq steal rest < /proc/stat
	CPU_TOTAL=$((user + nice + system + idle + iowait + irq + softirq + steal))
	CPU_IDLE=$((idle + iowait))
}

read_cpu_counters
previous_total="$CPU_TOTAL"
previous_idle="$CPU_IDLE"
sleep 1
read_cpu_counters
total_delta=$((CPU_TOTAL - previous_total))
idle_delta=$((CPU_IDLE - previous_idle))
if (( total_delta > 0 )); then
	cpu_usage=$(((total_delta - idle_delta) * 100 / total_delta))
else
	cpu_usage=0
fi

memory_usage="$(awk '
	/MemTotal:/ { total = $2 }
	/MemAvailable:/ { available = $2 }
	END {
		if (total > 0) {
			printf "%d", (total - available) * 100 / total
		} else {
			exit 1
		}
	}
' /proc/meminfo)"
disk_usage="$(df -P "$MONITOR_PATH" | awk 'NR == 2 { gsub(/%/, "", $5); print $5 }')"
process_count="$(ps -e --no-headers | awk 'END { print NR }')"

if [[ ! "$disk_usage" =~ ^[0-9]+$ || ! "$process_count" =~ ^[0-9]+$ ]]; then
	printf 'Unable to read disk usage for "%s" or running process count.\n' "$MONITOR_PATH" >&2
	exit 1
fi

printf 'CPU: %s%% (threshold %s%%)\n' "$cpu_usage" "$CPU_THRESHOLD"
printf 'Memory: %s%% (threshold %s%%)\n' "$memory_usage" "$MEMORY_THRESHOLD"
printf 'Disk (%s): %s%% (threshold %s%%)\n' "$MONITOR_PATH" "$disk_usage" "$DISK_THRESHOLD"
printf 'Processes: %s (threshold %s)\n' "$process_count" "$PROCESS_THRESHOLD"

alerts=0
check_threshold() {
	local label="$1"
	local value="$2"
	local threshold="$3"
	if (( value > threshold )); then
		printf 'ALERT: %s is above threshold (%s > %s)\n' "$label" "$value" "$threshold" >&2
		alerts=1
	fi
}

check_threshold 'CPU usage' "$cpu_usage" "$CPU_THRESHOLD"
check_threshold 'Memory usage' "$memory_usage" "$MEMORY_THRESHOLD"
check_threshold 'Disk usage' "$disk_usage" "$DISK_THRESHOLD"
check_threshold 'Running processes' "$process_count" "$PROCESS_THRESHOLD"
exit "$alerts"
