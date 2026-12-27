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
| 타워 탭 보관함 (부품 100개 이상) | 5 → 8 | `tower_shots` (부품 412개, `evidence/tower_*/`) | 테스트 "부품 카드" 10개 · "부품 그림" | 부품 보유 · 획득처, 조립 프리셋, 추천 장착 (뽑기와 같이) |
| 뽑기 탭 (시즌 · 캐러셀 · 이벤트 · 목록 → 무대 → 소환 연출 · 컷인) | 0 → 8.5 | `gacha_shots` (`evidence/gacha_*/`, 시즌 4개 · 언어 4개) | 테스트 "뽑기" · "보유" | 보석 얻는 곳, 히어로 타워 뽑기, 실기기에서 손맛 · 소리 확인, 결과 카드의 무기 · 부품 그림 크기 맞추기 |
| 다국어 · 글자 관리 | 0 → 6 | `story_shots` lang_* · english, `field_lineup` intro_* | lint `texts` · `i18n`, 테스트 "글자 표" · "글꼴" · "언어" | 남은 문구는 `tools/i18n_baseline.json` 참고. 아이템 이름, 원어민 검수 (docs/TEXT_SYSTEM.md) |
| 스테이지 난이도 | 기준 선수로 측정 (사람 기록은 아직) | `python tools/balance.py sim` (`evidence/balance/*.json`), 규칙 = 시험 `balance` | — | docs/BALANCE.md · BALANCE_LOG.md. 테스터 기록이 생기면 목표를 그것으로 |
| HUD | 8.5 | `hud_shots` (docs/HUD_LAYOUT.md) | 테스트 "머리줄" · "HUD" · lint `ui-kit` | 보스 이름 크기 |
| 맵 | 8 | `map_shots` | 테스트 "맵: 다리" · "맵: 몬스터가 걷는 줄", lint map-splat | 옛 강 자리 채우기 |

## 증거 찍는 법 (화면이 필요하므로 --headless 없이)

| 도구 | 찍는 것 | 결과 |
|---|---|---|
| `godot --path . res://tools/verify/combat_shots.tscn` | 타워 5개 + 몬스터 무리가 싸우는 순간 4장, 소리 재생 횟수 | `evidence/combat_<시각>/` |
| `python tools/verify/skill_showcase.py <이름> --godot <godot>` | 기본 공격 7종(콤보 둘째 타 · 마무리 일격) · 자동 스킬 17종 · 처치 장면을 실제 전투 코드로 한 장면씩 (영상 + 스킬별 대표 컷, 소리 포함). 고치기 전후를 다른 이름으로 찍어 비교한다 | `evidence/skill_showcase/<이름>/` |
| `godot --path . res://tools/verify/element_shots.tscn -- [wide] [lang=ko]` | 상성: 스테이지 카드의 약점 · 타워 방 표지 · 속성 관계도 · 장갑표 · 전투의 설치 칸 화살표 · 특별 1/2/3 · 보스 약점. 종료 코드 = 글자가 넘친 수 | `evidence/elements_<방향>_<시각>/` |
| `godot --path . res://tools/verify/showdown_shots.tscn -- [wide] [lang=ko]` | 마지막 결전: 4:58 → 빛 → 보스와 정예만 → 처치 → 결과. 결전 · 승리 · 보스 이름 자리가 어긋나면 종료 코드 1 | `evidence/showdown_<방향>_<시각>/` |
| `godot --path . res://tools/verify/map_shots.tscn` | HUD 없이 맵의 주요 갈림길·다리·연못·관문 | `evidence/map_<시각>/` |
| `godot --path . --resolution 720x1280 res://tools/verify/guardian_shots.tscn` | 온빛 수호석의 입장·충전·피격·위기·회복·파괴·밤·결계 완성 등 14장. 검증 프로필에서 경과 시간과 체력을 바꾼다. 마지막 두 장은 1-10의 마지막 0.1초부터 승리 전환을 재현한다. | `evidence/guardian_<시각>/` |
| `godot --path . res://tools/verify/story_shots.tscn` | 로비 챕터 지도: 처음 · 클리어 연출(도장 · 걷기) · 줄거리 · 상자 · 닫힌 챕터 · 전부 깸 · 결과 화면 | `evidence/story_<시각>/` |
| `godot --path . res://tools/verify/gacha_shots.tscn` | 뽑기 홈 · 3종 미리보기와 인사, 밀어 넘기기 · 확률표 · 단일 및 10회 봉인과 등장 · 건너뛰기 · 용사 다시 보기 · 재화 부족 · 시즌 4종 · 언어 4개 | `evidence/gacha_<시각>/` |
| `godot --path . res://tools/verify/summon_shots.tscn -- [wide] [lang=ko] [size=1680x720]` (가로는 `--resolution 1280x720` 을 같이) | 소환 연출을 정해진 순간마다: 사슬 세 번 · 암전 · 금 · 폭발 · 카드 날아옴 · 떨리는 카드 · 봉인 · 그림자 · 컷인 · 결과, 세 가지 뽑기 한 장씩. GPU 시간 · 그리기 호출 · 화면 밖 단추 | `evidence/summon_<시각>_tall\|wide/` |
| `godot --path . --fixed-fps 60 --write-movie evidence/gacha_reel.avi res://tools/verify/gacha_reel.tscn` | 검증용 프로필에서 홈, 용사 2명과 인사, 전설 1회, 영웅 포함 10회, 드루이드 다시 보기를 재생한다. 획득 결과는 촬영용으로 고정했다. | `evidence/gacha_reel.avi` |
| `godot --path . res://tools/verify/return_sweep.tscn [-- wide] [탭]` | 창에 다녀오거나 화면을 돌린 뒤 로비가 하얗게 비지 않나: 탭 다섯 × 창 열셋. 종료 코드 = 어긋난 수. 여러 화면이 함께 쓰는 그림을 놓는 곳을 고치면 돌린다 | 콘솔 |
| `python tools/verify/ime_type.py --godot <godot> [--rounds 3] [--gap 60] [--raw]` | 진짜 한글 자판으로 입력 칸(`TypeLine`)에 낱말을 쳐서 글자가 빠지지 않나 (제 시험 창이 앞에 있을 때만 누른다. 사람이 PC 를 쓰지 않을 때). `--raw` = 엔진의 입력 칸 그대로: 엔진이 고쳐졌는지 본다 | 콘솔 |
| `python tools/verify/stage_sweep.py --godot <godot>` | 스테이지 10개를 자동 조종으로 한 판씩: 승패 · 별 · 남은 마법진 체력 | `evidence/sweep_<시각>.json` |
| `godot --path . res://tools/verify/tower_shots.tscn` | 타워 탭: 진짜 부품 12개 / 가짜 400개를 더한 부품 카드 · 넘김 · 가진 것만 · 정렬 · 매달기 · 조립 · 조합 도감 | `evidence/tower_<시각>/` |
| `godot --path . res://tools/verify/hud_shots.tscn` | HUD 25장. 관문 한 곳·여러 곳·화면 안·모서리·확대 지도와 보스·결과 상태를 재현한다. | `evidence/hud_<시각>/` |
| `godot --path . --resolution 720x1280 res://tools/verify/stage_map_shots.tscn` | 1-1~1-10 입장·마법진·대표 장식물, 1-5 다리와 비교표 3장. 총 34장 | `evidence/stage_maps_<시각>/` |
| `godot --path . --resolution 720x1280 res://tools/verify/field_lineup.tscn` | 12직업 대기·공격 비교표, 검사·마법사 가장자리, 4개 언어 입장 화면. 실제 공격 신호도 검사한다. | `evidence/lineup_<시각>/` |
| `godot --path . res://tools/verify/hero_directions.tscn -- --strips` | 검사·마법사 8방향 대기·달리기·공격 비교표, 투명 PNG 16장, 프레임별 미리보기와 ZIP | `evidence/hero_directions_<시각>/` |
| `godot --path . res://tools/verify/verify_run.tscn -- --class=swordsman --speed=8` | 자동 조종 한 판 | `evidence/<시각>/` |
| `godot --path . res://tools/verify/occlusion_sweep.tscn [-- --stage=forest_7]` (창 크기와 상관없이 720×1280 고정 화면에 그린다) | **가림 연출 검사 (종료 코드 = 어긋난 경로 수)**: 용사를 수호 나무 · 타워 · 숲 나무 둘레로 0.1칸씩 옮기며, 걸음마다 용사 있음/숨김 두 장의 차이로 잰다. clear (가리지 않는데 나무가 바뀜) · jump (한 걸음에 확 바뀜 = 깜빡임) · seen (가려졌는데 용사가 안 비침 = 사라짐) · under (뒤에 있는데 앞처럼 보임). 나무 · 타워 · 용사 투시 셰이더(`hero_reveal` · `guardian_stone` · `prop_billboard` · `tower_body`)나 `visual.hero_reveal` 값을 바꾸면 돌린다. 2026-12-17 예전 버그 두 가지를 되살려 잡히는 것을 확인했다 | `evidence/occlusion_<시각>/` (경로별 띠 · 그림 자리 · 어긋난 걸음의 있음/숨김/차이 그림 · summary.json) |
| `godot --path . --disable-vsync --fixed-fps 60 res://tools/verify/tower_sweep.tscn [-- --stage=forest_6 --props] [--wide]` | 타워가 어디서 봐도 그려지나. 기본 = 보스 모드: 타워 12개를 짓고 용사를 한 칸씩 옮기며 보이는 점을 센다(용 앞의 타워가 사라지지 않나 · 타워 앞에 선 용사를 덮지 않나). `--props` = 특별 타워 · 화살 타워를 나무 · 덤불 · 바위의 앞뒤에 세워 소품이 덮지 않나. 종료 코드 = 어긋난 수, `evidence/tower_sweep/` |
| `godot --path . res://tools/verify/tower_cover.tscn -- --stage=forest_8 [--wide] [--count=60] [--kind=guardian] [--parts=받침,몸체,무기,룬] [--bare]` | 타워가 숲에 묻히지 않나. 지을 수 있는 자리마다 한 채씩 세워 보이는 몫을 잰다 (70% 넘게 보여야 하고, 뒤에 있는 소품이 덮으면 안 된다). `--bare` = 숲을 다듬지 않은 모습. 종료 코드 = 어긋난 자리 수, `evidence/tower_cover/<스테이지>/` |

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
| 기술의 장면 | 자동 스킬 19개마다 제 장면이 있다 (2026-12-23): 모으는 빛(무기 끝) → 터지는 순간(`cast`) → 뒤따르는 타격(`pulse`) → 결정타(`main`) → 부서지며 사라짐. 조각은 잿불룡의 불과 같은 방식(난류 격자를 읽는 작은 판을 시차를 두고 겹침)이고, 마물의 공격과 같은 조각을 함께 쓴다: 칼바람 · 번개 · 빛기둥 · 검은 구 · 떠오르는 빛 알갱이 · 불혀 · 흙먼지 · 부스러기 · 불티. 마물이 가려지지 않게 먼지는 고리 모양으로 낮게 깐다 | `HeroFx` · `StrikeParts` · `SkillPlasma` · `data/config/skill_fx.json` |
| 솟는 물체 | 얼음 · 바위 · 가시덩굴 · 공허의 가시는 빛이 아니라 **그려진 물체**가 땅에서 솟았다가 부서진다. 마물 · 용사 앞뒤로 제대로 가려지고(깊이 검사), 한 화면 상한 72개. 얼음 여섯 · 바위 여섯 · 덩굴 여섯 · 공허 여섯 모양을 섞고 뒤집어 되풀이가 안 보이게. 기술의 빛이 가운데에서 비추는 쪽만 밝고, 솟는 순간 발밑에서 흙먼지 · 눈안개가 인다 | `SkillMatter` · `skill_matter.gdshader` · `art/fx/matter.png` |
| 물체가 딛고 선 땅 | 물체만 솟으면 그림을 얹은 것처럼 떠 보인다. 그래서 물체마다 제 발밑의 땅을 바꾼다 (2026-12-23): 얼음 = 서리가 앉음, 바위 = 갈라진 흙, 가시 = 뒤집힌 흙과 이끼, 공허 = 속에서 빛나는 타르, 먹 = 스며든 먹, 물 = 맑은 웅덩이. 비탈에서는 비탈을 따라 기운다. 무늬는 월드 좌표로 읽어 이웃한 자리끼리 한 바닥으로 이어지고, 물체가 부서지면 0.75초에 걸쳐 돌아온다. 넓이는 `grow` 의 `bed`, 상한 84개. 보스전에서는 예고선보다 튀지 않게 옅다 (`light.duel_bed`) | `skill_bed.gd` · `skill_bed.gdshader` |
| 수호령 · 분신 | 때리는 물체가 없는 기술(포효 · 회복 · 순간이동 · 먹)은 그려진 존재가 나선다: 함성 = 황금 사자, 피의 갈망 = 핏빛 늑대와 발톱 자국 셋, 재기 = 불사조, 기도 = 빛의 사슴, 그림자 일격 = 분신 셋, 먹물 날리기 = 먹 매, 일필휘지 = 수묵 용. 그림을 띄우지 않고 **그 기술의 불로 만든다**: 그림의 밝기가 불의 온도가 되고, 갈기 · 날개 끝은 그림의 윤곽에서 번진 불꽃으로 풀리며, 용사의 발밑에서 올라온 불길 속에서 태어나 재로 흩어진다. 불의 색은 기술의 다른 불과 같은 식을 쓴다 (`skill_fire.gdshaderinc`). 용사 뒤에 서고 한 화면 상한 10. 보스전에서는 예고선을 가리지 않게 작고 옅다 (`light.duel_*`) | `SkillSpirit` · `skill_spirit.gdshader` · `art/fx/spirit.png` |
| 전장의 빛 | 큰 기술은 준비하는 동안 전장이 어두워졌다가 결정타에서 그 기술의 빛으로 물들고 돌아온다. 이어서 터지면 약하게(`light.gap` · `again`), 번쩍임 줄이기(`Calm`)를 따르고, 느린 기기(`RenderScale.light`)에서는 그리지 않는다. 결정타에 화면이 한 번 당겨진다(`fx.shake.zoom`, 레이드에서는 안 함) | `SkillDusk` · `CameraKick.draw_in` |
| 속성으로 쓰러짐 | 기술로 쓰러진 마물은 그 속성대로 사라진다: 불 = 재, 얼음 = 굳었다 깨짐(얼어 있을 때는 무엇에 맞아도), 번개 = 감전, 공허 = 빨려 듦, 먹 = 녹아내림, 빛 = 떠오름. 맞기만 한 마물은 잠깐 그 색이 밴다. 공허 폭발은 마물을 가운데로 끌어당긴다. 피해는 그대로 | `MonsterFate` · `Events.monster_fell` · `skill_fx.json` 의 `fates` |
| 타워 공격의 장면 | 타워마다 제 장면이 있다 (2026-12-23). 전에는 조립 타워가 속성과 상관없이 같은 실선을 쐈고, 얼음 · 회복은 고리가 번졌으며, 맞은 자리에 별 모양이 떴다. 지금은 기본 타워 = 화살이 꽂혀 떤다 · 포탄이 터지며 흙과 바위가 솟는다 · 광선이 달아오를수록 굵어진다 · 서리밭이 지형을 따라 눕고 마물의 발이 언다 · 샘물이 다친 용사와 마법진으로 흘러간다. 조립 타워 = 몸체의 속성(불 · 서리 · 번개 · 물 · 그늘 · 숲 · 해)이 모습을, 무기가 날아가는 꼴(곧은 줄기 · 덩어리 · 광선)을 정하고, 그 속성으로 마물이 쓰러진다. 조각은 용사 기술과 같은 것(`strike_scene.gd`)을 쓰되 묶음과 상한이 따로라 타워가 많아도 기술을 밀어내지 않는다. 탄은 피해보다 0.13초 먼저 떠나 피해와 함께 닿는다. 폭발 하나에 바뀌는 땅은 하나 (`one_bed` — 조각마다 깔면 테두리가 겹쳐 비늘처럼 보인다). 비탈에서는 바뀐 땅이 비탈을 따라 기운다 (평평하면 솟은 땅에 칼로 자른 듯 잘린다). **빛은 타워에서만 온다**: 해 속성은 맞을 때와 쓰러질 때 하늘에서 빛줄기가 내려왔는데, 비스듬한 광선과 방향이 갈려 어색했다 ("하늘에서 나오는 빛줄기가 어색함"). 지금은 맞은 자리에서 햇불이 피어올라 마물의 몸에 옮겨붙고, 쓰러지는 마물은 금빛으로 달아올라 사그라진다 (`sun`; 신관의 성광은 `holy` 그대로). | `TowerFx` · `StrikeScene` · `data/config/tower_fx.json` · 테스트 `test_tower_looks` · `test_tower_craft_flight` |
| 적의 반응 | 스킬 무게만큼 더 멀리 · 오래 밀리고 튀어 오른다. 쓰러지면 바로 사라지지 않고 맞은 반대쪽으로 튕겨 나가며 0.2초에 걸쳐 사라진다 (판정에서는 즉시 빠짐) | `Monster._react_to_hit` · `_die` |
| 마물의 공격 | 겉모습 20종마다 제 타격 효과: 무기가 지나온 길 · 칼날과 이빨 · 불혀 · 흙먼지 · 부스러기 · 번개를 겹친다. 닿는 자리(높이 · 거리)는 그 마물의 동작에 맞추고, 등을 보이고 때릴 때는 몸보다 앞에 그린다. 정예 · 보스는 때리기 직전 빛이 손 · 입 · 종으로 모이고, 닿으면 번쩍임 · 화면 흔들림 · 갈라져 빛나는 땅. 설원에서는 흰색 · 하늘색 대신 그 마물의 진한 색. 먼지는 양옆으로만 흘러 싸움을 가리지 않는다. 피해 · 시간표는 그대로 | `FoeFx` · `foe_scars.gd` · `data/config/foe_fx.json` |
| 맞는 순간 · 날아가는 기운 | 별 · × · 톱니 · 육각 테두리 · 네모 조각 · 점선 같은 도형을 쓰지 않는다. 번쩍임 · 치명타 · 무리의 작은 자국은 모두 결이 찢어지는 불꽃이고 (방향을 따라 읽는 잡음이라 이음매도 규칙도 없다), 조각은 날아가는 쪽으로 길게 늘어난 불티다. 검 · 도끼의 칼날은 뒤로 기운이 타들어 가고 끝에서는 잡음이 먹어 들어가며 사라진다. 창 · 단검 · 얼음은 끝이 풀리는 빛의 창, 나머지는 끓는 기운 덩어리(공허만 속이 어둡다). 용사가 맞을 때도 빨간 다각형 대신 같은 불꽃. 무리의 작은 자국은 그 마물의 색 | `skill_air.gdshader`(`lick` · `gas`) · `hero_attack.gdshader` · `hero_attack_hit.gdshader` · `BattleFx._on_blow` · `_on_player_hurt` |
| 바닥 마법진 | 모든 기술이 같은 마법진 위에 선다: 테두리 세 겹 · 룬 띠 · 이빨 고리 · 별과 다각형이 빛나는 선으로 그려지고 띠마다 서로 반대로 돈다 (기술 빛깔). 안쪽 도형 11종(별 · 눈꽃 · 태양 · 바람개비 · 십자 · 쐐기 · 번개 · 잎사귀 · 초승달 · 조준선 · 석조) · 가운데 띠 5종 · 심장 3종(고리 · 눈 · 보석)을 기술마다 고르고(`design`), 겹선 · 점선 · 구슬 · 원형 장식 같은 가는 세부는 마법진이 화면에서 작으면 저절로 빠진다. 시전 준비(0.28초) 동안 용사 발밑에 써지고, 터진 뒤에는 어둡게 물러나 얼음 · 바위 · 불이 주인공이 된다 (`FLOOR_GLOW`, 먹 기술만 그대로). 타격마다 한 번 밝게 탄다. 마물 · 물체 밑에 깔린다(깊이 검사). **바닥을 따라 퍼져 나가는 고리는 그리지 않는다** (어색하다는 지적) | `skill_floor.gdshader` · `SkillFx.charge` · `flare` |
| 마법진의 높이 | 둘레에서 빛줄기가 솟고 불티가 떠오른다 — 기울어진 카메라에서 바닥에 붙인 그림처럼 보이지 않게 | `SkillPlasma.halo` |
| 걷어 낸 그림 층 | 스티커처럼 떠 보이던 옛 층은 코드째 지웠다 (2026-12-23): 겹쳐 돌던 원판(`spell_stack`), 공중의 문양 · 빛줄기 · 날개 · 납작한 얼음과 바위. `skill_air` 에는 번쩍임 · 충격 · 치명타 · 무리의 작은 자국 넷만 남았다 | `SkillFx` · `skill_air.gdshader` |
| 화면 반응 | 타격 세기를 제곱해 흔든다 — 잦은 약한 타격은 거의 안 보이고 큰 기술만 크게. 카메라 위치는 건드리지 않는다 | `CameraKick` |
