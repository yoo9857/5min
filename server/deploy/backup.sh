#!/usr/bin/env bash
# DB 백업: 매일 한 번 (crontab: 15 4 * * * /opt/5min/server/deploy/backup.sh). 14일치를 남기고,
# rclone 원격(akamai)이 설정돼 있으면 Akamai Object Storage 로도 올린다. docs/SERVER.md "백업"
set -euo pipefail
cd "$(dirname "$0")"
DIR=${BACKUP_DIR:-/var/backups/5min}
mkdir -p "$DIR"
FILE="$DIR/game-$(date -u +%Y%m%d-%H%M%S).sql.gz"
docker compose exec -T db pg_dump -U game -d game --no-owner | gzip -9 > "$FILE"
find "$DIR" -name 'game-*.sql.gz' -mtime +14 -delete
if command -v rclone >/dev/null && rclone listremotes | grep -q '^akamai:'; then
	rclone copy "$FILE" "akamai:${BACKUP_BUCKET:-5min-backups}/"
fi
echo "백업: $FILE"
