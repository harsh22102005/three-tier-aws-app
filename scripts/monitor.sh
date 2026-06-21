#!/bin/bash
# monitor.sh
# Logs CPU, memory, and disk usage locally, and pushes a custom metric
# to AWS CloudWatch. Intended to run via cron every 5 minutes.
# Requires AWS CLI configured with CloudWatch PutMetricData permission
# (handled by the IAM instance role in iam.tf).

LOG_FILE="/var/log/app_monitor.log"
TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')

CPU_USAGE=$(top -bn1 | grep "Cpu(s)" | awk '{print $2 + $4}')
MEM_USAGE=$(free | awk '/Mem/{printf("%.2f"), $3/$2 * 100}')
DISK_USAGE=$(df -h / | awk 'NR==2{print $5}' | tr -d '%')

echo "[$TIMESTAMP] CPU: ${CPU_USAGE}% | MEM: ${MEM_USAGE}% | DISK: ${DISK_USAGE}%" >> "$LOG_FILE"

# Push disk usage as a custom CloudWatch metric
aws cloudwatch put-metric-data \
  --namespace "CustomApp/DiskUsage" \
  --metric-name "DiskUsedPercent" \
  --value "$DISK_USAGE" \
  --unit Percent

# Alert in log if thresholds are breached (CloudWatch Alarms handle actual notifications)
if (( $(echo "$CPU_USAGE > 85" | bc -l) )); then
  echo "[$TIMESTAMP] WARNING: High CPU usage detected ($CPU_USAGE%)" >> "$LOG_FILE"
fi

if (( DISK_USAGE > 80 )); then
  echo "[$TIMESTAMP] WARNING: High disk usage detected ($DISK_USAGE%)" >> "$LOG_FILE"
fi
