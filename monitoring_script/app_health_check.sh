#!/bin/bash
# simple app uptime check using http status code
# run it like: ./health_check.sh https://wisecow.altamash.cloud

URL=$1

# url dena zaroori hai
if [ -z "$URL" ]; then
    echo "Usage: $0 <url>"
    exit 2
fi

LOGFILE=/var/log/health_check.log
# if we can't write to /var/log, use the current folder
touch "$LOGFILE" 2>/dev/null || LOGFILE=./health_check.log

# get the http status code (000 means no response)
CODE=$(curl -s -o /dev/null -L --max-time 10 -w '%{http_code}' "$URL")

# 2xx and 3xx means app is working
if [ "$CODE" -ge 200 ] && [ "$CODE" -lt 400 ]; then
    STATUS="UP"
else
    STATUS="DOWN"
fi

MSG="$(date '+%Y-%m-%d %H:%M:%S') $STATUS - $URL (HTTP $CODE)"
echo "$MSG"
echo "$MSG" >> "$LOGFILE"

# exit code 0 = up, 1 = down
if [ "$STATUS" = "UP" ]; then
    exit 0
else
    exit 1
fi
