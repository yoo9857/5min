# 글자 시스템 (다국어 · 줄거리 · 아이템 글자 관리)

줄거리 · 아이템이 계속 늘어나도 **글자는 한 곳(표)에서, 같은 절차로, 기계가 검사하며** 관리한다.
지원 언어: 한국어 `ko` · 영어 `en` · 일본어 `ja` · 중국어 간체 `zh` (`data/config/balance.json` `locales`, 첫 번째가 기본).
출시 · 운영 전체 설계는 [GLOBAL_OPS.md](GLOBAL_OPS.md).

## 1. 구조 (기술 스택)

```
data/source/texts.csv ──(데이터 빌드 tools/build_data.gd + schema.json)──▶ data/generated/texts.json
        ▲                                                                        │
 tools/texts.py (현황 · 검사 · 동기화 · 번역 내보내기/가져오기)                      ▼
        ▲                                                   GameDB._load_texts → Godot TranslationServer (언어마다 Translation)
 lint `texts` · `i18n`  ·  테스트 "글자 표" · "글꼴" · "언어"                        │
                                                                                 ▼
                                      코드: T.t("키", [값]) · T.data("stage", id, "name", 원래 값)   (game/text.gd)
                                      글꼴: UiTheme.font_for(언어)  ← balance.json fonts (기본 + 언어별 보조)
                                      언어: Profile.language()  ← 설정에서 고른 것 → 기기 언어 → 영어
```

| 부분 | 파일 | 하는 일 |
|---|---|---|
| 글자 표 | `data/source/texts.csv` | `key` · 언어 열(`ko` `en` `ja` `zh`) · `note`(번역자에게 주는 설명). 사람이 고치는 유일한 곳 |
| 규칙 | `data/schema.json` `texts` | 열 정의 (언어 추가 = 열 추가) |
| 실행 | `game/text.gd` (`T`) · `game/game_db.gd` | 키 → 지금 언어 글자, 빈 칸 대신하기, 값 끼우기 |
| 글꼴 | `game/ui/ui_theme.gd` `font_for` · `art/fonts/` | Jua(한글 · 라틴) + 일본어 M PLUS Rounded 1c + 중국어 ZCOOL KuaiLe (모두 SIL OFL) |
| 관리 도구 | `tools/texts.py` | `status` · `check` · `sync` · `export` · `import` |
| 자동 검사 | `tools/lint.py` `texts` · `i18n`, `tests/suites/lobby.gd` · `story.gd` | 아래 4장 |

**키 이름 규칙**: `묶음.이름` 소문자 · 숫자 · `_` (예: `story.start`). 묶음 = 화면이나 기능(`nav` `settings` `story` `result` …).
데이터 표의 글자는 `<표 묶음>.<id>.<칸>` — 지금 `chapter.<id>.name|title|synopsis`, `stage.<id>.name|synopsis`.
값이 들어갈 자리는 `%s`(글자) · `%d`(정수)이고, 모든 언어에서 개수와 순서가 같아야 한다.

## 2. 일하는 순서

### 화면 글자를 새로 넣을 때
1. `texts.csv` 에 키와 한국어, `note`(어디에 나오고 값이 무엇인지)를 적는다. 다른 언어는 비워 둬도 된다.
2. 코드에서 `T.t("키")` 로 부른다. 한글을 코드에 직접 쓰면 lint `i18n` 이 막는다 (기준보다 늘어날 때).
3. 데이터 빌드 → `python tools/lint.py` → 테스트.

### 줄거리 · 스테이지 · 챕터를 늘릴 때
1. `chapters.csv` · `stages.csv` 에 항목을 추가한다 (한국어 원문 포함).
2. `python tools/texts.py sync` — 새 항목의 키가 글자 표에 자동으로 추가된다 (한국어는 채워지고 나머지는 빈 칸).
   안 돌리면 lint `texts (content)` 가 알려 준다.
3. 번역 전까지는 영어 → 한국어 순으로 대신 보인다. 번역은 아래 절차로.

### 아이템(무기 · 타워 · 몬스터 · 카드) 이름을 언어별로 만들 때 — 아직 안 옮김
1. `tools/texts.py` 의 `CONTENT` 에 표를 추가한다 (예: `"weapons": ("weapon", ["name", "desc"])`).
2. 그 이름을 보여 주는 코드에서 `T.data("weapon", id, "name", 원래 값)` 으로 바꾼다.
3. `sync` → 번역. (지금은 표의 한글이 그대로 나온다 — 영어 화면의 "고대 골렘" 같은 것)

### 번역을 맡기고 받을 때
```
python tools/texts.py export ja 번역_ja.csv --missing    # 빈 칸만: key · note · ko · en · ja
  … 번역자가 마지막 열만 채운다 (%s · %d 는 그대로) …
python tools/texts.py import ja 번역_ja.csv              # 값 자리가 원문과 다른 줄은 거절하고 알려 준다
python tools/texts.py status                              # 언어별 진행률, 묶음별 빈 칸 수
```

### 언어를 추가할 때
1. `balance.json` `locales` 에 코드, `schema.json` `texts` 와 `texts.csv` 에 열, `lang.<코드>` 키(그 언어로 쓴 언어 이름).
2. 그 언어 글자가 기본 글꼴에 없으면 `art/fonts/` 에 글꼴(라이선스 확인)을 넣고 `balance.json` `fonts.extra.<코드>` 에 순서대로 적는다.
   lint `texts (glyph)` 가 그 언어의 모든 글자가 글꼴 묶음에 있는지 확인한다.
3. `tools/verify/story_shots` 의 언어 목록에 추가해 화면 사진을 찍어 본다.

### 출시 전
`python tools/texts.py check --release` — 빈 칸이 하나라도 있으면 실패. 원어민 검수(LQA)는 화면 사진(`evidence/story_*/lang_*.png`)으로 한다.

## 3. 예외 처리 (잘못돼도 화면은 멈추지 않는다)

| 상황 | 게임에서 일어나는 일 | 미리 잡는 곳 |
|---|---|---|
| 코드가 부른 키가 표에 없다 | 키 이름을 그대로 보여 주고 경고 한 번 (`T.t`) | lint `texts (undefined)` |
| 그 언어 칸이 비어 있다 | 영어 → 한국어 → 키 순으로 대신 (`GameDB.text_in`) | `texts.py status`, 출시 전 `check --release` |
| `%s` · `%d` 개수가 넘긴 값과 다르다 | 값을 끼우지 않은 글을 보여 주고 오류 기록 (`T.t`) | lint `texts (placeholder)`, `import` 가 거절 |
| 언어마다 `%s` · `%d` 가 다르다 | 위와 같음 | lint `texts (placeholder)` |
| 글꼴에 없는 글자 | 그 언어의 보조 글꼴 → 기기 글꼴 → 네모 | lint `texts (glyph)` (`fonts.system_ok` 의 글자는 기기 글꼴에 맡김: 지금 `·`) |
| 글꼴 파일이 없다 | 그 글꼴을 건너뛰고 경고 한 번, 기본 글꼴도 없으면 엔진 기본 글꼴 (`UiTheme.font_for`) | 테스트 "글꼴" |
| 저장된 언어가 지원 목록에 없다 | 기기 언어 → 영어 (`Profile.language`) | 테스트 "언어" |
| 번역이 길어 칸을 넘는다 | 칸 크기는 그대로, 글자 크기를 단계별로 줄여 맞춤 (`BattlePage.fit_font`) | 테스트 "이야기 화면 배치" (모든 언어에서 자리 고정 · 글이 칸 안) |
| 데이터 표 항목은 있는데 키가 없다 | 표의 한국어 원문이 나온다 (`T.data` 의 원래 값) | lint `texts (content)` → `sync` |
| 지운 항목의 키가 남았다 | 영향 없음 (쓰이지 않음) | lint `texts (content)` |
| 글자 표 파일이 깨졌다 | 데이터 빌드가 실패해 예전 생성 파일로 계속 돈다 | 데이터 빌드 오류 |

## 4. 자동 검사 목록

| 검사 | 잡는 것 |
|---|---|
| lint `texts` | 키 형식 · 중복 · 값 자리 불일치 · 표에 없는 키를 부름 · 데이터 표와 어긋남 · 언어 열/이름 키 없음 · 글꼴에 없는 글자 |
| lint `i18n` | 화면 코드에 한글을 직접 쓴 줄 수가 기준(`tools/i18n_baseline.json`)보다 늘어남 |
| 테스트 "글자 표" | 값 자리 수, 빈 칸 대신하기, 값 개수가 틀려도 안 멈춤 |
| 테스트 "글꼴" | 언어마다 줄거리의 모든 글자가 그 언어 글꼴 묶음에 있음 |
| 테스트 "언어" · "이야기 화면 배치" | 언어를 바꾸면 글자가 바뀜 / 모든 언어에서 배치가 그대로이고 글이 칸 안 |
| `story_shots` | 언어별 화면 사진 (`lang_ja` · `lang_zh` · `english` …) |

## 5. 유지보수 규칙

- **원문은 한국어**: 뜻이 바뀌면 한국어를 고치고, 다른 언어 칸을 비운 뒤 다시 번역을 맡긴다 (낡은 번역을 남기지 않는다).
- **키는 바꾸지 않는다**: 뜻이 달라지면 새 키를 만든다. 안 쓰는 키는 `status` 가 알려 주면 지운다.
- **글자를 이어 붙이지 않는다**: `"A" + 이름 + "B"` 대신 `%s` 가 든 한 문장으로 (언어마다 어순이 다르다).
- **그림에 글자를 넣지 않는다**: 생성 지시문은 글자 금지 (언어별 그림을 만들지 않기 위해). 도장의 "CLEAR" 처럼 꾸밈으로 쓰는 영어만 예외.
- **한글 빚 줄이기**: 화면 코드에 남은 한글 줄(지금 143줄, 대부분 전투 HUD)을 파일 단위로 옮긴다. 옮긴 뒤 `tools/i18n_baseline.json` 을 지우고 lint 를 다시 돌려 기준을 낮춘다.
- **번역 품질**: 지금 일본어 · 중국어 · 영어는 기계가 쓴 초벌이다. 출시 전에 원어민 검수를 받는다.
- **중국어 번체 · 다른 언어**: 간체(`zh`)만 있다. 번체는 열(`zh_tw`)과 글꼴을 따로 준비해야 한다.
