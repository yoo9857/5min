#!/usr/bin/env bash
# 게임 서버(Akamai Linode) 관리. 어느 컴퓨터에서든 같은 명령 — docs/SERVER_OPS.md
#   bash tools/server.sh ssh              서버에 접속
#   bash tools/server.sh status           커밋 · 컨테이너 · 헬스 · 디스크 · 메모리 · 백업 · 경고 · 재부팅 필요
#   bash tools/server.sh deploy [브랜치]   백업 → GitHub 의 그 브랜치 최신으로 → 다시 빌드 → 헬스 확인 (기본: 서버가 지금 쓰는 브랜치)
#   bash tools/server.sh backup           지금 DB 백업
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
WHO="$(scutil --get ComputerName 2>/dev/null || hostname)"
run() { ssh -o ConnectTimeout=10 "$HOST" "$@"; }

case "${1:-}" in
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
         [ -f /tmp/5min-deploy.lock ] && echo \"배포 잠금: \$(cat /tmp/5min-deploy.lock)\" || true" ;;
  deploy)
    # 두 컴퓨터가 동시에 배포하지 않게 서버 쪽에 잠금. 배포는 GitHub 에 올라간 커밋만 (서버에서 손으로 고치지 않는다).
    # 마이그레이션이 DB 를 바꾸기 전에 백업을 먼저 뜬다 → 잘못되면 docs/SERVER_OPS.md "되돌리기".
    # 브랜치를 안 주면 서버가 지금 쓰는 브랜치 그대로 (실수로 서버 코드가 없는 브랜치로 바꾸지 않게)
    BRANCH="${2:-$(run "git -C $APP rev-parse --abbrev-ref HEAD")}"
    run "set -e
         git -C $APP cat-file -e origin/$BRANCH:server/deploy/docker-compose.yml 2>/dev/null || git -C $APP fetch --quiet origin
         git -C $APP cat-file -e origin/$BRANCH:server/deploy/docker-compose.yml || { echo '$BRANCH 에 서버 코드가 없다 — 배포 안 함'; exit 1; }
         if [ -f /tmp/5min-deploy.lock ]; then echo \"다른 곳에서 배포 중: \$(cat /tmp/5min-deploy.lock)\"; exit 1; fi
         echo '$WHO \$(date -u +%FT%TZ) $BRANCH' > /tmp/5min-deploy.lock
         trap 'rm -f /tmp/5min-deploy.lock' EXIT
         cd $APP && echo \"이전 커밋: \$(git log --oneline -1)\" | tee -a /var/log/5min-deploy.log
         $DEPLOY/backup.sh
         git fetch --quiet origin && git checkout --quiet $BRANCH && git reset --hard --quiet origin/$BRANCH
         echo \"\$(date -u +%FT%TZ) $WHO 배포: \$(git log --oneline -1)\" | tee -a /var/log/5min-deploy.log
         cd $DEPLOY && docker compose up -d --build --remove-orphans
         # Caddyfile 은 파일 하나를 묶어 둬서, git 이 새 파일로 바꾸면 컨테이너는 예전 것을 계속 본다 → 다르면 Caddy 를 다시 만든다 (몇 초)
         docker compose exec -T caddy cat /etc/caddy/Caddyfile | cmp -s - Caddyfile || { echo 'Caddyfile 바뀜 → Caddy 다시 만들기'; docker compose up -d --force-recreate caddy; }
         . ./.env && for i in \$(seq 30); do curl -fsS -m 5 https://\$DOMAIN/v1/health && echo && exit 0; sleep 2; done
         echo '헬스 체크 실패 → bash tools/server.sh logs'; exit 1" ;;
  backup)
    run "$DEPLOY/backup.sh" ;;
  restore-test)
    run "$DEPLOY/restore_test.sh" ;;
  logs)
    run -t "cd $DEPLOY && docker compose logs -f --tail 200 ${2:-api}" ;;
  setup)
    run "bash $DEPLOY/setup_host.sh" ;;
  keys)
    run "ssh-keygen -lf ~/.ssh/authorized_keys" ;;
  lock)
    run "cat /tmp/5min-deploy.lock 2>/dev/null || echo '잠금 없음'" ;;
  reboot)
    run "reboot" || true
    echo "재부팅 중… 1분 뒤"; sleep 60
    for _ in $(seq 20); do run true 2>/dev/null && break; sleep 5; done
    "$0" status ;;
  *)
    sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
