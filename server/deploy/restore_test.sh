#!/usr/bin/env bash
# 백업 복원 시험: 가장 최근 백업을 임시 PostgreSQL 컨테이너에 되살려 표 · 줄 수를 확인하고 지운다.
# 진짜 DB 는 건드리지 않는다. 매주 cron (setup_host.sh), 손으로: bash tools/server.sh restore-test
set -euo pipefail
DIR=${BACKUP_DIR:-/var/backups/5min}
FILE=${1:-$(ls -1t "$DIR"/game-*.sql.gz 2>/dev/null | head -1)}
[ -n "$FILE" ] && [ -f "$FILE" ] || { echo "$(date -u +%FT%TZ) 복원 시험 실패: 백업 파일 없음"; exit 1; }
NAME=5min-restore-test
docker rm -f "$NAME" >/dev/null 2>&1 || true
trap 'docker rm -f "$NAME" >/dev/null 2>&1 || true' EXIT
docker run -d --name "$NAME" -e POSTGRES_PASSWORD=test -e POSTGRES_DB=game -e POSTGRES_USER=game postgres:17-alpine >/dev/null
for _ in $(seq 30); do docker exec "$NAME" pg_isready -U game -d game >/dev/null 2>&1 && break; sleep 1; done
sleep 2
gunzip -c "$FILE" | docker exec -i "$NAME" psql -q -v ON_ERROR_STOP=1 -U game -d game >/dev/null
PLAYERS=$(docker exec "$NAME" psql -tA -U game -d game -c "SELECT count(*) FROM players")
TABLES=$(docker exec "$NAME" psql -tA -U game -d game -c "SELECT count(*) FROM information_schema.tables WHERE table_schema='public'")
echo "$(date -u +%FT%TZ) 복원 시험 성공: $(basename "$FILE") → 표 $TABLES 개, 플레이어 $PLAYERS 명"
