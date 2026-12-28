# 작업지시서: 다음에 이어 할 일

작성 2026-12-15 (커밋 `6275d43` 다음).
이어서 작업하는 세션은 위에서부터 차례로 진행한다. 끝난 항목은 이 문서에서 지우고, 결과는 docs/PERFORMANCE.md §4 에 "전 → 후" 로 남긴다.
배경 (원칙 · 도구 · 예산 · 측정 기록): docs/PERFORMANCE.md. HUD 조각 구조: docs/HUD_LAYOUT.md 「코드 나눔」.

> **2026-12-25 인계 (다른 컴퓨터에서 이어 할 때 먼저 읽는다)**
> - 한 일: 신의 축복 창 · 계정에 하나뿐인 타격 축복 · 무기 강화 의식 · 상단 금테 재화 판 · 천둥 연사 너프 (docs/DESIGN_BOSS.md 8.1.1, docs/BALANCE_LOG.md). 가지 규칙은 docs/QUALITY.md 「가지와 main 을 지키는 순서」.
> - 남은 일: ① 갤럭시 S20+ 에서 새 빛(오로라 · 타격 축복 · 여는 연출)의 프레임 재기 (docs/PERFORMANCE.md) ② 오로라 · 발톱 · 비늘 아이콘은 임시 그림, 사용자가 나중에 바꾼다 ③ 게임 서버 배포: 운영에는 마이그레이션 001 ~ 010 · 017 만 있다 (022 = 무기 오로라 환불). **배포는 사용자가 말할 때만** ④ 배포 뒤에 `release/consent-clear-gift` 지우기 ⑤ `python tools/release_check.py` 가 막는 것.
> - 사용자가 정한 것: 창의 용사는 정면만 보고 서 있다 · 가는 선으로 그린 칸이나 코드로 그린 아이콘은 쓰지 않는다 · 전투 효과는 진짜 전투 화면 크기로 보고 판단한다 · 커밋과 배포는 말할 때만.
> - git 에 없는 것: `evidence/` · `art/build/` · 서버 열쇠(docs/LAUNCH.md 의 위치 표) · Godot 실행 파일 (`.godot-version`). 새로 받으면 `--import` 를 먼저 돌린다.

> 2026-12-23 추가: 가격 · 스팀 · 이야기 작업은 docs/STEAM_STORY_2026-12.md 부터 읽는다.

> 2026-12-22 추가: 가로 모드 · 스팀 · 능력치 체계 작업의 남은 일과 커밋 범위는 docs/LANDSCAPE_AND_STATS_2026-12.md 「3. 남은 일」.

## 0. 시작할 때 (10분)

```bash
git switch main && git pull                                   # 일을 시작할 때 feature/<하는 일> 을 딴다 (docs/QUALITY.md)
<godot> --headless --path . --import
python tools/lint.py                                          # 기대: 위반 4건 (1-1) + i18n 안내 한 줄 (1-3)
bash tools/check_scripts.sh <godot>                           # 기대: 통과
python tools/test.py all                                      # 기대: 모두 통과
<godot> --path . res://tools/verify/perf_stress.tscn          # 기대: 종료 코드 0 (창 필요, 약 30초)
```

- 다른 Claude 세션이 이 저장소를 동시에 고칠 때가 많다. 시작하기 전에 `git status` 와 `git log -5` 를 보고, 지금 다른 작업이 돌고 있는지 사용자에게 확인한다. `dev_run` 은 한 번에 하나만 띄운다.
- 결과가 위 "기대" 와 다르면 그 자리에서 멈추고 원인부터 찾는다. 다른 세션이 바꾼 것인지는 `git log` 로 본다.

### 마지막으로 잰 값

2026-12-15 21:01 측정 (Ryzen 5 5600X · RTX 3060 · Mobile 렌더러 · 마법사). 출처 `evidence/perf_stress_2026-12-15_210107/summary.json`.

| 항목 | 값 | 상한 (gate) |
|---|---|---|
| crowd 220마리 | 평균 2.1 · p95 3.3 · 최악 7.0ms · 그리기 726 · **노드 1099** | 그리기 800 · 노드 1100 |
| storm (타워 12 · 원형 사격) | p95 6.3 · 최악 15ms · 그리기 868 · 노드 1416 | 최악 60 · 950 · 1450 |
| mass_kill 72마리 | 5.2ms | 25 |
| 창 열기: 처음 더 드는 시간 · 다시 열 때 | 전투 정보 21.7 · 22.5 / 보급 카드 11.4 · 15.3 / 일시정지 13.1 · 7.2ms | 30 · 40 |
| 텍스처 | 로비를 거친 전투 150.7MB · 로비 탭 최대 180.8MB (뽑기) | 175 · 220 |

## 1. 먼저 처리할 것: 작은 일과 결정

### 1-1. (끝남) 린트 `ui-kit` 위반 4건 — 지금 린트 위반 0건

- **무엇**: `art/ui/prompts.json` 과 `art/ui/kit_battle/kit.json` 의 `rampart` · `niche` · `niche_lit` · `gate` 를 쓰는 코드가 없다. 다른 세션이 설치 판을 새로 디자인하면서(`game/ui/hud/build_rail.gd` · `build_slot.gd` · `build_frame.gdshader` · `build_copy.gd`) 옛 테두리 그림을 더는 쓰지 않게 됐는데, 그 세션이 중간에 멈췄다.
- **영향**: CI 의 첫 단계가 린트라서, 이대로 main 에 합치거나 PR 을 열면 CI 가 실패한다.
- **사용자에게 물을 것**: "새 설치 판 디자인을 확정할까요?"
  - **확정하면**: 두 json 에서 네 항목을 지우고, `art/ui/kit_battle/{rampart,niche,niche_lit,gate}.png` 와 각 `.import` 도 지운다. 설치 판은 `build_bar_shots` · `hud_shots` 로 찍어 눈으로 확인한다.
  - **디자인을 이어 가면**: 그 작업을 마칠 때 같이 정리한다. 그때까지 main 에 합치지 않는다.
- **끝난 기준**: `python tools/lint.py` 의 위반이 0건.

### 1-2. (끝남, 2026-12-23) 노드 상한 — 미리 지어 둔 타워는 `warm_nodes` 로 따로 센다

- **왜 문제인가**: 상한 1100 은 노드가 1003 일 때 정했다. 그 뒤 `Battle.warm_tower_art` 가 덱의 타워를 숨긴 채 미리 지어 두는 `WarmTowers` 를 넣으면서 노드가 늘었고, 지금은 매번 1099 가 나온다. 그래서 덱에 특별 타워가 하나만 늘어도 몬스터 수와 상관없이 crowd 예산이 실패한다.
- **먼저 확인**: `WarmTowers` 아래 노드 수를 세어서, 늘어난 약 96개가 정말 이것 때문인지 본다.
- **권장**: perf_stress 가 `WarmTowers` 아래 노드 수를 따로 `warm_nodes` 로 기록한다. crowd · storm 의 `nodes` 는 그 수를 뺀 값으로 비교한다. 그러면 몬스터 수에 따라 늘어나는 노드만 지킨다. `warm_nodes` 에는 따로 상한을 둔다 (덱 크기 × 타워 하나의 노드 수 기준).
- **대안**: 상한을 1200 으로 올린다. 이때 이유를 `perf_budget.json` 의 주석과 PERFORMANCE.md §3 에 함께 적는다.
- **고칠 곳**: `tools/verify/perf_stress.gd` (`_crowd` · `_storm` · `_gate`), `data/config/perf_budget.json`, docs/PERFORMANCE.md §3.
- **끝난 기준**: perf_stress 를 두 번 연속 돌려 둘 다 종료 코드 0.

### 1-3. i18n 기준 낮추기 (1분)

- 린트가 "한글 줄 82 → 78 로 줄었다" 고 알려 준다. `tools/i18n_baseline.json` 을 지우고 `python tools/lint.py` 를 다시 돌리면 새 기준이 생긴다.
- `git diff tools/i18n_baseline.json` 으로 줄어든 4줄이 실제로 `T.t` 로 옮겨진 것인지 확인한다.

## 2. 개선 작업 (위에서부터, 항목마다 잼 → 고침 → 다시 잼)

### 2-1. 창 뼈대 다시 쓰기 (창을 열 때마다 7~22ms)

- **지금 상태**: `HudModal.open()` (`game/ui/hud/hud_modal.gd`) 이 `content` 의 자식을 모두 지운다. 그리고 각 창(`hud_details_sheet` · `hud_upgrade_sheet`(보급 카드) · `hud_pause_sheet`)이 열릴 때마다 내용을 처음부터 다시 짓는다. 그림은 이미 캐시에 있으므로(PERFORMANCE.md §4) 남은 비용은 노드를 짓고 글자를 배치하는 것이다.
- **순서**:
  1. 먼저 잰다. 창마다 짓기 · 글자 배치 · 첫 그리기 중 어디가 비싼지 본다. perf_stress 의 `first_window` 에 나눠 잰 값을 추가하거나, 임시로 시간을 찍어 본다.
  2. 창의 뼈대는 처음 열 때 한 번만 짓고, 다시 열 때는 값만 채운다 (`refresh(...)`). `HudModal` 은 창마다 자기 content 를 들고 있다가, 지우는 대신 보이기 · 숨기기로 바꾼다.
  3. 가장 비싼 창(전투 정보)부터 하나씩 바꾼다.
- **조심할 것**: 창을 다시 쓰면 지난 값이 남는 버그가 생기기 쉽다 (지난번 카드 · 선택 표시 · 포커스). 또 테스트가 `hud.details` · `hud.upgrade` · `hud.modal.content` 를 직접 들여다보므로 테스트도 같이 고친다.
- **확인**:
  - `hud_shots` 를 고치기 전과 후에 찍고 `python tools/verify/ui_tree_diff.py <전> <후> --noise <같은 코드로 한 번 더 찍은 폴더>` 로 비교한다. 구조가 같아야 한다.
  - 테스트를 돌린다.
  - perf_stress 의 `first_window` 를 잰다.
- **끝난 기준**: 다시 열 때(`again_ms`) 창마다 약 5ms 이하 (정확한 목표는 재 보고 정한다). 줄어든 만큼 `first_window.again_ms` 상한도 낮춘다.
- **우선순위**: 중간. 창이 열려 있는 동안 전투는 멈춰 있으므로, 플레이 중 끊기는 것이 아니라 창을 여는 순간 한 번 걸리는 것이다.

### 2-2. 로비 무기 아이콘 (34장 · 512px · 무손실 · 풀면 34MB)

- **어디**:
  - 그림: `art/weapons/*.png` (만드는 도구 `tools/art/gen_weapons.py`)
  - 읽는 곳: `game/app/pages/weapon_page.gd` (`ART_DIR`), `game/progression/hero_look.gd` (`WEAPON_DIR`)
- **먼저 볼 것**: 이 그림이 화면에 나오는 가장 큰 크기. 무기 탭의 큰 그림과 로비 초상 위에 얹은 무기를 본다.
- **권장**: 파일은 그대로 두고 `.import` 설정에서 줄인다. `process/size_limit` (화면에 나오는 가장 큰 크기의 2배쯤) 또는 VRAM 압축(`compress/mode=2` · `high_quality=true`) 을 쓴다. 파일 자체를 줄이면 생성 도구를 다시 돌릴 때 원래 크기로 돌아간다.
- **확인**: 무기 탭을 `story_shots` · `equip_shots` 로 고치기 전과 후에 찍어 눈으로 비교한다. perf_stress 의 `lobby.tabs.weapon` (지금 164.6MB) 이 줄었는지 본다.
- **끝난 기준**: 줄어든 값을 PERFORMANCE.md §4 에 기록한다. 다시 무손실로 돌아가지 않게 린트로 지킨다 (`battle-vram` 과 같은 방식).

### 2-3. 전투에서 용사가 손에 든 무기 그림 (`art/weapons/held` · 68장 · 무손실)

- **지금 상태**: `HeroRig` 가 이 그림을 전투의 3D 판에 그린다 (`EquipPose`). 장착한 무기 하나만 읽으므로 실제로 쓰는 메모리는 1MB 정도로 작다. 하지만 린트 `battle-vram` 의 검사 범위(`art/sprites`) 밖이라 무손실로 남아 있다.
- **할 일**: high_quality VRAM 압축으로 바꾸고, `tools/lint.py` 의 `lint_battle_vram` 검사 범위에 `art/weapons/held` 를 넣는다. `combat_shots` · `equip_shots` 로 눈으로 비교한다.
- **우선순위**: 낮음. 일이 작아서 2-2 와 함께 해도 된다.

### 2-4. CI 에서 성능 예산 자동 검사 (사용자 확인 필요: CI 설정이 바뀌고 Actions 사용 시간이 든다)

- **지금 상태**: CI(`.github/workflows/ci.yml`)는 헤드리스 시험(`tools/test.py all`)만 돌린다. `test_mass_kill_budget` 이 한 프레임에 하는 일의 수는 지키지만, 그리기 호출 · 노드 · 텍스처 MB 는 창이 있어야 잴 수 있다.
- **방법**: ubuntu 러너에 `xvfb` 와 Mesa 의 소프트웨어 Vulkan(lavapipe, `mesa-vulkan-drivers`) 을 설치하고, `xvfb-run ./godot --path . res://tools/verify/perf_stress.tscn -- --counts-only` 를 돌린다.
  - `--counts-only` 는 새로 만든다. ms 항목은 재기만 하고 예산 검사에서는 뺀다 (소프트웨어 GPU 라 ms 가 의미 없다).
  - 그리기 호출 · 텍스처 MB 는 실제 그래픽 카드와 다르게 나올 수 있다. 예를 들어 소프트웨어 Vulkan 이 BPTC 압축을 지원하지 않으면 텍스처가 풀려서 커진다. 그래서 CI 첫 실행 값으로 CI 전용 상한(`gate_ci`)을 따로 둔다.
- **제약**: 이 PC 에는 WSL · Docker 가 없어서 로컬에서 시험할 수 없다. 브랜치에 푸시해서 CI 로 시험한다.
- **끝난 기준**: CI 의 성능 단계가 통과한다. 그리고 노드나 그리기 호출을 일부러 상한 넘게 늘렸을 때 CI 가 실패하는 것을 한 번 확인한다.

### 2-5. 기준 폰 정하기와 아이폰 실측 (Mac 필요)

- 자세한 내용은 PERFORMANCE.md §6.
- (2026-12-17 끝남) 안드로이드 기준 폰 = 갤럭시 S20+ (`perf_budget.json` 의 `device.reference`). 폰에서 재는 법은 `tools/verify/android_perf.py` (frames · lab), 끊김 원인은 `SpikeLog`.
  이어서 할 일은 [S20_OPTIMIZATION_2026-12.md](S20_OPTIMIZATION_2026-12.md) §6 「남은 일」.
- `bash tools/ios_run.sh <godot>` 로 설치한다. 가장 중요한 것은 5분 동안 계속 돌렸을 때(`--sustained 300`)의 성능과 발열이다.

### 2-6. 필요해질 때만 (지금은 하지 않는다)

- **로비 2D 그림 압축**: 움직이는 초상 `art/sprites/portrait_motion` (60장, 풀면 234MB) 과 초상. 화면에 원래 크기 그대로 보여서 압축 자국이 보일 수 있다. 반드시 눈으로 비교한다. 기기에서 텍스처가 예산 300MB 에 다가갈 때 한다.
- **이야기 지도 `art/map/forest_*`**: 챕터마다 3장, 무손실 (풀면 22.8MB). 한 번에 한 챕터만 읽는지부터 확인한다.
- **로비 전용 그림 캐시 비우기**: `StoryArt._held` · `summon_circle._cache` · `HeroLook._held` (약 40MB). 로비를 거친 전투의 텍스처가 예산에 다가갈 때 한다. 대신 로비로 돌아올 때 다시 읽느라 느려진다.
- **게임을 끌 때 나오는 누수 경고**: ObjectDB 인스턴스 0~3개, 실행마다 개수가 다르다. 로비 쪽에서 나오고 이번 작업 전부터 있었다. `--verbose` 로 어떤 객체가 남는지 찍어 본다.
- **공간 격자 · MultiMesh · GDExtension(C++)**: PERFORMANCE.md §5 의 신호가 측정에 나타날 때만.

### 2-6a. 출시 뒤에 합칠 겹친 코드 (2026-12-28 점검)

지금 고치면 화면을 모두 다시 봐야 해서 출시 뒤로 미뤘다. 동작이 다르거나 틀린 것은 그날 고쳤다 (시간 글자 `T.clock` · 모자랄 때의 안내 `Enhance.short_text` · 하루의 경계 `ServerClock.day_clock` · 글자판에 가리는 칸 `Space.keep_seen` · 타워 열기 `TowerCraft.HEAT_HITS`).

| 겹친 것 | 어디 |
|---|---|
| 불꽃 셰이더의 몸통 (같은 줄 22개) | `raid_flames.gdshader` 와 `skill_plasma.gdshader` → `.gdshaderinc` 하나로 |
| 설정 줄 (이름 + 스위치 · 고르기) | `paper_form.gd` 와 `option_skin.gd` |
| 칸에 맞게 글자 줄이기 | 화면마다의 반복문 → `FitText` |
| 가이드북 칸 · 모서리를 자른 띠 · 용사 세 겹 놓기 | `guide_kit.gd` · `side_skin.gd` · `hero_preview.gd` 둘레 |
| 앱에 들어가지만 거의 안 쓰는 그림 | `art/weapons/held` (두 장만 화면에 나옴). `weapons.json` 이 38개를 가리키므로 그것부터 고치고 뺀다. 안 그러면 출시판에서만 무기가 사라진다 |
| 끝난 시즌의 그림 | `season_harvest.jpg` · `season_frost.jpg` (1.6MB 씩). 시즌 줄을 지울 때 함께 |

### 2-7. 소리 · 목소리 · 음악 → docs/SOUND.md §7 「남은 일」

지금 게임에 든 것(§0) · 규칙 · 도구 · 사용자가 귀로 정한 것(§5) · 비용(§6) 은 모두 docs/SOUND.md 에 있다. 출시 전 필수: ElevenLabs 요금제 · 사용 조건 확인.

### 2-8. 스킬 그림

- **스페셜 스킬**: 그림은 phoenix_descent 하나만 (frame + 빛 움직임 셰이더 `SpecialSkillView`). eternal_winter · judgement_light 는 Gemini 한도로 멈췄다 (`python tools/art/gen_skills.py special-generate`). 누가 · 어떻게 얻는지 게임 규칙과 데이터는 아직 없다 (사용자 결정).

## 3. 이 작업들에서 지킬 것

- **확인 순서**: 데이터 빌드 → `python tools/lint.py` → `bash tools/check_scripts.sh <godot>` → 테스트. 성능을 고쳤으면 perf_stress 를 두 번 돌리고, HUD 를 고쳤으면 `hud_shots` + `ui_tree_diff.py` 로 비교한다.
- **처음 재는 값(first_*)**: 한 번밖에 잴 수 없으므로, 같은 항목이 두 번 연속 상한을 넘을 때만 진짜 문제로 본다.
- **예산을 바꿀 때**: `perf_budget.json` (주석에 이유) 과 PERFORMANCE.md §3 을 함께 고친다. 고친 결과는 §4 표에 "전 → 후" 로 적는다.
- **ms 측정은 흔들린다**: 이 PC 가 바쁘면 ms 가 두 배까지 흔들린다. 다른 세션이 무거운 작업을 하는 동안에는 재지 않고, 판단은 개수(그리기 호출 · 노드 · 텍스처 MB)로 한다.
- **줄 끝은 LF** (`.gitattributes`). 파이썬으로 파일을 쓸 때는 바이트로 쓰거나 `newline="\n"` 을 준다.
- **커밋은 사용자가 말할 때만**. 사용자가 PC 를 옮겨 다니므로, 작업을 끝낼 때 푸시할지 묻는다.

## 4. 다 끝나면

이 문서에서 끝난 항목을 지운다. 모든 항목이 끝나면 이 파일을 지우고, CLAUDE.md 문서 지도에서 이 문서 줄도 지운다.
