# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

《5분만 버텨!》 — Godot **4.7.2-stable** (`.godot-version`) 세로 화면(720×1280) 액션 디펜스. GDScript 만 쓴다.

## 작업 규칙

기계로 강제되는 규칙은 여기 적지 않는다 → `python tools/lint.py`, 엄격 컴파일, 테스트가 알려준다 (목록: docs/QUALITY.md).

- 변경 후 순서: 데이터 빌드 → `python tools/test.py` (데이터 확인 · lint · 컴파일 · 고친 것과 가까운 시험만). 커밋 전에는 `python tools/test.py all`. 게임 동작이 바뀌면 `tools/verify` 로 증거를 남기고 스크린샷을 직접 본다.
- 같은 실수를 두 번 교정했다면 이 파일에 문장을 보태지 말고 lint 규칙이나 테스트로 만든다.
- 수치는 코드에 쓰지 않는다: 표는 `data/source/*.csv`(+schema.json), 설정은 `data/config/balance.json`. `data/generated/` 는 직접 수정 금지.
- 화면 글자는 코드에 쓰지 않는다: `data/source/texts.csv` 에 넣고 `T.t("키")` (docs/TEXT_SYSTEM.md).
- 상태가 늘면 `TRANSITIONS`, docs/STATE_CHART.md, 테스트를 함께 바꾼다.

## 명령

`<godot>` = Godot 4.7.2 콘솔 실행 파일. PATH 에 없으면 전체 경로를 준다.

```bash
<godot> --headless --path . --script res://tools/build_data.gd      # CSV → data/generated/*.json (CSV 를 고쳤으면 먼저, `-- --check` 면 쓰지 않고 검증만)
<godot> --headless --path . --import                                # 새 그림 · 새 class_name 스크립트를 등록 (아래 "걸리기 쉬운 곳")
python tools/test.py [all | <영역> | <영역>.<시험>] [--plan]           # 평소 = 바뀐 것과 가까운 영역만, all = 전부 + 서버 (약 100초), --plan = 무엇을 왜 돌릴지만
python tools/balance.py report|check|sim|ladder                      # 스테이지 밸런스: 장부 · 규칙 · 기준 선수가 5분을 싸운 결과 (docs/BALANCE.md)
python tools/lint.py                                                # 프로젝트 규칙 (docs/QUALITY.md) — test.py 가 같이 돌린다
bash tools/check_scripts.sh <godot>                                 # 모든 .gd 를 경고 = 오류로 컴파일 (약 10초) — test.py 가 같이 돌린다
python tools/dev_run.py --godot <godot> [--server https://api.5defense.com]   # 게임 실행 + 파일을 고치면 자동 반영 (--server = 서버 모드: 구글 로그인 · 계정 잇기 시험)
cd server && npm test                                               # 게임 서버 테스트 (메모리 PostgreSQL) · npm run typecheck · npm run dev
python tools/verify/server_e2e.py --godot <godot>                   # 서버를 띄우고 게임의 http Backend 로 끝까지
<godot> --headless --path . res://tools/web_rates.tscn               # 뽑기 표 · 시즌 · 천장을 고쳤으면 웹사이트 확률 페이지 다시 만들기 (안 하면 테스트 실패)
bash tools/server.sh status|deploy [브랜치]|rollback|logs|backup  # 게임 서버 운영: 끊김 없는 배포 · 되돌리기 (docs/UPDATES.md · SERVER_OPS.md)
python tools/discord_setup.py plan|apply|open|close                # 디스코드 서버를 코드에 적힌 모양으로 (docs/COMMUNITY.md)
python tools/social.py check|text <곳>|preview                      # 공식 X · 페이스북 · 인스타그램 · 스레드의 글 · 그림 (원본 store/social/profiles.json, docs/COMMUNITY.md)
python web/check.py                                                 # 웹사이트 검사 (번역 키 · 링크 · --release 면 TODO)
python tools/release_check.py [android|ios|steam]                   # 출시를 막는 것: 켜 둔 개발 설정 · 빈 값 · 없는 기능 (새로 알게 되면 CHECKS 에 넣는다)
python tools/verify/script_profile.py --godot <godot>               # 느린 함수 찾기 (함수마다 프레임당 ms, 구간별), --worst = 가장 긴 한 프레임을 채운 함수
python tools/android_run.py --godot <godot> [--debug] [--spikes] | --store   # 연결된 안드로이드 폰에 출시와 같은 빌드를 설치 · 실행 (저장이 남는다), --store = Play 에 올릴 AAB 를 업로드 키로 (docs/PLAYSTORE.md)
python tools/playstore.py check|plan|apply|upload                   # Play Console 의 글 · 그림 · 상품 채우기 (넣기 전에 plan, 심사에는 내지 않는다)
bash tools/ios_run.sh <godot> [--debug] [--spikes] [--pay] | --store | --beta  # 연결된 아이폰에 출시와 같은 빌드를 설치 · 실행 (Xcode 에 Apple ID 로그인 · Metal 도구 필요, 셰이더를 굽느라 몇 분)
```

- iOS: 공식 템플릿의 시뮬레이터 엔진은 x86_64 뿐이라 Apple Silicon 의 iOS 시뮬레이터에서는 못 돌린다 → 실제 아이폰으로 본다.
- 시험은 영역마다 한 파일 `tests/suites/<영역>.gd` 이고, `test_` · `prop_` 로 시작하는 함수는 실행기가 스스로 찾는다 (목록을 적지 않는다). 새 시험은 맞는 영역에 함수로 넣고, 기다릴 때는 `await pass_time(초)`, 진짜 시간을 재는 것만 `timing.gd` 에. 고치는 방법 · 도는 방식은 docs/QUALITY.md 「시험」.
- 화면 증거 (창이 필요하므로 `--headless` 없이): `<godot> --path . res://tools/verify/<도구>.tscn` → `evidence/<도구>_<시각>/` 에 PNG + `summary.json`.
  도구: `story_shots`(로비 · 언어 4개) · `guide_shots`(첫 판 안내 네 단계 · 패드 커서, 언어 4개) · `guidebook_shots`(가이드북 열한 장을 끝까지 넘기며 + 넘침 검사, `-- [wide|tall] [lang=ko] [new] [sealed] [tabs] [only=장,장]`, sealed = 막 시작한 사람의 봉인된 장) · `lesson_shots`(수련원 공책: 로비 수업 · 수료 · 전투 도움말 · 졌을 때의 조언, `-- [wide] [lang=ko]`, `-- rooms` = 방 둘러보기, `-- scenes` = 움직이는 그림 모두, 종료 코드 = 넘침 · 가림 · 종이 크기가 달라진 수) · `element_shots`(속성 · 장갑 상성: 스테이지 카드 약점 · 타워 표지 · 관계도 창 · 전투 화살표 · 특별 1/2/3, `-- [wide] [lang=ko]`, 종료 코드 = 넘친 수) · `showdown_shots`(마지막 결전: 5:00 의 빛 → 보스만 남음 → 결과, `-- [wide] [lang=ko]`, 종료 코드 1 = 결전 · 승리 · 보스 이름 자리가 어긋남) · `sheet_shots`(로비 창 12개 × 언어 4개: 공식 커뮤니티 · 출석 · 일일 미션 · 이벤트 · 우편함 · 친구 초대 · 상점 · 랭킹 · 처음 동의 · 설정 · 구매 확인 · 계정(게스트 · 연결됨 · 고르기, 서버 모드의 설정 · 동의 창)) · `wing_shots`(빛 날개: 용사 × 여덟 방향, `-- review|battle|lobby|icon`, 어깨 자리는 `res://tools/wing_marks.tscn` 에서 선을 그어 정한다, docs/DESIGN_HERO_EQUIP.md 12장) · `aura_shots`(오로라 1 ~ 3단계 · 무기 강화의 빛 +5 · +9 · +15 · 용의 발톱 · 비늘 화면: `-- lobby|battle [quick] [용사] [weapon=무기] [wide] [lang=ko]`, `-- motion <용사> [stage=endless]` = 달리며 휘두르는 모습을 없음 · 1 · 2 · 3단계 나란히, docs/DESIGN_BOSS.md 8.1.1) · `enhance_shots`(강화 의식을 초당 30장으로: `--fixed-fps 30`, `-- weapon|hero [level=12] [용사] [weapon=무기] [wide]`) · `steam_shop`(스팀판 상점: 뽑기 · 재화, 가로 2 · 세로 1 크기 × 언어 4개, `-- <이름> [quick]`) · `endless_run`(무한 모드 한 판을 빨리 감아) · `night_shots`(긴 밤 전용 전장 · 여섯 시대의 시공의 틈: 갈라짐 → 열림 → 문지기 → 닫힘, `-- [map] [rift] [tall] [world=frost] [lang=ko]`, `rift gpu` = 틈이 그래픽 칩에 더하는 시간) · `tower_shots`(타워 탭, 부품 400개) · `gacha_shots`(뽑기 탭 · 연출) · `summon_shots`(소환 연출을 순간마다, `-- [wide] [lang=ko]`, 재료는 `python tools/art/bake_summon.py`) · `hud_shots` · `combat_shots` · `map_shots` · `verify_run`(자동 조종 한 판) · `sound_mix`(전투 소리 녹음 → `python tools/audio/mix_report.py`, docs/SOUND.md) · `boss_shots`(잿불룡 등장 → 패턴 → 결과, `-- [폴더] [용사] [높이] [언어] [clear|miss|idle] [motion|wide]`, wide = 가로 화면, 연속 촬영은 `--fixed-fps 24`와 `motion` 사용) · `boss_ready_shots`(보스 준비 화면) · `dragon_shots`(잿불룡 2D 관절과 15개 자세를 정면 · 왼쪽 · 오른쪽 · 확대 화면에서 확인) · `special_skill_shots`(스페셜 스킬 시안: 전투 기술 버튼 자리 · 기본 메달과 비교 · 빛 움직임 프레임) · `perf_stress`(성능 예산: 몬스터 수 · 동시 처치 · 폭풍 · 처음 하는 행동 · 처음 보는 구역의 셰이더 준비, 종료 코드 = 예산 초과 수) · `gpu_breakdown`(그래픽 칩 시간을 무리 · 바닥 셰이더 부분마다 나눠 재기) · `ground_ab`(바닥 셰이더를 고친 뒤 모양 A/B) · `occlusion_sweep`(용사가 나무 · 타워 뒤를 지날 때: 나무가 안 바뀌는지 · 깜빡이지 않는지 · 용사가 사라지지 않는지 · 뒤 느낌, 종료 코드 = 어긋난 수 — 투시 셰이더를 고치면 돌린다) · `tower_sweep`(타워가 어디서 봐도 그려지는지: 보스 모드에서 용사를 한 칸씩 옮기며, `-- --stage=forest_6 --props` = 나무 · 바위 앞뒤의 특별 타워, `--wide`) · `tower_cover`(타워가 숲에 묻히지 않는지: 지을 수 있는 자리마다 보이는 몫을 재기, `-- --stage=forest_8 [--wide] [--bare]`, 종료 코드 = 어긋난 자리 — 소품 · 명소 자리나 `TowerClearing` 을 고치면 돌린다) · `reward_shots`(결과 화면 보상 · 광고 2배 / 잭팟, 언어 4개 + 글자 넘침 검사) · `boss_march`(`--headless` 가능: 이야기 보스 20판의 첫 타격 시각 — 길 · 속도 · 보스 줄의 시각을 바꾸면 돌린다) · `ranking_shots`(랭킹 창: 보스 · 무한 모드 · 이야기 × 이번 주 · 역대 · 내 주변, 언어 4개 + 글자 넘침 검사) · `python tools/verify/stage_sweep.py`(스테이지 난이도). `leak_hunt`(`--headless` 가능: 화면을 되풀이해 여닫으며 남는 노드 · 객체를 이름까지, `-- [wide] [steam] <이름>`, 종료 코드 = 새는 화면 수) · `press_sweep`(`--headless` 가능: 모든 화면의 보이는 단추를 진짜 마우스 자리로 짚어 덮임 · 크기 0 · 화면 밖 · 이어진 일 없음을 찾는다, `-- [wide] [steam] [lang=ko] <이름>`, 종료 코드 = 어긋난 단추 수 — 화면 · 창을 새로 만들거나 배치를 바꾸면 돌린다) · `return_sweep`(창에 다녀오거나 화면을 돌린 뒤 로비가 하얗게 비지 않는지: 탭 다섯 × 창 열셋, `-- [wide] [탭]`, 종료 코드 = 어긋난 수 — 여러 화면이 함께 쓰는 그림을 놓는 곳을 고치면 돌린다) · `python tools/verify/ime_type.py`(진짜 한글 자판으로 입력 칸 시험, 사람이 PC 를 쓰지 않을 때만) · `stall_watch`(멈춤 찾기: 켜기 → 로비 → 탭 · 창 → 출전 · 보스 · 긴 밤을 돌며 화면이 멈춘 순간을 단계 이름으로, 들를 때마다 메모리도, `-- [wide] [loads] [hero=용사] [stage=판] [only=battle,tour,boss,night] [times=번]`, loads = 미리 읽기 목록 `arrival_cache.gd` 에서 빠진 파일, 종료 코드 = 60ms 넘게 멈춘 수 — 화면 · 전장을 새로 만들거나 그림 · 셰이더를 더하면 돌린다) · `memory_watch`(화면을 되풀이해 여닫고 그래픽 · 일반 메모리가 돌아오는지 MB 로, `-- [wide] [left] [rounds=8] <이름>`, left = 남은 큰 그림의 이름, 종료 코드 = 되풀이마다 1 MB 넘게 느는 화면 수) · `texture_list`(로비 · 전투가 그래픽 메모리에 올려 둔 그림을 큰 것부터, `-- lobby|battle [wide] [최소 MB]`). 무엇을 찍는지는 docs/POLISH.md.
- **폰 성능** (USB 디버깅 폰 + 디버그 빌드): `python tools/verify/android_perf.py frames 20 --battle`(실제 화면 프레임 · GPU 바쁨) · `lab 15 [--variants <셰이더 폴더>]`(PerfLab: 부분별 GPU ms · 바닥 셰이더 안들을 같은 판에서 비교). 화면을 덮는 셰이더는 PC 추론이 폰에 안 통한다 — 폰에서 한 가지씩 잰다 (docs/PERFORMANCE.md §1 · §2).
- 글자 표: `python tools/texts.py status|check|sync|export|import`.
- **개발자 모드**: `dev_run` 으로 켠 게임에서만 설정 창에 '개발자' 묶음이 생기고, 켜면 모든 챕터 · 스테이지가 열린다 (`Profile.dev_mode()`). 테스트 · verify 도구 · 출시 빌드에서는 늘 꺼져 있다.
- 그림 생성 (사용자의 구독 한도를 쓴다 — 새 묶음을 뽑기 전에 묻는다): `tools/art/gen_image.py` 가 공통 입구이고 엔진은 `--engine codex|agy` 또는 `GEN_IMAGE_ENGINE`. 한 번에 하나씩만 돌린다.
- 소리 생성 (사용자의 ElevenLabs 크레딧을 쓴다 — `plan` 으로 값을 보이고 새 묶음 전에 묻는다): `tools/audio/gen_sfx_eleven.py`(효과음) · `gen_voice_eleven.py`(용사 목소리) · `gen_music_eleven.py`(배경음악), 모두 plan → generate → process. 규칙 · 지금 든 것 · 남은 일은 docs/SOUND.md.

## 큰 구조

저장소 맨 위 = **게임(Godot 프로젝트, 뿌리)** · `server/`(게임 서버) · `web/`(5defense.com 웹사이트) · `docs/` · `tools/`. `server/` · `web/` 에는 `.gdignore` 가 있어 Godot 이 보지 않는다 (게임 내보내기에도 안 들어감). 웹은 `web/README.md`, 서버 운영은 docs/SERVER_OPS.md.

의존 방향은 `game → core` 뿐이다. `core/` 는 게임 내용을 모르는 공용 계층(장면 전환 `Router`, 로그 `GameLog`, 세이브 `SaveStore`, 풀, CSV)이고, 모듈끼리는 직접 부르지 않고 `Events` 신호로 소통한다. 자세한 것은 docs/ARCHITECTURE.md.

- **autoload 순서** (project.godot): `StartPicture`(켤 때 그림을 창 모양에 맞춘다, `game/app/start_picture.gd`) → `GameLog` → `Router` → `DevReload` → `Events` → `GameDB` → `Profile` → `Backend` → `Sfx` → `Pad`(게임패드: 메뉴는 커서, 전투는 용사). `GameDB` 는 `data/generated/*.json` 과 `balance.json` 을 읽어 모든 표 · 설정(`GameDB.bal("a.b", 기본값)`) · 글자(Translation)를 준다. `Profile` 은 `user://profile.json` (설정 · 재화 · 이야기 진행 · 장착).
- **장면 3개**: `boot` → `lobby` ⇄ `battle`. 전환은 `Router.goto(Routes.X, params)` 만 쓰고, 받는 쪽은 `enter(params)`.
- **화면은 전부 코드로 짓는다** (`.tscn` 은 뿌리 노드뿐). 로비 = `game/app/lobby.gd` 가 탭 페이지(`game/app/pages/*.gd`)를 끼우고, 전투 = `game/battle/battle.gd` 가 모듈을 조립하며 승패 · 상태 머신을 혼자 가진다. HUD(`game/ui/hud.gd` 가 `game/ui/hud/*` 조각을 조립)는 `Events` 만 듣는다.
- **서버와 나누기** (docs/SERVER.md): 재화 · 보유 · 진행을 바꾸는 요청은 화면이 직접 하지 않고 `Backend` 로 (lint `server-boundary`). `backend.mode` local = 폰 안 / http = `server/` (Node · PostgreSQL, Akamai 오사카). 뽑기 · 강화 규칙을 고치면 `server/src/rules` 도 같이.
- **데이터 한 방향**: `data/source/*.csv` + `data/schema.json` → 빌드 → `data/generated/` (커밋함, CI 가 CSV 와 일치하는지 확인) → `GameDB`. 표를 추가하면 schema(참조되는 표보다 뒤) · CSV · `GameDB` 로더 · `.csv.import`(importer="keep") 를 같이.
- **그림은 "있으면 그림, 없으면 도형"**: UI 세트(`UiTheme.skin_or`, `art/ui/kit*/` + kit.json), 아이콘(`IconView`), 이야기 화면(`StoryArt`), 탑 부품(`TowerArt`, parts.json), 용사 세 겹(`HeroRig` · `EquipPose`, rig.json), 스킬 아이콘(`SkillArt`, art/skills/prompts.json → `tools/art/gen_skills.py`). 그래서 그림 목록 ↔ 파일 ↔ 코드가 쓰는 이름을 lint 가 맞춰 본다 (`ui-kit` · `story-art` · `sfx` · `hero-rig` · `texts` · `skill-art`).
  생성 지시문은 그림 옆의 json (`art/ui/prompts.json`, `art/story/prompts.json`, `art/sprites/raw/body_prompts.json`, `art/skills/prompts.json`) 에 있고, `tools/art/gen_*.py` · `hero_*.py` · `rig_heroes.py` 가 생성 → 자르기 → 검수 → 게임용 파일까지 만든다.
- **소리는 신호를 듣고 이름으로**: `Sfx` 가 `Events` · `Router` 를 듣고 틀며 (화면 쪽은 `Sfx.play("이름")`), 이름이 표의 id 를 따른다 (`atk_<무기 종류>` · `kill_<몬스터>` · `skill_<스킬>` · `vo_<줄>_<용사>`). 배경음악은 `Sfx.music` (`MusicPlayer`) 이 장면 · 보스 · 승패를 따라 바꾼다. 목록은 `data/config/sfx.json` · `music.json` (lint `sfx` · `music`).
- **로비 테두리 규칙**: 정보 = 양피지 판(`panel`) / 고르는 것 = 남색 칸(`tab_cell`, 고르면 `tab_cell_active`) / 걸러 보기 = 알약(`chip` · `chip_active`) / 실행 = 버튼. 위에 뜨는 창은 전투의 결과 창과 같은 손그림 금장식(`SideSkin.mount` · `Opt.action` · `Plate`, docs/DESIGN.md 「로비 창」). 설정 · 가이드북은 용사 · 무기 · 타워와 같은 펼친 책이다 (`BookSheet` · `PaperForm`, 「설정 책」).

## 걸리기 쉬운 곳

- **새 `class_name` 스크립트 · 새 그림은 `--import` 를 돌려야** 다른 스크립트와 실행 중인 게임이 안다. 안 돌리면 "Identifier not found" 나 빈 화면이 된다. 컴파일 검사(`tests/compile_all.gd`)도 마찬가지다.
- **CSV 를 새로 만들면 Godot 이 번역 파일로 가져온다** → `*.translation` 을 지우고 `<이름>.csv.import` 를 다른 CSV 것처럼 `importer="keep"` 으로 (lint `csv-import`).
- **`_draw()` 안에서 `load()` 한 텍스처는 붙들어 둔다**: 지역 변수로만 받으면 그리기 전에 풀려 흰 네모가 된다 (`StoryArt` · `PartGrid` 는 캐시를 둔다).
- **보조 글꼴은 줄 높이를 키운다**: 일본어 · 중국어 글꼴은 그 언어에서만 붙인다 (`UiTheme.font_for`). 글 길이가 달라도 배치가 움직이지 않게 칸은 고정하고 글자 크기를 줄인다 (`BattlePage.fit_font`).
- **마물을 찾을 때는 `Foes`** (`within` · `ranked` · `nearest`)를 쓴다. 그룹을 직접 훑지 않는다 (docs/PERFORMANCE.md §1).
- **화면을 흔들거나 크게 번쩍이는 연출**은 세기에 `Calm.shake()` · `Calm.light()` 를 곱한다 (설정 「흔들림 · 번쩍임 줄이기」).
- **로비 화면 · 전장 물건을 새로 만들면 `Slices.build([단계, …])` 로 나눠 짓고, 새 그림 · 셰이더는 `arrival_cache.gd` 의 미리 읽기 목록에 넣는다**: 빠지면 로딩 화면이 멈춘다 (docs/PERFORMANCE.md §1.25 ~ 27, `stall_watch -- loads` 가 찾아 준다).
- **게임 로직에 `await` 를 쓰지 않는다** (lint `no-await`): 연출은 시간 변수 + `_process` 로 한다 (`StageMap.celebrate`, `tower_bond.gd`). 테스트 · verify 도구에서는 써도 된다.
- 셸에서 파이썬 heredoc 으로 `.gd` 를 고치면 `\n` · `\\` 가 깨지기 쉽다 → 패치 스크립트를 파일로 써서 실행하거나 Edit 를 쓴다. 줄 끝은 LF (`.gitattributes`): 파이썬으로 쓸 때는 바이트로 쓰거나 `newline="\n"`.
- **`dev_run` 의 자동 반영은 장면만 다시 들어간다**: `Sfx` 처럼 켤 때 한 번 읽는 autoload 의 입력(`sfx.json` · `music.json` · 소리 파일)을 바꿨으면 게임을 다시 켜야 들린다.
- **다른 Claude 세션이 같은 작업 트리를 동시에 고칠 때가 많다**: 읽은 뒤 파일이 바뀌어 있으면 되돌리지 말고 다시 읽는다. 커밋에 남의 작업이 섞이므로 범위를 사용자에게 묻는다.
- 커밋은 사용자가 요청할 때만 한다. `evidence/` · `art/build/` 는 git 에 넣지 않는다.

## 문서 지도

| 알고 싶은 것 | 문서 |
|---|---|
| 코드 구조 · 예외 처리 원칙 | docs/ARCHITECTURE.md |
| **밸런스 디렉터 지침서** (스테이지마다의 질문 · 예산 · 규칙 · 순서) · 기록. 에이전트 `balance-director` | docs/BALANCE.md, docs/BALANCE_LOG.md |
| 성능 예산 · 측정 · 커질 때 무엇을 (몬스터 · 필살기 · 이펙트 · 텍스처) | docs/PERFORMANCE.md |
| 갤럭시 S20+ 렉 · 프레임 최적화 기록 (2026-12-16~17: 원인 · 한 일 · 버그 · 남은 일) | docs/S20_OPTIMIZATION_2026-12.md |
| **출시 준비 현황** (로그인 · 결제 · 쿠폰 · 영상 · 대시보드 · 남은 일 · 비밀 값 위치) | docs/LAUNCH.md |
| **지금 상태 · 이어서 할 일 · 디자이너팀 지침** (2026-12-27, 출시 2027-01-15) | docs/HANDOFF_2026-12-27.md |
| **안드로이드 출시** (사업자 계정 전환 · 업로드 키 · 서비스 계정 · 앱 콘텐츠 답 · 결제 시험 · 차례) | docs/PLAYSTORE.md |
| **아이폰 출시** (App Store Connect 에 넣을 글 · 상품 · 설문 답, 사람이 할 일, 올릴 파일 만들기) | docs/APPSTORE.md |
| 다음에 이어 할 일 (작업지시서: 결정 · 성능 · CI · 기기 측정) | docs/WORK_ORDER.md |
| 가로 모드 · 스팀 · 능력치 합산 규칙 · 패시브 공명 (2026-12-21~22: 한 일 · 남은 일 · 커밋 범위) | docs/LANDSCAPE_AND_STATS_2026-12.md |
| 스팀판 · 체험판 (다른 점 · 내보내기 · 상점 문구 4개 언어 · 그림 규격 · 등록 순서) | docs/STEAM.md |
| **이어서 할 일** (2026-12-23: 가격 · 스팀 체험판 · 가로 화면 거리 · 판마다 나아가는 이야기, 커밋 범위) | docs/STEAM_STORY_2026-12.md |
| lint 규칙 전체 | docs/QUALITY.md |
| 완성도 점수판 · 증거 도구 · 숫자로 조정하는 곳 | docs/POLISH.md |
| **처음 온 사람 안내 「수련원 공책」 · 「방 둘러보기」 · 「가이드북」** (수업 열 장의 순서 · 원칙 · 방마다 비추는 곳 · 책의 열한 장이 열리는 때 · 더하는 법) | docs/ONBOARDING.md |
| 글자 표 · 언어 4개 · 번역 절차 | docs/TEXT_SYSTEM.md, docs/GLOBAL_OPS.md |
| 전투 HUD 배치 · HUD 코드 나눔 | docs/HUD_LAYOUT.md |
| 소리 규칙 「온빛 소리」 · ElevenLabs 로 효과음 · 용사 목소리 · 배경음악 만들기 · 고르기 | docs/SOUND.md |
| 용사 그림(몸 · 얼굴 · 무기) · 달리기 · 방향 공격 도구 | docs/DESIGN_HERO_EQUIP.md |
| 탑 조립 · 부품 · 조합 | docs/DESIGN_TOWER_CRAFT.md |
| **속성 14개 · 장갑 5종의 상성** (관계도 · 균형 규칙 · 속성 늘리는 법) | docs/DESIGN_ELEMENTS.md |
| 게임 규칙 · 전투 상태 | docs/DESIGN.md, docs/STATE_CHART.md (기획서 원본: `5min_g.txt`) |
| **업데이트** (끊김 없는 배포 · 되돌리기 · 심사 없는 데이터 패치 · 공지 · 새 버전 알림 · 점검 예약) | docs/UPDATES.md |
| 디스코드 커뮤니티 (만들기 · 열기 · 웹훅) · 소셜 계정 (X · 페이스북 · 인스타그램 · 스레드) | docs/COMMUNITY.md |
| 게임 서버 · API · DB · Akamai 배포 | docs/SERVER.md |
| 서버 운영 (구성 · 안전장치 · 백업 · 감시 · 장애 대응, `tools/server.sh`) | docs/SERVER_OPS.md |
| 무한 모드 「긴 밤」 설계 (고리 · 주간 랭킹 · 보상) | docs/DESIGN_ENDLESS.md |
| 랭킹 (보스 타임어택 · 무한 모드 · 별, 이번 주 / 역대 · 부정 기록 방지 · 닉네임 금칙어 · 운영자 숨기기) | docs/RANKING.md |
| 결과 화면 보상 · 광고 보고 2배 / 잭팟 3배 (규칙 · 한 번만 · 가짜 광고 · 실제 SDK 붙이기) | docs/ADS.md |
| 보스 모드 「메아리 골짜기」 · 잿불룡 (2D 원화와 관절 · 해와 달 발판 · 역린 · 정산 · 구현 현황) | docs/DESIGN_BOSS.md |
| 3장 물길 섬마을 · 4장 잿빛 성의 땅 (판마다의 자리 · 마물 15종 · 새 전장을 더할 때 빠뜨리기 쉬운 것) | docs/DESIGN_CASTLE.md |
| 세계관 · 줄거리 · 인물 · 마물 설정 (옵시디언 볼트, 시작은 `00 홈.md`, 줄거리의 기준은 `시놉시스.md`, 이름의 네 언어 표기는 `이름 사전.md`) | docs/world/ |
