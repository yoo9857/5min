# 아키텍처

> 게임 규칙·덱·타워 체계는 `docs/DESIGN.md`. 이 문서는 코드 구조.

## 0. 기술 스택

| 자리 | 쓰는 것 | 까닭 · 지킬 것 |
|---|---|---|
| 게임 | Godot **4.7.2** (`.godot-version`), GDScript, Mobile 렌더러 (Vulkan · Metal, 옛 폰은 OpenGL) | 한 코드로 안드로이드 · iOS · 스팀. 경고도 오류로 컴파일한다. 엔진을 올리면 `core/script_kind.gd`(읽기 빠르게) · `game/ui/type_line.gd`(한글 입력 보호) · 셰이더 모양을 다시 본다 |
| 서버 | Node **22** (타입스크립트를 그대로 실행), Fastify 5, `pg` 8 → PostgreSQL. 실행에 쓰는 바깥 부품은 이 둘뿐 | 부품이 적을수록 고칠 것도 뚫릴 곳도 적다. `cd server && npm audit` · `npm outdated` 를 달마다 본다. 시험은 PGlite(같은 PostgreSQL 을 Node 안에서)로 DB 없이 돈다 |
| 운영 | Docker Compose + Caddy (Akamai 오사카), 무중단 배포 · 되돌리기 (`tools/server.sh`) | docs/SERVER_OPS.md |
| 웹 | 정적 HTML · CSS · JS (빌드 도구 없음) | web/README.md |
| 검사 | `tools/lint.py`(규칙) · 엄격 컴파일 · `tools/test.py`(영역별) · CI 가 같은 것을 돌린다 | docs/QUALITY.md |

## 1. 시리즈 구조 (분할 설계)
```
core/            시리즈 공용 엔진 계층 — 게임 내용을 모른다. 후속작에 그대로 복사/서브모듈로 재사용
  game_log.gd      로그 (autoload GameLog): 콘솔 + 파일(user://logs, 크기 제한·교체) + 최근 200줄 보관
  engine_ear.gd    엔진이 알린 오류(스크립트 오류 · 못 읽은 그림)를 받아 GameLog 에 남긴다
  scene_router.gd  장면 전환 (autoload Router): 비동기 로딩·진행률·페이드·연타 거절·예약·실패 시 대체 화면
  background.gd   뒤에서 하는 일(파일 읽기 · 계산)의 창구: 시작한 일을 적어 두고, 꺼질 때 Router 가 settle() 로 끝까지 기다린다 (안 기다리면 로딩 중에 끌 때 비정상 종료)
  slices.gd        큰 화면을 여러 프레임에 나눠 짓기: 로딩 화면이 도는 동안만 나누고, 그 밖에는 한 번에 (docs/PERFORMANCE.md §1.25)
  safe_area.gd     노치·홈 바를 피한 안전 영역 여백
  save_store.gd    세이브: 원자적 쓰기·백업·체크섬·버전 마이그레이션·기본값 합치기
  object_pool.gd   오브젝트 풀
  csv_table.gd     CSV → 스키마 검증 → 데이터
  json_io.gd       JSON 안전 입출력
game/            《5분만 버텨!》 전용
  app/             앱 껍데기: 부팅 검사(boot.gd), 로비(lobby.gd: 상단 바 + 탭 페이지 + 하단 탭바), 로비 탭 페이지(pages/), 프로필 세이브(profile.gd, autoload Profile: 설정·기록·재화), 장면 경로(routes.gd)
  events.gd        이벤트 버스 (autoload Events)
  game_db.gd       런타임 데이터 조회 (autoload GameDB)
  battle/          전투 총괄(battle.gd), 웨이브 스포너, 맵 배치(map_layout.gd: 관문·길), 타워 설치 규칙(tower_builder.gd)
  economy/         전투 내 골드(wallet.gd) — 매 판 0에서 시작
  entities/        플레이어·몬스터·투사체·마법진·타워·설치자리·입력·임시그래픽, 용사 그림(hero_rig.gd: 몸 · 얼굴 · 무기 세 겹, docs/DESIGN_HERO_EQUIP.md)
  progression/     보급 일정(supply_schedule.gd: 정해진 시각·보스 처치), 보급 카드(upgrade_system.gd: 타워 강화·룬 → 타워 능력치 계산),
                   용사 무기 능력치(hero_weapons.gd) · 겉모습 고르기(hero_look.gd) · 착용 계산(equip_pose.gd, 순수 함수)
  ui/              HUD, 조이스틱, 공통 디자인 테마(ui_theme.gd), 메뉴 아이콘(icon_view.gd: art/ui/icons/<종류>.png 가 있으면 그림, 없으면 코드로 그림),
                   로비 용사 미리보기(hero_preview.gd: 전투와 같은 세 겹 · 같은 계산, 입어 보기·착용 샷)
scenes/          boot.tscn(첫 장면) · lobby.tscn · battle.tscn
data/
  source/*.csv     ★ 기획 데이터 원본 (엑셀로 편집)
  schema.json      CSV 규칙 (타입·범위·enum·참조)
  config/          밸런스 설정 JSON (직접 편집), maps/<id>.json 전투 맵 (관문·길·이동 범위), terrain/<set>.json 바닥 지형 세트
  generated/       빌드 산출물 JSON (직접 수정 금지, 커밋함)
tools/build_data.gd  CSV → JSON 빌드
tests/             헤드리스 시험 (영역마다 suites/<영역>.gd, docs/QUALITY.md 「시험」)
```

**의존 방향 규칙:** `game → core` 만 허용. `core` 는 `game`, `Events`, `GameDB` 를 참조하면 안 된다.
모듈끼리는 서로 직접 부르지 않고 `Events` 신호로 소통한다 (UI는 로직을 모르고, 로직은 UI를 모른다).
`battle.gd` 만이 모듈을 조립하고 승패 규칙을 가진다.

## 2. 데이터 파이프라인
```
기획자: data/source/monsters.csv 수정 (엑셀 → CSV UTF-8 저장)
   ↓  godot --headless --path . --script res://tools/build_data.gd
검증: 타입 · 최소/최대 · enum · 키 중복 · 다른 테이블 참조(ref) · 필수값
   ↓  오류가 하나라도 있으면 generated 를 건드리지 않고 실패 (줄 번호와 함께 출력)
data/generated/*.json (압축, 키 정렬) + manifest.json (원본 md5)
   ↓
GameDB 가 런타임에 로드 (교차 규칙만 재확인)
```
- 새 컬럼 추가: `schema.json` 에 컬럼 정의 → CSV 에 열 추가 → 빌드.
- 새 테이블 추가: `schema.json` 의 `tables` 에 추가(참조되는 테이블보다 뒤) → `source/<이름>.csv` → `GameDB` 에 로더 한 줄.

## 3. 예외 처리 원칙
GDScript 에는 try/catch 가 없으므로 **"검증하고, 기록하고, 안전한 값으로 계속"** 을 원칙으로 한다.

| 계층 | 방법 |
|---|---|
| 데이터 빌드 | 엄격: 오류 1건이라도 빌드 실패 (사람이 고칠 때 잡는다) |
| 런타임 데이터 | 관대: 문제 항목만 제외하고 진행, `GameDB.load_errors` 에 기록 |
| 설정값 | `GameDB.bal(path, 기본값)` — 없거나 타입이 틀리면 기본값 + 1회 경고 |
| 노드 참조 | 다른 노드를 쓰기 전 `is_instance_valid()` (풀링 때문에 필수) |
| 풀 | 고갈 시 `null` 반환 → 호출자는 그 동작만 생략 (게임은 안 멈춤). 중복 반납 거부 |
| 수치 입력 | 피해량 ≤0·NaN 무시, 능력치 클램프 (공속 하한 등) |
| 상태 전이 | `battle.gd` 상태 머신. 승리·패배 동시 발생해도 `_end()` 는 1회만 |
| 앱 생명주기 | 백그라운드 전환 시 자동 일시정지, 터치 입력 초기화 |
| 치명 오류 | 부팅 때 `Boot.fatal_problems()` → 오류 화면 + [다시 시도]. 전투 중이면 `Hud.show_fatal()` + [로비로] |
| 장면 전환 | `Router.goto` 만 사용. 연타 거절, 전환 중 다른 목적지는 1개 예약, 실패하면 로비로, 그것도 실패하면 화면에 안내하고 누르면 다시 시도 (검은 화면 금지). 20초 넘게 읽으면 기록에 남긴다 |
| 세이브 | `SaveStore`: 임시 파일 → 백업 → 교체. 읽기는 본 파일 → 임시 파일 → 백업 → 기본값. 못 읽은 본 파일은 `.kept` 로 치워 백업을 덮지 않는다. 깨진 세이브는 복구 안내를 로비에서 1회 |
| 서버 세션 | 게스트 계정의 열쇠는 `http_session.json` 의 기기 번호뿐 → 같은 `SaveStore` 로 둔다 (깨져도 백업에서) |
| 저장 시점 | 값이 바뀌면 즉시. 실패하면 `Profile.keeper`(save_keeper.gd)가 3초 뒤부터 간격을 늘려 다시 쓰고, 두 번째도 안 되면 로비에서 저장 공간을 확인하라고 알린다. 앱이 백그라운드로 가거나 닫힐 때도 한 번 더 |
| 서버의 답 | JSON 묶음이 아니면(앞에 선 장비의 안내 페이지 · 잘린 글) 성공도 거절도 아닌 **끊김**으로 다룬다 (`ServerReply.read`) — 이긴 판을 지우거나 기기 진행을 비우지 않는다 |
| 튕김 | 켤 때 `user://logs/running` 표시를 두고 제대로 꺼지면 지운다 → 남아 있으면 지난번에 튕겼다 (`GameLog.broke_last`). 설정의 「문의용 정보 복사」에 이 사실과 마지막 경고 · 오류 여섯 줄이 같이 담긴다 (이름 · 계정 없음) |
| 서버 트랜잭션 | 되돌리기까지 실패하면 처음 오류를 던지고 그 연결은 버린다 (`db.ts` `runTx`) |
| 로그 | `print` 금지. `GameLog.debug/info/warn/error/warn_once` 만 사용. 배포판도 INFO 이상은 파일에 남는다 (`GameLog.log_path()`, `recent()`) |

## 4. 성능 원칙 (모바일)
- 몬스터·투사체는 전부 `ObjectPool` (기본 상한: 몬스터 `max_monsters`, 투사체 300).
- 충돌은 물리 엔진 대신 거리 계산 (수백 마리 대응). 병목 시 공간 분할 그리드로 교체.
- 몬스터 타깃 재탐색은 0.5초 간격.
- 한 프레임에 몰리는 일(동시 처치 · 범위 치명타)은 프레임당 한도, 처음 나오는 그림은 전투 시작 때 미리 준비. 측정 · 예산 · 커질 때 순서는 docs/PERFORMANCE.md.

## 5. 맵과 행군
- 맵 파일 `data/config/maps/<id>.json` (balance 의 `map` 이 고름): 이동 범위 `half_size`, 카메라 세로 범위, 관문별 길(관문 → 마법진 점 목록).
- 웨이브 표의 `gate` 열: 관문 id / `all`(일반 관문 전부에서 나눠서) / `random`(일반 관문 하나). 맵에 없는 값은 GameDB 가 걸러낸다.
- 웨이브 시작 `march.warn_sec` 초 전에 `Events.gate_warning` 으로 예고 → HUD 가 관문 쪽 화면 가장자리에 화살표. 관문은 예고 시점에 정해져서 예고와 실제가 항상 같다.
- 몬스터는 길(옆으로 lane 만큼 비켜 선 줄)을 따라 걷는다. 용사를 노리는 몬스터는 `march.aggro_radius` 안에 용사가 오면 길을 버리고 쫓는다. 길찾기 없이 점 따라가기라 수백 마리도 가볍다.

## 6. 바닥 (재질 섞기)
맵 전체를 그림 한 장으로 그리지 않는다. 반복 재질 몇 장을 맵마다 다른 비율로 섞는다 → 확대해도 선명, 메모리 작음, 맵 json 만 고치면 바닥이 따라온다.
- 지형 세트 `data/config/terrain/<set>.json` (맵 json `terrain.set` 이 고름): 재질 8종(풀·짙은 풀·마른 풀·꽃밭·숲 바닥·흙길·샛길·모래톱)의 텍스처·크기·채도·색 보정, 스탬프(광장·여울·동굴), 바닥 무늬 아틀라스.
- 스플랫 `art/map/<id>/splat_a·b.png + splat.json`: `python tools/art/map_guide.py` 가 맵 json 에서 굽는다. 맵을 고치고 안 구우면 `tools/lint.py`(map-splat)가 실패.
- 셰이더 `game/battle/ground.gdshader`: 높이 기준 섞기, 반복 감추기(두 번 어긋나게 샘플), 경계 노이즈, 격자당 하나씩 바닥 무늬, 스탬프. 스플랫·세트가 없으면 단색 바닥 + 상자 길로 대신(`MapView._terrain_material` 이 null).
- 새 스테이지: 맵 json 작성 → `map_guide.py` 굽기. 새 분위기(사막·설원 등)면 `art/terrain/<set>/prompts.json` 작성 → `tools/art/gen_terrain.py generate <set>` → `process <set>` → `data/config/terrain/<set>.json`.

## 7. 앱 흐름 (부팅 → 로비 → 전투)
```
boot.tscn ──(Boot.fatal_problems 없음)──▶ lobby.tscn ──[출전! {class_id}]──▶ battle.tscn
   │ 있으면 오류 화면 + [다시 시도]             ▲                                  │
   │                                            └───────[로비로]────────────────────┤
   │                                                           [다시 하기 {class_id}]─┘ (battle → battle)
```
- 장면을 바꾸는 곳은 `Router.goto(Routes.X, params)` 하나뿐 (`reload_current_scene`·`change_scene_to_*` 직접 호출 금지).
- 진입 규약: 장면에 `enter(params)` 가 있으면 트리에 넣기 **전에** 불린다 → `_ready` 에서 params 를 쓴다. params 가 없거나 틀리면 그 장면이 스스로 안전한 상태로 시작한다 (전투는 직업 선택 창).
- 테스트·검증은 `Profile.open("user://test_profile.json")` 처럼 별도 세이브를 쓴다 (플레이어 세이브 오염 금지). `Router.stage` 로 장면을 넣을 부모를 지정하면 테스트 러너가 교체되지 않는다.
- 새 화면 추가: `scenes/<이름>.tscn` + `game/app/<이름>.gd` (루트 Control 에 `theme = UiTheme.get_theme()`) → `Routes` 에 경로 → 부팅 검사(`Routes.ALL`)와 테스트가 파일 존재를 확인.
- 디자인: 색·글자 크기·버튼/패널 모양은 `UiTheme` 한 곳. 주요 행동 버튼은 `UiTheme.primary()`(금색) — 화면마다 하나만.
- 로비 탭(하단 순서): 캐릭터 · 타워(조합) · **전투**(가운데, 처음 탭, 뒤로 가기의 목적지) · 무기 · 뽑기(상점 포함). 탭을 바꿔도 장면은 그대로이고 페이지만 바뀐다.
  새 탭 기능을 열 때: `game/app/pages/<탭>_page.gd` 를 만들고 `Lobby._build_pages` 의 `_pages` 에 넣는다.
- 재화: `Profile` 의 `wallet` — coins(판에서 번 골드가 쌓임), gems(유료). 바꾸는 곳은 `Profile._add_currency` 한 곳, 바뀌면 `currency_changed` 신호.
