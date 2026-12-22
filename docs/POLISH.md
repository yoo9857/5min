# 완성도 관리 (상용 수준으로 끌어올리기)

"베타처럼 보인다"를 감으로 고치지 않는다. 항목마다 **점수 · 증거 · 자동 검사 · 다음 일**을 이 표 하나로 관리하고,
고칠 때마다 증거 사진을 다시 찍어 점수를 갱신한다. 점수는 상용 모바일 디펜스 게임을 10으로 본 값이다.

## 점수판 (2026-12-12)

| 항목 | 점수 | 증거 (찍는 법) | 자동 검사 | 다음 일 |
|---|---|---|---|---|
| 소리 | 0 → 6 | `combat_shots` 의 summary.json `sounds_played` | lint `sfx` (목록 ↔ 파일 ↔ 코드), 테스트 "효과음" | 배경음악(음원 필요), 몬스터 공격 소리 `foe_*` 만 합성음 (나머지는 ElevenLabs, docs/SOUND.md) |
| 타격감 · 연출 | 3 → 7 (2026-12-19 타격감 패스 뒤 다시 매길 것) | `evidence/combat_*/fight_*.png` · `field_lineup` · `skill_showcase` (기본 공격 7 · 스킬 17 · 처치 장면 영상) | 테스트 "전투 연출" · "스킬 다단 히트" · "기본 공격 콤보" · "처치 연출" · "화면 흔들림" · "불길 묶음" | 폰에서 불길 묶음(`SkillPlasma`)의 GPU 시간 재기, 화면 흔들림 끄기 설정, 검사·마법사 외 10직업 전용 동작 |
| 화면 밀도 · 카메라 | 4 → 7.5 | `combat_shots`, `hud_shots` play | balance `camera` 키 (lint balance-key) | 실기기 화면비 확인 |
| 빛 · 색 대비 | 5 → 7 | `map_shots` | — | 시간대별 색, 물 반짝임 |
| 그림 통일성 | 5 → 6 | `stage_map_shots` compare_landmark · bridge, `hud_shots` gate_visible | 스테이지별 전장·관문 연결 검사 | 실제 휴대폰에서 물가와 포탈의 움직임 확인 |
| 로비 이야기 화면 (챕터 지도) | 3 → 8 | `story_shots` (`evidence/story_*/`, 언어 4개) | 테스트 "이야기" · "지도 연출" · "별 상자" · "이야기 화면 배치", lint `story-art` | 2 · 3장 스테이지, 스테이지별 적 구성 |
| 로비 UI 일관성 | 6 → 8 | `story_shots` tab_* · settings | lint `ui-kit` | 전투 HUD 세트를 같은 계열로, 캐릭터 탭 이름 가독성 |
| 타워 탭 보관함 (부품 100개 이상) | 5 → 8 | `tower_shots` (부품 412개, `evidence/tower_*/`) | 테스트 "보관함" 10개 · "부품 그림" | 부품 보유 · 획득처, 조립 프리셋, 추천 장착 (뽑기와 같이) |
| 뽑기 탭 (시즌 · 캐러셀 · 이벤트 · 목록 → 무대 → 소환 연출 · 컷인) | 0 → 8.5 | `gacha_shots` (`evidence/gacha_*/`, 시즌 4개 · 언어 4개) | 테스트 "뽑기" · "보유" | 보석 얻는 곳, 히어로 타워 뽑기, 실기기에서 손맛 · 소리 확인, 결과 카드의 무기 · 부품 그림 크기 맞추기 |
| 다국어 · 글자 관리 | 0 → 6 | `story_shots` lang_* · english, `field_lineup` intro_* | lint `texts` · `i18n`, 테스트 "글자 표" · "글꼴" · "언어" | 남은 문구는 `tools/i18n_baseline.json` 참고. 아이템 이름, 원어민 검수 (docs/TEXT_SYSTEM.md) |
| 스테이지 난이도 | 미검증 → 측정 | `python tools/verify/stage_sweep.py` (`evidence/sweep_*.json`) | — | 측정 결과로 배수 조정, 스테이지별 적 구성 |
| HUD | 8.5 | `hud_shots` (docs/HUD_LAYOUT.md) | 테스트 "머리줄" · "HUD" · lint `ui-kit` | 보스 이름 크기 |
| 맵 | 8 | `map_shots` | 테스트 "맵: 다리" · "맵: 몬스터가 걷는 줄", lint map-splat | 옛 강 자리 채우기 |

## 증거 찍는 법 (화면이 필요하므로 --headless 없이)

| 도구 | 찍는 것 | 결과 |
|---|---|---|
| `godot --path . res://tools/verify/combat_shots.tscn` | 타워 5개 + 몬스터 무리가 싸우는 순간 4장, 소리 재생 횟수 | `evidence/combat_<시각>/` |
| `python tools/verify/skill_showcase.py <이름> --godot <godot>` | 기본 공격 7종(콤보 둘째 타 · 마무리 일격) · 자동 스킬 17종 · 처치 장면을 실제 전투 코드로 한 장면씩 (영상 + 스킬별 대표 컷, 소리 포함). 고치기 전후를 다른 이름으로 찍어 비교한다 | `evidence/skill_showcase/<이름>/` |
| `godot --path . res://tools/verify/map_shots.tscn` | HUD 없이 맵의 주요 갈림길·다리·연못·관문 | `evidence/map_<시각>/` |
| `godot --path . --resolution 720x1280 res://tools/verify/guardian_shots.tscn` | 온빛 수호석의 입장·충전·피격·위기·회복·파괴·밤·결계 완성 등 14장. 검증 프로필에서 경과 시간과 체력을 바꾼다. 마지막 두 장은 1-10의 마지막 0.1초부터 승리 전환을 재현한다. | `evidence/guardian_<시각>/` |
| `godot --path . res://tools/verify/story_shots.tscn` | 로비 챕터 지도: 처음 · 클리어 연출(도장 · 걷기) · 줄거리 · 상자 · 닫힌 챕터 · 전부 깸 · 결과 화면 | `evidence/story_<시각>/` |
| `godot --path . res://tools/verify/gacha_shots.tscn` | 뽑기 홈 · 3종 미리보기와 인사, 밀어 넘기기 · 확률표 · 단일 및 10회 봉인과 등장 · 건너뛰기 · 용사 다시 보기 · 재화 부족 · 시즌 4종 · 언어 4개 | `evidence/gacha_<시각>/` |
| `godot --path . --fixed-fps 60 --write-movie evidence/gacha_reel.avi res://tools/verify/gacha_reel.tscn` | 검증용 프로필에서 홈, 용사 2명과 인사, 전설 1회, 영웅 포함 10회, 드루이드 다시 보기를 재생한다. 획득 결과는 촬영용으로 고정했다. | `evidence/gacha_reel.avi` |
| `python tools/verify/stage_sweep.py --godot <godot>` | 스테이지 10개를 자동 조종으로 한 판씩: 승패 · 별 · 남은 마법진 체력 | `evidence/sweep_<시각>.json` |
| `godot --path . res://tools/verify/tower_shots.tscn` | 타워 탭: 진짜 부품 12개 / 가짜 400개를 더한 보관함 · 넘김 · 걸러 보기 · 정렬 · 비교 판 · 장착 | `evidence/tower_<시각>/` |
| `godot --path . res://tools/verify/hud_shots.tscn` | HUD 25장. 관문 한 곳·여러 곳·화면 안·모서리·확대 지도와 보스·결과 상태를 재현한다. | `evidence/hud_<시각>/` |
| `godot --path . --resolution 720x1280 res://tools/verify/stage_map_shots.tscn` | 1-1~1-10 입장·마법진·대표 장식물, 1-5 다리와 비교표 3장. 총 34장 | `evidence/stage_maps_<시각>/` |
| `godot --path . --resolution 720x1280 res://tools/verify/field_lineup.tscn` | 12직업 대기·공격 비교표, 검사·마법사 가장자리, 4개 언어 입장 화면. 실제 공격 신호도 검사한다. | `evidence/lineup_<시각>/` |
| `godot --path . res://tools/verify/hero_directions.tscn -- --strips` | 검사·마법사 8방향 대기·달리기·공격 비교표, 투명 PNG 16장, 프레임별 미리보기와 ZIP | `evidence/hero_directions_<시각>/` |
| `godot --path . res://tools/verify/verify_run.tscn -- --class=swordsman --speed=8` | 자동 조종 한 판 | `evidence/<시각>/` |
| `godot --path . res://tools/verify/occlusion_sweep.tscn [-- --stage=forest_7]` (창 크기와 상관없이 720×1280 고정 화면에 그린다) | **가림 연출 검사 (종료 코드 = 어긋난 경로 수)**: 용사를 수호 나무 · 타워 · 숲 나무 둘레로 0.1칸씩 옮기며, 걸음마다 용사 있음/숨김 두 장의 차이로 잰다. clear (가리지 않는데 나무가 바뀜) · jump (한 걸음에 확 바뀜 = 깜빡임) · seen (가려졌는데 용사가 안 비침 = 사라짐) · under (뒤에 있는데 앞처럼 보임). 나무 · 타워 · 용사 투시 셰이더(`hero_reveal` · `guardian_stone` · `prop_billboard` · `tower_body`)나 `visual.hero_reveal` 값을 바꾸면 돌린다. 2026-12-17 예전 버그 두 가지를 되살려 잡히는 것을 확인했다 | `evidence/occlusion_<시각>/` (경로별 띠 · 그림 자리 · 어긋난 걸음의 있음/숨김/차이 그림 · summary.json) |

## 고치는 곳 (코드를 열지 않고 숫자 · 목록만)

| 바꾸고 싶은 것 | 파일 | 그다음 |
|---|---|---|
| 카메라 거리 · 안개 · 가장자리 음영 | `data/config/balance.json` 의 `camera` | 바로 반영 |
| 피해 숫자 크기 · 시간, 파편 수 | `data/config/balance.json` 의 `fx` | 바로 반영 |
| 챕터 · 스테이지 글(줄거리) · 난이도 · 보상 · 지도 위 마디 자리 | `data/source/chapters.csv` · `stages.csv` | 데이터 빌드 (자리를 바꿨으면 `gen_story.py generate --force --only ch_<챕터>`) |
| 별 기준 · 별 보상 상자 · 클리어 연출 시간 | `data/config/balance.json` 의 `story` | 바로 반영 |
| 챕터 지도 · 마디 그림 지시문 | `art/story/prompts.json` | `python tools/art/gen_story.py generate` → `process` |
| 효과음 추가 · 음색 · 크기 · 간격 | `data/config/sfx.json` | `python tools/audio/gen_sfx.py` |
| 길 폭(큰길 · 샛길), 강 · 지형 위치 | `data/config/maps/<맵>.json` | `python tools/art/map_guide.py` |
| 바닥 재질 색 · 무늬 | `data/config/terrain/<세트>.json` | 바로 반영 |

## 규칙

- 연출 · 소리는 `Events` 신호만 듣는다 (`BattleFx`, `Sfx`). 전투 규칙 코드에서 연출을 직접 부르지 않는다.
- 효과음은 녹음 파일이 아니라 `sfx.json` 의 recipe 로 합성한다. 같은 recipe 는 항상 같은 파일이 나온다.
- 점수를 올렸다고 적으려면 증거 사진을 다시 찍고 직접 본다. 못 본 항목은 표에 그렇게 적는다.

## 타격감 패스 (2026-12-19)

"스킬 · 기본 공격이 간단하고 베타 같다"는 평에 대해. 수치는 `balance.json` 의 `fx.shake` · `hero_skills.pulses` · `weight` · `hero_attack`.

| 무엇 | 어떻게 | 코드 |
|---|---|---|
| 기본 공격 3타 콤보 | 둘째 타는 반대쪽으로 베고 셋째 타는 마무리 일격: 그림 1.45배 · 무기 끝에서 뻗는 기운의 칼날(근접) 또는 꼬리를 끄는 불덩이(지팡이) · 화면이 맞은 쪽으로 살짝 밀림. 피해 · 판정은 그대로 | `Player._auto_attack` · `hero_attack*.gdshader` |
| 스킬 다단 히트 | 한 번에 주던 피해를 시간표대로 나눠 때린다 (총 피해 같음). 결정타만 치명타 숫자 · 큰 넉백 · 큰 흔들림. 화염구 · 유성은 날아간 뒤에 떨어진다. 둘레 사격은 한 발씩 돌려 쏜다 | `SkillRunner._schedule` |
| 불길 · 연기 · 불티 | 잿불룡의 불과 같은 방식 — 난류 격자를 읽는 작은 판 수십 장을 시차를 두고 겹치고 불티는 식으로 날린다. 스킬마다 구성(분출 · 둘레 불혀 · 불기둥 · 기운 · 번개 줄기 · 칼날 · 유성)을 고른다 | `SkillPlasma` · `skill_plasma.gdshader` |
| 적의 반응 | 스킬 무게만큼 더 멀리 · 오래 밀리고 튀어 오른다. 쓰러지면 바로 사라지지 않고 맞은 반대쪽으로 튕겨 나가며 0.2초에 걸쳐 사라진다 (판정에서는 즉시 빠짐) | `Monster._react_to_hit` · `_die` |
| 바닥 마법진 | 모든 기술이 같은 마법진 위에 선다: 테두리 세 겹 · 룬 띠 · 이빨 고리 · 별과 다각형이 빛나는 선으로 그려지고 띠마다 서로 반대로 돈다 (기술 빛깔). 안쪽 도형 11종(별 · 눈꽃 · 태양 · 바람개비 · 십자 · 쐐기 · 번개 · 잎사귀 · 초승달 · 조준선 · 석조) · 가운데 띠 5종 · 심장 3종(고리 · 눈 · 보석)을 기술마다 고르고(`design`), 겹선 · 점선 · 구슬 · 원형 장식 같은 가는 세부는 마법진이 화면에서 작으면 저절로 빠진다. 시전 준비(0.28초) 동안 용사 발밑에 써지고, 터지면 그 자리에서 타다가 사그라든다. 타격마다 한 번 밝게 탄다. **바닥을 따라 퍼져 나가는 고리는 그리지 않는다** (어색하다는 지적) | `skill_floor.gdshader` · `SkillFx.charge` · `flare` |
| 마법진의 높이 | 둘레에서 빛줄기가 솟고 불티가 떠오른다 — 기울어진 카메라에서 바닥에 붙인 그림처럼 보이지 않게 | `SkillPlasma.halo` |
| 걷어 낸 그림 층 | 스티커처럼 떠 보이던 옛 층을 문양 번호마다 뺀다: 얼음 창 · 결정, 바위 · 네모 파편, 날개, 윤곽선 불꽃, 구슬 줄기 | `SkillStyle.HIDE` |
| 화면 반응 | 타격 세기를 제곱해 흔든다 — 잦은 약한 타격은 거의 안 보이고 큰 기술만 크게. 카메라 위치는 건드리지 않는다 | `CameraKick` |
