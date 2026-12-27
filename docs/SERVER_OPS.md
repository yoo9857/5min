# 서버 운영 — 구성 · 안전장치 · 유지보수 · 장애 대응

> 무엇을 만드는지(API · 규칙 · DB 표)는 docs/SERVER.md. 이 문서는 **돌리는 법**.
> 명령은 전부 `bash tools/server.sh <명령>` (어느 컴퓨터에서든 같음). 서버 기본 설정은 `server/deploy/setup_host.sh` 에 코드로 있다 — 손으로 바꾼 설정은 여기에도 넣는다.

## 1. 지금 구성 (2026-12-16)

| 층 | 무엇 | 어디 |
|---|---|---|
| 서버 | Akamai Linode **2GB Shared** (1 CPU · 50GB · 디스크 암호화), Ubuntu 26.04, 이름 `5min` | **Osaka** `172.235.198.59` |
| 주소 | **`api.5defense.com`** (2026-12-16 부터, 그전 임시 `172-235-198-59.sslip.io` 는 더 안 씀). DNS 는 Linode Domains: A 레코드 `@` · `www` · `api` → `172.235.198.59` | `.env` DOMAIN |
| HTTPS | Caddy 2 — Let's Encrypt 인증서 자동 발급 · 갱신, 보안 헤더, API 주소는 `/v1/*` 밖은 404 | `server/deploy/caddy/Caddyfile` |
| 웹사이트 | **`5defense.com`** — `web/landing` 정적 파일을 같은 Caddy 가 내보냄 (`WEB_DOMAIN`, www → 맨 주소). 비우면 꺼짐 | `web/README.md` |
| API | Node 22 + TypeScript + Fastify 5. 자리가 둘(`api-blue` · `api-green`)이고 평소에는 하나만 돈다 → 배포가 끊기지 않는다 (docs/UPDATES.md) | `server/src`, `server/Dockerfile` |
| DB | PostgreSQL 17 (컨테이너, 밖으로 포트 안 엶), 마이그레이션은 배포 때 새 서버가 받기 전에 (늘리기만) | `server/migrations` |
| 묶음 | Docker Compose (`restart: unless-stopped`) | `server/deploy/docker-compose.yml` |
| 비밀 | `server/deploy/.env` (서버에만, 600) — DB 비밀번호 · 운영자 키는 서버에서 `openssl rand` 로 만들었다 | git 에 넣지 않음 |

```
플레이어 폰 ──HTTPS 443──▶ [Cloud Firewall] ──▶ Caddy ──▶ API :8787 ──▶ PostgreSQL :5432
우리 컴퓨터 ──SSH 22 (등록 IP + 키만)──▶ 서버                (둘 다 Docker 내부망에만)
```

## 2. 안전장치 (겹겹이)

**네트워크**
- Cloud Firewall `min-firewall`: 들어오는 것 기본 **Drop**, 허용은 22(우리 IP) · 80 · 443 만. 나가는 것 Accept.
- DB · API 포트는 서버 밖으로 열지 않는다 (Docker 내부망). 밖에서 닿는 것은 Caddy 뿐.
- Caddy: HSTS · nosniff · `Server` 헤더 숨김 · `/v1/*` 외 404 · http → https.

**접속**
- SSH 는 키로만 (`PasswordAuthentication no`, `MaxAuthTries 3`). root 비밀번호는 Linode 웹의 **LISH 콘솔** 비상용.
- 키는 컴퓨터마다 따로, 개인 키는 옮기지 않는다 (docs/SERVER.md "여러 컴퓨터에서 관리").

**API**
- 요청 수 제한: 토큰(또는 IP)마다 초당 8 · 순간 40 (`balance.json backend.rate`). 요청 크기 64KB.
  제한 통(`util.ts` `makeBuckets`)은 5만 개까지만 두고, 넘치면 다 찬 통과 오래 쉰 통부터 버린다 — 전부 비우면 주소를 바꿔 가며 두드려 남의 제한까지 풀 수 있다.
- 같은 사람의 동시 요청: 트랜잭션 + `SELECT … FOR UPDATE`, 결제 · 보상은 request_id 로 중복 지급 막기 (SERVER.md).
- DB 연결 시간 제한 (`server/src/db.ts`): 쿼리 10초 · 트랜잭션 중 멈춤 30초 · 연결 대기 5초. 하나가 막혀도 전체가 멈추지 않게.
  되돌리기(ROLLBACK)마저 실패한 연결은 풀에 돌려주지 않고 버린다 (`runTx`) — 다음 손님이 앞사람의 트랜잭션 안에서 돌지 않게.

**DB**
- 2GB 서버용 설정 (compose `command`): shared_buffers 256MB · effective_cache_size 768MB · work_mem 4MB · max_connections 40.
- 500ms 넘는 쿼리와 잠금 대기는 로그에 남는다 → `bash tools/server.sh logs db`.

**서버**
- 자동 보안 업데이트 (unattended-upgrades). 재부팅이 필요하면 `status` · 경고에 뜬다 → 사람이 `reboot`.
- swap 2GB (swappiness 10) — 빌드 · 순간 부하에 메모리가 모자라 죽지 않게.
- 로그 크기 제한: 컨테이너마다 10MB × 5, 시스템 로그 300MB, 우리 로그는 주마다 돌려 8주.

## 3. 백업 · 복원

| 겹 | 무엇 | 언제 | 보관 |
|---|---|---|---|
| 1 | `pg_dump` → `/var/backups/5min/game-*.sql.gz` | 매일 03:15 KST (18:15 UTC) + **배포 직전** | 14일 |
| 2 | Linode Backups (서버 디스크 통째) | Akamai 가 매일 · 매주 | Akamai 기준 (켜 두었는지 콘솔에서 확인) |
| 3 | Akamai Object Storage (다른 곳에 사본) | 1 과 같이 (rclone 원격 `akamai` 를 설정하면) | **미설정 — §7** |

- **복원 시험**: 매주 월요일 04:00 KST 에 가장 최근 백업을 임시 컨테이너에 되살려 표 · 줄 수를 센다 (진짜 DB 는 안 건드림). 손으로: `restore-test`. 결과는 `status` 의 "복원 시험".
- **진짜로 되돌리기** (DB 를 백업 시점으로 — 그 뒤 데이터는 사라진다, 꼭 필요할 때만):
  ```bash
  bash tools/server.sh ssh
  cd /opt/5min/server/deploy && ./backup.sh                       # 지금 상태도 먼저 남긴다
  API=deploy-api-$(cat /var/lib/5min-deploy/active)-1; docker stop $API
  docker compose exec -T db psql -U game -d postgres -c "DROP DATABASE game WITH (FORCE)" -c "CREATE DATABASE game OWNER game"
  gunzip -c /var/backups/5min/game-<시각>.sql.gz | docker compose exec -T db psql -v ON_ERROR_STOP=1 -U game -d game
  docker start $API && curl -fsS https://$(grep ^DOMAIN= .env | cut -d= -f2)/v1/health
  ```

## 4. 감시 · 경고

- `server/deploy/watch.sh` 가 5분마다: 헬스 체크 · 디스크 85% · 메모리 90% · 26시간 넘게 백업 없음 · 인증서 14일 미만 · 재부팅 필요.
- 배포의 시작 · 끝 · 되돌림은 `DEPLOY_WEBHOOK` (비우면 `ALERT_WEBHOOK`), 대시보드에서 올린 새 버전 소식은 `NEWS_WEBHOOK`, 점검 · 이벤트 공지는 `NOTICE_WEBHOOK` (비우면 NEWS) 으로도 가고, `NEWS_ROLES` 에 적은 역할만 부른다. 디스코드 채널과 웹훅은 `tools/discord_setup.py` 가 만든다 (docs/COMMUNITY.md).
- 문제가 있을 때만 `/var/log/5min-watch.log` 에 한 줄, `.env` 의 `ALERT_WEBHOOK` (디스코드 · 슬랙 웹훅)이 있으면 거기로도. 같은 경고는 1시간에 한 번.
- **서버가 통째로 죽으면 자기 자신은 알릴 수 없다** → 바깥 감시가 필요하다 (§7: 무료 업타임 감시 + Linode 알림 메일).
- 한눈에: `bash tools/server.sh status`.

## 5. 유지보수 달력

| 언제 | 무엇 | 명령 |
|---|---|---|
| 배포할 때 | push → 배포 (백업 · 검사 · 되돌리기가 자동, 브랜치를 안 주면 마지막에 배포한 브랜치) — docs/UPDATES.md | `deploy [브랜치]` · `rollback` |
| 매주 (자동) | 복원 시험 · 오래된 Docker 이미지 정리 | — |
| 매주 (사람, 5분) | `status` 를 한 번 본다: 경고 · 재부팅 필요 · 디스크 | `status` → 필요하면 `reboot` |
| 매달 | 등록된 키 · 방화벽 IP 정리 (안 쓰는 컴퓨터 빼기) · Linode 청구 확인 | `keys` |
| 분기 | 진짜 되돌리기 연습 (§3, 새 임시 서버에서) · PostgreSQL · Node 소수 버전 올리기 | — |
| 해마다 | Ubuntu LTS · PostgreSQL 큰 버전 올리기 계획 (17 → 18 은 `pg_dump` 로 옮긴다) | — |

배포는 끊기지 않는다 (docs/UPDATES.md §1). db · caddy 컨테이너 설정이 바뀐 배포(`--gap`)만 몇 초 끊기므로 사람이 적은 시간 (한국 새벽)에 한다.

## 6. 장애 대응

| 증상 | 먼저 볼 것 | 대응 |
|---|---|---|
| 헬스 체크 실패 | `status`, `logs api` | 컨테이너가 꺼졌으면 `ssh` → `docker start deploy-db-1 deploy-caddy-1 deploy-api-$(cat /var/lib/5min-deploy/active)-1`. 배포 직후라면 아래 "배포가 잘못됨" |
| 배포가 잘못됨 | `deploy-log`, `logs api` | 검사를 못 넘었거나 바로 나빠졌으면 이미 저절로 옛 서버로 돌아가 있다. 나중에 알았으면 `rollback` (몇 초, DB 는 늘리기만 해서 옛 코드도 돈다). 데이터가 망가진 경우에만 §3 되돌리기 |
| 느려짐 | `logs db` 의 느린 쿼리, `status` 메모리 · swap | 인덱스 추가 (마이그레이션), 그래도면 서버 키우기 (§8) |
| 디스크 가득 | `ssh` → `du -sh /var/lib/docker /var/backups/5min` | `docker system prune -af` (데이터 볼륨은 안 지움), 백업 보관 일수 줄이기 |
| SSH 가 안 됨 | 내 IP 가 바뀌었나 (`server.sh` 가 말해 준다) | `bash tools/server.sh allow` 로 무엇이 바뀌는지 보고 `allow --yes`. 열쇠(Firewalls 만 쓰는 Linode 토큰, `~/.5min/linode.token`)가 없으면 Linode 웹 → Firewalls → 22번 규칙에 새 IP. 키 문제면 LISH 콘솔 |
| 컴퓨터 분실 | — | 다른 컴퓨터에서 `keys` → 그 키 줄 삭제, 방화벽 IP 삭제. `.env` 비밀 교체 (DB 비밀번호 · ADMIN_KEY) |
| 서버가 통째로 사라짐 | — | 새 Linode (§1 같은 사양) → `setup_host.sh` → 저장소 받기 → `.env` (비밀번호 관리자의 사본) → Object Storage 의 최근 백업으로 §3 → DNS 를 새 IP 로 |

## 7. 아직 안 한 것 (정해야 할 것)

| 무엇 | 왜 | 필요한 것 |
|---|---|---|
| **계정 2단계 인증** | Akamai · GitHub · 도메인 등록 업체 · Apple 계정 중 하나만 털려도 서버 · 코드 · 주소를 잃는다 | 각 계정에서 2FA 켜기 (Akamai: Profile → Login & Access) |
| **root 비밀번호 교체** | 대화에 적힌 적이 있다. SSH 로는 못 쓰지만 LISH 콘솔에는 통한다 | Linode → 5min → Settings → Reset Root Password → 비밀번호 관리자 |
| **`.env` 사본** | DB 비밀번호 · ADMIN_KEY 는 서버에서 만들어 서버에만 있다 | 내 터미널에서 직접 `ssh 5min cat /opt/5min/server/deploy/.env` → 비밀번호 관리자 (대화 · 채팅에 붙이지 않기) |
| ~~**도메인 `5defense.com`**~~ ✅ 2026-12-16 | DNS A 레코드 3개 → `.env` DOMAIN · WEB_DOMAIN → 인증서 3개 받음 (서버 `.env.bak-20261216-*` 가 바꾸기 전 사본) | 남은 것: 등록 업체에서 자동 갱신 · 이전 잠금(transfer lock) · WHOIS 비공개 확인 |
| **게임이 서버를 쓰게** | 지금 `balance.json backend.mode` = local, url = 127.0.0.1 → 출시판은 서버를 안 쓴다 | 도메인 됨 (`https://api.5defense.com/v1/health` 응답 확인) → 출시 빌드에서 mode=http, url=https://api.5defense.com (개발은 local 유지 방법도 같이 정하기) |
| **개인정보 처리방침 · 지원 주소** | App Store 심사 필수. 서버가 기기 id · 국가 · 접속 IP(로그)를 다룬다 | `5defense.com` 에 정적 페이지 두 개 (Caddy 로 같은 서버에서 가능) + 지원 메일 |
| **저장소 비공개로** (사용자가 곧, 2026-12-23 결정) | 지금은 **공개** — 그림 · 세계관 · 서버 규칙까지 누구나 받는다. 비밀은 기록에 없음(확인함) | 바꾸기 **전에** 서버의 배포 키를 등록한다. 안 하면 `deploy` 가 새 커밋을 못 받는다 (돌던 서버는 그대로 돈다): 아래 "비공개 저장소" |
| ~~**다른 컴퓨터의 SSH**~~ ✅ 2026-12-15 | Windows PC(DESKTOP-GNION03)도 붙음: 자기 키 `~/.ssh/akamai_5min` + 방화벽 IP. (그 PC 의 `id_rsa` 는 서버에 없었다) | 새 컴퓨터는 위 "새 컴퓨터 붙이기". 브라우저 Weblish 콘솔에서는 `Ctrl+V` · `Shift+Insert` 가 안 먹을 수 있다 → 마우스 오른쪽 붙여넣기, 안 되면 이미 붙은 컴퓨터에서 등록 |
| **Linode Backups 켜짐 확인** | §3 겹 2 | Linode → 5min → Backups 탭 |
| **Object Storage 백업 (겹 3)** — 사용자가 직접 | 서버 · 계정 사고에도 데이터가 남게 | Akamai Object Storage 버킷 (월 수 달러) + 접근 키 → 서버에 rclone |
| **바깥 감시** | 서버가 죽으면 watch.sh 도 죽는다 | 무료 업타임 감시(예: UptimeRobot · Better Stack)에 헬스 주소 등록 + Linode 콘솔의 알림 메일 확인 |
| **경고 받을 곳** | 지금은 서버 로그에만 쌓인다 | `python tools/discord_setup.py apply` 가 만든 웹훅 주소 → `.env` ALERT_WEBHOOK · DEPLOY_WEBHOOK · NEWS_WEBHOOK · NOTICE_WEBHOOK · NEWS_ROLES (docs/COMMUNITY.md) |
| **개발 서버 분리** | 출시 뒤에는 시험을 진짜 서버에서 하지 않는다 | 같은 구성의 1GB 서버 + `ALLOW_TEST_PURCHASE=1` (출시 전까지는 지금 서버 하나로 충분) |

### 비공개 저장소

서버는 GitHub 에서 읽기만 한다. 이 서버 전용 읽기 키를 하나 만든다 (사람의 키를 옮기지 않는다):

```bash
bash tools/server.sh ssh
ssh-keygen -t ed25519 -N '' -C 5min-server -f ~/.ssh/github_5min && cat ~/.ssh/github_5min.pub   # 이 한 줄을 GitHub 저장소 → Settings → Deploy keys (쓰기 허용은 끈다)
printf 'Host github.com\n  IdentityFile ~/.ssh/github_5min\n  IdentitiesOnly yes\n' >> ~/.ssh/config
cd /opt/5min && git remote set-url origin git@github.com:<계정>/<저장소>.git && git fetch origin   # 받아지면 비공개로 바꾼다
```

비공개로 바꾸면 GitHub Actions 는 무료 시간(달마다) 안에서만 돈다. 이미 받아 간 사본 · 포크는 남는다.

## 8. 키우는 길 (필요해질 때만)

지금 규모에서 미리 넣으면 관리할 것만 는다. **신호가 보이면** 그때 한다.

| 신호 | 할 것 |
|---|---|
| CPU 가 늘 70% 넘음 · 응답이 느림 | Linode Resize → 4GB Shared → Dedicated. PostgreSQL 설정(§2)도 메모리에 맞춰 올린다 |
| DB 가 서버 자원을 다툼 | DB 를 Akamai **Managed PostgreSQL** 로 (자동 백업 · 장애 조치), API 서버만 남긴다 |
| API 를 2대 이상으로 | 앞에 NodeBalancer. 이때 **Redis** 가 필요해진다: 요청 수 제한 · 세션을 여러 API 가 나눠 써야 하므로 (지금은 한 프로세스 메모리로 충분) |
| 랭킹 조회가 DB 부하의 대부분 | Redis 정렬 집합(ZSET) 캐시. 진짜 값은 계속 PostgreSQL |
| 실시간 협동 (Phase 2) | 실시간 서버(Nakama 등)를 따로 — SERVER.md |

## 운영 대시보드

**https://api.5defense.com/admin** — 열쇠는 서버 `.env` 의 `ADMIN_KEY` (탭을 닫으면 잊는다). 코드: `server/src/admin.ts` · `server/admin/index.html`.

- 오늘 접속 · 신규 · 기간 매출(앞 기간 대비) · 결제자 · 결제 비율 · 결제자 평균(ARPPU) · 1인당 평균(ARPU)
- 날짜별 접속 · 신규(선) · 매출(막대), 상품별 매출, 나라별 표(누르면 그 나라만), 다시 온 비율(다음 날 · 7일 · 30일), 최근 결제 20건
- 돈 = 현금 결제(`pay = krw`)만, 스토어 수수료 빼기 전. 테스트 결제는 [테스트 결제 포함] 을 켤 때만. 지운 계정의 결제(`purchase_archive`)는 나라를 모르므로 "모든 나라" 에만 들어간다
- 접속 = `player_days`(010): 하루 한 번 플레이어 · 날짜만 (개인정보 처리방침 "접속한 날짜")
- 나라 = 가입할 때 기기 설정의 국가 (`players.country`)
- 화면 확인용 가짜 데이터: `cd server && node scripts/dashboard_demo.ts` → http://127.0.0.1:8790/admin (열쇠 `demo`)
