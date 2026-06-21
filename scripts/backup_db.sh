#!/bin/bash
# backup_db.sh
# Dumps the MySQL database and uploads the backup to S3.
# Schedule via cron, e.g.: 0 2 * * * /home/ec2-user/scripts/backup_db.sh

set -e

DB_HOST="your-rds-endpoint.rds.amazonaws.com"
DB_USER="admin"
DB_NAME="tododb"
S3_BUCKET="s3://your-backup-bucket-name"
TIMESTAMP=$(date +%F_%H-%M-%S)
BACKUP_FILE="/tmp/tododb_backup_${TIMESTAMP}.sql"

echo "Starting backup at $TIMESTAMP..."

# Password is read from MYSQL_PWD env var (set securely, not hardcoded)
mysqldump -h "$DB_HOST" -u "$DB_USER" "$DB_NAME" > "$BACKUP_FILE"

echo "Uploading backup to S3..."
aws s3 cp "$BACKUP_FILE" "$S3_BUCKET/db-backups/"

echo "Cleaning up local backup file..."
rm -f "$BACKUP_FILE"

echo "Backup complete: ${S3_BUCKET}/db-backups/tododb_backup_${TIMESTAMP}.sql"

# Optional: delete backups older than 30 days from S3
aws s3 ls "$S3_BUCKET/db-backups/" | while read -r line; do
  FILE_DATE=$(echo "$line" | awk '{print $1}')
  FILE_NAME=$(echo "$line" | awk '{print $4}')
  if [[ $(date -d "$FILE_DATE" +%s) -lt $(date -d "-30 days" +%s) ]]; then
    aws s3 rm "$S3_BUCKET/db-backups/$FILE_NAME"
  fi
done
