# 스팀판 · 체험판

> 2026-12-23 작성. 상점 문구, 그림 목록, 체험판 빌드, 등록 순서. 규격은 Steamworks 공식 문서에서 확인했다 (맨 아래).

## 1. 스팀판은 폰판과 무엇이 다른가

| | 폰 (Android · iOS) | 스팀 정식판 | 스팀 체험판 |
|---|---|---|---|
| 값 | 무료 + 현금 상점 · 광고 | 12,900원 | 무료 |
| 이야기 | 전부 | 전부 | 1챕터 (10 스테이지) |
| 무한 모드 · 보스 모드 | 1-10 을 깨면 | 같음 | 같음 |
| 뽑기 | 보석 · 뽑기권 | 게임에서 번 것만 (확률 · 천장은 폰과 같음) | 같음 |
| 상점 [재화] 탭 | 보석 상품 · 코인 교환 | 「보석 모으기」(출석 · 일일 미션 · 보석이 남은 이벤트를 그림 카드로, 누르면 그 창) · 코인 교환. `game/app/pages/gem_sources.gd`, 양은 표에서 센다. 사진은 `tools/verify/steam_shop.tscn` | 같음 |
| 얼리 억세스 특전 | 없음 | 우편 한 통: 붉은 보석 1,000개 + 「황금 날개」(능력치 없는 꾸미기, 모든 용사 공용) | 없음 |
| 현금 상품 · 광고 보상 · VIP | 있음 | 없음 | 없음 |
| 전투 2배속 | VIP 상품 | **없음** (사용자 결정 2026-12-23) | 없음 |

코드는 `game/app/edition.gd` 한 곳이 정한다. 내보내기 기능 태그 `steam` · `demo` 를 읽고, 폰 · 개발 실행에는 둘 다 없다. 테스트는 `tests/edition_checks.gd`.

### 얼리 억세스 특전 (사용자 요청 2026-12-23)

- 세이브마다 한 번, 사라지지 않는 우편으로 간다 (`game/app/early_gift.gd`, 내용 `balance.json early_access.mail`). 이미 하던 세이브도 다음에 켤 때 받는다.
- **테스터판(`steam,tester`)에는 보내지 않는다**: 기본 시작(환영 선물)에 테스터 선물 보석 3,000개만 (사용자 2026-12-25). 저장 폴더도 따로다 (`%APPDATA%\5min_tester`, project.godot 의 `custom_user_dir_name.tester`): 개발하던 컴퓨터에서 켜도 처음 상태로 시작한다.
- **얼리 억세스가 끝나는 업데이트에서 `early_access.on` 을 `false` 로** 바꾼다 → 그 뒤에 시작한 사람에게는 가지 않고, 이미 받은 사람의 날개는 그대로다.
- 날개는 용사 · 무기 탭의 [신의 축복] 단추 → 「신의 축복」 창의 날개 칸에서 달고 뗀다 (처음 받는 순간의 연출만 `WingSheet`). 만드는 법은 docs/DESIGN_HERO_EQUIP.md 12장.

## 2. 체험판 만들기

```bash
<godot> --headless --path . --export-release "Windows (스팀 체험판)" build/steam_demo/5min_demo.exe
```

- 2챕터를 펼치면 "정식 버전에서 이어지는 이야기예요"와 [정식 버전에서 계속!] 이 나온다. 이 단추는 `balance.json` 의 `steam.store_url` 을 연다. 스팀 앱 번호가 나오기 전이라 비어 있고, 비어 있는 동안 단추는 잠겨 있다.
- 저장 폴더가 정식판과 같다. 같은 PC 라면 체험판 기록이 정식판으로 이어진다. 개발 PC 에서 실행하면 **개발 중인 기록을 함께 쓴다**.
- 정식판: `--export-release "Windows (스팀 정식판)" build/steam/5min.exe` (`custom_features="steam"`, 2026-12-23).
- 조작: 키보드(W A S D 이동 · 1~5 타워 · Tab 일반 / 특별 · Esc 일시정지) · 마우스 · 게임패드(`game/app/pad.gd` · `game/battle/battle_keys.gd`). 메뉴는 스틱으로 커서를 움직여 A 로 누른다. **진짜 패드 · 스팀 덱으로는 아직 해 보지 않았다.**

## 3. 상점 문구

짧은 설명은 스팀 칸에 맞게 짧게 썼다. "인앱 결제 없음"은 스팀판에만 맞는 말이므로 폰 문구로 옮기지 않는다.

### 한국어

**이름** 5분만 버텨!

**짧은 설명**
딱 5분만 버텨라! 등을 켜는 꼬마 용사로 직접 뛰고 싸우며 타워를 짓고, 1분마다 보급 카드를 골라 매번 다른 조합으로 금이 간 수호석을 지키는 로그라이크 액션 디펜스.

**자세한 설명**
백 년 동안 세상을 지킨 다섯 수호석에 금이 갔습니다. 다시 봉인하는 데 필요한 시간은 딱 5분. 등을 켜던 열두 아이가 돌 앞을 막는 동안, 온 마을이 뒤에서 탑을 세웁니다. 사방에서 몰려오는 마물로부터 수호석을 지키고, 끝까지 버티세요.

- **한 판 5분.** 시간이 갈수록 웨이브가 거세집니다. 마지막 1초까지 버티면 승리입니다.
- **직접 뛰는 디펜스.** 용사를 움직여 싸우면서 길 밖 빈 땅 어디에나 타워를 짓습니다.
- **매번 달라지는 조합.** 보급 카드 세 장 중 하나를 골라 연쇄, 폭발, 치명타 같은 힘을 쌓습니다.
- **나만의 타워 조립.** 받침, 몸체, 무기, 룬을 바꿔 끼우면 성능도 모습도 달라집니다. 부품 50여 개, 숨은 조합 13가지.
- **용사 14명, 무기 38개.** 용사마다 싸우는 방식이 다릅니다.
- **이야기 30 스테이지, 무한 모드, 거대 보스전.** 이야기를 끝낸 뒤에도 기록에 도전할 수 있습니다.

인앱 결제와 광고가 없습니다. 용사와 장비는 모두 게임을 하며 얻습니다. 일부는 확률형 소환으로 얻으며, 소환에 쓰는 재화는 게임 안에서만 벌 수 있습니다.

### English

**Name** Hold Out 5 Minutes!

**Short description**
Hold out for just 5 minutes! Run, fight and build towers as a little lamp-lighter guarding a cracked stone, and pick a supply card every minute in this roguelike action defense.

**About this game**
For a hundred years, five Guardian Stones kept the world safe. Now they are cracking. Sealing one takes just 5 minutes. Twelve lamp-lighting children stand in front of the stone while whole villages build towers behind them. Monsters are closing in from every side. Hold out to the end.

- **5-minute runs.** The waves grow fiercer as the clock runs down. Survive to the last second to win.
- **Defense on your feet.** Move and fight as your hero while building towers on any open ground off the path.
- **A new build every run.** Choose one of three supply cards and stack powers such as Chain, Blast and Critical.
- **Assemble your own tower.** Swap the Base, Body, Weapon and Rune to change how it fights and how it looks. More than 50 parts and 13 hidden combinations.
- **14 heroes, 38 weapons.** Every hero fights differently.
- **30 story stages, an endless mode and a giant boss.** Keep chasing records after the story ends.

No in-app purchases and no ads. Every hero and piece of gear is earned by playing. Some come from randomized summons, paid for only with currency you earn in the game.

### 日本語

**名前** 5分だけ耐えろ！

**短い説明**
たった5分、耐え抜け！灯をともすちびっこ勇者で走って戦い、タワーを建て、1分ごとに補給カードを選ぶ。毎回ちがう組み合わせで守護石を守るローグライクアクションディフェンス。

**ゲームについて**
百年のあいだ世界を守ってきた五つの守護石に、ひびが入りました。封印し直すのに必要な時間は、たった5分。灯をともしてきた十二人の子が石の前に立ち、村じゅうの人がその後ろでタワーを建てます。四方から押し寄せる魔物から守護石を守り、最後まで耐え抜きましょう。

- **1プレイ5分。** 時間とともに敵の波は激しくなります。最後の1秒まで耐えれば勝利です。
- **自分で走るディフェンス。** 勇者を動かして戦いながら、道の外の空き地にタワーを建てます。
- **毎回変わる組み合わせ。** 3枚の補給カードから1枚を選び、連鎖、爆発、クリティカルなどの力を重ねます。
- **自分だけのタワー。** 台座、本体、武器、ルーンを付け替えると、性能も見た目も変わります。パーツ50種以上、隠し組み合わせ13種。
- **勇者14人、武器38種。** 勇者ごとに戦い方がちがいます。
- **物語30ステージ、エンドレスモード、巨大ボス戦。** 物語のあとも記録に挑戦できます。

アプリ内課金と広告はありません。勇者と装備はすべてゲームを遊んで手に入ります。一部はランダムな召喚で入手し、召喚に使う通貨はゲーム内でのみ獲得できます。

### 简体中文

**名称** 坚持5分钟！

**简短描述**
只要坚持5分钟！操控点灯的小勇者奔跑战斗、建造防御塔，每分钟选择一张补给卡，用每局不同的组合守护守护石。一款肉鸽动作塔防。

**关于这款游戏**
守护世界一百年的五颗守护石裂开了。重新封印只需要5分钟。十二个点灯的孩子挡在石前，全村人在他们身后建塔。魔物从四面八方涌来，守住守护石，坚持到最后吧。

- **一局5分钟。** 时间越久，敌潮越猛。坚持到最后一秒就是胜利。
- **亲自奔跑的塔防。** 一边操控勇者战斗，一边在道路以外的空地上建塔。
- **每局都不同的组合。** 从三张补给卡中选择一张，叠加连锁、爆炸、暴击等力量。
- **组装专属防御塔。** 更换底座、塔身、武器和符文，性能与外观都会改变。50多种部件，13种隐藏组合。
- **14名勇者，38种武器。** 每名勇者的战斗方式各不相同。
- **30个剧情关卡、无尽模式与巨型首领战。** 剧情结束后仍可挑战纪录。

没有内购，也没有广告。所有勇者和装备都通过游玩获得。其中一部分来自随机召唤，召唤所用的货币只能在游戏中获得。

### 태그 (안)

Tower Defense · Action Roguelike · Survival · Cute · Fantasy · Singleplayer · Anime · Casual

### AI 콘텐츠 설명 (콘텐츠 설문에 적을 초안)

스팀은 게임에 들어간 AI 생성물을 상점에 밝히게 한다. 이 게임은 그림과 소리에 썼으므로 **반드시 적는다**.

> Some of the game's art, sound effects, hero voices and music were created with generative AI tools during development, then selected and edited by the developer. The game does not generate any content with AI while it is running.

제출 전에 실제로 쓴 범위와 맞는지 한 번 더 본다 (그림 `art/**/prompts.json`, 소리 docs/SOUND.md).

## 4. 그림 목록

`python tools/store/steam_assets.py` 가 키 아트(`store/web_kv/final`)와 언어별 로고로 전부 만든다. 결과는 `store/steam/`, 한눈에 보기는 `sheet_<언어>.jpg`.

| 그림 | 크기 | 상태 |
|---|---|---|
| Header capsule | 920×430 | 언어 4개 있음 |
| Small capsule | 462×174 | 있음 |
| Main capsule | 1232×706 | 있음 |
| Vertical capsule | 748×896 | 있음 |
| Library capsule | 600×900 | 있음 |
| Library header | 920×430 | 있음 |
| Library hero | 3840×1240, 글자 금지 | 있음 (공통) |
| Library logo | 너비 1280, 투명 PNG | 있음 |
| Page background (선택) | 1438×810 | 있음 (공통) |
| Screenshots | 1920×1080 이상 16:9, 5장 이상, 게임 화면만 | 언어 4개 × 8장 (2026-12-25). 한눈에 보기 `store/steam/screens_<언어>.jpg` |
| Trailer | - | 가로 영상이 필요. 아직 없음 |
| 체험판 따로 페이지 | 체험판임을 알리는 그림 | 만들지 않음 (정식판 페이지의 체험판 단추로 충분) |

- 캡슐에는 게임 이름 말고 다른 글을 넣을 수 없다. 로고 아래 리본 `FIVE MINUTES : LITTLE HEROES` 는 부제라, 스팀에 등록하는 이름에 넣거나 리본 없는 로고를 써야 한다.
- 스크린샷 다시 찍기: ① `<godot> --path . --resolution 1920x1080 res://tools/verify/store_shots.tscn -- --lang=ja [--only=boss,frost]` ② 잿불룡 `<godot> --path . res://tools/verify/boss_shots.tscn -- steam_ja swordsman 960 ja clear wide` ③ `python tools/store/steam_screens.py` 가 가장 새 사진을 순서대로 모은다. 뽑기 연출(06_legend)은 폰 상점용이라 스팀에는 넣지 않는다. 저장 폴더가 섞이지 않게 `APPDATA` · `LOCALAPPDATA` 를 따로 주고 돌린다.

## 5. 등록 순서

1. Steamworks 가입 — **사용자가 직접** (계약 서명 · 결제 · 계좌 · 세금 · 신분증). **2026-12-25 이름 · 계약 서명 · 등록비 · 은행 · 세금 정보까지 냈고, 신원 확인을 기다리는 중** (스팀 안내: 영업일 최대 45일, 앞당길 수 없고 그동안 낸 정보는 못 고친다). 등록비 기준으로는 2027-01-15 부터 출시할 수 있다
   - 이름 · 주소 칸은 영문 · 숫자와 `& - , ' / # .` 만 받는다 (한글 · 괄호 안 됨)
   - 비밀 유지 계약 · 배포 계약 전자 서명 → 앱 등록비 100달러 (스팀 지갑은 안 됨, 매출 1,000달러를 넘으면 돌려받음) → 은행 · 세금 · 신원 확인
   - 개인사업자는 회사 형태에 `Sole Proprietorship`, 회사 이름에 **상호가 아니라 대표자의 법적 이름**을 적는다 (상호 · 별칭 금지). 은행 계좌의 예금주 · 세금 서류의 이름과 글자까지 같아야 한다. 상점에 보이는 개발사 · 배급사 이름은 나중에 따로 적는다
   - **기다리는 시간**: 등록비를 낸 날부터 21일 뒤에야 출시할 수 있다. 세금 · 신원 확인은 15~30일. 상점 심사는 영업일 3~5일, 빌드 심사는 상점 심사를 낸 뒤에 낼 수 있다
2. 앱 번호를 받으면 `steam.store_url` 을 채우고 체험판을 다시 내보낸다. 체험판은 앱 번호를 따로 받는다
3. 상점 페이지 심사: 공개하려는 날보다 영업일 7일 이상 먼저 제출
4. "출시 예정" 페이지 공개 → 체험판 공개 (정식판보다 먼저 내려면 정식판 페이지가 공개돼 있어야 함)
5. Next Fest 는 게임마다 한 번만 나갈 수 있다. 시작 전까지 공개 체험판이 있어야 하고, 끝나기 전에 정식 출시하면 안 된다. 체험판 심사는 3~5주 전에 끝나야 한다. 2027년 2월은 취소, 6월 14~21일이 다음
6. 정식 출시는 "출시 예정" 페이지를 2주 이상 띄운 뒤

## 5-1. 스팀 클라우드 저장 (사용자 결정 2026-12-27)

스팀판의 기록은 **스팀 클라우드**로 옮겨 다닌다 (구글 로그인 · 게임 서버는 스팀판에 넣지 않는다). 방식은 **자동 클라우드(Auto-Cloud)**: 게임이 켜지고 꺼질 때 스팀이 파일을 맞추므로 SDK 도 코드도 필요 없다.

**켜기 전에 게임에서 고칠 것**
- [x] **저장 폴더 이름 고정** (2026-12-28): 스팀 정식판 · 체험판은 `%APPDATA%\HoldOut5Minutes` (`project.godot` 의 `custom_user_dir_name.steam`). 게임 이름을 바꿔도 기록이 끊기지 않는다. 테스터판(`steam,tester`)은 지금처럼 `5min_tester` — 두 표시가 다 있으면 `project.godot` 에 먼저 적힌 tester 가 이긴다 (작은 프로젝트를 내보내 확인)
- [x] **기기 설정을 기록에서 떼기** (2026-12-28): `graphics` · `fps` · `fullscreen` · `landscape` · `screen_picked` 는 `profile.device.json` 에 (`game/app/device_settings.gd`, 모든 판이 같다). 예전 기록에 있던 값은 이어받는다. 시험 `core.test_device_settings_stay_here`
- [ ] 다른 PC 에서 이어 하기 · 인터넷 없이 하다가 겹쳤을 때 · 스팀 덱 재우기를 진짜로 해 보기

**Steamworks 에 넣을 값** (앱 번호가 나온 뒤, 앱 관리 → Steam Cloud)

| 칸 | 값 |
|---|---|
| Byte quota per user / Number of files | 10 MB / 10 (지금 기록은 약 10 KB 한 개) |
| Root | `WinAppDataRoaming` |
| Subdirectory | `HoldOut5Minutes` |
| Pattern | `profile.json` 하나만 (`profile.device.json` · `screen.cfg` · `device_perf.json` · `logs` · `shader_cache` 는 올리지 않는다) |
| OS / Recursive | Cross-Platform / 끔 |
| 체험판의 Shared cloud APP ID | 정식판 앱 번호 → 체험판 기록이 정식판으로 이어진다. 정식판이 아직 공개되지 않았을 때는 권하지 않는다고 문서에 있으니 순서를 확인한다 |

시험할 때는 「Enable cloud support for developers only」 를 켜고, 끝나면 끈 뒤 Publish. 기록은 `<Steam>\logs\cloud_log.txt`. 규격: [Steam Cloud](https://partner.steamgames.com/doc/features/cloud)

## 6. 남은 일

- 분량: 1장(10판)을 처음 끝내는 데 약 90~105분 (루비 2,000 으로 용사를 뽑은 사람), 뽑지 않은 초보는 약 2시간으로 어림한다 (2026-12-25, 초보 기준 선수 20판: 1-1~1-6 전승 · 1-7~1-9 절반 · 1-10 전패 `evidence/balance/1225_011911.json` + 화면을 오가는 시간은 판마다 1.5~2분으로 가정). 두 장이면 3시간 안팎. 환불 기준 2시간은 넘지만, 정식 출시 전에 5시간 이상이 되게 늘린다.
- 재화: 폰은 현금 상품으로도 뽑지만 스팀은 번 보석뿐이다. 용사 14명을 모으는 데 걸리는 시간을 재고 스팀 수급량을 정한다.
- 스팀 클라우드 (5-1) · 도전 과제, 실제 패드로 확인, 가로 예고편

## 출처 (2026-12-23 확인)

[상점 그림](https://partner.steamgames.com/doc/store/assets/standard) · [라이브러리 그림](https://partner.steamgames.com/doc/store/assets/libraryassets) · [체험판](https://partner.steamgames.com/doc/store/application/demos) · [등록비](https://partner.steamgames.com/doc/gettingstarted/appfee) · [출시 예정](https://partner.steamgames.com/doc/store/coming_soon) · [심사](https://partner.steamgames.com/doc/store/review_process) · [Next Fest](https://partner.steamgames.com/doc/marketing/upcoming_events/nextfest) · [콘텐츠 설문](https://partner.steamgames.com/doc/gettingstarted/contentsurvey) · [가입](https://partner.steamgames.com/doc/gettingstarted/onboarding) · [출시](https://partner.steamgames.com/doc/store/releasing) (가입 · 출시는 2026-12-25 확인)
