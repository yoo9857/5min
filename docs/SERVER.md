# 게임 서버 — 클라이언트 · 서버 나누기

> 결정 (2026-12-14): Akamai(Linode) **오사카** 서버 한 대 (처음엔 도쿄로 정했다가 2026-12-15 오사카로)에 직접 만든 API(Node · TypeScript) + PostgreSQL. 한국 · 일본 · 미국을 한 DB 로.
> 실시간 협동(Phase 2)을 하게 되면 그때 실시간 서버를 더한다 (Nakama 등).

## 1. 한 줄

**돈 · 보유 · 진행은 서버가 정하고, 게임은 보여 준다.** 게임 안의 모든 변경은 `Backend` 한 곳을 지나고, 그 뒤가 폰(local)인지 서버(http)인지는 설정 하나로 바뀐다.

```
화면 (상점 · 뽑기 · 강화 · 별 상자 · 전투 결과 · 랭킹)
   │  Backend.pull / buy / enhance / claim_chest / report_battle / ranking   (lint server-boundary 가 지킨다)
   ▼
Backend (autoload, game/net/backend.gd) ── balance backend.mode
   ├─ LocalBackend  (game/net/local_backend.gd)  폰 안에서 — 개발 · 테스트 · 오프라인
   └─ HttpBackend   (game/net/http_backend.gd)   서버에 요청 → 응답의 state 를 Profile 에 받아 적음
                         │  HTTPS JSON (Bearer 토큰, request_id)
                         ▼
                Caddy (HTTPS) → API (server/src, Fastify) → PostgreSQL
```

## 2. 무엇이 어디서

| 게임 (Godot) | 서버 |
|---|---|
| 전투 전부 · 화면 · 연출 · 소리 · 설정 · 언어 | 계정 (게스트 = 기기 id, 나중에 구글 · 애플 연결) |
| 표 데이터 읽기 (확률표 · 상품을 **보여 주려고**) | 지갑 (코인 · 보석) — 서버 값이 진짜 |
| 고른 스테이지 · 장착 · 설정 (기기에만) | 뽑기 결과 (서버 난수 · 천장 · 하루 무료 · 뽑기권) |
| 결과 화면 미리 계산 (`Profile.stage_outcome`) | 상점 지급 · 영수증 확인 · 중복 지급 막기 |
| | 강화 (코인 · 중복 · +11 부터 용의 발톱), 신의 축복 (용의 비늘 · 코인, `/v1/aura`: 몸 오로라 `character`/용사 · 타격 축복 `strike`/`all`) |
| | 전투 결과 검사 → 별 · 첫 클리어 보상 (+ 축하 선물 우편, balance `story.clear_gifts`) · 번 코인 · 기록 |
| | 별 상자 · 랭킹 · 닉네임 |

**같은 규칙, 같은 표**: 서버는 게임과 같은 `data/generated/*.json` 과 `data/config/balance.json` 을 읽는다 (`server/src/gamedata.ts`). 확률 · 가격 · 보상을 고치는 곳은 여전히 `data/source/*.csv` 하나.
규칙 코드는 두 벌이다: `game/progression/gacha.gd` · `enhance.gd` ↔ `server/src/rules/gacha.ts` · `enhance.ts`. **한쪽을 고치면 다른 쪽도** 고치고 양쪽 테스트를 돌린다 (`server/test` 는 실제 게임 데이터로 값을 맞춰 본다).

## 3. 게임 쪽

- **전환**: `balance.json` `backend.mode` = `local` | `http`, `backend.url` = 서버 주소. 테스트 · 도구는 `Backend.use_mode("http", url, session_path)`.
- **기다림**: 요청은 콜백(`done(result)`)으로 끝난다. 화면은 기다리는 동안 단추를 잠그고(뽑기 · 구매 · 강화 · 상자), `busy_hint_sec` 넘게 걸리면 로비에 "연결 중" 한 줄. local 은 바로 끝나지만 `backend.local_delay_sec` 로 일부러 늦춰 볼 수 있다.
- **result** = `{ ok, error, ... }`. 화면이 아는 오류: `short`(모자람) · `sold_out` · `store_soon` · `offline` · 강화의 `coins` · `dupes` · `max` · `locked`. 그 밖은 `NetText.error()` 가 한 줄로.
- **로그인 · 맞추기**: 로비가 열릴 때 `Backend.sync()` (게스트 로그인 + 서버 상태 받기), 앱이 다시 앞으로 오면 `resync_sec` 에 한 번까지 다시. 기기 id · 토큰은 `user://backend_session.json`. 토큰이 만료(401)면 한 번 다시 로그인.
- **전투 결과**: 보내기 **전에** 결과(request_id 포함)를 세션 파일에 적고, 서버가 답하면 지운다. 끊기거나 결과 화면에서 앱이 꺼져도 다음 `sync` 때 같은 request_id 로 다시 보낸다 — 번 코인을 잃지 않고, 두 번 들어가지도 않는다.
- **전투 시작을 못 알림**: 서버가 봐주는 시간(`time_ratio` · `time_slack_sec` 에서 셈한 약 20초) 동안 되풀이해 알리고, 그래도 안 되면 그 자리에서 "이번 판은 기록과 보상이 남지 않아요" 를 보인다 (`Events.battle_unrecorded`).
- **끊긴 뒤 똑같이 다시 누름**: 뽑기 · 강화 · 구매 · 쿠폰 모두 결과를 모르고 끝난 요청의 request_id 를 기억해 같은 id 로 보낸다 (`_unsure`) — 값이 두 번 나가지 않는다.
- **시계**: 상태의 `now` 로 기기 시계의 어긋남을 바로잡아(`ServerClock`) 「오늘」 · 우편 기한 · 이번 주를 정한다.
- **장착**: 서버에 있는 장착을 세션 파일에도 적어, 바꾸자마자 앱을 꺼도 다음에 켤 때 옛 장착으로 되돌아가지 않는다.
- **서버 모드에서 바뀌는 설정 창**: '이야기 진행 초기화'는 숨기고(폰만 지워도 서버가 다시 덮는다) '계정 삭제'를 보인다. 닉네임 칸은 두 모드 모두.
- **다시 보내기**: 끊김 · 5xx 면 `retry_sec` 뒤 `retries` 번 더, **같은 request_id** 로 (서버가 두 번 실행하지 않는다). 끝내 안 되면 `offline`.
- **서버 상태 받기**: 응답의 `state` → `Profile.apply_server_state()` (JSON 숫자 → 정수, 서버의 "오늘" → `Gacha.server_day`).
- **경계 지키기**: lint `server-boundary` — `Gacha.pull` · `Enhance.run` · `Profile.spend/gain/grant_purchase/record_*/claim_chest/...` 는 `LocalBackend` · `Profile` · 규칙 파일만 부른다.

## 4. API (`/v1`, JSON)

바꾸는 요청(★)은 모두 `request_id`(8~64자 영문 · 숫자 · `-_`)를 받고, 응답에 새 `state` 를 담는다. 같은 request_id 를 다시 보내면 처음 결과 + 지금의 `state` + `"replayed": true` (`requests` 에는 상태를 빼고 결과만 적는다 — 요청마다 몇 KB 라 디스크를 채웠다).

| 요청 | 보내는 것 | 받는 것 |
|---|---|---|
| `GET /health` | — | `{ ok, day, release }` |
| `GET /ready` | — | `{ ready, able, release, data }` — 배포가 본다: 지금 손님을 받는 서버만 200 |
| `GET /live` | — | `{ now, latest, maintenance, notices, data: { hash, … } }` — 로비가 5분마다 (docs/UPDATES.md) |
| `GET /live/data/:hash` | — | 지금 쓰는 표 묶음 (데이터 패치) |
| `GET /admin/live` · `POST /admin/notices` · `POST /admin/notices/update` | (x-admin-key) | 공지 목록 · 올리기 · 내리기, 들어온 앱 버전, 서버 커밋 · 표 지문 |
| `POST /auth/device` | `{ device_id, country? }` | `{ token, player_id, created, state }` |
| `GET /state` | — | `{ state }` |
| ★ `POST /gacha/pull` | `{ pool, count, expect? }` (1 또는 ten_count. expect = 화면에 보인 값 `free` · `ticket` · `pay`, 더 비싸게 치러야 하면 409 `changed`) | `{ items: [{ item, rarity, pickup, new, count }], free, ticket }` |
| ★ `POST /shop/buy` | `{ item_id, store, receipt? }` (store = test · google · apple) | `{ item_id }` |
| ★ `POST /shop/restore` | `{ receipts: [Apple 증명서] }` | `{ restored: [상품], unclaimed: [돈만 내고 못 받은 상품 → /shop/buy 로] }` 한 번만 사는 것의 혜택 · 물건만, 재화는 다시 주지 않는다 |
| `POST /shop/apple/notify` | `{ signedPayload }` (Apple 이 보냄) | `{ ok }` — 환불하면 평생 혜택을 거둔다 |
| ★ `POST /enhance` | `{ pool, item }` | `{ level }` |
| `POST /battle/start` | `{ stage_id, mode? }` (mode = `endless` 면 무한 모드: 1-10 을 깨야, `locked`) | `{ battle_id }` |
| ★ `POST /battle/report` | `{ battle_id, victory, survived_sec, kills, gold_earned, circle_ratio }` | `{ stars, first_clear, reward, next, ad_offer? }` — `ad_offer = { id, base, mult }` 광고 보상 제안 (docs/ADS.md, 없으면 빠짐) |
| ★ `POST /battle/ad_bonus` | `{ battle_id }` | `{ bonus, mult }` — 광고를 끝까지 본 뒤 그 판에 한 번 base × (mult − 1) 코인 (`claimed` · `limit` · `not_reported` · `not_found`). 하루 수 = `ad_reward.daily_limit` (서버 날짜) |
| ★ `POST /story/chest` | `{ chapter_id, index }` | `{ coins }` |
| ★ `POST /daily/claim` | `{ mission_id }` | `{ coins, gems, tickets }` — 오늘 진행이 goal 이상 (`not_done` · `already`). 진행은 서버가 행동을 받아들일 때 센다 (뽑기 · 강화 · 전투 결과 · 출석) |
| ★ `POST /daily/chest` | `{ index }` | `{ coins, gems, tickets }` — 오늘 받은 미션 점수 합 ≥ `missions.chests[index].points` (`locked` · `already`) |
| ★ `POST /event/claim` | `{ event_id, mission_id }` | `{ coins, gems, tickets }` — 미션 이벤트, 기간 동안 누적된 진행이 goal 이상이면 이벤트마다 한 번 (`closed` · `not_done` · `already`) |
| ★ `POST /event/login` | `{ event_id }` | `{ day, coins, gems, tickets }` — 출석 이벤트, 기간 안에 하루 한 번씩 표 끝까지 (`closed` · `already`) |
| ★ `POST /attendance/claim` | — | `{ day, coins, gems, tickets }` — 서버 날짜로 하루 한 번(`already`), 받은 날 수로 `attendance.csv` 를 차례로 (빠진 날은 처음으로 돌리지 않음, 다 돌면 1일) |
| `GET /mail` | — | `{ mails: [{ id, kind, title, body, coins, gems, claws, scales, tickets, items, created_at, expires_at, claimed }] }` — 열 때 모두에게 보낸 우편의 내 몫을 만든다 |
| ★ `POST /mail/claim` | `{ mail_id }` | `{ coins, gems, claws, scales, tickets, items }` (`already` · `expired` · `not_found`) |
| ★ `POST /mail/claim_all` | — | `{ count, coins, gems, claws, scales, tickets, items }` |
| `GET /invite` | — | `{ code, friends, list: [{ nickname, joined, cleared }], redeemed, paid, can_redeem, redeem_until, max_friends, invitee, inviter, milestones: [{ friends, …보상, sent }] }` — `friends` = 첫 스테이지를 깬 친구 수, `list` = 코드를 등록한 모두 |
| ★ `POST /invite/redeem` | `{ code }` | `{ inviter, paid }` — 두 사람의 보상 · 초대한 사람의 누적 단계 우편은 초대받은 사람이 **첫 스테이지를 깬 때** (`src/invites.ts`, 이미 깼으면 바로 = `paid`) (`not_found` · `self` · `already` · `expired` · `device_used`) |
| ★ `POST /coupon/redeem` | `{ code }` | `{ code, reward: { coins, gems, claws, scales, tickets, items }, mail_id }` — 보상은 우편 한 통 (아래 "쿠폰"). `format` · `not_found` · `already` · `closed` · `not_started` · `expired` · `sold_out` · `too_many_tries` |
| `POST /admin/coupons` | (x-admin-key) `{ code?, count?, prefix?, coins, gems, claws, scales, tickets, items, starts_at, ends_at, max_uses?, note? }` | `{ coupons: [...] }` — code 를 주면 그 코드 하나, 비우면 `count` 개를 무작위로 (`PREFIX-XXXX-XXXX-XXXX`). 같은 코드 `exists` |
| `GET /admin/coupons` | (x-admin-key) | `{ coupons: [{ code, …보상, starts_at, ends_at, max_uses, uses, accounts, active, status, note }] }` — status = `live` · `scheduled` · `ended` · `sold_out` · `off` |
| `POST /admin/coupons/update` | (x-admin-key) `{ code, active?, starts_at?, ends_at?, max_uses?, note? }` | `{ coupon }` — 끄기 · 켜기 · 기간 · 수량 · 메모 (보상은 바꾸지 않는다) |
| `POST /admin/mail` | 헤더 `x-admin-key`, `{ to: 플레이어 id · 초대 코드 · "all", title: { ko, en, ja, zh }, body, coins, gems, claws, scales, tickets, items, expire_days }` | `{ mail_id }` 또는 `{ broadcast_id }` — 운영자 우편 (`ADMIN_KEY` 가 없으면 꺼짐) |
| `PUT /consent` | `{ terms_version }` | `{ terms }` — 약관 동의 기록 (`consents`: 버전마다 처음 받은 시각). 상태의 `terms` 가 이 기기에서 동의한 버전보다 옛것이면 게임이 한 번 보낸다. 서버의 `legal.terms_version` 보다 새 버전은 400 |
| `PUT /profile` | `{ nickname?, loadout? }` | `{ state }` — 닉네임 금칙어(`balance.json nickname`)는 400 `nickname_banned` |
| `GET /ranking?board=boss\|endless\|stars&period=week\|all&limit=` | — | `{ board, total, ends_in, top: [{ rank, nickname, score, tiebreak, class_id, me }], me: { …, hidden? } \| null, around, last_week }` — last_week = 이번 주 판에서 지난주 정산의 내 자리 { rank, total, tier, mailed } \| null, 보스 score = 경과 ms, 이번 주 = 서버 날짜 월요일 0시부터, 내가 limit 밖이면 around = 앞뒤 2명씩 (docs/RANKING.md). 옛 `board=endless_best` 도 받음 |
| `GET /admin/ranking?board=&period=` | (x-admin-key) | `{ board, previous_best, rows: [{ …줄, player_id, hidden, suspicious, updated_at }] }` — 위 100명 (숨긴 사람 포함), suspicious = 지난주 1위보다 크게 앞섬 |
| `POST /admin/ranking/hide` | (x-admin-key) `{ player_id, hidden }` | `{ player_id, hidden }` — 모든 순위에서 빼기 · 되돌리기 (기록은 남는다) |
| `POST /admin/ranking/settle` | (x-admin-key) | `{ settled: [{ board, kind, week, total, rewarded }], recent: [...] }` — 밀린 주간 랭킹 보상 정산을 지금 (보통은 월요일 0시 뒤 첫 요청이 한다, 판마다 한 번 · docs/RANKING.md 6장) |
| `DELETE /account` | `{ confirm: "DELETE" }` | `{ deleted }` — 플레이어와 지갑 · 보유 · 기록 · 장부 · 구매 기록 · 로그인 연결 · 인계 코드를 모두 지운다 (스토어 정책) |
| `GET /account` | — | `{ account: { player_id, guest, providers, transfer_code, available, merge_ready_at } }` — 계정 잇기 (아래 "계정") |
| `POST /account/nonce` | — | `{ nonce }` — 로그인 요청에 붙이는 일회용 값 (`account.nonce_minutes` 동안 한 번) |
| `POST /account/link` | `{ provider: apple · google · test, token, device_id }` | `{ result: linked \| switched \| conflict, account, ... }` (`provider_taken` · `bad_login` · `login_expired` · `login_unavailable`) |
| `POST /account/resolve` | `{ ticket, choice: merge \| switch }` | `{ result: merged \| switched, token, player_id, state, merged, account }` (`ticket_expired` · `merge_locked` · `must_merge` · `not_guest`) |
| `POST /account/unlink` | `{ provider, force? }` | `{ account }` (`not_found` · `last_login`) |
| `POST /account/transfer_code` | — | `{ code: "XXXX-XXXX-XXXX-XXXX", account }` — 원문은 이때 한 번만 (서버는 sha256 만) |
| `POST /account/transfer` | `{ code, device_id }` | link 와 같은 결과 (`not_found` · `self` · `too_many_tries`) |
| `POST /account/google/start` | `{ return_to }` | `{ url, state }` — 웹 로그인: 게임이 url 을 창 · 브라우저로 연다 (서버가 nonce · PKCE 를 만든다). return_to = 로그인을 마친 브라우저가 돌아갈 이 기기의 게임 (`fivemin://login` · `http://127.0.0.1:<포트>/login` 만). 설정이 없거나 return_to 가 없는 옛 앱이면 501 `login_unavailable` |
| `GET /account/google/callback` | `?state&code` (Google 이 브라우저를 돌려보냄) | return_to?claim=… 으로 보낸다 — 서버가 코드를 ID 토큰으로 바꿔 `web_logins`(009 · 027) 에 잠깐 둔다. claim = 그 브라우저에만 건네는 한 번짜리 값 |
| `POST /account/google/poll` | `{ state, claim? }` | `{ status: pending \| done \| failed \| expired, token?, error? }` — claim 이 맞아야 done (없으면 pending) → 로그인 주소를 남에게 보내 그 사람의 계정을 가져가지 못한다. token 은 게임이 `/account/link` 에 보낸다 |
| `GET /admin/stats?days&test&country` | (x-admin-key) | 운영 대시보드 숫자 — `/admin` 화면 (docs/SERVER_OPS.md "운영 대시보드") |
| `POST /account/apple/notify` | `{ payload }` (Apple 이 보냄) | `{ ok }` — 동의 철회 · Apple 계정 삭제면 연결을 끊는다 |

**state** (게임 `Profile.data` 와 같은 키): `wallet{coins,gems,claws,scales}` · `gacha{owned,pity,free,tickets}` · `enhance{levels,spent,aura}` · `story{stars,chests}` · `shop{bought,perks}` · `attendance{count,last_day}` · `daily{day,progress,claimed,chests}` · `events{<id>:{progress,claimed,login}}` · `mail_unclaimed` · `stats` · `nickname` · `loadout` · `day`.

### 오류 코드 (`{ "error": code }`)

| HTTP | code | 뜻 |
|---|---|---|
| 400 | `bad_request` | 모양이 틀린 요청 |
| 401 | `unauthorized` | 토큰 없음 · 만료 |
| 401 | `bad_login` · `login_expired` | 로그인 토큰이 틀렸거나(서명 · 발급자 · 받는 쪽 · nonce) 오래됨 |
| 403 | `test_purchase_off` · `test_login_off` | 테스트 결제 · 가짜 로그인을 끈 서버 |
| 404 | `not_found` | 모르는 상품 · 전투 · 인계 코드 · 연결 안 된 로그인 |
| 400 | `format` | 쿠폰 코드 모양이 틀림 (영문 · 숫자 · 하이픈, 하이픈 빼고 `coupon.min_length` 글자 이상 · `coupon.max_length` 글자 이하) |
| 409 | `short` · `sold_out` · `locked` · `max` · `dupes` · `already` · `not_done` · `closed` · `expired` · `not_started` · `self` · `device_used` · `receipt_used` · `already_reported` · `request_reused` · `claimed` · `limit` · `not_reported` | 규칙상 안 됨 (아무것도 안 바뀜) |
| 409 | `data_outdated` | 화면의 확률 · 가격이 서버와 다름 (`X-Data`) → 아무것도 쓰지 않았다. 게임이 새 표를 받는다 |
| 409 | `exists` | 운영자: 같은 쿠폰 코드가 이미 있음 |
| 409 | `provider_taken` · `ticket_expired` · `merge_locked` · `must_merge` · `not_guest` · `last_login` · `busy` | 계정 잇기 규칙상 안 됨 (아무것도 안 바뀜, 대기표는 남아 다른 것을 고를 수 있다) |
| 422 | `implausible` | 전투 보고가 말이 안 됨 |
| 429 | `rate_limited` · `too_many_tries` | IP 하나가 너무 몰아침 · 인계 코드 · 쿠폰 코드를 너무 많이 틀림 |
| 501 | `store_unavailable` · `login_unavailable` | 스토어 결제 확인 · 그 로그인(aud 설정)을 아직 안 붙임 — 게임은 다시 보내지 않는다 |
| 503 | `login_unavailable` | Apple · Google 공개 키를 받지 못함 (잠깐 뒤 다시) |
| 500 | `server` | 서버 문제 (게임은 같은 request_id 로 다시) |
| 426 | `update_required` | 앱이 최소 버전보다 옛것 (「문」) |
| 503 | `maintenance` + `until` | 점검 중 (「문」). 본문이 없는 503 은 배포 중 Caddy 가 주는 것이라 여느 끊김 |

### 문 (점검 · 최소 버전)

- 게임은 모든 요청에 `X-App: android/1.2.0` 을 붙인다. 서버는 요청을 받자마자 점검 · 최소 버전을 보고 막는다 (`src/gate.ts`). 늘 열려 있는 길: `/v1/health` · `/v1/ready` · `/v1/live` · `/admin` · `/v1/admin/*` · Google 콜백 · Apple 알림.
- **바꾸기**: 운영 대시보드 `/admin` 「문」, 또는 `POST /v1/admin/gate` `{ maintenance?, from?, until?, min_android?, min_ios?, latest_android?, latest_ios? }` (준 것만 바뀐다). 배포 없이 바로 듣고, 값은 DB(`gate`, 018)에 남아 서버를 다시 띄워도 그대로다.
- `from` 은 점검 예약이다: 그때 저절로 닫히고, 여는 것은 늘 사람이 한다. `latest_*` 는 막지 않고 새 버전을 권하기만 한다.
- `until` 은 안내에 보일 예상 시각이다. 지나도 저절로 열리지 않는다.
- 최소 버전은 **새 버전이 스토어에서 실제로 받아지는 것을 확인한 뒤에** 올린다. 심사가 늦는 쪽이 있으므로 Android · iOS 를 따로 둔다. 머리글이 없는 앱(이 기능 전의 빌드)은 하나라도 정하면 막힌다. PC 는 막지 않는다.
- 게임: 막힌 요청은 끊김(`offline`)으로 끝나 밀린 전투 결과가 남고, 로비에 `GateSheet` 가 뜬다 (점검은 1분마다 스스로 다시 묻는다). 싸우던 판은 끊지 않는다.

### 쿠폰

- **어디에**: 쿠폰과 보상은 서버 DB(`coupons` · `coupon_redemptions`, 012)에만 있다. 게임 파일에는 코드가 없고, local 모드는 등록하지 않는다 (`offline` → "서버에 연결하면…").
- **사전예약 `5MIN-HEROES`** (웹사이트에 공개한 코드): 마이그레이션 013 이 배포 때 만든다 — **보석 300 + 용사 소환권 1장** (사용자 결정 2026-12-20), 배포 때부터 **2027-12-31 23:59 (KST)** 까지, 수량 제한 없음. 운영자가 먼저 같은 코드를 만들어 두었으면 그대로 둔다.
- **만들기**: 운영 대시보드 `/admin` 의 「쿠폰」 칸 (만들기 · 목록 · 끄기/켜기) 또는 `POST /v1/admin/coupons`. 예:
  `curl -X POST https://api.5defense.com/v1/admin/coupons -H "x-admin-key: $ADMIN_KEY" -H "content-type: application/json" -d '{"code":"NEWYEAR-2027","gems":100,"tickets":"weapon:1","starts_at":"2027-01-01T00:00:00+09:00","ends_at":"2027-01-08T00:00:00+09:00","note":"새해"}'`
  기간 · 수량 · 메모 · 켜기/끄기만 바꾸기: `POST /v1/admin/coupons/update` (예: `-d '{"code":"5MIN-HEROES","ends_at":"2027-06-30T23:59:59+09:00"}'`).
  보상은 만든 뒤 바꾸지 않는다 (먼저 받은 사람과 달라지지 않게) — 틀렸으면 끄고 새 코드로. 보상 칸은 우편과 같다: 코인 · 보석 · 뽑기권 `pool:장수` · 물건 `pool:id`, 하나는 있어야 한다.
- **코드 모양**: 사람이 옮겨 적으니 너그럽게 받는다 — 전각 → 반각 · 여러 줄표(– — − ー) → `-` · 띄어쓰기와 보이지 않는 글자 빼기 · 대문자. **하이픈은 비교에서 뺀다** (`5MIN-HEROES` = `5minheroes`). 같은 규칙이 게임 `coupon_panel.gd normalize()` 와 서버 `coupon.ts normalizeCoupon()` 에 있다 (테스트가 같은 예를 쓴다).
- **등록 규칙** (이 순서로, 걸리면 아무것도 안 바뀜): 모양 `format` → 없음 `not_found` → 이 계정이 이미 `already` → 운영자가 끔 `closed` → 시작 전 `not_started` → 끝남 `expired` → 수량 끝 `sold_out`. 쿠폰 줄을 잠그고(FOR UPDATE) 세므로 마지막 몇 장을 동시에 받아도 `max_uses` 를 넘지 않는다.
- **다시 보내기**: `mutate` 틀이라 같은 request_id 는 처음 응답 그대로. 게임은 끊겨 결과를 모르면 그 코드의 request_id 를 기억했다가 다시 누를 때 같은 id 로 보낸다 → 응답을 잃어도 "이미 사용" 대신 성공을 다시 받는다 (`http_backend.gd redeem_coupon`).
- **코드 맞히기**: 없는 코드 · 모양 틀림만 계정마다 센다 — `coupon.fail_burst` 번 뒤부터 `coupon.fail_refill_sec` 초에 한 번 (`too_many_tries`). 맞는 코드 · 이미 쓴 코드는 세지 않는다. 무작위 코드는 12글자(60비트, 헷갈리는 0 O 1 I 없음).
- **계정 합치기 · 삭제**: 합치면 등록 기록이 본 계정으로 오고, 두 계정이 같은 쿠폰을 썼으면 게스트 쪽 안 받은 쿠폰 우편은 옮기지 않는다. 계정을 지워도 `uses` 는 줄지 않는다 (선착순 자리가 다시 생기지 않게).
- **기록**: 등록 · 실패마다 서버 기록에 `{ coupon, result }` 한 줄 (플레이어 id 는 남기지 않는다 — 누가 썼는지는 `coupon_redemptions`).
- **스토어 정책**: 무료 (결제 · 광고 시청 조건 없음) · 정해진 보상 (무작위 상자 아님 — 뽑기권은 주지만 쿠폰 자체는 확률이 아니다) → Google Play 결제 · 도박 정책에 걸리지 않는다. **iOS**: App Store 심사 지침 3.1.1 은 앱 자체 코드로 콘텐츠를 여는 것을 막는다 → iOS 빌드는 `coupon.ios_in_game = false` 이면 쿠폰 탭을 숨긴다 (사용자 결정 전까지 false).

### 계정 (계정 잇기 · 합치기)

게스트 = 기기 id 뿐인 계정 (`POST /auth/device`). 앱을 지우거나 폰을 바꾸면 기기 id 가 사라지므로, 계정 창(설정 → 계정 · 데이터 → [연결 · 인계 관리], 처음 동의 창 → [이전 계정 불러오기])에서 이어 갈 수단을 붙인다.
**본 계정** = Apple · Google 로그인이 연결됐거나 인계 코드가 있는 계정. 같은 로그인(provider, subject)은 한 계정에만, 한 계정에 같은 provider 는 하나만.

| 수단 | 어떻게 | 기기 |
|---|---|---|
| Apple · Google | Apple = 서버 nonce → 기기의 로그인 창(`SignIn`) → ID 토큰. Google = 웹 로그인 (`/account/google/start` → 브라우저 → 서버 callback → 게임이 poll). 어느 쪽이든 서버가 공개 키로 확인하고 이메일 · 이름은 저장하지 않는다 | 여러 대 (같은 Apple ID 의 아이폰 · 아이패드) |
| 인계 코드 | 서버가 만든 16자 (`XXXX-XXXX-XXXX-XXXX`, 0 O 1 I 없음). 한 번 쓰면 없어지고 다시 만들면 예전 것은 무효 | **옮기기**: 쓰면 그 계정의 다른 기기는 로그아웃 → 옛 기기는 다시 켜면 새 게스트 (`Backend.account_lost` → 로비 안내) |
| test | 개발 서버만 (`ALLOW_TEST_LOGIN=1`), 토큰 `test.<계정>.<nonce>`. 게임은 디버그 실행에서만 보인다 | — |

이미 다른 계정에 붙은 로그인 · 코드를 쓰면 (`result`):

| 이 기기 | 결과 |
|---|---|
| 빈 게스트 (판 0 · 보유 0 · 구매 0 = 새로 깐 앱) | `switched` — 묻지 않고 그 계정으로, 빈 게스트는 지운다 |
| 진행이 있는 게스트 | `conflict` → [합치기] (`account.merge_cooldown_days` 에 한 번) · [불러오기만] (게스트 진행을 버림, 두 번 눌러야) |
| 현금 결제가 있는 게스트 | `conflict` + `must_merge` — 버릴 수 없다. 30일 제한도 받지 않는다 (**돈 낸 것은 사라지지 않는다**) |
| 본 계정인데 비었다 (Apple 만 눌러 둔 새 폰) | `switched` — 묻지 않고 그 계정으로, 이 계정의 로그인도 함께 옮긴다. 비었다 = 판 · 보유 · 구매 · 재화 · 쿠폰 · 안 받은 개인 우편이 하나도 없음 (`isBlank`) |
| 상대 계정이 비었다 | `linked` — 묻지 않고 그 로그인을 이 계정으로 가져온다 |
| 본 계정 (Apple 계정 + Google 계정, 둘 다 진행이 있음) | `conflict` (`guest: false`) → [합치기] (로그인 둘 다 남는다, 두 계정 모두 30일 제한) · [이 계정으로 바꾸기] (지금 계정은 그대로 남는다) |
| 본 계정인데 같은 종류의 로그인이 겹친다 (Google 이 둘) · 인계 코드로 왔다 | `conflict` → [이 계정으로 바꾸기] 만 |

같은 토큰을 다시 보내도 (답을 못 받은 재시도) 이미 이 계정의 로그인이면 `linked` 다.

`conflict` 는 대기표(`account.ticket_minutes`)를 준다. 고르는 사이 로그인 토큰이 만료돼도 다시 로그인하지 않고, 그 로그인 · 코드가 아직 같은 계정을 가리켜야 받는다 (`ticket_expired`).

**합치기 규칙** (`server/src/merge.ts`, 게스트 → 본 계정, 게스트는 지운다):

| 표 | 규칙 |
|---|---|
| 지갑 · 뽑기권 · 통계 · 무한 모드 판 수 · 보유 수 | 더함 (장부도 본 계정으로 옮기고 `merge` 표시 한 줄) |
| 강화 · 오로라 단계 · 뽑기 천장 · 이야기 별 · 최고 기록 · 랭킹 점수 | 높은 쪽 (강화는 낮은 쪽에 쓴 중복 · 용의 발톱 · 비늘을 돌려받는다 · 별 랭킹은 합친 별로 다시) |
| 별 상자 · 상점 혜택 · 구매 기록 · 초대 관계 · 기기 · 로그인 | 합침 (구매 기록의 5년 보관도 이어진다) |
| 안 받은 우편 | 옮김 — 환영 선물 · 본 계정이 이미 가진 전체 우편 · 두 계정이 모두 받은 같은 첫 클리어 선물은 빼고 |
| 약관 동의 기록 | 버전마다 먼저 동의한 시각 |
| 출석 · 일일 미션 · 이벤트 · 하루 무료 뽑기 · 닉네임 · 장착 · 초대 코드 | 본 계정 것 (닉네임 · 장착이 비어 있으면 게스트 것) |

합친 기록은 `account_merges` (요약 포함). 계정 삭제 · 연결 해제(`last_login` 이면 `force` 로 게스트가 된다) · Apple 알림(`consent-revoked` · `account-delete`)이면 연결이 사라진다.

**2단계 · 네이티브**: **Android = 게임 위 계정 고르기 창** (Credential Manager, `native/android/sign_in` → `bash tools/android/build_sign_in.sh` → `addons/five_sign_in/bin/five_sign_in.aar`, 내보낼 때 `addons/five_sign_in/export_plugin.gd` 가 AAR · 의존성을 넣는다 — Android 프리셋은 Gradle 빌드). `SignIn.native` 가 true 면 그 창이 서버 nonce 를 담은 ID 토큰(aud = 웹 클라이언트 id)을 바로 주고 `/account/link` 로. 창이 안 되는 기기(`login_unavailable`)는 아래 웹 로그인으로 넘어간다.
Google 콘솔에 **Android 클라이언트**(패키지 `kr.signpost.fivemin` + 서명 SHA-1)가 있어야 창이 뜬다: 디버그 키 · 출시(업로드) 키 · Play 앱 서명 키의 SHA-1 을 각각 등록. iOS 는 아직 웹 로그인 (Mac 에서 `native/ios` 플러그인 예정).
**웹 로그인 (예비 · PC)**: Google 은 웹 로그인으로도 됨 (`server/src/web_login.ts`, 네이티브 플러그인 없이 iOS · Android · PC 같은 코드). 게임은 창(아이폰) · 브라우저(그 밖)를 열고 `account.web_login_poll_seconds` 마다 서버에 묻는다 (`game/net/web_login.gd`). 로그인을 마친 브라우저만 받는 한 번짜리 값(claim)이 이 기기의 게임으로 돌아와야 결과를 준다: 아이폰 = `fivemin://login` 창이 돌려줌, 그 밖 = 게임이 잠깐 여는 `http://127.0.0.1:<포트>/login` (`game/net/login_return.gd`). 그래서 로그인 주소를 남에게 보내 그 사람의 계정을 가져갈 수 없다. **claim 을 모르는 옛 앱은 웹 로그인이 501 로 닫힌다 → 서버 배포와 새 앱을 같이 낸다.** 계정 창을 닫으면 `Backend.cancel_login`.
켜는 법: Google Cloud 콘솔 → OAuth 동의 화면(범위 `openid` 만) → 사용자 인증 정보 → **웹 애플리케이션** 클라이언트, 승인된 리디렉션 URI = `https://api.5defense.com/v1/account/google/callback` → 클라이언트 id 를 balance `account.google_server_client_id` 와 `google_audiences` 에, 비밀을 서버 `.env` `GOOGLE_CLIENT_SECRET` 에 (`PUBLIC_URL` 은 compose 가 `https://${DOMAIN}` 으로 넣는다).
Apple 의 로그인 창은 `addons/five_sign_in/ios/native.cpp.txt` 에 있다. 예전 계획: `SignIn` 에 GodotApplePlugins 의 AuthenticationServices (nonce 의 sha256 을 청에). 붙기 전에는 `SignIn.supported` 가 false 라 계정 창에 그 줄이 없다. **앱스토어 규정상 Google 로그인을 내놓으면 Sign in with Apple 도 같이 내놓아야 한다** → iOS 출시 전 필수.
필요한 것: `balance account.apple_audiences`(번들 id) · `google_audiences`(웹 · iOS 클라이언트 id) · `google_server_client_id`, Apple 의 Sign in with Apple 키(.p8 · Key ID · Team ID) → 연결 때 authorization code 를 refresh token 으로 바꿔 두고 **계정 삭제 때 Apple `/auth/revoke`** (애플 규정), Apple 계정 알림 주소 = `https://api.5defense.com/v1/account/apple/notify`.

**Apple 로그인 끊기** (지침 5.1.1(v), `src/apple_login.ts`): 로그인 때 게임이 보낸 `code` 를 연결 값으로 바꿔 `identities.apple_refresh` 에 두고, 계정을 지우거나 연결을 풀면 Apple 의 `/auth/revoke` 로 끊는다. Apple 이 답하지 않으면 `apple_revocations` 에 남겨 한 시간마다 다시 한다. 켜는 법: Apple 개발자 사이트 → Keys → Sign in with Apple 키(.p8)를 만들고 서버 `.env` 에 `APPLE_TEAM_ID` · `APPLE_LOGIN_KEY_ID` · `APPLE_LOGIN_KEY`(= `base64 -i AuthKey_XXXX.p8 | tr -d '\n'`). 비어 있으면 로그인은 되고 끊기만 하지 않는다.

**Google Play 결제** (`src/google_play.ts` · `refunds.ts`): 게임이 보낸 구매 번호(purchase token)를 Play Developer API 에 물어 상품 · 상태를 확인하고 지급한다 (사람의 줄을 잠그기 **전에** 묻는다: 구글이 늦어도 그 사람의 다른 요청이 멈추지 않게).
- 「받았다」: 한 번만 사는 것은 acknowledge, 여러 번 사는 것은 consume. 사흘 안에 알리지 않으면 구글이 돈을 돌려주므로 지급과 같은 트랜잭션에서 `google_unsettled`(029)에 적고, 알려질 때까지 직후 · 한 시간마다 되풀이한다. 폰도 알린다 (먼저 닿은 쪽으로 끝).
- 아무것도 주지 못한 구매(이미 가진 평생 상품 등)는 일부러 닫지 않는다 → 구글이 사흘 뒤 돌려준다.
- 환불: 한 시간마다 취소된 구매 목록(지난 사흘, 켤 때는 29일)을 읽어 준 것을 거둔다. App Store 의 알림과 같은 함수(`refund`)다.
- 구글이 답하지 않으면 5xx → 게임이 들고 있다가 다시 보낸다. 열쇠가 없으면 501 `store_unavailable`.
- 낸 돈의 실제 금액은 구매 확인에 없어 적지 않는다 (`paid_milli` 비움, 매출은 표의 원화로 센다).
- 켜는 법: 서비스 계정(docs/PLAYSTORE.md 4장)의 JSON → 서버 `.env` 의 `GOOGLE_PLAY_KEY` (= `base64 -w0 파일`) → 배포.

## 5. 안전 장치

| 위험 | 막는 것 |
|---|---|
| 세이브 파일을 고쳐 보석을 늘림 | 지갑은 서버에만. 게임의 값은 서버가 준 것을 적어 둔 사본 |
| 네트워크가 끊겨 같은 요청이 두 번 | `requests(player_id, request_id)` — 두 번째는 저장해 둔 처음 결과와 지금 상태 |
| 같은 사람의 요청 두 개가 동시에 | 트랜잭션 안에서 `players` 줄을 잠근다 (`SELECT … FOR UPDATE`) |
| 지갑이 음수 | `UPDATE … WHERE coins + Δ >= 0` + DB `CHECK (coins >= 0)` |
| 같은 영수증으로 두 번 지급 | `purchases UNIQUE(store, store_tx)` |
| 사서 쓰고 환불받기 | App Store 의 환불 알림이 오거나 Google Play 의 취소 목록에 오르면(한 시간마다, `refunds.ts`) 준 재화 · 뽑기권 · 물건 · 평생 혜택을 남아 있는 만큼 거두고(`takeBack`, 거둔 것은 `purchases.reclaimed`), 환불이 되돌려지면 거둔 만큼 다시 준다. 지갑은 0 아래로 내려가지 않는다. 환불 정책 제6조와 같다. 복원으로 준 것은 실제로 새로 준 물건만(`purchases.granted`) 거둔다. 환불 뒤 같은 상품을 다시 사면 다시 준다 |
| 환불받은 영수증 · 남의 영수증으로 복원 | 환불보다 먼저 서명된 영수증은 거절, 한 구매를 되살릴 수 있는 계정은 `shop.restore_accounts` 개까지 |
| 돈이 안 드는 시험 결제(TestFlight · 심사관 · Play 라이선스 테스터)로 재화 쌓기 | 계정마다 `shop.sandbox_max` 번까지, 이름이 `apple_sandbox` · `google_sandbox` 라 매출에서 빠진다. 출시 전에 시험 계정을 정리한다 (LAUNCH 5-2) |
| 돈의 흐름을 모름 (문의 · 환불) | `ledger` 에 지갑 변화마다 한 줄 (이유 · 근거) |
| 뽑기 결과 예측 | 서버 암호학적 난수 (`crypto.randomBytes`) |
| 전투 결과 조작 | `battle/start` 시각을 서버가 적어 두고, 보고가 `survived ÷ 배속 × time_ratio − time_slack` 초보다 빠르면 거절. 초당 처치 · 골드 상한 (`backend.battle`). 한 사람의 판들은 걸린 시간(`battles.span_sec`)이 겹칠 수 없다 → 여러 판을 미리 시작해 두고 한꺼번에 보고하면 한 판만 받는다 |
| 토큰 탈취 | DB 에는 sha256 만, 만료 `session_days` |
| 요청 폭주 | 토큰 통 (`backend.rate`): 로그인한 요청은 **사람(토큰)마다**, 로그인 전은 IP 마다 — 통신사 공유 IP 뒤의 여러 사람이 서로를 막지 않게. 로그인 · 운영자 길과 없는 토큰은 늘 IP 로 센다 (아무 토큰이나 붙여 피하지 못하게). 서버를 여러 대로 늘리면 프록시에서 |
| 앞 스테이지를 건너뛰어 첫 클리어 보상 | 서버가 스테이지 열림을 확인 (`locked`). 개발 서버만 `DEV_UNLOCK=1` 로 풀기 (게임의 개발자 모드와 짝) |
| 초대 보상 되풀이 (계정을 지웠다 다시 만들기 · 기기 번호를 새로 만들기) | 보상은 초대받은 사람이 첫 스테이지를 깬 뒤에만 (`invites.paid_at`, 한 판은 서버 시계로 5분). 코드를 등록한 기기의 해시를 계정과 따로 남긴다 (`invite_devices`, 계정을 지워도 남음) → 같은 기기는 `device_used`. 자기 코드 `self`, 가입 `redeem_days` 일 뒤 `expired`, 초대한 사람 보상은 `max_friends` 명까지이고, 이 수(`players.invited`)는 친구가 계정을 지워도 줄지 않는다 |
| 운영자 API 남용 | `ADMIN_KEY` 헤더가 맞아야, 열쇠가 없으면 API 자체가 없다. 운영자 우편 글은 언어마다 200자까지 |
| 쿠폰 되풀이 · 맞히기 | 계정마다 한 번 (`coupon_redemptions` 기본 키), 수량은 쿠폰 줄을 잠그고 센다, 없는 코드를 몰아 넣으면 `too_many_tries` (`coupon.fail_*`). 게스트를 새로 만들어 공개 쿠폰을 또 받을 수는 있다 — 그 계정에만 들어가고 합치기는 쿠폰마다 한 번으로 줄인다 |
| 표가 끝없이 커짐 | 한 시간마다 정리: 30일 지난 요청 기록 · 만료 세션 · 로그인 일회용 값 · 합치기 대기표 · 7일 넘게 보고 없는 전투 (`cleanup`) |
| 남의 로그인 토큰을 가져와 붙이기 | 토큰은 Apple · Google 의 공개 키로 서버가 직접 확인 (RS256 만 · iss · aud · exp), nonce 는 서버가 이 사람에게 준 일회용 값이어야 받는다 (`identity.ts`) |
| 인계 코드 맞혀 보기 | 16자 = 80비트, 틀리기는 사람마다 · IP 마다 `account.transfer_tries` (게스트를 새로 만들어 가며 맞혀 보지 못하게) |
| 게스트를 새로 만들어 보상만 모아 합치기 | 합치기는 본 계정으로만 (Apple 계정과 Google 계정끼리도 된다), 두 계정 모두 `account.merge_cooldown_days` 에 한 번, 환영 선물 우편은 옮기지 않는다 |

## 6. DB 표 (`server/migrations/`)

`players` · `devices` · `sessions` · `identities` · `transfer_codes` · `login_nonces` · `account_tickets` · `account_merges`(008) · `wallets` · `attendance`(002) · `daily_progress` · `daily_claims` · `daily_chests`(003, 14일 지나면 정리) · `event_progress` · `event_claims` · `event_login`(004) · `mails` · `mail_broadcasts` · `invites` · `invite_devices` · `invite_milestones` · `players.invite_code`(005) · `coupons` · `coupon_redemptions`(012, 사전예약 쿠폰 013) · `inventory`(보유 · 강화 단계 · 쓴 중복) · `gacha_state`(천장 · 무료 날 · 뽑기권) · `story_stars` · `story_chests` · `stats` · `purchases` · `perks` · `ledger` · `requests` · `battles`(광고 보상 제안 · 받은 날 014, 무한 모드 출전 용사 015) · `rankings`(015: 동점 값 · 용사 · 주간 판, docs/RANKING.md) · `players.rank_hidden`(015, 운영자가 순위에서 뺌).
스키마를 바꿀 때는 **새 파일** `002_….sql` 을 더한다 (이미 돈 서버에 들어간 파일은 고치지 않는다). 서버가 켜질 때 안 한 것만 차례로 한다.

## 7. 로컬 개발 · 검사

```bash
cd server && npm install                 # 한 번
npm run dev                              # http://127.0.0.1:8787 (DB = server/.data/pglite, 지우면 처음부터)
ALLOW_TEST_PURCHASE=1 npm run dev        # 테스트 결제까지 (PowerShell: $env:ALLOW_TEST_PURCHASE=1; npm run dev)
npm test                                 # API 테스트 (메모리 PostgreSQL = PGlite)
npm run typecheck                        # 타입 검사
python tools/verify/server_e2e.py --godot <godot>   # 서버를 띄우고 게임의 http Backend 로 끝까지 (evidence/server_e2e_*)
```

게임을 로컬 서버에 붙이려면 `balance.json` 의 `backend.mode` 를 `http` 로 (커밋하지 않는다).

## 8. Akamai 배포 (오사카)

> 서버는 만들어 돌고 있다 (2026-12-15). 운영 · 안전장치 · 장애 대응은 **docs/SERVER_OPS.md**. 아래는 새로 만들 때의 순서 — 2~3 의 서버 설정은 `server/deploy/setup_host.sh` 가 한다.

1. **서버 만들기**: Akamai Cloud → Linode, 지역 **Osaka (jp-osa)**, Ubuntu 26.04 LTS, **공유 CPU(Shared) 4GB** (2GB 도 됨, 나중에 Resize). 전용 CPU 는 사용자가 늘어 CPU 가 늘 높을 때. Cloud Firewall: 들어오는 것은 22(SSH, 작업하는 컴퓨터들의 IP 만) · 80 · 443. Backups 켜기.
2. **DNS**: `api.<도메인>` A 레코드 → 서버 IP.
3. **설치**: SSH 로 들어가 Docker 설치 (`curl -fsSL https://get.docker.com | sh`), 저장소를 `/opt/5min` 에 받기.
4. **설정**: `cd /opt/5min/server/deploy && cp .env.example .env` → `DOMAIN` · `POSTGRES_PASSWORD`(`openssl rand -hex 32`) 채우기. 출시 서버는 `ALLOW_TEST_PURCHASE=0`.
5. **켜기**: `docker compose up -d --build` → `https://api.<도메인>/v1/health` 가 `{"ok":true}` 면 끝. 인증서는 Caddy 가 자동으로.
6. **게임**: `backend.mode` = `http`, `backend.url` = `https://api.<도메인>` 으로 빌드.

**업데이트**: `git pull && docker compose up -d --build` (새 마이그레이션은 켜질 때 자동). 표(CSV)를 고쳤으면 데이터 빌드 → 커밋 → 같은 방법으로 (게임과 서버가 같은 표를 쓰도록 **같은 커밋**으로 내보낸다).

**백업**: `server/deploy/backup.sh` 를 cron 에 (매일, 14일 보관). Akamai Object Storage 에도 올리려면 rclone 원격 `akamai` 를 설정. 한 달에 한 번은 백업으로 **복원해 보기**.

**로그**: `docker compose logs -f api`.

### 여러 컴퓨터에서 관리

두 대 이상에서 같이 작업한다. 규칙 네 가지:

1. **키는 컴퓨터마다 따로.** 개인 키(`~/.ssh/akamai_5min`)는 그 컴퓨터 밖으로 옮기지 않는다 (복사 · 메신저 · git 금지). 새 컴퓨터는 자기 키를 만들고 **공개 키만** 등록한다. 컴퓨터를 잃어버리면 그 키 한 줄만 지우면 된다.
2. **배포는 GitHub 를 거쳐서만.** 서버에서 파일을 손으로 고치지 않는다. 고친 것은 push → `bash tools/server.sh deploy [브랜치]` (서버가 그 브랜치의 GitHub 최신으로 맞춘다). 그래서 어느 컴퓨터에서 배포해도 결과가 같고, 지금 서버의 코드는 `status` 의 커밋 하나로 알 수 있다. 저장소가 **공개**이므로 서버는 키 없이 받는다 — 대신 비밀은 절대 커밋하지 않는다.
3. **동시에 배포하지 않는다.** `deploy` 가 서버에 잠금(`/tmp/5min-deploy.lock`, 컴퓨터 이름 · 시각)을 건다. 막히면 `lock` 으로 누가 하는 중인지 본다.
4. **비밀은 서버 `.env` 한 곳 + 비밀번호 관리자.** `POSTGRES_PASSWORD` · `ADMIN_KEY` 는 서버의 `server/deploy/.env` 에만 있고, 사본은 비밀번호 관리자(1Password · iCloud 키체인 등)에 둔다. git · 문서 · 채팅에 적지 않는다.

**새 컴퓨터 붙이기** (컴퓨터마다 한 번):

```bash
ssh-keygen -t ed25519 -N "" -C "5min-server <컴퓨터 이름>" -f ~/.ssh/akamai_5min
cat ~/.ssh/akamai_5min.pub        # → 이미 붙은 컴퓨터에서: ssh 5min "echo '<공개 키 한 줄>' >> ~/.ssh/authorized_keys"
                                  #   (Linode 프로필의 SSH Keys 는 서버를 "새로 만들 때"만 들어간다)
# ~/.ssh/config 에 추가
Host 5min
  HostName <서버 IP>
  User root
  IdentityFile ~/.ssh/akamai_5min
  IdentitiesOnly yes
```

그리고 Cloud Firewall 의 22번 규칙에 그 컴퓨터의 공인 IP 를 더한다 (집 IP 가 바뀌면 다시).
**뺄 때**: `bash tools/server.sh keys` 로 지문을 보고 `~/.ssh/authorized_keys` 에서 그 줄을 지운다. 방화벽 IP 도 지운다.

**등록된 컴퓨터** (공개 키 지문 — 바뀌면 여기도):

| 컴퓨터 | 지문 (SHA256) | 등록일 |
|---|---|---|
| MacBook Pro (iOS 빌드) | `EVnOd/4eat6ZPk8YLUEd87nSH77q3chbxlZYmFKeIMY` | 2026-12-15 |

## 9. 출시 전 확인표

| 무엇 | 개발 · 테스트판 | 출시판 |
|---|---|---|
| `balance` `backend.mode` · `backend.url` | `local` | `http` · `https://api.<도메인>` |
| `balance` `gacha.own_everything` | `true` (다 가진 테스트판) | **`false`** — 서버도 이 값을 읽어 강화 잠금을 정한다 |
| `balance` `shop.test_purchase` · `backend.store` | `true` · `test` | 스토어 결제를 붙인 뒤 `false` · `google`/`apple` |
| 서버 `.env` `ALLOW_TEST_PURCHASE` | `1` (개발 서버) | **`0`** |
| 서버 `DEV_UNLOCK` | `1` 가능 (개발 서버) | **넣지 않는다** |
| 서버 `ALLOW_TEST_LOGIN` | `1` (개발 서버, 가짜 로그인 test) | **넣지 않는다** |
| `balance` `account.*_audiences` | 비어 있어도 됨 (인계 코드 · test 만) | Apple 번들 id · Google 클라이언트 id (2단계) |
| 게임 개발자 모드 | `dev_run` 실행에서만 | 출시 빌드는 늘 꺼짐 (따로 할 일 없음) |
| 백업 cron · 복원 연습 | — | 켜 두고 한 번 복원해 본다 |
| 사전예약 쿠폰 `5MIN-HEROES` | 마이그레이션 013 이 만든다 (보석 300 + 용사 소환권 1장, ~2027-12-31) | 쿠폰 코드를 배포하면 저절로 생긴다 → `/admin` 「쿠폰」 목록에 `5MIN-HEROES` 가 "받는 중" 인지 한 번 본다. 기간을 바꾸려면 `coupons/update` |
| `balance` `coupon.ios_in_game` | `false` | iOS 심사 전에 결정 (3.1.1) |
| 광고 보상 (`ad_reward`, docs/ADS.md) | 디버그 빌드는 가짜 광고 | 실제 광고 SDK · 광고 단위 · 서버 확인(SSV) 을 붙이기 전에는 출시 빌드에 단추가 없다 (가짜 광고는 디버그에서만). 잭팟 확률 공개 여부(`show_odds`) 결정 |

## 10. 다음 단계

| 순서 | 할 일 | 메모 |
|---|---|---|
| 1 | (됨) 스토어 결제 확인 | App Store = `apple_receipt.ts`, Google Play = `google_play.ts` (위 「Google Play 결제」). 남은 것: 서비스 계정의 열쇠를 .env 에 |
| 2 | 장착 동기화 | 닉네임은 됨. 장착(고른 용사 · 무기 · 탑 부품)은 서버 `PUT /profile` 의 `loadout` 이 준비됨 — 게임이 바뀔 때 보내고 로그인 때 받기 |
| 3 | 계정 잇기 | (1단계 됨) 연결 · 인계 코드 · 합치기 · 서버의 Apple/Google 토큰 확인 · Apple 알림 · Apple 연결 끊기 — 위 "계정". 남은 것: Apple 키를 .env 에 |
| 4 | 운영 도구 | 플레이어 찾기 · 장부 보기 · 보상 지급 (우편함과 함께) |
| 5 | (됨) 우편함 · 친구 초대 | 운영자 우편 보내기 예: `curl -X POST https://api.<도메인>/v1/admin/mail -H "x-admin-key: $ADMIN_KEY" -H "content-type: application/json" -d '{"to":"all","title":{"ko":"점검 보상"},"body":{"ko":"기다려 줘서 고마워요"},"gems":100}'`. 출석 체크(`attendance.csv`) · 일일 미션(`missions.csv`) · 이벤트(`events.csv` · `event_missions.csv` · `event_login.csv`)는 됨. 행동 하나는 일일 미션과 열린 미션 이벤트에 함께 센다 (`bumpActions` · `Profile.daily_bump`). 같은 틀로 서버의 "오늘"(`backend.day_offset_hours`) 기준 |
| 6 | 실시간 협동 | 필요해지면 별도 실시간 서버 |
