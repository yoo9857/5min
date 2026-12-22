# 품질 설계 — 슬롭(대충 찍어낸 코드)을 구조로 막는다

참고: Lorenzo "Poteto" 발표 「All code is slop (except mine)」의 포테이토 피라미드.
위 칸일수록 넓다 = 더 많이 투자한다. 아래 칸(문서·사람 리뷰)은 판단이 필요한 것만.

| 칸 | 이 프로젝트에서 | 강제 수단 |
|---|---|---|
| 1. 코드베이스 | `core/`(공용) ↔ `game/` 분리, 신호 버스, 오브젝트 풀, 상태 전이표, CSV 스키마 | 구조 자체가 잘못된 코드를 못 쓰게 함 |
| 2. 정적 분석 | `tools/lint.py`(프로젝트 규칙) + GDScript 경고를 오류로(`project.godot [debug]`) | CI 실패 |
| 3. 검증 | 단위 테스트, **속성 테스트**(무작위 입력 수백 회), 상태 전이 전 조합 테스트, 밸런스 수식 검사, **실행 검증**(`tools/verify`: 자동 조종 + 스크린샷 + summary.json) | CI 실패 / PR 증거 |
| 4. 문서 | `CLAUDE.md` 는 판단이 필요한 몇 줄만 | 사람이 읽음 |
| 5. 사람 리뷰 | 코드 대신 **증거**(스크린샷·summary·테스트 출력)를 본다 | PR 양식 |

## 운영 규칙
1. **교정 = 자동 검사.** 같은 실수를 두 번 고쳤다면 문서에 한 줄 보태기 전에 `tools/lint.py` 규칙이나 테스트로 만든다.
   오류 메시지는 "땜질하지 말고 근본 원인을 고쳐라"를 구체적으로 안내한다.
2. **새 것부터 막고, 있는 것은 그다음에 치운다.** 규칙을 추가할 때 기존 위반을 한 번에 다 고치지 못하면 규칙을 먼저 켜고 목록을 만든다.
3. **주석 금지(`#`).** 주석은 낡고, 강제할 수 없고, 땜질의 변명이 된다. 이유는 이름·구조·테스트로 드러낸다.
   `##` 문서 주석은 파일 머리말과 선언 바로 위에만.
4. **증거 없이 병합 없음.** 게임 동작이 바뀌는 PR은 `tools/verify` 증거를 첨부한다.

## 현재 린트 규칙 (`python tools/lint.py`)
| 규칙 | 막는 것 |
|---|---|
| no-comment / doc-placement | 일반 주석, 엉뚱한 위치의 문서 주석 |
| core-isolation | 공용 `core/` 가 게임 코드를 참조 |
| use-gamelog | print / push_error 직접 호출 |
| pool-release | 풀링 엔티티의 queue_free |
| no-adhoc-timer | create_timer / Timer.new 남발 (GC·끊김) |
| no-await | 게임 로직의 await (일시정지·재시작 중 오동작) |
| no-node-path | get_node / $경로 / get_parent (구조 변경 시 조용히 깨짐) |
| typed-var | 타입 없는 변수 |
| state-transition | 전투 상태를 `_change_state()` 밖에서 대입 |
| dead-signal / unheard-signal | 아무도 보내지 않거나 듣지 않는 이벤트 |
| balance-key | 코드가 읽는 밸런스 키가 balance.json 에 없음 (조용한 기본값 방지) — 게임 `GameDB.bal` 과 서버 `bal(data, …)` 둘 다 |
| equip-art | 용사 무기 아이콘을 바꾸고 `gen_weapons.py process` 를 안 돌림(지문), 손잡이 비율이 weapon_types.csv 와 다름 |
| hero-rig | 몸 세트의 프레임에 손 자리 · 얼굴 자리가 없음, 대표 머리 · 덮개 그림 없음, rig_fix 의 없는 프레임, 재료가 바뀌었는데 `rig_heroes.py process` 안 돌림, 되풀이 애니메이션의 이웃 프레임 각도 튐 |
| ui-kit | UI 테두리 세트(로비 kit · 전투 kit_battle)의 목록(prompts.json) ↔ 그림 ↔ kit.json ↔ 코드가 부르는 이름이 어긋남, 안 쓰는 전투 테두리 |
| sfx | 효과음 목록(data/config/sfx.json) ↔ 합성 파일(art/audio/sfx) ↔ 코드의 `Sfx.play("이름")` 이 어긋남 (소리가 조용히 안 남) |
| story-art | 이야기 화면 그림 목록(art/story/prompts.json) ↔ 코드의 `StoryArt.tex("이름")` ↔ chapters.csv 지도 이름이 어긋남, 원본만 있고 잘라 낸 그림이 없음 (그림 대신 도형이 조용히 나옴) |
| i18n | 화면 코드에 한글을 직접 쓴 줄 수가 기준(tools/i18n_baseline.json)보다 늘어남 — 새 글자는 texts.csv + `T.t` (docs/GLOBAL_OPS.md) |
| texts | 화면 글자 표(texts.csv): 키 형식 · 중복 · `%s` `%d` 가 언어마다 다름 · 코드가 표에 없는 키를 부름 · chapters/stages 와 어긋남(→ `python tools/texts.py sync`) · 언어 열/이름 키 없음 · 글꼴에 없는 글자 (docs/TEXT_SYSTEM.md) |
| portrait | 용사 카드 초상이 규격(art/sprites/portraits/standard.json: 같은 캔버스 · 발바닥 높이 · 발→눈 거리와 눈 사이로 정한 크기 · 몸 가운데)에서 벗어남, 용사 표의 용사가 규격 목록에 없음 → `python tools/art/portrait_norm.py` |
| server-boundary | 화면 코드가 재화 · 보유 · 진행을 직접 바꿈 (`Gacha.pull` · `Enhance.run` · `Profile.spend/gain/grant_purchase/record_*/claim_chest` …) → `Backend` 를 거친다 (docs/SERVER.md) |
| world | 세계관 볼트(docs/world)가 게임 데이터와 어긋남: 머리말 type · status 누락, 끊어진 `[[링크]]`, `data:` 의 id 가 표에 없음, 용사 · 마물 · 챕터의 노트 없음, 스킬 id · 무기 · 타워 이름이 도감에 없음 |
| anim-event | 스프라이트 애니메이션의 타격 프레임(hit)이 범위 밖, durations 개수가 프레임 수와 다름 |
| hot-path-load | 매 프레임 · 입력마다 불리는 함수(`_process` · `_physics_process` · `_draw` · `_input` 계열)에서 파일 읽기(`load` · `JsonIO.read` · `FileAccess.open`) — 미리 읽어 두기 (docs/PERFORMANCE.md) |
| file-size | `game/` · `core/` 의 .gd 가 800줄을 넘음 (이미 넘은 파일은 `tools/file_size_baseline.json` 의 줄 수보다 늘어남) — 바뀌는 이유가 다른 덩어리를 따로 떼어 낸다 |
| battle-vram | 전투 3D 그림(`art/sprites/*` — 초상 · 움직이는 초상 · raw 제외, 전장 장식 arcana · relics)을 무손실로 가져옴 → `compress/mode=2` · `high_quality=true` (메모리 4배 방지) |
| shader-float-eq | 조각(fragment) 셰이더에서 실수를 `==` · `!=` 로 비교함 — 꼭짓점마다 같은 수를 넣어도 삼각형 안에서 보간되면 6.9999995 처럼 어긋나 픽셀마다 참 · 거짓이 갈리고, 카메라가 움직이면 자글거린다 (2026-12-16 자수정 · 연등 빛 웅덩이). `round()` 해 정수로 비교하거나 범위로 |
| screen-lossy | 원본 100KB 이상 그림을 무손실(`compress/mode=0`)로 가져옴 → `compress/mode=1` · `lossy_quality=0.92`. 무손실은 JPG 까지 크게 다시 저장해 APK 가 Google Play 기본 모듈 상한 200MB 를 넘었다 (2026-12-17, 예상 다운로드 222 → 174MB). 빼는 것: UI 틀 · 아이콘(`art/ui`), 바닥 섞기 데이터(splat), 픽셀 비교 테스트가 쓰는 초상(`art/sprites/portraits`), 원본(raw) |
| string-newline | GDScript 의 따옴표 하나짜리 문자열이 줄을 넘어감 — 셸 heredoc 으로 고치면 `"\n"` 이 진짜 줄바꿈으로 들어가고, 컴파일은 되므로 숨는다. `tools/build_data.gd` 의 줄 끝 통일이 이렇게 아무 일도 안 하게 되어 있었다 (12-09 ~ 12-17). 여러 줄 글은 `"""` |
| export-exclude | 게임 코드 · 장면 · `data/config` 가 폰 · 아이폰 내보내기에서 빠지는 파일(`export_presets.cfg` 의 exclude_filter: 원본 그림 `art/*/raw/*` · 지도 `guide.png` · tools …)을 `res://` 로 부름 — PC 에서는 되고 폰에서만 조용히 빠진다 |
| skill-art | 스킬 아이콘: `skills.csv` 의 스킬이 `art/skills/prompts.json` 시트 목록에 없음 · 두 번 있음 · 그림 설명 없음, `art/skills/<id>.png` 없음 · 표에 없는 스킬의 그림, 밉맵 없이 가져옴 (`tools/art/gen_skills.py`) |

## 실행 검증 기준선 (자동 조종: 마법진 둘레를 돌기만 함, 회피 없음)
| 날짜 | 직업 | 버틴 시간 | 처치 | 레벨 | 결과 |
|---|---|---|---|---|---|
| 2026-12-09 (밸런스 수정 전) | 마법사 | 22초 | 6 | 2 | 마법진 파괴 — 초반 DPS < 유입 체력 발견 → 밸런스 테스트 추가 |
| 2026-12-09 (수정 후) | 마법사 | 74초 | 46 | 6 | 고블린 등장 후 쓰러짐 |
| 2026-12-09 (타워 추가, 자동 설치) | 마법사 | 150초 | 193 | 14 | 2분에 타워 4자리 모두 설치. 타워 가격이 싸서 너무 빨리 다 지어짐 → 가격·자리 수 플레이테스트 필요 |
| 2026-12-09 (수정 후) | 검사 | 80초 | 37 | 5 | 60초에 마법진 체력 55% — 슬라임이 마법진에 붙는 속도 점검 필요 |
| 2026-12-10 (관문·길 행군, 자동 조종은 타워 자리 순회) | 검사 | 149초 | 191 | 14 | 타워 4자리 설치. 몬스터가 길로 와서 길목 타워가 일함. 길 위에서 몬스터끼리 겹침 → 3단계(부대 진형)에서 처리 |
| 2026-12-10 (바닥을 재질 섞기로 교체) | 검사 | 100초 | 12 | 3 | 바닥만 바뀌고 오류·경고 0. 자동 조종이 타워 자리 12곳을 돌다가 마법진을 못 지킴(타워 0) → 자동 조종 경로 수정 필요 |
| 2026-12-10 (경험치·레벨업 제거 → 보급 카드) | 검사 | 119초 | 13 | - | 60초에 보급 카드 창 정상. 오류·경고 0. 카드는 아직 용사 능력치뿐 → 타워·룬 카드로 바꿀 것 |
| 2026-12-10 (보급 카드 → 타워 강화·룬) | 검사 | 107초 | 14 | - | 오류·경고 0. 카드가 이제 타워에만 작용하는데 자동 조종이 타워를 못 지어서(0개) 카드 효과가 이 기록에 안 드러남 → 자동 조종 수정이 먼저 |
| 2026-12-10 (용사 무기 착용 + 여러 장 공격 · 타격 프레임) | 검사 | 110~114초 | 49~52 | - | 오류·경고 0. 타격 순간 다시 겨누기로 처치 증가 |
| 2026-12-10 (같음) | 마법사 | 105초 | 33~35 | - | 오류·경고 0. 처음엔 탄 판정을 지팡이 끝에서 내보내 16~21로 떨어짐 → 판정은 발밑, 그림만 끝에서 (테스트로 고정) |
