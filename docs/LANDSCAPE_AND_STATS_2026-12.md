# 가로 모드 · 능력치 체계 정리 기록 (2026-12-21 ~ 22)

브랜치 `feature/hero-motion`. **2026-12-22 커밋 `c739a8b`** (사용자 요청으로 작업 트리 전부 — 다른 세션 작업 · store/ 홍보 자료 포함, 푸시 안 함).
결정은 docs/DESIGN.md 「가로 화면」 · 「3. 용사」 첫 줄에 반영돼 있다. 이 문서는 무엇을 왜 했고, 무엇이 남았는지.

## 1. 사용자 결정

- 가로 모드는 **설정 「가로 화면」 토글**로 전환한다 (자동 회전 아님). **스팀(PC)도 동시 출시** — 내보낸 PC 빌드는 첫 실행을 가로로.
- 화살 타워가 너무 세다 → 보급 카드 하향.
- 용사 · 무기 능력치 합 · 곱 연산을 체계적으로.
- 같은 패시브 공명 = **C안**: 하나로 합쳐 효과 폭 **×1.2** + 패시브마다 공명 보너스 (A안 두 번 겹침 · B안 합치기만은 버림).

## 2. 한 일

### 가로 모드 (`game/app/screen_mode.gd` = `ScreenMode`)
- 기준 해상도 720×1280 · expand 그대로 → 가로에서도 논리 높이 1280. 배치는 설정이 아니라 **실제 화면 모양**(`ScreenMode.landscape(node)`)으로 나누고, 돌리거나 창을 늘리면 다시 맞춘다.
- 폰: `screen_set_orientation` (project.godot handheld orientation = **6 센서** — iOS 가 Info.plist 에 가로를 넣어야 돌릴 수 있다, Boot 가 켜자마자 설정 방향으로 고정). PC: 창 16:9 / 9:16 (`balance.json` `screen`).
- 전투 카메라: 가로는 높이에 맞추고 **망원**(렌즈 `camera.landscape_fov` 30° · 보이는 넓이 `landscape_frame` 60° (2026-12-23 "너무 가깝다"는 평으로 46 → 60), 거리 · 안개 함께 배율) — 넓은 화각의 원근 왜곡(가장자리 늘어짐, "찌그러져 보임")을 없앴다. 앵글은 세로와 같다.
- HUD: 타워 판 · 체력 · 다음 적 · 보스 막대는 가운데 띠(`ui.landscape_band`), 스킬 부채꼴은 오른쪽 아래 구석으로, 회전 때 안전 영역(노치) 다시 잼.
- 로비: 아래 탭 → **왼쪽 세로 막대**(`lobby_nav.gd` `set_rail` · `place`), 위 막대 프로필 칸 고정 폭, 카드 격자 열 자동(`ScreenMode.grid_columns`: 용사 6~8열 · 무기 10열, `PartGrid` 칸 폭 620 기준).
- 로딩 · 타이틀(arrival): 양옆을 같은 그림의 흐린 판으로.
- 10회 뽑기 카드: 가로에서 폭으로만 재 카드가 겹치고 잘리던 것 → 세로 비율 유지(`SummonCard.grid_slot`).
- PC: F11 · Alt+Enter 전체 화면 (`core/scene_router.gd`).

### 능력치 체계
- **합치는 규칙 하나** `HeroWeapons.combine`: 최종 = (기본 + 모든 덧셈) × 모든 곱셈. 예전엔 들어온 순서대로 더하고 곱해 무기의 +값은 강화 배율을 받고 패시브의 +값은 못 받았다 ("어떤 건 합쳐지고 어떤 건 안 됨"의 원인).
- 로비 화면(`HeroLoadout.stats`)과 전투(`SkillRunner.equip`)가 같은 함수. 투사체 · 관통 정수, 안전 범위 공통.
- 자동 스킬 공명 표시 버그: 무기 상세 판이 공명 수치를 자기 강화 단계로 셈(마법사 +4 · 겁화의 핵 +2 → 744%) → 전투처럼 **높은 단계**(888%).
- 패시브 공명 `HeroSkills.passive_set` · `resonant_passive`: 효과 폭 × `hero_skills.resonance.passive`(1.2) + `skills.csv` **resonance 열** 보너스. 새 용사 능력치 `crit_chance`(치명타 = × `hero_crit.mult` 1.8) · `guard`(받는 피해 감소) · `skill_rate`(스킬 충전). 상세 판에 「공명」 + "공명 보너스" 줄, 무기 카드 금빛 겹고리는 자동 스킬 공명만(`shared(..., ["auto"])`).
- 화살 보급 카드: 공격력 ×1.25 최대 5 → ×1.2 최대 3, 공격 속도 ×0.83 최대 4 → ×0.89 최대 3 (다 모으면 8.8배 → 약 3.5배, 캐논 3.9배와 비슷). 계산 근거만 있고 실제 판으로는 아직 못 봄.

### 번역 누락
- 보급 카드 14장(`upgrade.<id>.name · desc`) · 카드 꼬리표 · 전투 정보 창(제목 · 표 머리 · 안내 · 버튼 `details.*`)이 한국어로 박혀 있었다 → 4개 언어. i18n 기준(`tools/i18n_baseline.json`) 65 → 49 줄.

### 검증 · 도구
- 테스트 `tests/landscape_checks.gd`(탭 막대 가로 ↔ 세로 · 가운데 띠 · 첫 실행 · 뽑기 카드 비율), `tests/stat_checks.gd`(순서 무관 · 화면 = 전투 336조합 · 공명 95쌍 · 패시브 공명 · 피해 감소 · 스킬 충전 · 치명타). 마지막 실행 **8684 통과 / 0 실패**.
- verify 도구 가로 촬영: 대부분 `--resolution 1280x720`, `boss_shots ... wide`, `shop_layout_shots` · `summon_layout` 에 `-- wide`, `arrival_shots` 의 `*_720_*`, `hud_shots -- en|ja|zh` 로 언어.

## 3. 남은 일 (위에서부터)

1. ~~커밋~~ — 끝 (`c739a8b`). 푸시는 사용자가 정한다 (store/ 때문에 약 0.9GB 커졌다).
2. **폰 실기** (S20+ USB): 토글로 실제 회전 · 가로 노치 여백 · `android_perf.py frames 20 --battle` 로 가로 프레임 · GPU (가로는 보이는 땅이 넓다).
3. **화살 하향 체감 확인**: 실제 판으로 (사람이 직접). `stage_sweep.py` 는 이 용도로 못 쓴다 — 2026-12-22 표본 6판(forest_3 · 7 · 10, pass_3 · 7 · 10)이 `--immortal` 로도 전부 마법진이 부서져 졌다 (120~227초, `evidence/sweep_2026-12-22_174410.json`). 12-12 기록도 전부 패배 → 자동 조종이 타워를 충분히 못 짓는 도구 한계. 균형을 재려면 자동 조종의 타워 짓기부터 고쳐야 한다.
4. 캐릭터 「능력치」 탭에 치명타 · 피해 감소 · 스킬 충전이 안 보인다 (칸 8개가 판을 꽉 채움 — 공명 보너스는 「스킬」 탭에). 보이게 하려면 판 배치를 바꿔야 한다.
5. ~~전투 정보 표의 긴 히어로 타워 이름 잘림~~ — 끝: 이름 칸이 글자를 줄여 맞춘다 (`hud_details_sheet._row`, 22 → 최소 13).
6. 성능 예산 초과 3건 (세로에서도 같음, 가로와 무관): `crowd.nodes` 1104 > 1100, `memory.texture` 261 > 175MB, `lobby.texture_mb` 282 > 220MB. 원인 후보: 압축 없는 그림이 약 75% (지도 안내 그림 24장 장당 15MB, `art/build` 확인용 큰 그림). → 2026-12-22 화면 그림 압축으로 로비 191MB(예산 안) · 전투 240MB(아직 초과 — 남은 것의 약 절반은 그림 파일이 아닌 것: 화면 버퍼 등). docs/PERFORMANCE.md §4.
7. Steamworks (업적 · 클라우드 저장 · 스팀 내보내기 설정) — 스팀 앱 ID 필요.
8. 작은 것: 용사 도감 촬영 도구(`collection_shots`)가 「13명」을 기대 (지금 14명), `game/entities/forest_motion.gd`(다른 세션의 새 파일) 컴파일 오류.

## 4. 바꾼 파일 (커밋 범위)

- 새 파일: `game/app/screen_mode.gd`, `tests/landscape_checks.gd`, `tests/stat_checks.gd`, 이 문서
- 게임: `game/app/boot.gd` · `profile.gd`(설정 `landscape` · `screen_picked`) · `settings_sheet.gd` · `lobby.gd` · `lobby_nav.gd` · `arrival.gd`, `game/app/pages/character_page.gd` · `weapon_page.gd` · `part_grid.gd` · `summon_card.gd` · `collection_detail.gd` · `collection_skill.gd`, `game/battle/field_entry.gd` · `battle.gd` · `hero_loadout.gd` · `skill_runner.gd`, `game/ui/hud.gd` · `hud/hud_header.gd` · `hud/hud_hero_dock.gd` · `hud/hud_upgrade_sheet.gd` · `hud/hud_details_sheet.gd`, `game/entities/player.gd` · `projectile.gd`, `game/progression/hero_weapons.gd` · `hero_skills.gd` · `upgrade_system.gd`, `core/scene_router.gd`
- 데이터: `data/config/balance.json`(screen · camera.landscape_* · ui.landscape_band · hero_skills.resonance.passive · hero_crit), `data/source/texts.csv` · `skills.csv`(resonance 열) · `upgrades.csv`, `data/schema.json`, `data/generated/*` (빌드 결과), `project.godot`(orientation 6), `tools/i18n_baseline.json`
- 도구 · 문서: `tools/verify/boss_shots.gd` · `arrival_shots.gd` · `shop_layout_shots.gd` · `summon_layout.gd` · `hud_shots.gd`, `tests/test_runner.gd`(두 묶음 등록), `docs/DESIGN.md`, `CLAUDE.md`(boss_shots wide)
- ⚠️ 위 파일 중 `balance.json` · `texts.csv` · `battle.gd` · `DESIGN.md` · `CLAUDE.md` 등은 다른 세션도 고쳤다 → `git diff` 로 섞인 부분을 보고 사용자와 범위를 정한다.
