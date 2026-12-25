# 가격 · 스팀 · 이야기 (2026-12-23): 한 일과 이어서 할 일

이어서 작업하는 세션은 여기부터 읽는다. 브랜치 `feature/hero-motion`, 마지막 커밋 `3de8cdb` (push 안 함, 원격보다 3개 앞).
**`3de8cdb` 뒤의 작업은 전부 커밋하지 않은 상태다.** 작업 트리에는 다른 세션이 고치던 것도 섞여 있다 (6장).

## 1. 이어서 할 일 (위에서부터)

| # | 할 일 | 상태 |
|---|---|---|
| 1 | 이긴 직후 결과 화면에 그 판의 뒷이야기 두 줄(`tale.<판>.after`)을 바로 보여 주기 | **사용자 답 대기** (제안함, 추천). 지금은 로비에서 깬 판을 다시 눌러야 읽힌다. 자리 후보: `game/ui/hud/hud_result_sheet.gd` (다른 세션도 고친 파일) |
| 2 | 스팀 대표 그림을 ChatGPT 로 제작 | **사용자가 요청함**, 아직 한 장도 안 뽑음 (4장) |
| 3 | 플레이 영상 (스팀 예고편) | **사용자가 요청함**, 시작 안 함. 넓어진 가로 화면으로 찍는다 (4장) |
| 4 | 체험판 다시 내보내기 | 지금 `build/steam_demo/5min_demo.exe` 는 화면 거리 · 새 이야기를 넣기 **전** 것이다 |
| 5 | 3~10장 줄거리와 새 라이벌 「지름길 상단」 승인받기 | **사용자 답 대기**. 2026-12-23 에 뼈대를 고쳤다 (3장 「이야기 다지기」). 정할 것은 [미정 사항](world/관리/미정%20사항.md) 9~12번. 승인 전에는 게임에 넣지 않는다 |
| 6 | 커밋 | 사용자가 말할 때만. 범위는 6장 |
| 7 | 사용자가 "몇 가지 고쳐야 한다"고 했다. 화면 거리 · 이야기 말고 더 있는지 묻기 | 물었고 답이 아직 없음 |

## 2. 정해진 것 / 안 정해진 것

**사용자가 정함**
- 스팀 정식판 12,900원. **스팀에 2배속을 넣지 않는다.**
- 모바일 가격은 지금 표(`data/source/shop.csv`)대로. "너무 비싸면 부담스럽다"가 기준이다.
- 뽑기 확률은 낮추되 천장은 늘리지 않는다 (커밋됨).
- 가로 화면이 너무 가깝다 → 넓힘.
- 이야기는 판을 깰 때마다 나아가야 한다. 모든 판이 같은 글이면 안 된다.
- 대표 그림과 영상은 외국인에게 잘 먹히게, 그림은 ChatGPT 로.

**내가 제안했고 아직 답이 없음**
- 스팀판에 현금 상점 · 광고를 두지 않고 뽑기는 번 재화로만 하는 것 (이대로 만들어 둠, 반대는 없었음)
- 월정액 4,900원 · 매일 주는 용사 소환권을 주 1회로 바꾸기
- 5부 10장 구성, 결과 화면에 뒷이야기

## 3. 한 일

### 모바일 가격
`shop.csv` · `missions.csv` · `balance.json` 의 뽑기 값과 미션 보상, `texts.csv` 의 상점 글, 웹사이트 확률 페이지. 상품 17개. 상점 화면은 세로 · 가로에서 확인했다.

### 스팀판 · 체험판 (자세히: docs/STEAM.md)
- `game/app/edition.gd` 가 내보내기 태그 `steam` · `demo` 를 읽어 정한다. 테스트 `tests/edition_checks.gd`.
- 체험판은 1장만 열린다. 내보낸 실행 파일로 확인했다.
- 「정식 버전에서 계속!」 단추는 `balance.json` 의 `steam.store_url` 이 비어 있어 잠겨 있다.
- 상점 문구 4개 언어, 그림(`store/steam/`, `python tools/store/steam_assets.py`), 스크린샷 초안(ko 6장 · en 5장).

### 가로 화면 거리
- `camera.landscape_frame` 46 → 60 (가로세로 약 36% 넓게). 보스 모드는 `landscape_raid_frame` 46 으로 그대로 둔다. 같이 넓히면 용이 너무 작아진다.
- 맵 네 귀퉁이와 보스전을 캡처로 봤다. **폰 가로 화면에서는 아직 보지 않았다.**

### 이야기
- 게임 안 (1 · 2장, 20판): 전투 탭 「줄거리」 = 깨기 전 `tale.<판>.scene`, 깬 뒤 `tale.<판>.after`. 「용사 이야기」 = `tale.<판>.diary`, 주인공은 `stages.csv` 의 `hero` 열. 스테이지를 바꿔도 읽던 탭이 그대로다. 테스트 `tests/tale_checks.gd`.
- 두 줄 글의 줄바꿈은 `|`. 한국어 글에는 `…` 를 못 쓴다 (글꼴에 없음, `...` 로 쓴다).
- 문서 (제안): [등불길 연대기](world/이야기/등불길%20연대기.md) · [스테이지 3~10장](world/이야기/등불길%20연대기%20스테이지.md) · [대본 1부](world/이야기/대본%201부.md) · [용사 이야기](world/이야기/용사%20이야기.md) · [지름길 상단](world/인물/지름길%20상단.md)
- 「지름길 상단」은 문서와 대본에만 있고 게임 글에는 넣지 않았다.
- 새 장을 만들면 판마다 글 3개 × 4개 언어, `hero` 열, 맵 · 몬스터가 필요하다.

### 이야기 다지기 (2026-12-23, 사용자 요청 "이야기부터 탄탄하게")
- **게임 글 9곳 × 4개 언어** (1 · 2장): `stage.forest_1` · `pass_8` · `pass_10` 소개, `tale.forest_4.after` · `forest_10.scene` · `pass_1.scene` · `pass_6.after` · `pass_7.scene` · `pass_8.after`. 메운 구멍: 선생님이 사라졌다는 말이 1장에 없었음 / 세라 · 모스가 2장에서 돌아오지 않음 / 가을이 갑자기 겨울이 됨 / 소개 글이 결말을 먼저 말하거나 장면과 같은 말을 함.
- **3~10장 제안의 뼈대** ([등불길 연대기](world/이야기/등불길%20연대기.md)): 규칙 셋(켜기와 타기는 다르다 · 길이 시간을 먹는다 · 안개는 기억을 들고 있다), 길을 타는 것은 세 번뿐, 60년 전 사람들은 아직 길 위에 있다, 리오와 미아의 비밀과 화해, 마지막 5분은 고리마다 한 겨레. 세계 규칙 · 연표 · 인물 · 복선표 · 대본 1부도 맞췄다.
- **설정집 누락 채움**: 2장 마물 10종 · 잿불룡 · 빈 등지기 · 루다 · 둥둥딱 · 도그룬 · 이름 없는 척후 · 고장 사람들 · 별빛 서고 노트, 용사 14명의 「숨긴 것 · 사람들 · 변하는 길」. 빠지면 lint `world` 가 알려 준다. 아직 빈 것은 [누락 점검표](world/관리/누락%20점검표.md).
- 세로 · 가로 × 네 언어 × 20판의 글이 칸 안에 들어가는 것을 쟀다 (깨기 전 · 깬 뒤 · 용사 이야기).

## 4. 그림과 영상을 만들 때

**대표 그림**
- 도구: `tools/art/gen_image.py <out.png> "<내용>" --kind key --style char --engine codex --ref store/ref/feature_ref_sheet.png`. 한 번에 하나씩만 돌린다. 사용자의 구독 한도를 쓴다.
- 구도 제안: 작은 용사와 거대한 적(고대 골렘 · 잿불룡)의 크기 대비, 수호석과 타워가 함께 보여 장르가 바로 읽히게, 로고 놓을 자리 비우기. 시안 3장을 뽑아 고르게 한다.
- 전에 구글 플레이 그림에서 사용자가 일러스트를 "너무 ChatGPT AI 같다"고 했다 (docs/STORE_ASSETS.md) → 게임 속 꼬마 용사 모습을 그대로 지킨다. 지금 `store/steam/` 의 키 아트 판을 쓸지는 아직 답이 없다.
- 고른 그림은 `tools/store/steam_assets.py` 의 `WIDE` · `TALL` 을 바꾸면 모든 크기로 다시 나온다. 스팀 캡슐에는 게임 이름 말고 다른 글을 넣을 수 없다.

**영상**
- 전에 정한 원칙: 실제 게임 플레이 녹화이고 AI 영상이 아니다 (docs/LAUNCH.md 5-4).
- 녹화는 Godot 의 `--write-movie` 와 `--fixed-fps`, 장면은 `tools/verify/` 의 `store_shots` · `boss_shots` · `combo_reel` 을 가져다 쓴다. ffmpeg 이 깔려 있다.

## 5. 검사 결과

| 검사 | 결과 |
|---|---|
| `python tools/lint.py` | 이번 작업은 통과. 문서를 쓸 때 다른 세션이 고치던 `game/ui/mission_row.gd` 에 `no-node-path` 1건 |
| 서버 테스트 | 131 통과 / 0 실패 |
| `pass_lobby_shots` (네 언어 로비 카드) | 문제 0 |
| 게임 전체 테스트 | 02:55 무렵 9,019 통과 / 0 실패. 그 뒤 실행에서 「이벤트 ja: 탭을 바꿔도 창이 같은 크기」가 실패했다 (1205 / 1172). 이벤트 창은 이번 작업에서 고치지 않았고 그 시각에 다른 세션이 관련 파일을 고치고 있었다. 이어서 할 때 먼저 전체 테스트를 다시 돌린다 |

- 화면 글이 칸에 들어가는지는 세로 · 가로 × 네 언어 × 20판을 재서 넘친 곳이 없었다.
- 시험은 2026-12-23 에 영역별로 나눴다: `python tools/test.py` (docs/QUALITY.md 「시험」). 위 표의 옛 명령 대신 이것을 쓴다.
- 「가로 → 세로: 상점 … 가 원래 자리로」가 가끔 실패하던 것은 배너의 반짝임(`shop_banner.gd` 의 `_shine`)이 스스로 자리를 옮겨서였다. 배치 문제가 아니라 검사에서 뺐다.

## 6. 커밋할 때

**이번 작업에서만 바뀐 새 파일**: `game/app/edition.gd` · `tests/edition_checks.gd` · `tests/tale_checks.gd` (각 `.uid`) · `tools/store/steam_assets.py` · `docs/STEAM.md` · 이 문서 · `docs/world/이야기/` 의 새 글 4개 · `docs/world/인물/지름길 상단.md` · `store/steam/`

**이번 작업의 줄이 들어 있는 파일** (다른 세션의 줄이 섞였을 수 있다. `git diff` 로 덩어리마다 확인):
- 데이터: `shop.csv` · `missions.csv` · `stages.csv` · `texts.csv` · `schema.json` · `balance.json`(섞임: ui · render) · `data/generated/*`
- 코드: `profile.gd` · `game_db.gd` · `screen_mode.gd` · `field_entry.gd` · `local_backend.gd` · `battle_page.gd` · `stage_brief.gd` · `shop_page.gd`(섞임)
- 테스트 · 도구: `tests/suites/*.gd` · `server/test/api.test.ts` · `server/test/admin.test.ts` · `pass_lobby_shots.gd` · `shop_layout_shots.gd`
- 그 밖: `export_presets.cfg` · `CLAUDE.md` · `docs/LANDSCAPE_AND_STATS_2026-12.md` · `web/landing/**/rates/` · `docs/world/` 의 홈 · 4장 이후 구상 · 복선 관리표

**다른 세션이 만든 아직 커밋 안 된 새 파일에 이번 작업이 한두 줄 들어간 것**: `game/app/pages/shop_layout.gd` (상점 칸 자리 · 재화 단) · `tests/wide_page_checks.gd` (탭 되돌리기 · 배너 반짝임 빼기). 이 둘은 가로 화면 작업의 다른 새 파일(`*_layout.gd`, `wide_split.gd`, `gilt_*`, `hud/*`)과 묶여 있어 따로 커밋하면 컴파일이 깨진다. 그 작업과 순서를 맞춘다.

`game/app/pages/combo_fx.gd`, `tests/tmp_*`, `art/sprites/**`, 지워진 `lobby*.ogg` 와 `art/collection/trim/*.svg` 는 이번 작업이 아니다. 되돌리거나 함께 커밋하지 않는다.
이야기 · 가격은 서버도 같은 데이터(`data/generated`)를 읽으므로, 출시 전에 서버 배포가 필요하다. 배포는 사용자가 말할 때만.

## 7. 출시까지 남은 큰 것
- Steamworks 가입과 앱 등록비 100달러 (사용자가 직접). 앱 번호가 나오면 `store_url` 을 채운다.
- 분량: 20판 약 100분이라 스팀 환불 기준 2시간보다 짧다. 100판이면 약 8시간이다.
- 웹사이트 약관 등의 TODO 14개 (`python web/check.py --release`).
- 테스트용 설정 `gacha.own_everything` · `shop.test_purchase` 가 켜져 있다. 출시 전에 끈다 (스팀판은 전부 보유를 무시한다).
