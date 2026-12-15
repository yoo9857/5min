#!/usr/bin/env bash
# 5분마다 상태 점검 (cron). 문제가 있을 때만 한 줄 남긴다 → /var/log/5min-watch.log.
# ALERT_WEBHOOK 이 .env 에 있으면 (디스코드 · 슬랙 웹훅) 거기에도 보낸다. 같은 경고는 1시간에 한 번만.
set -uo pipefail
cd "$(dirname "$0")"
DOMAIN=$(grep -E '^DOMAIN=' .env | cut -d= -f2-)
HOOK=$(grep -E '^ALERT_WEBHOOK=' .env 2>/dev/null | cut -d= -f2- || true)
STATE=/var/lib/5min-watch; mkdir -p "$STATE"
alert() {
	local key=$1 msg=$2 mark="$STATE/$1"
	[ -f "$mark" ] && [ $(( $(date +%s) - $(stat -c %Y "$mark") )) -lt 3600 ] && return
	touch "$mark"
	echo "$(date -u +%FT%TZ) [$key] $msg"
	[ -n "$HOOK" ] && curl -fsS -m 10 -H 'content-type: application/json' \
		-d "$(jq -nc --arg m "[5min 서버] $msg" '{content:$m, text:$m}')" "$HOOK" >/dev/null || true
}
resolved() { rm -f "$STATE/$1"; }

curl -fsS -m 10 "https://$DOMAIN/v1/health" >/dev/null && resolved health || alert health "헬스 체크 실패 (https://$DOMAIN/v1/health)"

WEB=$(grep -E '^WEB_DOMAIN=' .env | cut -d= -f2- || true)
if [ -n "$WEB" ]; then curl -fsS -m 10 -o /dev/null "https://$WEB/" && resolved web || alert web "웹사이트 응답 없음 (https://$WEB/)"; fi

DISK=$(df --output=pcent / | tail -1 | tr -dc 0-9)
[ "$DISK" -lt 85 ] && resolved disk || alert disk "디스크 ${DISK}% 사용"

MEM=$(free | awk '/Mem:/ {printf "%d", ($3/$2)*100}')
[ "$MEM" -lt 90 ] && resolved mem || alert mem "메모리 ${MEM}% 사용"

LAST=$(ls -1t /var/backups/5min/game-*.sql.gz 2>/dev/null | head -1)
if [ -z "$LAST" ] || [ $(( $(date +%s) - $(stat -c %Y "$LAST") )) -gt 93600 ]; then alert backup "26시간 넘게 새 백업이 없다"; else resolved backup; fi

DAYS=$(echo | openssl s_client -connect "$DOMAIN:443" -servername "$DOMAIN" 2>/dev/null | openssl x509 -noout -enddate 2>/dev/null | cut -d= -f2)
if [ -n "$DAYS" ]; then
	LEFT=$(( ( $(date -d "$DAYS" +%s) - $(date +%s) ) / 86400 ))
	[ "$LEFT" -gt 14 ] && resolved cert || alert cert "HTTPS 인증서 ${LEFT}일 남음 (Caddy 자동 갱신 확인)"
fi

[ -f /var/run/reboot-required ] && alert reboot "보안 업데이트 적용에 재부팅 필요 (bash tools/server.sh reboot)" || resolved reboot
exit 0
