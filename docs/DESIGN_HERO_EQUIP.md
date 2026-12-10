# 용사 그림 — 몸 · 얼굴 · 무기 세 겹 (구현 설계)

> 상위 문서: `docs/DESIGN.md` 3장(용사) · 5장([무기] 탭). 이 문서는 용사를 **몸 · 얼굴 · 무기 세 겹**으로 나눠 그리는 그림 · 데이터 · 계산 · 표시 · 도구 · 검사.
> 원칙: 수치는 CSV · `balance.json`, 그림은 도구로 만들고 같은 이름으로 넣으면 교체, 계산은 노드를 모르는 순수 함수(테스트로 고정).

## 0. 왜 세 겹인가
| 겹 | 만드는 법 | 보장되는 것 |
|---|---|---|
| **몸** (머리 · 무기 없음) | 프레임 그림 — 팔다리가 그려져 있다 | 팔다리가 자연스럽다. 돌리지 않으니 꺾이거나 망토를 뚫을 일이 없다 |
| **얼굴** | 대표 머리 몇 장(기본 · 외침 · 집중) | 모든 프레임에서 얼굴이 같다. 프레임마다 목 자리에 붙고 기울기 · 크기만 바뀐다 |
| **무기** | 무기 그림 한 장(아이콘 겸용) | 프레임마다 손 자리에 붙는다. 무기를 바꿔도 몸 · 얼굴은 그대로 → 그림 수 = 용사 + 무기 (곱이 아니라 합) |
- **하지 않는 것**: 팔다리를 잘라 뼈로 돌리는 컷아웃. 이 손그림 체에서는 손목 · 소매 · 망토가 겹쳐 종이 인형처럼 보였고(다리 꺾임 · 망토 관통),
  전문 리거 없이 자동으로는 그 수준을 넘지 못했다. 팔다리는 프레임 그림 안에 둔다.
- 해부학(어느 팔이 어느 어깨에서 나오나)은 몸 프레임 그림이 정한다 → 몸 프레임은 생성할 때 "어느 어깨"를 지시문에 못 박고, 사람이 미리보기로 본다 (7장).

## 1. 구조
```
HeroRig (전투, Node3D — 매 프레임 카메라와 같은 방향 = 빌보드를 직접)      HeroPreview (로비, 2D — 같은 계산)
 층(카메라 쪽, equip.layer_gap 배수)
 −3   빛 (등급, 가산) — 실루엣 둘레로만 번짐
 −2   무기 뒤 토막 (프레임 layer/tail = back 일 때)
 −1   무기 손잡이 토막 — 주먹 뒤 (주먹 샌드위치)
  0   몸 프레임
 +1   얼굴 (rig frames.N.head: 대표 머리 · 목 자리 · 기울기 · 크기)
 +1.5 머리 위 덮개 (원래 그림에서 머리 앞에 있던 몸 — 치켜든 주먹 등, 있을 때만)
 +2.5 무기 앞 토막 (날 · 머리 / 손잡이 끝)
 +3   휘두르기 궤적 · +3.5 무기 끝 번쩍
```
- Godot `BILLBOARD_ENABLED` 는 노드 회전을 버려 얼굴 · 무기를 기울일 수 없다 → `HeroRig` 가 `global_basis` 를 카메라와 맞추고 자식은 빌보드를 끈다.
- 왼쪽을 볼 때는 계산(`EquipPose`)이 x 와 각도를 뒤집고 각 그림에 `flip_h`.
- 몸 세트가 없으면 `HeroLook.resolve` 가 빈 사전 → 도형으로 대신 (옛 "무기 든 그림"으로 대신하지 않는다). 무기 그림이 없으면 기본 무기, 그것도 없으면 맨손.

## 2. 그림
### 2.1 몸 — `art/sprites/<직업>_body/`
- `frame_NN.png` (머리 · 무기 없음), `frame_NN_over.png` (머리 위 덮개, 있을 때만), `head_<표정>.png`, `portrait.png`(카드 초상), `<직업>_body.json`, `rig.json`.
- 재료는 무장 원본 `art/sprites/<직업>/`(게임 화면에는 안 씀): 머리 위 · 양옆 여백(`pad`) · 머리 가로 위치 맞춤(`recenter`) · 동작 시트(`extend`) · 손 고친 프레임(`fix`).
- 동작: idle(대기 · 숨쉬기) · run(4) · attack(예비 동작 → 휘두르기 → 타격 → 마무리, `hit` = 타격 프레임, `durations`) · pose(착용 샷).
### 2.2 얼굴 — 대표 머리
- `body_prompts.json` `heads`: 표정마다 그 머리를 떼어 올 프레임 (기본 = 대기, 외침 = 찌르기, 집중 = 예비 동작). 프레임마다 가장 잘 맞는 표정을 고른다(비슷하면 기본).
- 목 자리(`anchor`) = 대표 머리 아래쪽 가운데. 프레임마다 `head { variant, main, deg, scale }` — 목 자리를 main 에, deg 만큼, scale 배.
### 2.3 무기 — `art/weapons/<그림>.png` (한 장이 아이콘이자 손에 든 그림)
- `tools/art/gen_weapons.py process` → `held/<그림>.png`(끝이 위) · `held/<그림>_glow.png` · `weapons.json`
  (주성분 축으로 세움, 가드 = 아래쪽 절반에서 가장 넓은 줄, 손잡이 = 가드 아래 좁은 구간 가운데, 가드가 없으면 `weapon_types.csv grip` 비율).
### 2.4 rig.json
```json
{ "fist": 31.5, "source_md5": "…",
  "heads": { "neutral": { "file": "head_neutral.png", "anchor": [120.0, 205.0], "size": [230, 220] } },
  "frames": { "0": { "main": [345.7, 431.8], "deg": 130.3, "layer": "front", "tail": "back",
                      "head": { "variant": "neutral", "main": [281.0, 333.0], "deg": 0.0, "scale": 1.0 } } } }
```
- `main · deg` = 무기 손잡이 자리 · 무기 끝 방향(위 0, 시계 +), `layer · tail` = 무기 머리 · 꼬리 토막을 몸 앞/뒤, `head.over` = 머리 위 덮개 그림. 사람이 고칠 값은 `rig_fix.json`.

## 3. 만드는 흐름 — `tools/art/rig_heroes.py`
```
generate : 무장 프레임마다 "무기만 지운 같은 그림" (gen_image.py --kind edit)
heads    : 무기 없는 몸 프레임마다 "머리만 지운 같은 그림" (마네킹처럼, 짧은 목)
process  : ① 맞추기 (생성 그림을 프레임 좌표로, 배치 → ECC 아핀)
           ② 무기 마스크 → 마스크 안만 지운 그림, 밖은 원본 픽셀 → 무기 없는 몸
           ③ 기본 무기를 원래 무기 픽셀에 끼워 맞춤 → 프레임마다 손 자리 · 각도 · 앞뒤 (몸 뒤로 숨는 만큼 감점 — 뒤집힌 답 방지)
           ④ 머리 마스크(넓혀서) → 머리 없는 몸 + 대표 머리(표정별) → 프레임마다 가장 잘 맞는 표정을 목 자리에 끼워 맞춤 (몸에 가려진 곳은 점수에서 뺌)
           ⑤ 머리 위 덮개: 원래 그림에서 머리 위쪽 70% 안에 보이던 몸 중 머리 밖 몸에서 이어진 덩어리만 (턱 · 목 둘레 어긋남은 제외)
           ⑥ 카드 초상 (대기 · 얼굴 · 기본 무기)
preview  : 프레임마다 원본 | 몸만 | 무기마다 세 겹 합친 모습 → art/build/rig_<직업>.png (사람이 직접 본다)
```

## 4. 데이터
- `weapon_types.csv`: hands · length(손에 든 길이 = 캐릭터 키 × 이 값) · grip · muzzle(none/tip) · trail.
- `weapons.csv`: type · starter(직업마다 하나, 아무것도 안 꼈을 때) · art · scale · glow · mods.
- `balance.json` `equip`: layer_gap · max_length · rarity_glow · glow_pulse · trail_sec · trail_alpha · shot_sec · muzzle_drop_sec.
- 프로필: `weapons: { class: id }` (`""` = 기본 무기).

## 5. 계산 — `EquipPose` (순수 함수)
- `solve(rig_frame, fist, held, s, frame_size, flip)` → 무기 세 토막(손잡이 · 머리 · 꼬리)의 자리 · 각도 · 앞뒤, 끝 · 날 밑동 자리.
- `head_place(head_frame, head_meta, frame_size, flip)` → 얼굴 그림 가운데 자리 · 기울기 · 크기.
- 테스트: 400회 무작위(길이 불변 · 좌우 반전 대칭 · 세 토막의 합 · 손잡이는 늘 몸 뒤 · 머리/꼬리 층), 0도/90도 방향, 얼굴(기울기 0 이면 목 자리 그대로 · 좌우 반전 대칭 · 자리 없으면 안 그림).

## 6. 표시
### 6.1 전투 — `HeroRig`
- 공격 `attack(interval)`: 공격 애니메이션 전체를 공격 간격의 90% 안에 맞춰 재생 (공속이 빨라지면 동작도 빨라짐).
- 타격 프레임: `Player` 는 노린 몬스터 · 퍼짐 각만 정해 두고 `take_hit()` 순간에 그 몬스터의 지금 위치로 다시 겨눠 쏜다. 못 쐈으면 다음 공격 · 공격 간격에서 바로.
- 검 궤적: 프레임이 바뀔 때 앞 프레임의 칼 → 지금 칼 사이를 7점 호로 메운 띠 (무기 빛 색).
- 지팡이: 타격 순간 끝이 번쩍, 공은 끝에서 보이기 시작해 판정 경로(발밑 → 몬스터 일직선)로 합류. 공 색 = 무기 빛 색.
- 맞으면 hit 애니메이션(있을 때만, 공격 중엔 끊지 않음).
### 6.2 로비 — `HeroPreview`
- 같은 세 겹 · 같은 계산. [무기] 탭: 카드를 누르면 바로 입어 보기, [장착] → 착용 샷(무기가 돌며 날아와 손에 꽂힘 + pose + 빛). 착용 샷 동안 아이콘 배지는 숨김.
- [캐릭터] 탭 카드 = `portrait.png`, 상세 · [전투] 탭 = 지금 든 무기를 쥔 미리보기.

## 7. 기계가 지키는 것 · 사람이 보는 것
- **lint** `equip-art`(무기 아이콘 지문 · 손잡이 비율) · `anim-event`(hit · durations 범위) · `hero-rig`(프레임마다 손 자리 · 얼굴 자리, 대표 머리 · 덮개 그림, 재료 지문, 되풀이 동작의 각도 튐).
- **테스트**: 착용 계산 성질 · 얼굴 자리 성질 · 겉모습(세 겹 · 프레임마다 손/얼굴 자리 · 카드 초상 · 몸 세트 없으면 빈 사전) · 전투(얼굴 겹 · 손에 든 무기 · 지팡이만 끝에서) · 공격 타이밍(타격 프레임 · 공속 맞춤 · 판정 경로) · 맞음 움찔 · [무기] 탭.
- **사람**: `rig_heroes.py preview` 미리보기와 `tools/verify/equip_shots.tscn` 전투 근접 사진. 해부학(팔 · 어깨)은 기계가 못 잡으므로 여기서 본다 —
  틀린 프레임은 `body_prompts.json "fix"` 에 "어느 팔이 어느 어깨에서" 를 못 박아 그 프레임만 다시 그린다.

## 8. 넓히기
- 스킨 = 몸 세트(+ 얼굴) 교체, 무기와 독립. 표정 추가 = `heads` 에 프레임 하나. 동작 추가 = `extend` 표에 프레임 이름 · 애니메이션.
- 맞음 움찔 · 쓰러짐 · 부활 동작, 두손 대검 자세 세트.

## 9. 지금 상태 · 이어서 할 일 (2026-12-10 기준, 브랜치 `feature/hero-layers`)
**된 것**: 무기 착용 시스템 전체(데이터 · 계산 · 전투 · 로비 · 착용 샷 · 타격 프레임 · 궤적 · 지팡이 발사), 몸 프레임(검사 11 · 마법사 10, 무기 없음, 손 자리 측정),
세 겹 코드(`HeroRig` · `HeroPreview` · `EquipPose.head_place` · lint · 테스트), 머리 분리 도구(`heads` · `process` 의 ④⑤⑥).
검사 머리 지우기 8/11장 생성 · 확인 완료(원본과 거의 같게 합쳐짐, 표정 기본 · 외침 · 집중).

**남은 것 (ChatGPT 이미지 생성 한도 때문에 멈춤)** — 이것만 하면 세 겹이 완성된다:
```
python tools/art/rig_heroes.py heads swordsman      # 머리 지우기: 검사 8 · 9 · 10번 (이미 있는 것은 건너뜀)
python tools/art/rig_heroes.py heads mage           # 마법사 0~9번
python tools/art/rig_heroes.py process swordsman    # 머리 분리 → 머리 없는 몸 + 얼굴 자리 + 덮개 + 카드 초상
python tools/art/rig_heroes.py process mage
python tools/art/rig_heroes.py preview swordsman    # art/build/rig_<직업>.png — 해부학 · 얼굴 맞춤 · 덮개를 눈으로 확인
python tools/art/rig_heroes.py preview mage
```
그다음 검사 순서(CLAUDE.md): 데이터 빌드 → `python tools/lint.py` → `bash tools/check_scripts.sh <godot>` → 테스트 →
`godot --path . --resolution 720x1280 res://tools/verify/equip_shots.tscn` 사진을 직접 본다.
- 지금(머리 분리 전)은 lint `hero-rig` 4건(얼굴 겹 없음 · 재료 지문)과 테스트 8건(얼굴 겹 · 카드 초상)이 실패한다 — 위를 마치면 통과해야 정상.
- 머리 분리 전에도 게임은 돈다: 몸 프레임에 머리가 붙어 있어 그대로 보이고, 무기는 손에 붙는다.
- 틀린 프레임(팔 · 어깨)은 `art/sprites/raw/body_prompts.json "fix"` 로 그 프레임만 다시 → `generate --only N` → `heads --only N` → `process`.

**집에서 처음 할 것**
- Godot 4.7.2 (`GODOT` 환경변수 또는 `tools/dev_run.py` 의 기본 경로), 받은 뒤 한 번 `godot --headless --path . --import` (클래스 목록).
- Python 3.11 + `pip install numpy opencv-python pillow`.
- 그림 생성: Codex CLI(`npm i -g @openai/codex`) + ChatGPT 로그인 (`tools/art/gen_image.py` 가 씀). 사용 한도가 있다 — 실패한 장은 다시 돌리면 그 장만 만든다.

**알려진 것**: 칼을 머리 위로 들 때 체력바가 칼에 조금 겹친다. 마법사 프레임은 머리 분리 뒤 사람이 한 번 봐야 한다.
