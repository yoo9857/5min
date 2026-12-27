#!/usr/bin/env bash
# 끊김 없는 배포와 되돌리기 (서버에서 돈다. 부르는 법: bash tools/server.sh deploy|rollback — docs/UPDATES.md)
#   deploy.sh deploy <커밋> [--gap]   새 이미지 → DB 늘리기 → 빈 자리에 띄워 검사 → 새 것이 받고 옛 것이 비킴 → 지켜봄 → 옛 것 끔
#   deploy.sh rollback [--gap]        바로 앞 배포로 (이미지가 남아 있어 몇 초). DB 는 건드리지 않는다: 늘리기만 하므로 옛 코드도 그대로 돈다
# 어디서 실패해도 손님은 옛 서버를 계속 쓴다. 바꾼 뒤에 나빠지면 저절로 옛 서버로 되돌린다.
# --gap: db · caddy 컨테이너 설정이 바뀐 배포는 그 컨테이너를 다시 만들어야 해서 몇 초 끊긴다 → 일부러 허락할 때만
set -euo pipefail

APP=${APP:-/opt/5min}
DEPLOY=$APP/server/deploy
STATE=${STATE:-/var/lib/5min-deploy}
LOG=${LOG:-/var/log/5min-deploy.log}
LOCK=${LOCK:-/var/lock/5min-deploy.lock}
WAIT_READY=${WAIT_READY:-60}
WATCH_SEC=${WATCH_SEC:-20}
SETTLE=${SETTLE:-3}
KEEP_IMAGES=4
MIN_FREE_KB=3000000

say() { echo "$(date -u +%FT%TZ) $*" | tee -a "$LOG"; }
env_of() { grep -E "^$1=" "$DEPLOY/.env" 2>/dev/null | tail -1 | cut -d= -f2- || true; }
tell() {
	local hook; hook=$(env_of DEPLOY_WEBHOOK); [ -n "$hook" ] || hook=$(env_of ALERT_WEBHOOK)
	say "$1"
	local line=${1//\\/\\\\}; line="[5min 서버] ${line//\"/\\\"}"
	[ -z "$hook" ] || curl -fsS -m 10 -H 'content-type: application/json' -d "{\"content\":\"$line\",\"text\":\"$line\"}" "$hook" >/dev/null 2>&1 || true
}
stop() { say "✗ $*"; exit 1; }

read_state() { cat "$STATE/$1" 2>/dev/null || true; }
write_state() { printf '%s\n' "$2" > "$STATE/$1.new" && mv "$STATE/$1.new" "$STATE/$1"; }

# 새 커밋의 compose 파일을 쓰되 경로 · .env 는 늘 $DEPLOY 기준
compose() {
	BLUE_TAG=$(read_state blue.tag) GREEN_TAG=$(read_state green.tag) \
		docker compose --project-directory "$DEPLOY" --env-file "$DEPLOY/.env" -f "$COMPOSE_FILE" "$@"
}

# 지금 컨테이너가 이 compose 설정으로 만들어진 것인가 (아니면 다시 만들어야 한다)
same_container() {
	local want have
	want=$(compose config --hash "$1" | awk '{print $2}')
	have=$(docker inspect -f '{{index .Config.Labels "com.docker.compose.config-hash"}}' "deploy-$1-1" 2>/dev/null || true)
	[ -n "$have" ] && [ "$want" = "$have" ]
}

# 자리 이름 blue · green. legacy = 두 자리가 생기기 전의 컨테이너 하나 (deploy-api-1, 처음 한 번만)
# 깃발: 그 파일이 있는 서버만 /v1/ready 에 "받는 중" 이라 답하고, Caddy 는 1초마다 보고 그쪽으로만 보낸다
serve() { docker exec "deploy-api-$1-1" touch /tmp/serving; }
aside() { docker exec "deploy-api-$1-1" rm -f /tmp/serving >/dev/null 2>&1 || true; }
place_files() { git -C "$APP" checkout --quiet --force --detach "$1"; }
reload_caddy() { docker exec deploy-caddy-1 caddy reload --config /etc/caddy/Caddyfile >/dev/null 2>&1; }

ready_inside() { docker exec "deploy-api-$1-1" node src/smoke.ts "$2"; }
ready_outside() { curl -fsS -m 5 "https://$(env_of DOMAIN)/v1/ready" 2>/dev/null | grep -F '"ready":true' | grep -qF "\"release\":\"$1\""; }

# 새 자리가 뜰 때까지: 컨테이너 안에서 진짜 요청을 보내 본다
wait_ready() {
	local end=$((SECONDS + WAIT_READY))
	while [ $SECONDS -lt $end ]; do
		ready_inside "$1" "$2" >/dev/null 2>&1 && return 0
		sleep 1
	done
	ready_inside "$1" "$2" || true
	docker logs --tail 30 "deploy-api-$1-1" 2>&1 | tail -30 || true
	return 1
}

# 바꾼 뒤 지켜보기: 밖에서 새 버전이 계속 답하고, 새 컨테이너가 다시 켜진 적이 없어야 한다. 세 번 잇달아 실패하면 나쁘다
watch_new() {
	local color=$1 tag=$2 bad=0 good=0 end=$((SECONDS + WATCH_SEC))
	while [ $SECONDS -lt $end ] || [ $good -eq 0 ]; do
		if ready_outside "$tag"; then good=$((good + 1)); bad=0; else bad=$((bad + 1)); fi
		[ $bad -ge 3 ] && return 1
		[ "$(docker inspect -f '{{.RestartCount}}' "deploy-api-$color-1" 2>/dev/null || echo 9)" = 0 ] || return 1
		sleep 1
	done
}

# $1 = 태그(커밋). 이미지는 이미 있다. 빈 자리에 띄우고 → 검사 → 바꾸고 → 지켜보고 → 옛 것 끄기
switch_to() {
	local tag=$1 old new before remade=no
	old=$(read_state active); old=${old:-legacy}
	new=$(slot_after "$old")
	before=$(git -C "$APP" rev-parse HEAD)
	write_state "$new.tag" "$tag"
	say "· $new 자리에 $tag 띄우는 중 (지금 손님은 $old 가 받는다)"
	compose up -d --no-deps --force-recreate "api-$new" >/dev/null || true
	if ! wait_ready "$new" "$tag"; then
		drop "$new"
		tell "❌ 배포 멈춤: $tag 이 검사를 통과하지 못했다. 손님은 옛 서버를 그대로 쓰고 있다"
		exit 1
	fi

	serve "$new"
	if ! same_container caddy; then
		# caddy 를 다시 만든다 (--gap 은 앞에서 확인했다): 뜨자마자 새 서버로 간다
		place_files "$TARGET"
		compose up -d --no-deps caddy >/dev/null
		remade=yes
	fi
	# Caddy 가 새 서버를 알아볼 틈을 준 뒤 옛 것이 비킨다. 옛 것도 그동안 온 요청은 끝까지 처리한다
	sleep "$SETTLE"
	[ "$old" = legacy ] || aside "$old"

	if ! watch_new "$new" "$tag"; then
		if [ "$old" = legacy ]; then
			place_files "$before"
			docker compose --project-directory "$DEPLOY" -f "$DEPLOY/docker-compose.yml" up -d --no-deps caddy >/dev/null 2>&1 || true
		else
			serve "$old"; sleep "$SETTLE"
			aside "$new"; place_files "$before"
		fi
		drop "$new"
		tell "↩️ 되돌림: $tag 으로 바꿨다가 응답이 나빠져서 옛 서버로 저절로 돌아왔다 ($old)"
		exit 1
	fi

	# 여기부터는 새 서버가 손님을 받는다. 웹사이트 · Caddyfile · 스크립트를 같은 커밋으로 (Caddyfile 이 틀렸으면 지금 설정을 계속 쓴다)
	[ "$old" = legacy ] || write_state previous "$(read_state "$old.tag")"
	write_state active "$new"
	place_files "$TARGET"
	# Caddyfile 이 바뀐 배포에서만 다시 읽는다 (이어져 있던 손님 몇이 다시 접속하게 된다 — 게임은 저절로 다시 보낸다)
	if [ $remade = yes ] || git -C "$APP" diff --quiet "$before" "$TARGET" -- server/deploy/caddy 2>/dev/null; then
		:
	elif docker exec deploy-caddy-1 caddy validate --config /etc/caddy/Caddyfile >/dev/null 2>&1; then
		reload_caddy || tell "⚠️ Caddy 설정을 다시 읽지 못했다 (지금 설정으로 계속 돈다)"
	else
		tell "⚠️ 새 Caddyfile 에 틀린 곳이 있어 옛 설정으로 계속 돈다"
	fi
	say "· 옛 서버를 천천히 끈다 (하던 요청을 마치고)"
	if [ "$old" = legacy ]; then
		docker stop -t 30 deploy-api-1 >/dev/null 2>&1 || true
		docker rm deploy-api-1 >/dev/null 2>&1 || true
	else
		compose stop "api-$old" >/dev/null || true
	fi
}

slot_after() { if [ "$1" = blue ]; then echo green; else echo blue; fi; }
drop() { compose rm -sf "api-$1" >/dev/null 2>&1 || true; write_state "$1.tag" ""; }

preflight() {
	exec 9>"$LOCK"
	flock -n 9 || stop "다른 곳에서 배포 중이다"
	mkdir -p "$STATE"
	[ -f "$DEPLOY/.env" ] || stop "$DEPLOY/.env 가 없다"
	[ "$(df -Pk / | awk 'NR == 2 { print $4 }')" -gt $MIN_FREE_KB ] || stop "디스크가 3GB 도 남지 않았다 → docker system prune"
}

check_gap() {
	local changed=""
	for part in db caddy; do same_container "$part" || changed="$changed $part"; done
	[ -z "$changed" ] || [ "$GAP" = yes ] || stop "이번 배포는$changed 컨테이너를 다시 만들어 몇 초 끊긴다. 괜찮으면 --gap 을 붙인다"
	same_container db || compose up -d --no-deps db >/dev/null
}

deploy() {
	TARGET=$(git -C "$APP" rev-parse --verify "$1^{commit}")
	local tag=${TARGET:0:12} slot
	BUILD=$(mktemp -d); trap 'rm -rf "$BUILD"' EXIT
	git -C "$APP" archive "$TARGET" server data/generated data/config/balance.json project.godot | tar -x -C "$BUILD"
	COMPOSE_FILE=$BUILD/server/deploy/docker-compose.yml
	[ -f "$COMPOSE_FILE" ] || stop "$tag 에 서버 코드가 없다"
	check_gap
	say "배포 시작: $tag ($(git -C "$APP" log -1 --format=%s "$TARGET" | cut -c1-60))"
	docker build -q -f "$BUILD/server/Dockerfile" --build-arg "RELEASE=$tag" -t "5min-api:$tag" "$BUILD" >/dev/null || stop "이미지를 만들지 못했다. 손님은 그대로"
	"$DEPLOY/backup.sh" | tee -a "$LOG" || stop "백업을 뜨지 못했다. 아무것도 바꾸지 않았다"
	# 옛 서버가 도는 동안 DB 를 늘린다 (늘리기만 — server/test/live.test.ts 가 지킨다)
	slot=$(slot_after "$(read_state active)")
	write_state "$slot.tag" "$tag"
	if ! compose run --rm --no-deps -T "api-$slot" node src/migrate.ts 2>&1 | tee -a "$LOG"; then
		write_state "$slot.tag" ""
		tell "❌ 배포 멈춤: DB 를 바꾸지 못했다 ($tag). 손님은 옛 서버를 그대로 쓰고 있다"
		exit 1
	fi
	switch_to "$tag"
	echo "$TARGET" >> "$STATE/history"
	docker images 5min-api --format '{{.Tag}}' | tail -n +$((KEEP_IMAGES + 1)) | while read -r t; do
		[ "$t" = "$tag" ] || [ "$t" = "$(read_state previous)" ] || docker rmi "5min-api:$t" >/dev/null 2>&1 || true
	done
	tell "✅ 배포 끝: $tag — $(git -C "$APP" log -1 --format=%s "$TARGET" | cut -c1-80)"
}

rollback() {
	local active tag
	active=$(read_state active); [ -n "$active" ] || stop "되돌릴 배포가 없다"
	tag=$(read_state previous)
	[ -n "$tag" ] && docker image inspect "5min-api:$tag" >/dev/null 2>&1 || stop "바로 앞 배포의 이미지가 없다 → 그 커밋으로 deploy"
	TARGET=$(git -C "$APP" rev-parse --verify "$tag^{commit}")
	BUILD=$(mktemp -d); trap 'rm -rf "$BUILD"' EXIT
	COMPOSE_FILE=$BUILD/docker-compose.yml
	git -C "$APP" show "$TARGET:server/deploy/docker-compose.yml" > "$COMPOSE_FILE"
	check_gap
	say "되돌리기 시작: $(read_state "$active.tag") → $tag"
	switch_to "$tag"
	echo "$TARGET" >> "$STATE/history"
	tell "↩️ 되돌리기 끝: 지금 $tag"
}

main() {
	local what=${1:-} commit=""
	GAP=no; TARGET=""; COMPOSE_FILE=""; BUILD=""
	shift || true
	for arg in "$@"; do if [ "$arg" = --gap ]; then GAP=yes; else commit=$arg; fi; done
	preflight
	case "$what" in
		deploy)
			[ -n "$commit" ] || stop "커밋을 준다"
			deploy "$commit"
			[ -z "${BRANCH:-}" ] || write_state branch "$BRANCH" ;;
		rollback) rollback ;;
		*) stop "deploy <커밋> 또는 rollback" ;;
	esac
}
# 배포가 이 파일 자신을 바꾸므로 끝까지 읽어 둔 뒤에 돈다
main "$@"; exit $?
