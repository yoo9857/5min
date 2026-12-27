#!/usr/bin/env bash
# 게임 서버(Akamai Linode) 관리. 어느 컴퓨터에서든 같은 명령 — docs/SERVER_OPS.md
#   bash tools/server.sh allow [--yes]    이 컴퓨터의 지금 IP 를 방화벽에 (집 IP 가 바뀌어 접속이 막혔을 때, tools/server_allow.py)
#   bash tools/server.sh ssh              서버에 접속
#   bash tools/server.sh status           커밋 · 컨테이너 · 헬스 · 디스크 · 메모리 · 백업 · 경고 · 재부팅 필요
#   bash tools/server.sh deploy [브랜치] [--gap]   끊김 없이: 백업 → 새 서버를 옆에 띄워 검사 → 바꿈 → 나쁘면 저절로 되돌림 (기본: 마지막 브랜치)
#   bash tools/server.sh rollback         바로 앞 배포로 되돌리기 (몇 초)
#   bash tools/server.sh deploy-log       지금 도는 · 마지막 배포의 기록
#   bash tools/server.sh backup           지금 DB 백업
#   bash tools/server.sh backup-pull      가장 최근 백업을 이 컴퓨터에도 (~/.5min/backups, 최근 14개). 서버가 통째로 사라져도 남게
#   bash tools/server.sh restore-test     가장 최근 백업을 임시 DB 에 되살려 확인 (진짜 DB 는 안 건드림)
#   bash tools/server.sh logs [api|db|caddy]   로그 따라 보기 (기본 api)
#   bash tools/server.sh setup            서버 기본 설정 다시 적용 (setup_host.sh, 몇 번 돌려도 같음)
#   bash tools/server.sh keys             서버에 등록된 SSH 키 지문
#   bash tools/server.sh lock             배포 잠금 상태 (누가 배포 중인지)
#   bash tools/server.sh reboot           재부팅 (보안 업데이트 뒤) → 다시 올라오면 status
# 접속 대상은 ~/.ssh/config 의 Host 5min (컴퓨터마다 한 번 설정). 다른 이름이면 SERVER_HOST=...
set -euo pipefail
HOST="${SERVER_HOST:-5min}"
APP=/opt/5min
DEPLOY="$APP/server/deploy"
STATE=/var/lib/5min-deploy
WHO="$(scutil --get ComputerName 2>/dev/null || hostname)"
run() { ssh -o ConnectTimeout=10 "$HOST" "$@"; }
# 접속이 안 되면 까닭을 바로 말한다: 22번만 막혀 있으면 방화벽에 이 컴퓨터의 IP 가 없는 것이다
reach() {
  local ip; ip="$(ssh -G "$HOST" 2>/dev/null | awk '$1 == "hostname" {print $2}')"
  (exec 3<>"/dev/tcp/$ip/22") 2>/dev/null & local try=$!
  for _ in 1 2 3 4 5 6 7 8; do kill -0 $try 2>/dev/null || break; sleep 1; done
  if kill -0 $try 2>/dev/null; then kill $try 2>/dev/null; wait $try 2>/dev/null || true
  elif wait $try; then return 0; fi
  echo "서버($ip)의 22번에 닿지 않는다. 서버가 살아 있다면 방화벽에 이 컴퓨터의 IP 가 없는 것이다 → bash tools/server.sh allow" >&2
  exit 1
}

case "${1:-}" in ssh|status|deploy|rollback|deploy-log|backup|restore-test|logs|setup|keys|lock|reboot|backup-pull) reach ;; esac

case "${1:-}" in
  allow)
    shift; python3 "$(dirname "$0")/server_allow.py" "$@" ;;
  ssh)
    ssh "$HOST" ;;
  status)
    run "cd $APP && echo \"커밋: \$(git rev-parse --abbrev-ref HEAD) \$(git log --oneline -1)\"
         cd $DEPLOY && docker compose ps --format 'table {{.Service}}\t{{.Status}}'
         . ./.env; echo -n '헬스: '; curl -fsS -m 10 https://\$DOMAIN/v1/health || echo 실패; echo
         echo \"디스크: \$(df -h --output=used,size,pcent / | tail -1)   메모리: \$(free -h | awk '/Mem:/{print \$3\"/\"\$2}')   swap: \$(free -h | awk '/Swap:/{print \$3\"/\"\$2}')\"
         echo \"마지막 백업: \$(ls -1t /var/backups/5min/game-*.sql.gz 2>/dev/null | head -1 | xargs -r basename || echo 없음)\"
         echo \"복원 시험: \$(grep '복원 시험' /var/log/5min-backup.log 2>/dev/null | tail -1 || echo 기록 없음)\"
         echo '최근 경고:'; tail -5 /var/log/5min-watch.log 2>/dev/null || echo '  없음'
         [ -f /var/run/reboot-required ] && echo '⚠ 재부팅 필요 (bash tools/server.sh reboot)' || true
         echo \"받는 자리: \$(cat $STATE/active 2>/dev/null || echo '하나 (옛 방식)') · 바로 앞 배포: \$(cat $STATE/previous 2>/dev/null || echo 없음)\"
         flock -n /var/lock/5min-deploy.lock true || echo '배포가 도는 중 (deploy-log)'" ;;
  deploy|rollback)
    # 끊김 없는 배포 (docs/UPDATES.md). GitHub 에 올라간 커밋만 (서버에서 손으로 고치지 않는다). 브랜치를 안 주면 마지막에 배포한 브랜치.
    # 스크립트는 배포할 커밋의 것을 쓰고, 서버에서 따로 돈다 → 이 창이 끊겨도 배포는 끝까지 간다 (다시 보기: tools/server.sh deploy-log)
    WHAT="$1"; shift
    GAP=""; BRANCH=""
    for arg in "$@"; do if [ "$arg" = --gap ]; then GAP=--gap; else BRANCH="$arg"; fi; done
    ssh -o ConnectTimeout=10 "$HOST" bash -s -- "$APP" "$STATE" "$WHAT" "'$BRANCH'" "$GAP" <<'REMOTE'
APP=$1 STATE=$2 WHAT=$3 BRANCH=$4 GAP=${5:-}
set -e
mkdir -p "$STATE"
[ -n "$BRANCH" ] || BRANCH=$(cat "$STATE/branch" 2>/dev/null || git -C "$APP" rev-parse --abbrev-ref HEAD)
git -C "$APP" fetch --quiet origin
SHA=$(git -C "$APP" rev-parse --verify --quiet "origin/$BRANCH^{commit}") || { echo "$BRANCH 브랜치가 GitHub 에 없다"; exit 1; }
git -C "$APP" show "$SHA:server/deploy/deploy.sh" > "$STATE/run.sh" 2>/dev/null || { echo "$BRANCH 에 배포 스크립트가 없다 — 배포 안 함"; exit 1; }
[ "$WHAT" = deploy ] || SHA=""
export APP BRANCH STATE
rm -f "$STATE/last.code"; : > "$STATE/last.log"
setsid nohup bash -c 'bash "$0" "$@"; echo $? > "$STATE/last.code"' "$STATE/run.sh" "$WHAT" $SHA $GAP >> "$STATE/last.log" 2>&1 < /dev/null &
tail -n +1 -f "$STATE/last.log" & TAIL=$!
while [ ! -f "$STATE/last.code" ]; do sleep 1; done
sleep 1; kill $TAIL 2>/dev/null
exit "$(cat "$STATE/last.code")"
REMOTE
    ;;
  deploy-log)
    run "cat $STATE/last.log; echo \"종료 코드: \$(cat $STATE/last.code 2>/dev/null || echo '아직 도는 중')\"; tail -5 /var/log/5min-deploy.log" ;;
  backup)
    run "$DEPLOY/backup.sh" ;;
  backup-pull)
    KEEP="${FIVEMIN_HOME:-$HOME/.5min}/backups"; mkdir -p "$KEEP"; chmod 700 "$KEEP"
    LAST="$(run "ls -1t /var/backups/5min/game-*.sql.gz | head -1")"; NAME="$(basename "$LAST")"
    ( umask 077; run "cat '$LAST'" > "$KEEP/$NAME.part" )
    WANT="$(run "sha256sum '$LAST'" | cut -d' ' -f1)"
    [ "$(shasum -a 256 "$KEEP/$NAME.part" | cut -d' ' -f1)" = "$WANT" ] && gzip -t < "$KEEP/$NAME.part" || { rm -f "$KEEP/$NAME.part"; echo "받은 백업이 원본과 다르다"; exit 1; }
    mv "$KEEP/$NAME.part" "$KEEP/$NAME"
    ls -1t "$KEEP"/game-*.sql.gz | tail -n +15 | while read -r old; do rm -f "$old"; done
    echo "받았다: $KEEP/$NAME ($(du -h "$KEEP/$NAME" | cut -f1 | tr -d ' ')) · 가진 것 $(ls "$KEEP"/game-*.sql.gz | wc -l | tr -d ' ')개" ;;
  restore-test)
    run "$DEPLOY/restore_test.sh" ;;
  logs)
    NAME="deploy-${2:-api}-1"
    [ "${2:-api}" != api ] || NAME="deploy-api\$(sed 's/^/-/' $STATE/active 2>/dev/null)-1"
    run -t "docker logs -f --tail 200 $NAME" ;;
  setup)
    run "bash $DEPLOY/setup_host.sh" ;;
  keys)
    run "ssh-keygen -lf ~/.ssh/authorized_keys" ;;
  lock)
    run "flock -n /var/lock/5min-deploy.lock echo '잠금 없음' || echo '배포가 도는 중'" ;;
  reboot)
    run "reboot" || true
    echo "재부팅 중… 1분 뒤"; sleep 60
    for _ in $(seq 20); do run true 2>/dev/null && break; sleep 5; done
    "$0" status ;;
  *)
    sed -n '2,/^set -/p' "$0" | grep '^#' | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
