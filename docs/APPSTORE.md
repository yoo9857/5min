# 아이폰 출시 준비: App Store Connect 에 넣을 것

2026-12-27. 위에서부터 차례로. 막는 것이 남았는지는 늘 `python tools/release_check.py ios` 가 맞다.

## 1. 지금 되는 것

| 무엇 | 상태 |
|---|---|
| 앱 ID `kr.signpost.fivemin` · Apple 로그인 권한 | 개발자 계정(개인 팀 `XSD82KP9Q6`)에 등록됨 |
| 올릴 파일 | `bash tools/ios_run.sh <godot> --store` → `build/ios_store/5min.ipa` (출시 서명 · 385MB, 빌드 번호 = 커밋 수) |
| Apple 로그인 | 앱 쪽 완성. **서버를 배포해야 받아진다** (`balance account.apple_audiences`) · 실기기 확인 전 |
| 구글 로그인 | 게임 위 창 (`web_window.gd`) · 실기기 확인 전 |

판매자 이름은 개발자 계정의 개인 이름으로 보인다. 운영자가 개인사업자이면 Apple 은 조직이 아니라 개인으로 받는다 (조직 계정은 법인 등록이 있어야 한다).

## 1-1. 베타 (TestFlight)

1. App Store Connect 에 앱이 한 번은 만들어져 있어야 한다 (아래 2-2). 없으면 `App record … not found` 로 멈춘다 (2026-12-27 에 여기까지 확인: 묶기와 서명은 되고 등록만 남았다).
2. `bash tools/ios_run.sh <godot> --beta` → 묶어서 바로 올린다. 팀 안의 사람만 받는 판이라 심사가 없고, 이 판은 심사에 낼 수도 없다.
3. App Store Connect → TestFlight → 내부 테스팅 → 그룹을 만들고 사람을 넣는다 → 받는 사람은 TestFlight 앱으로 깐다.
4. 같은 빌드 번호(커밋 수)는 두 번 올릴 수 없다: 고친 것을 커밋한 뒤 다시 올린다.
5. 베타도 운영 서버(`api.5defense.com`)에 붙는다. Apple 로그인 · 구매 복원 · 7일 보고는 서버를 배포해야 된다.

## 2. 사람이 할 일 (App Store Connect 웹)

1. **계약**: 비즈니스 → 유료 앱 계약에 동의, 은행 · 세금 정보. 이것이 끝나야 상품이 팔리고 샌드박스 결제도 시험된다. 시간이 걸리니 가장 먼저.
2. **앱 만들기**: 나의 앱 → + → iOS / 기본 언어 한국어 / 번들 ID `kr.signpost.fivemin` / SKU `fivemin`.
3. **API 키**: 사용자 및 액세스 → 통합 → App Store Connect API → 키 만들기 (역할: 앱 관리자). 받은 `.p8` 은 저장소 밖 `~/.5min/` 에 둔다. 이 키가 있으면 올리기 · 상품 등록 · 글 넣기를 명령으로 할 수 있다.
4. **Apple 로그인 키**: 개발자 사이트 → Certificates, Identifiers & Profiles → Keys → Sign in with Apple. 계정을 지울 때 Apple 토큰을 폐기하는 데 쓴다 (심사 지침 5.1.1(v)). 서버 코드는 키를 받은 뒤에 만든다.
5. **서버 알림**: 앱 정보 → App Store 서버 알림 → 운영 · 샌드박스 주소 둘 다 `https://api.5defense.com/v1/shop/apple/notify` (Version 2). 환불을 알려 준다.
6. **앱 번호**가 나오면 `balance app.update_url.iOS` 에 `https://apps.apple.com/app/id<번호>`.

## 3. 글 (이름 30자 · 부제 30자 · 키워드 100자)

| 언어 | 이름 | 부제 | 키워드 |
|---|---|---|---|
| 한국어 | 5분만 버텨! : 로그라이크 타워 디펜스 | 달리고 짓고 버티는 5분 디펜스 | 디펜스,타워디펜스,로그라이크,생존,액션,꼬마용사,뽑기,수집,보스,5분게임,캐주얼,판타지,무한모드,랭킹 |
| 영어 | Hold Out 5 Minutes! Defense | 5-minute roguelike towers | tower,survival,action,hero,boss,endless,cute,fantasy,casual,build,summon,collect,wave,quick,pixel |
| 일본어 | 5分だけ耐えろ！- ローグライクタワーディフェンス | 走って建てて耐える5分間 | タワーディフェンス,ローグライク,サバイバル,アクション,勇者,ガチャ,ボス,収集,短時間,ファンタジー,放置なし,ランキング |
| 중국어 간체 | 坚持5分钟！- 小勇者肉鸽塔防 | 边跑边建的5分钟塔防 | 塔防,肉鸽,生存,动作,勇者,抽卡,首领,收集,休闲,奇幻,无尽,排行,五分钟 |

설명은 [STORE_LISTING_KO.md](STORE_LISTING_KO.md) · [STORE_LISTING_GLOBAL.md](STORE_LISTING_GLOBAL.md) 의 「자세한 설명」을 그대로 쓰되, Google Play 를 말하는 줄이 없는지 본다.
주소: 지원 `https://5defense.com/support` · 개인정보 `https://5defense.com/privacy` (열리는지 확인). 카테고리: 게임 → 전략 · 액션.

## 4. 상품 14개 (shop.csv 의 현금 상품)

가격은 표의 원화와 같은 값, 없으면 가장 가까운 값을 고른다. 비소모성 = 한 번만 사는 것 → [구매 복원]이 되살린다.

| 제품 ID | 종류 | 가격 | 한국어 | 영어 | 일본어 | 중국어 |
|---|---|---|---|---|---|---|
| `kr.signpost.fivemin.vip` | 비소모성 | 14,900원 | 평생! VIP | Lifetime VIP | 永久VIP | 终身VIP |
| `kr.signpost.fivemin.starter` | 비소모성 | 3,900원 | 스타터 패키지 | Starter Pack | スターターパック | 新手礼包 |
| `kr.signpost.fivemin.all_in_one` | 비소모성 | 19,900원 | 올인원 패키지 | All-in-One Pack | オールインワンパック | 全能礼包 |
| `kr.signpost.fivemin.gems_60` | 소모성 | 1,200원 | 보석 60개 | 60 Gems | ジェム 60個 | 宝石 60颗 |
| `kr.signpost.fivemin.gems_300` | 소모성 | 5,900원 | 보석 330개 | 330 Gems | ジェム 330個 | 宝石 330颗 |
| `kr.signpost.fivemin.gems_650` | 소모성 | 11,900원 | 보석 750개 | 750 Gems | ジェム 750個 | 宝石 750颗 |
| `kr.signpost.fivemin.gems_1400` | 소모성 | 24,900원 | 보석 1,700개 | 1,700 Gems | ジェム 1,700個 | 宝石 1,700颗 |
| `kr.signpost.fivemin.gems_3000` | 소모성 | 49,900원 | 보석 3,800개 | 3,800 Gems | ジェム 3,800個 | 宝石 3,800颗 |
| `kr.signpost.fivemin.gems_6500` | 소모성 | 99,000원 | 보석 8,500개 | 8,500 Gems | ジェム 8,500個 | 宝石 8,500颗 |
| `kr.signpost.fivemin.hero_bundle` | 비소모성 | 4,900원 | 용사 묶음 | Hero Bundle | 勇者セット | 勇者合集 |
| `kr.signpost.fivemin.hero_tickets` | 소모성 | 9,900원 | 용사 소환권 10장 | Hero Summon x10 | 勇者召喚券 10枚 | 勇者召唤券 10张 |
| `kr.signpost.fivemin.weapon_tickets` | 소모성 | 7,900원 | 무기 단조권 10장 | Weapon Forge x10 | 武器鍛造券 10枚 | 武器锻造券 10张 |
| `kr.signpost.fivemin.gold_chest` | 소모성 | 4,900원 | 골드 상자 | Gold Chest | ゴールド箱 | 金币宝箱 |
| `kr.signpost.fivemin.ruby_chest` | 소모성 | 19,900원 | 붉은 보석 상자 | Ruby Chest | 赤い宝石箱 | 红宝石宝箱 |

## 5. 설문 답

- **개인정보**: 추적 안 함. 사용자에게 연결되는 것 = 사용자 ID · 게임 콘텐츠 · 구매 기록(앱 기능), 제품 상호작용(분석: 접속한 날짜). 앱 안의 `PrivacyInfo.xcprivacy` 와 같은 답이다 (프리셋 「iOS」 `privacy/collected_data/*`). 처리방침이 바뀌면 셋을 함께 고친다.
- **암호화**: 면제되는 것만 쓴다 (HTTPS). 앱에 이미 적혀 있어 묻지 않는다.
- **연령**: [RATING.md](RATING.md) 2장.
- **판매 지역**: 중국 본토는 판호가 없으면 뺀다.
- **심사 메모**: 로그인 없이 [게스트로 시작]으로 모든 기능을 볼 수 있다. 계정 삭제 = 설정 → 계정 · 데이터.

## 6. 심사 전에 남은 개발

1. ~~StoreKit 결제 · 구매 복원 · 서버 영수증 확인~~ 만들었다 (LAUNCH 5-2) → 상품을 등록하고 서버를 배포한 뒤 샌드박스 계정으로 사 본다 (`ios_run.sh --pay`)
2. 개발 설정 끄기: `gacha.own_everything` · `shop.test_purchase` → 서버와 함께 배포
3. 계정 삭제 때 Apple 토큰 폐기 (위 2-4 의 키)
4. ~~환불 안내 글~~ 아이폰은 Apple 에 신청하는 글로 바꿨다
5. 스크린샷 6.9인치 (1320×2868) 언어마다
