# 완성도 관리 (상용 수준으로 끌어올리기)

"베타처럼 보인다"를 감으로 고치지 않는다. 항목마다 **점수 · 증거 · 자동 검사 · 다음 일**을 이 표 하나로 관리하고,
고칠 때마다 증거 사진을 다시 찍어 점수를 갱신한다. 점수는 상용 모바일 디펜스 게임을 10으로 본 값이다.

## 점수판 (2026-12-12)

| 항목 | 점수 | 증거 (찍는 법) | 자동 검사 | 다음 일 |
|---|---|---|---|---|
| 소리 | 0 → 6 | `combat_shots` 의 summary.json `sounds_played` | lint `sfx` (목록 ↔ 파일 ↔ 코드), 테스트 "효과음" | 배경음악(음원 필요), 몬스터 공격 소리 `foe_*` 만 합성음 (나머지는 ElevenLabs, docs/SOUND.md) |
| 타격감 · 연출 | 3 → 7 | `evidence/combat_*/fight_*.png` · `field_lineup` | 테스트 "전투 연출" | 검사·마법사 외 10직업 전용 동작, 실기기에서 다수 타워의 효과 확인 |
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
