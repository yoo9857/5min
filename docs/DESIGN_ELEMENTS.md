# 속성과 장갑 (상성)

피해 = 공격력 × **장갑 배수** × **속성 배수**. 규칙은 `game/progression/affinity.gd` 한 곳, 수는 모두 표에 있다.

![속성 상관관계도](img/elements_map.png)

![장갑 상관관계도](img/armor_map.png)

두 그림은 표를 읽어 그린 것이다. 표를 고치면 `python tools/art/gen_elements.py map`.

## 속성 (`data/source/elements.csv`)

- 14개가 고리로 서서 늘 **다음 칸을 이기고**, 하나씩을 더 이긴다. 모두 2승 2패라 표만 보면 치우침이 없다 (`elements.test_chart_is_even`).
- 이기면 `elements.strong`(1.4)배. 지는 쪽이거나 같은 속성이면 `elements.dull`(0.7)배. 상관없으면 그대로. 빛과 어둠은 서로에게 강하다.
- 이야기 속 뜻은 docs/world/세계/열네 빛.md.

## 장갑 (`data/source/hides.csv`)

몸 5가지(말랑한 몸 · 단단한 껍질 · 갑옷 · 돌 몸 · 나는 몸) × 때리는 방식 4가지(찌르기 · 베기 · 부수기 · 마법).

| 누가 | 속성 | 방식 |
|---|---|---|
| 기본 타워 | `towers.csv` element | 공격이 정한다: 화살 = 찌르기, 캐논 = 부수기, 레이저 = 마법. 얼음 타워는 피해 대신 **둔화**가 속성을 탄다 |
| 특별 타워 | 몸체 부품의 element | 무기 부품의 attack |
| 용사 기본 공격 | 없음 | 손에 보이는 무기 (`weapon_types.csv` strike) |
| 용사 기술 | `skills.csv` element | 없음 |
| 마물 | `monsters.csv` · `frost_foes.csv` element | — (hide = 몸) |

보스 모드의 잿불룡은 기록을 겨루는 판이라 상성을 받지 않는다 (`raid_keeper.gd take_damage`).

## 치우치지 않게

- 표가 공평해도 **나오는 마물**이 치우치면 어떤 속성만 센다. 스테이지마다 마물 체력으로 가중한 평균 배수가 챕터마다 모든 속성에서 0.85~1.15 안에 있어야 한다 (`elements.test_no_element_is_left_behind`). 웨이브나 마물 속성을 고치면 이 시험이 알려준다.
- 뽑기 없이도 길이 있게, 스테이지마다 기본 타워 가운데 하나는 0.95 이상 통해야 한다.

## 화면에서

- 설치 칸: 왼쪽 위 = 그 타워의 속성, 오른쪽 위 = **다음 적**에게 잘 통하면 초록 위 화살표, 안 통하면 빨강 아래 화살표 (`HudBuildBar.versus`).
- 다음 적 알약: 얼굴 옆에 그 적의 속성. 보스 체력 줄 · 스테이지 카드: "약점" 메달 둘 (`WeakRow`).
- 용사 · 무기 화면: 능력치 탭 왼쪽 위에 기본 공격이 때리는 방식("베기 공격"), 스킬 그림의 오른쪽 아래에 기술의 속성 메달.
- 졌을 때의 조언: 남은 마물에게 타워들이 잘 안 통했으면 초록 화살표를 보고 짓게 한다 (`DefeatCoach`, `guide.coach.dull`).
- 피해 숫자: 약점이면 금빛으로 크게 + 「약점!」, 안 통하면 잿빛으로 작게 + 「팅!」 (`balance fx.edge_*`).
- 속성표 창(`ElementSheet`): 타워 화면의 속성 이름표나 스테이지 카드의 "약점" 메달을 누르면 열린다. 메달을 고르면 화살표와 속성 카드가 바뀐다. 장갑표는 게임에 싣지 않는다 (사용자 결정 2026-12-24): 몸은 그림에서 보이고, 잘 통하는지는 설치 칸의 화살표와 「팅!」 이 알려 준다. 배수표는 이 문서에만 있다.

## 속성 늘리기 (새 챕터)

1. 이기는 화살표 두 개를 골라 **가른다**: a→b 를 a→새→b 로. 이러면 나머지도 새 속성도 2승 2패 그대로다. 하나는 고리에서 이웃한 화살표를 골라 그 사이에 자리(order)를 잡는다.
2. `elements.csv` 에 한 줄, `texts.csv` 에 `element.<id>.name` · `.lore` · `.over.<이기는 속성>` 두 줄.
3. 메달: `art/elements/prompts.json` more 에 지시문 → `gen_image.py` 로 `raw/<id>.png` → `python tools/art/gen_elements.py process` → `--import`.
4. 속성표 창과 상관관계도는 수에 맞춰 저절로 그려진다.
