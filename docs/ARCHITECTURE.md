# 아키텍처

## 1. 시리즈 구조 (분할 설계)
```
core/            시리즈 공용 엔진 계층 — 게임 내용을 모른다. 후속작에 그대로 복사/서브모듈로 재사용
  game_log.gd      로그 (autoload GameLog)
  object_pool.gd   오브젝트 풀
  csv_table.gd     CSV → 스키마 검증 → 데이터
  json_io.gd       JSON 안전 입출력
game/            《5분만 버텨!》 전용
  events.gd        이벤트 버스 (autoload Events)
  game_db.gd       런타임 데이터 조회 (autoload GameDB)
  battle/          전투 총괄(battle.gd), 웨이브 스포너, 타워 설치 규칙(tower_builder.gd)
  economy/         전투 내 골드(wallet.gd) — 매 판 0에서 시작
  entities/        플레이어·몬스터·투사체·마법진·타워·설치자리·입력·임시그래픽
  progression/     레벨, 성장 카드
  ui/              HUD
data/
  source/*.csv     ★ 기획 데이터 원본 (엑셀로 편집)
  schema.json      CSV 규칙 (타입·범위·enum·참조)
  config/          밸런스 설정 JSON (직접 편집)
  generated/       빌드 산출물 JSON (직접 수정 금지, 커밋함)
tools/build_data.gd  CSV → JSON 빌드
tests/             헤드리스 테스트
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
| 치명 오류 | 직업 데이터 없음 등 → `Hud.show_fatal()` 로 화면 안내 |
| 로그 | `print` 금지. `GameLog.debug/info/warn/error/warn_once` 만 사용 |

## 4. 성능 원칙 (모바일)
- 몬스터·투사체는 전부 `ObjectPool` (기본 상한: 몬스터 `max_monsters`, 투사체 300).
- 충돌은 물리 엔진 대신 거리 계산 (수백 마리 대응). 병목 시 공간 분할 그리드로 교체.
- 몬스터 타깃 재탐색은 0.5초 간격.
