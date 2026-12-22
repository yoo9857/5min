# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

《5분만 버텨!》 — Godot **4.7.2-stable** (`.godot-version`) 세로 화면(720×1280) 액션 디펜스. GDScript 만 쓴다.

## 작업 규칙

기계로 강제되는 규칙은 여기 적지 않는다 → `python tools/lint.py`, 엄격 컴파일, 테스트가 알려준다 (목록: docs/QUALITY.md).

- 변경 후 순서: 데이터 빌드 → `python tools/lint.py` → `bash tools/check_scripts.sh <godot>` → 테스트. 게임 동작이 바뀌면 `tools/verify` 로 증거를 남기고 스크린샷을 직접 본다.
- 같은 실수를 두 번 교정했다면 이 파일에 문장을 보태지 말고 lint 규칙이나 테스트로 만든다.
- 수치는 코드에 쓰지 않는다: 표는 `data/source/*.csv`(+schema.json), 설정은 `data/config/balance.json`. `data/generated/` 는 직접 수정 금지.
- 화면 글자는 코드에 쓰지 않는다: `data/source/texts.csv` 에 넣고 `T.t("키")` (docs/TEXT_SYSTEM.md).
- 상태가 늘면 `TRANSITIONS`, docs/STATE_CHART.md, 테스트를 함께 바꾼다.

## 명령

`<godot>` = Godot 4.7.2 콘솔 실행 파일. PATH 에 없으면 전체 경로를 준다.

```bash
<godot> --headless --path . --script res://tools/build_data.gd      # CSV → data/generated/*.json (CSV 를 고쳤으면 먼저, `-- --check` 면 쓰지 않고 검증만)
<godot> --headless --path . --import                                # 새 그림 · 새 class_name 스크립트를 등록 (아래 "걸리기 쉬운 곳")
python tools/lint.py                                                # 프로젝트 규칙 (docs/QUALITY.md)
bash tools/check_scripts.sh <godot>                                 # 모든 .gd 를 경고 = 오류로 컴파일
<godot> --headless --path . res://tests/test_runner.tscn            # 테스트 전부 (약 20초, 종료 코드 = 실패 수)
python tools/dev_run.py --godot <godot> [--server https://api.5defense.com]   # 게임 실행 + 파일을 고치면 자동 반영 (--server = 서버 모드: 구글 로그인 · 계정 잇기 시험)
cd server && npm test                                               # 게임 서버 테스트 (메모리 PostgreSQL) · npm run typecheck · npm run dev
python tools/verify/server_e2e.py --godot <godot>                   # 서버를 띄우고 게임의 http Backend 로 끝까지
<godot> --headless --path . res://tools/web_rates.tscn               # 뽑기 표 · 시즌 · 천장을 고쳤으면 웹사이트 확률 페이지 다시 만들기 (안 하면 테스트 실패)
bash tools/server.sh status|deploy <브랜치>|logs|backup           # 게임 서버 운영 (docs/SERVER_OPS.md)
python web/check.py                                                 # 웹사이트 검사 (번역 키 · 링크 · --release 면 TODO)
bash tools/ios_run.sh <godot>                                       # 연결된 아이폰에 빌드 · 설치 · 실행 (Xcode 에 Apple ID 로그인 필요)
```

- iOS: 공식 템플릿의 시뮬레이터 엔진은 x86_64 뿐이라 Apple Silicon 의 iOS 시뮬레이터에서는 못 돌린다 → 실제 아이폰으로 본다.
- 테스트 하나만 돌리는 기능은 없다. `tests/test_runner.gd` 한 파일의 `_ready()` 가 `test_*` 함수를 차례로 부른다 → 출력에서 그 테스트 이름으로 걸러 본다 (`... | grep -E "FAIL|결과|<이름>"`).
- 화면 증거 (창이 필요하므로 `--headless` 없이): `<godot> --path . res://tools/verify/<도구>.tscn` → `evidence/<도구>_<시각>/` 에 PNG + `summary.json`.
  도구: `story_shots`(로비 · 언어 4개) · `sheet_shots`(로비 창 11개 × 언어 4개: 출석 · 일일 미션 · 이벤트 · 우편함 · 친구 초대 · 상점 · 랭킹 · 처음 동의 · 설정 · 구매 확인 · 계정(게스트 · 연결됨 · 고르기, 서버 모드의 설정 · 동의 창)) · `endless_run`(무한 모드 한 판을 빨리 감아) · `tower_shots`(타워 탭, 부품 400개) · `gacha_shots`(뽑기 탭 · 연출) · `hud_shots` · `combat_shots` · `map_shots` · `verify_run`(자동 조종 한 판) · `sound_mix`(전투 소리 녹음 → `python tools/audio/mix_report.py`, docs/SOUND.md) · `boss_shots`(잿불룡 등장 → 패턴 → 결과, `-- [폴더] [용사] [높이] [언어] [clear|miss|idle] [motion|wide]`, wide = 가로 화면, 연속 촬영은 `--fixed-fps 24`와 `motion` 사용) · `boss_ready_shots`(보스 준비 화면) · `dragon_shots`(잿불룡 2D 관절과 15개 자세를 정면 · 왼쪽 · 오른쪽 · 확대 화면에서 확인) · `special_skill_shots`(스페셜 스킬 시안: 전투 기술 버튼 자리 · 기본 메달과 비교 · 빛 움직임 프레임) · `perf_stress`(성능 예산: 몬스터 수 · 동시 처치 · 폭풍 · 처음 하는 행동 · 처음 보는 구역의 셰이더 준비, 종료 코드 = 예산 초과 수) · `gpu_breakdown`(그래픽 칩 시간을 무리 · 바닥 셰이더 부분마다 나눠 재기) · `ground_ab`(바닥 셰이더를 고친 뒤 모양 A/B) · `occlusion_sweep`(용사가 나무 · 타워 뒤를 지날 때: 나무가 안 바뀌는지 · 깜빡이지 않는지 · 용사가 사라지지 않는지 · 뒤 느낌, 종료 코드 = 어긋난 수 — 투시 셰이더를 고치면 돌린다) · `reward_shots`(결과 화면 보상 · 광고 2배 / 잭팟, 언어 4개 + 글자 넘침 검사) · `ranking_shots`(랭킹 창: 보스 · 무한 모드 · 이야기 × 이번 주 · 역대 · 내 주변, 언어 4개 + 글자 넘침 검사) · `python tools/verify/stage_sweep.py`(스테이지 난이도). 무엇을 찍는지는 docs/POLISH.md.
- **폰 성능** (USB 디버깅 폰 + 디버그 빌드): `python tools/verify/android_perf.py frames 20 --battle`(실제 화면 프레임 · GPU 바쁨) · `lab 15 [--variants <셰이더 폴더>]`(PerfLab: 부분별 GPU ms · 바닥 셰이더 안들을 같은 판에서 비교). 화면을 덮는 셰이더는 PC 추론이 폰에 안 통한다 — 폰에서 한 가지씩 잰다 (docs/PERFORMANCE.md §1 · §2).
- 글자 표: `python tools/texts.py status|check|sync|export|import`.
- **개발자 모드**: `dev_run` 으로 켠 게임에서만 설정 창에 '개발자' 묶음이 생기고, 켜면 모든 챕터 · 스테이지가 열린다 (`Profile.dev_mode()`). 테스트 · verify 도구 · 출시 빌드에서는 늘 꺼져 있다.
- 그림 생성 (사용자의 구독 한도를 쓴다 — 새 묶음을 뽑기 전에 묻는다): `tools/art/gen_image.py` 가 공통 입구이고 엔진은 `--engine codex|agy` 또는 `GEN_IMAGE_ENGINE`. 한 번에 하나씩만 돌린다.
- 소리 생성 (사용자의 ElevenLabs 크레딧을 쓴다 — `plan` 으로 값을 보이고 새 묶음 전에 묻는다): `tools/audio/gen_sfx_eleven.py`(효과음) · `gen_voice_eleven.py`(용사 목소리) · `gen_music_eleven.py`(배경음악), 모두 plan → generate → process. 규칙 · 지금 든 것 · 남은 일은 docs/SOUND.md.

## 큰 구조

저장소 맨 위 = **게임(Godot 프로젝트, 뿌리)** · `server/`(게임 서버) · `web/`(5defense.com 웹사이트) · `docs/` · `tools/`. `server/` · `web/` 에는 `.gdignore` 가 있어 Godot 이 보지 않는다 (게임 내보내기에도 안 들어감). 웹은 `web/README.md`, 서버 운영은 docs/SERVER_OPS.md.

의존 방향은 `game → core` 뿐이다. `core/` 는 게임 내용을 모르는 공용 계층(장면 전환 `Router`, 로그 `GameLog`, 세이브 `SaveStore`, 풀, CSV)이고, 모듈끼리는 직접 부르지 않고 `Events` 신호로 소통한다. 자세한 것은 docs/ARCHITECTURE.md.

- **autoload 순서** (project.godot): `GameLog` → `Router` → `DevReload` → `Events` → `GameDB` → `Profile` → `Backend` → `Sfx`. `GameDB` 는 `data/generated/*.json` 과 `balance.json` 을 읽어 모든 표 · 설정(`GameDB.bal("a.b", 기본값)`) · 글자(Translation)를 준다. `Profile` 은 `user://profile.json` (설정 · 재화 · 이야기 진행 · 장착).
- **장면 3개**: `boot` → `lobby` ⇄ `battle`. 전환은 `Router.goto(Routes.X, params)` 만 쓰고, 받는 쪽은 `enter(params)`.
- **화면은 전부 코드로 짓는다** (`.tscn` 은 뿌리 노드뿐). 로비 = `game/app/lobby.gd` 가 탭 페이지(`game/app/pages/*.gd`)를 끼우고, 전투 = `game/battle/battle.gd` 가 모듈을 조립하며 승패 · 상태 머신을 혼자 가진다. HUD(`game/ui/hud.gd` 가 `game/ui/hud/*` 조각을 조립)는 `Events` 만 듣는다.
- **서버와 나누기** (docs/SERVER.md): 재화 · 보유 · 진행을 바꾸는 요청은 화면이 직접 하지 않고 `Backend` 로 (lint `server-boundary`). `backend.mode` local = 폰 안 / http = `server/` (Node · PostgreSQL, Akamai 오사카). 뽑기 · 강화 규칙을 고치면 `server/src/rules` 도 같이.
- **데이터 한 방향**: `data/source/*.csv` + `data/schema.json` → 빌드 → `data/generated/` (커밋함, CI 가 CSV 와 일치하는지 확인) → `GameDB`. 표를 추가하면 schema(참조되는 표보다 뒤) · CSV · `GameDB` 로더 · `.csv.import`(importer="keep") 를 같이.
- **그림은 "있으면 그림, 없으면 도형"**: UI 세트(`UiTheme.skin_or`, `art/ui/kit*/` + kit.json), 아이콘(`IconView`), 이야기 화면(`StoryArt`), 탑 부품(`TowerArt`, parts.json), 용사 세 겹(`HeroRig` · `EquipPose`, rig.json), 스킬 아이콘(`SkillArt`, art/skills/prompts.json → `tools/art/gen_skills.py`). 그래서 그림 목록 ↔ 파일 ↔ 코드가 쓰는 이름을 lint 가 맞춰 본다 (`ui-kit` · `story-art` · `sfx` · `hero-rig` · `texts` · `skill-art`).
  생성 지시문은 그림 옆의 json (`art/ui/prompts.json`, `art/story/prompts.json`, `art/sprites/raw/body_prompts.json`, `art/skills/prompts.json`) 에 있고, `tools/art/gen_*.py` · `hero_*.py` · `rig_heroes.py` 가 생성 → 자르기 → 검수 → 게임용 파일까지 만든다.
- **소리는 신호를 듣고 이름으로**: `Sfx` 가 `Events` · `Router` 를 듣고 틀며 (화면 쪽은 `Sfx.play("이름")`), 이름이 표의 id 를 따른다 (`atk_<무기 종류>` · `kill_<몬스터>` · `skill_<스킬>` · `vo_<줄>_<용사>`). 배경음악은 `Sfx.music` (`MusicPlayer`) 이 장면 · 보스 · 승패를 따라 바꾼다. 목록은 `data/config/sfx.json` · `music.json` (lint `sfx` · `music`).
- **로비 테두리 규칙**: 정보 = 양피지 판(`panel`) / 고르는 것 = 남색 칸(`tab_cell`, 고르면 `tab_cell_active`) / 걸러 보기 = 알약(`chip` · `chip_active`) / 실행 = 버튼.

## 걸리기 쉬운 곳

- **새 `class_name` 스크립트 · 새 그림은 `--import` 를 돌려야** 다른 스크립트와 실행 중인 게임이 안다. 안 돌리면 "Identifier not found" 나 빈 화면이 된다. `check_scripts.sh` 는 스크립트를 따로따로 컴파일해서 autoload 이름을 모른다 → 새 autoload 를 만들면 그 스크립트의 허용 목록에 이름을 넣는다.
- **CSV 를 새로 만들면 Godot 이 번역 파일로 가져온다** → `*.translation` 을 지우고 `<이름>.csv.import` 를 다른 CSV 것처럼 `importer="keep"` 으로 (lint `csv-import`).
- **`_draw()` 안에서 `load()` 한 텍스처는 붙들어 둔다**: 지역 변수로만 받으면 그리기 전에 풀려 흰 네모가 된다 (`StoryArt` · `PartGrid` 는 캐시를 둔다).
- **보조 글꼴은 줄 높이를 키운다**: 일본어 · 중국어 글꼴은 그 언어에서만 붙인다 (`UiTheme.font_for`). 글 길이가 달라도 배치가 움직이지 않게 칸은 고정하고 글자 크기를 줄인다 (`BattlePage.fit_font`).
- **게임 로직에 `await` 를 쓰지 않는다** (lint `no-await`): 연출은 시간 변수 + `_process` 로 한다 (`StageMap.celebrate`, `ComboFx`). 테스트 · verify 도구에서는 써도 된다.
- 셸에서 파이썬 heredoc 으로 `.gd` 를 고치면 `\n` · `\\` 가 깨지기 쉽다 → 패치 스크립트를 파일로 써서 실행하거나 Edit 를 쓴다. 줄 끝은 LF (`.gitattributes`): 파이썬으로 쓸 때는 바이트로 쓰거나 `newline="\n"`.
- **`dev_run` 의 자동 반영은 장면만 다시 들어간다**: `Sfx` 처럼 켤 때 한 번 읽는 autoload 의 입력(`sfx.json` · `music.json` · 소리 파일)을 바꿨으면 게임을 다시 켜야 들린다.
- **다른 Claude 세션이 같은 작업 트리를 동시에 고칠 때가 많다**: 읽은 뒤 파일이 바뀌어 있으면 되돌리지 말고 다시 읽는다. 커밋에 남의 작업이 섞이므로 범위를 사용자에게 묻는다.
- 커밋은 사용자가 요청할 때만 한다. `evidence/` · `art/build/` 는 git 에 넣지 않는다.

## 문서 지도

| 알고 싶은 것 | 문서 |
|---|---|
| 코드 구조 · 예외 처리 원칙 | docs/ARCHITECTURE.md |
| 성능 예산 · 측정 · 커질 때 무엇을 (몬스터 · 필살기 · 이펙트 · 텍스처) | docs/PERFORMANCE.md |
| 갤럭시 S20+ 렉 · 프레임 최적화 기록 (2026-12-16~17: 원인 · 한 일 · 버그 · 남은 일) | docs/S20_OPTIMIZATION_2026-12.md |
| **출시 준비 현황** (로그인 · 결제 · 쿠폰 · 영상 · 대시보드 · 남은 일 · 비밀 값 위치) | docs/LAUNCH.md |
| 다음에 이어 할 일 (작업지시서: 결정 · 성능 · CI · 기기 측정) | docs/WORK_ORDER.md |
| 가로 모드 · 스팀 · 능력치 합산 규칙 · 패시브 공명 (2026-12-21~22: 한 일 · 남은 일 · 커밋 범위) | docs/LANDSCAPE_AND_STATS_2026-12.md |
| lint 규칙 전체 | docs/QUALITY.md |
| 완성도 점수판 · 증거 도구 · 숫자로 조정하는 곳 | docs/POLISH.md |
| 글자 표 · 언어 4개 · 번역 절차 | docs/TEXT_SYSTEM.md, docs/GLOBAL_OPS.md |
| 전투 HUD 배치 · HUD 코드 나눔 | docs/HUD_LAYOUT.md |
| 소리 규칙 「온빛 소리」 · ElevenLabs 로 효과음 · 용사 목소리 · 배경음악 만들기 · 고르기 | docs/SOUND.md |
| 용사 그림(몸 · 얼굴 · 무기) · 달리기 · 방향 공격 도구 | docs/DESIGN_HERO_EQUIP.md |
| 탑 조립 · 부품 · 조합 | docs/DESIGN_TOWER_CRAFT.md |
| 게임 규칙 · 전투 상태 | docs/DESIGN.md, docs/STATE_CHART.md (기획서 원본: `5min_g.txt`) |
| 게임 서버 · API · DB · Akamai 배포 | docs/SERVER.md |
| 서버 운영 (구성 · 안전장치 · 백업 · 감시 · 장애 대응, `tools/server.sh`) | docs/SERVER_OPS.md |
| 무한 모드 「긴 밤」 설계 (고리 · 주간 랭킹 · 보상) | docs/DESIGN_ENDLESS.md |
| 랭킹 (보스 타임어택 · 무한 모드 · 별, 이번 주 / 역대 · 부정 기록 방지 · 닉네임 금칙어 · 운영자 숨기기) | docs/RANKING.md |
| 결과 화면 보상 · 광고 보고 2배 / 잭팟 3배 (규칙 · 한 번만 · 가짜 광고 · 실제 SDK 붙이기) | docs/ADS.md |
| 보스 모드 「메아리 골짜기」 · 잿불룡 (2D 원화와 관절 · 해와 달 발판 · 역린 · 정산 · 구현 현황) | docs/DESIGN_BOSS.md |
| 세계관 · 줄거리 · 인물 · 마물 설정 (옵시디언 볼트, 시작은 `00 홈.md`) | docs/world/ |
