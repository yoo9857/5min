# 출시 준비 현황 (iOS · Android 동시 출시)

마지막 정리 2026-12-16 (커밋 `1dd483d` 까지) · 서버 api.5defense.com 에 배포됨.
이어 하는 세션은 **5. 남은 일** 을 위에서부터. 끝난 항목은 4 로 옮겨 적고, 결정이 바뀌면 3 을 고친다.
비밀 값(키 · 비밀번호)은 이 문서에 쓰지 않는다 — 어디 있는지만 적는다 (6).

---

## 1. 한눈에

| 영역 | 상태 | 자세히 |
|---|---|---|
| 게임 서버 (재화 · 뽑기 · 상점 · 계정) | ✅ 배포됨 (오사카) | docs/SERVER.md · docs/SERVER_OPS.md |
| 계정 잇기 (게스트 → Google · 인계 코드 · 합치기) | ✅ 배포됨 | docs/SERVER.md "계정" |
| Google 로그인 — Android 게임 안 창 | ✅ 갤럭시 S20+ 에서 확인 | 2-1 |
| Google 로그인 — PC · iOS (브라우저) | ✅ 실제 계정으로 확인 | 2-1 |
| 시작 화면 [Google로 시작] · 재설치 자동 복구 | ✅ 폰에서 확인 | 2-1 |
| 장착 · 고른 것 서버 저장 | ✅ 끝까지 검사 통과 | 2-2 |
| Android 빌드 (APK) | ✅ 디버그 빌드 · 서버 모드 | 2-3 |
| 웹사이트 5defense.com | ✅ 배포됨 | docs/WEB_LANDING.md |
| 운영 대시보드 api.5defense.com/admin | ✅ 배포됨 | 2-4 · docs/SERVER_OPS.md |
| **Sign in with Apple** | ❌ 없음 — **iOS 심사 필수** | 5-1 |
| **실제 스토어 결제** (지금은 테스트 결제) | ❌ | 5-2 |
| 사전예약 쿠폰 입력 (사이트에 코드는 이미 공개) | 🟡 기능 완성 · `5MIN-HEROES` = 보석 300 + 용사 소환권 1장 (2026-12-20) — 커밋 · 배포만 남음 | 5-3 |
| 오프닝 영상 (게임 플레이 녹화) | ❌ | 5-4 |

## 2. 오늘 만든 것 (2026-12-16)

### 2-1. Google 로그인
- **Android**: 게임 위에 계정 고르기 창 (Credential Manager). 플러그인 `native/android/sign_in` → `bash tools/android/build_sign_in.sh` → `addons/five_sign_in/bin/five_sign_in.aar`. 순서: 전에 쓴 계정은 창 없이 → 계정 목록 → 계정 추가.
- **PC · iOS(플러그인 전)**: 웹 로그인 — 서버가 주소를 주고 브라우저로 Google → 서버 `/v1/account/google/callback` → 로그인한 그 브라우저가 게임으로 돌아와 한 번짜리 값을 건네야 게임이 가져감 (`server/src/web_login.ts` · `game/net/web_login.gd`). Android 창이 안 되는 기기도 이쪽으로 넘어간다.
- **시작 화면**: 처음 동의 창 = 필수 체크 두 줄(이용약관 동의 · 개인정보 처리방침 확인, [모두 동의하기]) → [Google로 시작] · [게스트로 시작] · [이전 계정 불러오기]. 동의하기 전에는 서버에 계정을 만들지 않고, 동의한 버전 · 시각은 서버에도 남는다 (2026-12-22, `Legal.pending` · `PUT /v1/consent`). 같은 Google 계정이면 다시 깔아도 그 계정으로 돌아온다 (확인함).
- Google 콘솔: 웹 클라이언트(id 는 `balance.json account.google_*`, 비밀은 서버 `.env`) · Android 클라이언트 넷(패키지 `kr.signpost.fivemin` + 디버그 키 · 업로드 키 · Play 서명 키 둘의 SHA-1). OAuth 동의 화면은 2026-12-28 에 **게시**함 (누구나 로그인, PLAYSTORE 3장).

### 2-1b. 스토어 리뷰 창 · 1-2 첫 클리어 선물 (2026-12-22)
- **리뷰 창 (Android)**: 1-2 를 깬 뒤 이기고 로비로 돌아오면 Google Play 인앱 리뷰 창을 한 번 (`ReviewPrompt`, balance `review.*`, 플러그인 `FiveReview` = `native/android/sign_in` 의 같은 AAR). Play 로 설치한 앱에서만 실제로 뜬다 → 확인은 내부 테스트 트랙으로 (디버그 APK 를 직접 깔면 안 뜬다).
- **선물 (모든 기기)**: 1-2 를 처음 깨면 우편으로 코인 1000 · 붉은 보석 500 · 용사 소환권 1장 (`ClearGift`, 서버 `/v1/battle/report`, balance `story.clear_gifts`). 이미 1-2 를 깬 계정에는 가지 않는다.
- **둘을 엮지 않는다**: Play 정책은 평점 · 리뷰의 대가로 보상을 주는 것을 (좋은 리뷰만이 아니라 모두) 막고, 구글은 리뷰를 썼는지 앱에 알려 주지도 않는다. "리뷰 쓰면 보상" 문구 · 미리 묻는 질문 · 리뷰 창을 여는 단추를 넣지 않는다 ([정책](https://support.google.com/googleplay/android-developer/answer/9898684) · [인앱 리뷰 지침](https://developer.android.com/guide/playcore/in-app-review)).

### 2-2. 계정 데이터
- 돈 · 보석 · 뽑기권 · 가진 것 · 강화 · 별 · 상점 · 출석 · 미션 · 이벤트 · 우편 · 기록 · 무한 모드 · 닉네임 · 초대 코드 = 원래부터 서버가 진짜 값.
- 이번에 더함: 장착 · 고른 것 (`game/net/loadout_sync.gd` → `PUT /v1/profile loadout`, 3초마다 바뀐 것만). 기기에만 두는 것 = 소리 · 진동 · 언어 · 화면 설정.

### 2-3. 빌드 · 실행
- Godot 4.7.2 내보내기 템플릿 설치됨 (이 PC). Android 프리셋 = Gradle 빌드 · arm64 · 최소 Android 7.
- 내보내기 기능 태그 `server` (Android · iOS 둘 다) → `balance backend.server_url` 의 서버로. 기본(`backend.mode = local`)은 개발 · 테스트용.
- 개발 실행에서 서버 붙이기: `python tools/dev_run.py --godot <godot> --server https://api.5defense.com`
- 폰에서 도는 빌드는 디버그여도 저절로 뜨는 창(동의 · 출석)을 띄운다.

### 2-4. 운영 대시보드
- https://api.5defense.com/admin — 오늘 접속 · 신규 · 매출(앞 기간 대비) · 결제 비율 · ARPPU/ARPU · 날짜별 차트 · 상품별 · **나라별(누르면 필터)** · 다시 온 비율(1 · 7 · 30일) · 최근 결제.
- 접속 기록 `player_days`(마이그레이션 010)는 **2026-12-16 배포부터** 쌓인다 (그 전 날짜는 0). 400일 뒤 정리 (개인정보 처리방침 2번).
- 화면만 확인: `cd server && node scripts/dashboard_demo.ts` → http://127.0.0.1:8790/admin (열쇠 `demo`, 가짜 숫자).

### 2-5. 웹사이트
- 오프닝(마법진 → 05:00 → 04:59 → 키 아트 → 로고) · 5분의 규칙 시계 · 용사 12명(6명 공개 · 6명 실루엣) · 타워 룬 · 이야기(3장 흐림) · 모드 · 실제 화면 · 사전예약 쿠폰 `5MIN-HEROES` · 질문.
- 로고 그림 `art/app/logo_ko.png` (Gemini 생성, 게임 타이틀 · 스토어 이미지에도 쓸 수 있음). 테두리는 게임 UI 그림 그대로.
- 공개 조절: 용사 = `web/landing/js/home.js` 의 `REVEALED`, 3장 = `.chapter.sealed`.

## 3. 정한 것 (사용자 결정)

| 날짜 | 결정 |
|---|---|
| 12-16 | Google 로그인: 처음엔 웹 로그인 → 사용자가 "상위 게임처럼" 원해 **네이티브(Android 창)** 로. 웹 로그인은 예비로 남긴다 |
| 12-16 | 로그인 흐름 = **시작 화면 + 자동** (넷마블 · 넥슨 방식) |
| 12-16 | 사전예약 = **공개 쿠폰 코드** (이메일 · 전화를 받지 않는다 — 개인정보 부담 없음) |
| 12-16 | 오프닝 영상 = **실제 게임 플레이 녹화**, 역동적으로 "하고 싶게" (AI 영상 아님) |
| 12-16 | 제목 = 글꼴이 아니라 **로고 그림** |
| 12-16 | 웹사이트 = 정적 HTML (Next.js 아님) — 소개 · 정책 페이지에는 이쪽이 맞다 |
| 12-20 | 사전예약 쿠폰 `5MIN-HEROES` 보상 = **보석 300 + 용사 소환권 1장**, 기간 = 배포 때부터 **2027-12-31 23:59 (KST)** |

## 4. 확인한 것 · 알아 둘 것
- 매출 숫자 = 우리 가격표의 **원화 정가** (스토어 수수료 · 세금 · 환율 · 환불 반영 전). 실제 결제를 붙일 때 실제 통화 · 금액을 저장해야 정확해진다.
- 대시보드에 **개발 · 테스트 계정이 섞인다** (지금 가입 4명 = 모두 테스트).
- Caddy 설정을 바꾸면 배포 스크립트가 Caddy 를 다시 만든다 (파일 묶음은 git 이 바꾼 새 파일을 못 봄 — 2026-12-16 에 한 번 겪음).
- 이 PC 의 인터넷 회사 DNS 가 한동안 5defense.com 예전 주소를 기억했었다 (지금은 풀림).

## 5. 남은 일 (위에서부터)

**먼저 돌려 본다: `python tools/release_check.py [android|ios|steam]`** — 켜 둔 개발 설정 · 빈 값 · 없는 기능을 지금 코드에서 읽어 알려 준다 (✗ 막는 것 / △ 정할 것). 아래 글보다 이 출력이 맞다. 새로 알게 된 것은 그 파일의 `CHECKS` 에 넣는다.

### 5-0. 2026-12-23 검토에서 새로 찾은 것

- (만듦) **끊김 없는 배포 · 데이터 패치 · 새 소식**: docs/UPDATES.md. 2026-12-25 첫 배포까지 끝남 (`e6f6cd1`, 배포 앞뒤로 표 비교 · 복원 시험). 이제 `--gap` 없이 배포한다.
- (만듦) **디스코드 만들기**: docs/COMMUNITY.md. 봇 토큰을 받으면 `apply`.
- **저장소 비공개** (사용자): 바꾸기 전에 서버에 배포 키 — docs/SERVER_OPS.md 「비공개 저장소」.
- **푸시 알림은 없다**: Firebase · Apple 계정과 플러그인, 알림 동의가 필요 (docs/UPDATES.md §4).
- (고침) **안드로이드에서 뒤로 가기를 누르면 앱이 꺼졌다**: 엔진 기본값 `quit_on_go_back` 이 켜져 있었다. 이제 창 닫기 → 전투 탭 → 두 번 누르면 종료. PC 의 Esc 도 같다. **폰에서 한 번 눌러 볼 것.**
- (만듦) **점검 · 최소 버전 「문」**: 운영 대시보드 `/admin` 「문」에서 배포 없이 켜고 끈다 (`server/src/gate.ts`, 018 · docs/SERVER.md 「문」). 규칙(확률 · 가격)이 서버와 앱에 같이 들어 있으므로 첫 출시판부터 이 기능이 있어야 한다. 서버 배포 필요.
- (만듦) 첫 판 안내 `FirstSteps` · 설정 「흔들림 · 번쩍임 줄이기」(`Calm`) · 게임패드(`Pad`)와 키보드 단축키(`battle_keys.gd`) · 내보내기 프리셋 「Android (Play 출시)」(AAB) · 「Windows (스팀 정식판)」. 증거 `tools/verify/guide_shots` · `sheet_shots`.
- (없음) 산 것 복원 — 스토어 결제(5-2)와 같이 만든다.
- `gacha.own_everything` 이 켜져 있어 지금은 모든 용사 · 무기 · 부품을 가진 채 시작한다. 끄고 처음부터 **사람이** 해 봐야 한다 (첫 10판의 재미 · 난이도가 달라진다). 자동 조종(`stage_sweep.py --fresh --immortal`)으로는 가려지지 않았다: 1-1 만 이기고 1-3 부터 지는데, 모두 가진 상태에서도 1-3 · 1-5 를 똑같이 진다 (타워를 한두 개밖에 못 짓는다).

### 5-1a. iOS 빌드 상태 (2026-12-27, 맥 · Xcode 27.3)
- 출시용 설정(`--export-release "iOS"`)으로 내보내기 → Release 컴파일까지 됨 (서명 없이 확인. 스토어용 서명 · 업로드는 아직). ipa 약 330MB, 그중 게임 묶음 476MB(풀었을 때) 의 대부분이 ASTC 그림.
- 개발자 계정은 유료 개인 팀 → App Store 판매자 이름이 개인 이름으로 보인다. 회사 이름으로 내려면 조직 계정이 있어야 한다 (**사용자 결정**, Apple 로그인 키 · 상품을 만들기 전에).
- 홈 화면 이름은 언어마다 (`addons/five_sign_in/ios/names`), 엔진이 품은 마이크 · 카메라 · 사진 API 의 설명 글은 프리셋 「iOS」의 `privacy/*`. 아이콘은 투명 없음 · 모든 크기 확인.
- **스토어에 올릴 것도 `--headless` 없이 내보낸다**: 화면이 없으면 셰이더 굽기가 말없이 빠져 처음 쓰는 효과마다 0.5 ~ 2초 멈춘다 (docs/PERFORMANCE.md 「아이폰 16 Pro」). 구우면 앱이 약 134MB 커진다.
- 시작 그림은 프리셋 `storyboard/image_scale_mode=3`(화면 가득)으로: 엔진(4.7.2)이 옛 설정 이름을 찾다 못 찾아 그림을 가운데 작게 놓았다.
- `tools/ios_run.sh` 는 기기를 JSON 으로 찾는다 (Xcode 27.3 에서 표 모양이 바뀌어 못 찾았다).

### 5-1. Sign in with Apple — iOS 출시 필수 (Mac 필요)
**2026-12-27 앱 쪽 완성** (`apple_window.gd` · `native.cpp.txt` · 앱 ID 권한 등록). 남은 것: 서버 배포 · 실기기 확인 · 계정 삭제 때 토큰 폐기. 순서와 넣을 값은 [APPSTORE.md](APPSTORE.md). 아래는 만들기 전의 메모다.
Google 로그인을 넣은 앱은 앱스토어 규정상 Apple 로그인도 있어야 한다. 서버 쪽(토큰 확인 · Apple 알림)은 이미 있다. 남은 것: `native/ios` 플러그인(AuthenticationServices, nonce 의 sha256) · iOS Google 창(같은 플러그인에, 사파리로 내보내지 않고 ASWebAuthenticationSession 으로 — 지침 4.0 거절 사례) · 계정 삭제 때 Apple 토큰 폐기 · `balance account.apple_audiences` = 번들 id `kr.signpost.fivemin`. docs/SERVER.md "2단계".

### 5-2. 실제 스토어 결제
**2026-12-27 App Store 쪽 완성** (StoreKit 2). 남은 것: 상품 등록 · 서버 배포 · 샌드박스로 사 보기 · Google Play.
- 길: [구매하기] → `store_clerk.gd` → `store_door.gd` ↔ `addons/five_sign_in/ios/store.swift` (Apple 결제 창) → Apple 이 서명한 증명서 → `POST /v1/shop/buy` → 서버가 확인하고 지급 → 그제야 거래를 닫는다. 닫기 전에 끊기거나 꺼지면 App Store 가 켤 때마다 다시 내밀어 돈만 나가는 일이 없다.
- 서버는 비밀 키 없이 확인한다 (`server/src/apple_receipt.ts`): Apple 뿌리 인증서의 지문 · 서명 · 앱 · 상품. 심사관의 샌드박스 결제도 받되 이름이 `apple_sandbox` 라 매출에 안 들어간다. 실제로 낸 돈과 통화도 적는다 (024).
- 구매 복원: 설정 → 계정 · 데이터 → [구매 복원] (`POST /v1/shop/restore`). 평생 혜택과 물건만 되살리고 재화는 다시 주지 않는다.
- 환불: App Store Connect 의 서버 알림 주소에 `https://api.5defense.com/v1/shop/apple/notify` (Version 2) 를 넣으면 환불한 VIP 를 거둔다.
- 켜기: `balance backend.store = "store"` · `shop.test_purchase = false`. 그 전에 폰에서 보려면 `ios_run.sh --pay`.
- **출시 직전에 시험 결제 정리**: TestFlight 의 결제는 돈이 들지 않는다 (`purchases.store = 'apple_sandbox'`, 계정마다 `sandbox_max` 번까지). 그렇게 얻은 재화 · 물건이 순위에 섞이지 않게, 거둘지 그 계정을 순위에서 숨길지 정하고 한 번 돌린다. 그때까지 TestFlight 공개 링크는 열지 않는 편이 안전하다.

**Google Play** (2026-12-28 만듦): 같은 길에서 장터만 다르다. `store_door.gd` ↔ `native/android/sign_in` 의 `FiveStore` (Play Billing) → 구매 번호를 서버로 → 서버가 구글에 물어 확인하고 지급 → 서버와 폰이 구글에 「받았다」. 서버 쪽은 docs/SERVER.md 「Google Play 결제」, 등록 · 시험 순서는 [PLAYSTORE.md](PLAYSTORE.md).

### 5-3. 쿠폰 입력
2026-12-20 완성: 서버 쿠폰 표(012) · `POST /v1/coupon/redeem` (계정마다 한 번 · 기간 · 수량 · 끄기 · 코드 맞히기 막기) → 보상 우편 · 운영 대시보드 `/admin` 「쿠폰」 칸 (만들기 · 무작위 여러 개 · 목록 · 끄기). 게임: 설정 → 쿠폰 탭에서 등록 (전각 · 띄어쓰기 · 하이픈 없이 쳐도 됨), 결과 안내 4개 언어, 등록 뒤 [우편함]. 자세한 규칙은 docs/SERVER.md "쿠폰".
증거: `python tools/verify/coupon_shots.py --godot <godot>` (실제 로비 · 실제 서버, 4개 언어 × 8장면).
**남은 결정 (사용자)**:
- ~~`5MIN-HEROES` 의 보상 · 기간~~ → 2026-12-20 결정: **보석 300 + 용사 소환권 1장**. 마이그레이션 013 이 배포 때 만든다 (기간은 배포 때부터 2027-12-31 23:59 KST, 바꾸려면 docs/SERVER.md "쿠폰" 의 `coupons/update`).
- **iOS**: App Store 지침 3.1.1 (앱 자체 코드로 콘텐츠 열기 금지) 때문에 iOS 빌드는 쿠폰 탭을 숨겨 둠 (`coupon.ios_in_game = false`). 그대로 둘지 · 웹사이트에서 넣는 쿠폰 페이지를 따로 만들지.

### 5-3a. 결과 화면 광고 보상 (2배 · 잭팟 3배)
2026-12-21 완성 (가짜 광고까지): 결과 화면 카운트업 · 「광고 보고 2배 받기」 · 10% 잭팟 3배, 서버가 잭팟을 정하고 한 판에 한 번만 준다 (마이그레이션 014). 자세한 것은 docs/ADS.md.
**출시판에는 아직 광고가 없다** (광고 SDK 없음 → 출시 빌드는 단추를 숨기고, VIP 만 광고 없이 2배). 실제 광고를 켜려면 docs/ADS.md 5장 전부:
- AdMob 가입 · 보상형 광고 단위 (사용자가 직접 가입 · 약관 동의) → Godot 4 AdMob 플러그인 → AdMob 서버 검증(SSV, 그 전까지 서버는 "광고를 봤다"는 게임 말을 믿는다)
- **개인정보 처리방침을 먼저 고친다**: 지금 "광고 ID · 맞춤 광고를 쓰지 않는다"고 적혀 있다 (`web/landing/privacy`). Play 「광고 포함」 · 광고 ID 선언 · 데이터 보안 양식 · App Store 개인정보 라벨도 함께
- **Play 타겟층 · 맞춤 광고 (사용자 결정)**: 타겟층(누구를 위해 만들었나, 13세 이상 권장 — 13세 미만을 넣으면 가족 정책)과 콘텐츠 등급(설문 결과, **전체이용가 목표** — 2026-12-21 사용자 결정, 벨라 카드를 얌전한 판으로 바꾼 뒤 설문)은 서로 다른 것이라 함께 쓴다. 13~15세가 타겟에 들어가므로 나이를 모를 때는 비맞춤 광고 (docs/ADS.md 5장). 스토어별 설문 답안 · 예상 등급은 **docs/RATING.md** (App Store 한국 All · 그 밖 9+ · 호주 16+)
- ~~상점 문구~~ 2026-12-21: VIP · 올인원의 혜택 줄을 「평생 광고 제거 · 추가 보상 바로」(4개 언어)로 — 광고 없이 출시해도 혜택이 보인다. 상점 실화면 4개 언어 × 3 높이 넘침 없음 (`tools/verify/shop_layout_shots`)

### 5-3b. 랭킹 개편 · 주간 보상
2026-12-21 완성: [보스] [긴 밤] [이야기] 탭, 이번 주 / 역대, 내 순위 · 상위 % · 내 주변, 닉네임 금칙어(서버 · 게임), `/admin` 랭킹 숨기기 · 이상 기록 목록. 월요일 0시(서버 날짜) 뒤 첫 요청에서 지난주 긴 밤 · 보스 판을 한 번 정산해 우편으로 보낸다 (마이그레이션 015 · 016, 구간과 보상은 `balance.json ranking.rewards`). 자세한 것은 docs/RANKING.md.
- 배포 뒤 첫 월요일: 정산이 됐는지 확인 — `POST /v1/admin/ranking/settle` (x-admin-key) 가 밀린 정산을 하고 최근 정산 기록을 돌려준다
- 닉네임 금칙어는 글자 일부만 맞아도 막는다 → Essex · Dickens · 시발점 같은 이름도 막힌다. 신고가 오면 `balance.json nickname.banned` 에서 고친다
- `server_e2e` 2026-12-23: 65개 모두 통과 (오래 있던 `account_lost` 실패도 고침 — 계정이 바뀐 직후 `account_info` 가 새 계정으로 한 번 더 묻는다)

### 5-4. 오프닝 영상 (게임 플레이 녹화)
Godot `--write-movie` 로 실제 전투 녹화 (5:00 카운트다운 · 타워 짓기 · 보급 카드 · 보스) → 30초 티저로 편집 → 웹사이트 오프닝 · 스토어. 장면 구성안을 먼저 사용자에게 보인다.

### 5-5. 출시 직전 (작은 일 여러 개)
- **Google 보안 비밀번호 교체** (12-16 에 채팅에 한 번 붙었음) → 서버 `.env` · 배포. 사용자가 직접 하기로 함
- Google 콘솔 [앱 게시] (테스트 모드 풀기)
- ~~업로드 키 만들기~~ 2026-12-28 만듦 → 그 SHA-1 + Play 앱 서명 키 SHA-1 을 Google Android 클라이언트에 추가 ([PLAYSTORE.md](PLAYSTORE.md) 3장)
- ~~앱 아이콘~~ 2026-12-17 바꿈 (피아 · 네바, iOS · Android 설정까지, `tools/app_icon.py`). 2026-12-19 Android 디버그 내보내기로 확인: 경고 없음, 앱 아이콘 · 둥근 아이콘 배경 정상.
  Android 13+ 「테마 아이콘」(한 가지 색): 2026-12-28 아이콘 속 「5」 를 오려 시계 고리에 넣었다 (`art/app/android_mono_432.png`) · iOS 아이콘은 Mac 에서 내보낼 때 확인
- **APK 크기** (2026-12-17): 498 → 227MB, Google Play 예상 다운로드 약 174MB (기본 모듈 상한 200MB, 넘으면 Play Asset Delivery 가 필요하다).
  줄인 것: 원본 그림을 내보내기에서 빼기 · 전투 그림 VRAM 압축 · 큰 화면 그림 손실 WebP 0.92 (린트 `screen-lossy` 가 지킨다). ~~앱 번들(AAB)로 내보내기~~ 2026-12-28 부터 AAB 로 올린다 (`android_run.py --store`)
  (2026-12-23 프리셋 「Android (Play 출시)」 = AAB 를 따로 둠, 폰에 바로 까는 APK 는 「Android」) — 업로드 키로 서명한 출시판을 만들어 Play Console 이 보여 주는 실제 다운로드 크기를 확인한다
  2026-12-23 디버그 AAB 를 만들어 봄: 전체 231MB = 기본 모듈 31MB + 설치 때 받는 묶음(assetPackInstallTime) 200MB. Godot 이 그림을 따로 묶으므로 기본 모듈 200MB 상한에는 걸리지 않는다.
  명령: `python tools/android_run.py --godot <godot> --store` (서명 · 버전 번호 · 끝나지 않는 Gradle 도우미까지 맡는다).
- 대시보드에서 내부 · 테스트 계정 빼기 표시
- ~~로고 영 · 일 · 중 판~~ 2026-12-19 홈페이지 · 공유 그림에 언어별로 연결 (`art/app/raw/logo_{en,ja,zh}.png`)
- `python web/check.py --release` (약관 · 개인정보 · 환불의 노란 TODO)
- ~~**Suno 무료 계정 음악 교체**~~ 2026-12-19 같은 날 해결: 게임 음악을 ElevenLabs 곡(lobby_f · winter_c · winter_d · frost_boss_b)으로 바꾸고 Suno 시험곡은 게임 밖
  `art/audio/raw/music/suno_review/` 로 뺐다 (내보내기에 안 들어감). 다시 Suno 곡을 게임에 넣으면 린트가 '참고:' 줄로 알려 준다 (Suno 무료 곡 = 상업 사용 불가)

## 6. 어디에 있나 (비밀 값은 적지 않는다)

| 무엇 | 위치 |
|---|---|
| 서버 접속 | `bash tools/server.sh ssh` (Host `5min`, docs/SERVER_OPS.md) |
| 서버 비밀 (DB · 운영자 키 · Google 비밀) | 서버 `/opt/5min/server/deploy/.env` |
| 운영자 키 이 PC 사본 | `C:\Users\hanbi\.5min\admin_key.txt` (저장소 밖, 본인만 읽기) |
| Google 클라이언트 JSON | 사용자가 받아 둔 파일 (저장소 밖) |
| Android 디버그 키 | `%APPDATA%\Godot\keystores\debug.keystore` (SHA-1 `D7:0E:87:…:10:D8`) |
| 배포 | `bash tools/server.sh deploy main` (백업 먼저 뜬다) |
| 폰 설치 | `"$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe" install -r build/android/5min.apk` (만들어서 깔기까지: `python tools/android_run.py --godot <godot> [--debug]`) |
