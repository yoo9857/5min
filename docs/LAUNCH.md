# 출시 준비 현황 (iOS · Android 동시 출시)

마지막 정리 2026-12-16 · 브랜치 `feature/hero-motion` (커밋 `1dd483d` 까지) · 서버 api.5defense.com 에 배포됨.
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
| 사전예약 쿠폰 입력 (사이트에 코드는 이미 공개) | ❌ | 5-3 |
| 오프닝 영상 (게임 플레이 녹화) | ❌ | 5-4 |

## 2. 오늘 만든 것 (2026-12-16)

### 2-1. Google 로그인
- **Android**: 게임 위에 계정 고르기 창 (Credential Manager). 플러그인 `native/android/sign_in` → `bash tools/android/build_sign_in.sh` → `addons/five_sign_in/bin/five_sign_in.aar`. 순서: 전에 쓴 계정은 창 없이 → 계정 목록 → 계정 추가.
- **PC · iOS(플러그인 전)**: 웹 로그인 — 서버가 주소를 주고 브라우저로 Google → 서버 `/v1/account/google/callback` → 게임이 물어 가져감 (`server/src/web_login.ts`). Android 창이 안 되는 기기도 이쪽으로 넘어간다.
- **시작 화면**: 처음 동의 창 = [Google로 시작] · [게스트로 시작] · [이전 계정 불러오기]. 같은 Google 계정이면 다시 깔아도 그 계정으로 돌아온다 (확인함).
- Google 콘솔: 웹 클라이언트(id 는 `balance.json account.google_*`, 비밀은 서버 `.env`) · Android 클라이언트(패키지 `kr.signpost.fivemin` + **디버그 키 SHA-1** 만 등록됨). OAuth 동의 화면은 **테스트 모드** (등록한 테스트 사용자만 로그인).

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

## 4. 확인한 것 · 알아 둘 것
- 매출 숫자 = 우리 가격표의 **원화 정가** (스토어 수수료 · 세금 · 환율 · 환불 반영 전). 실제 결제를 붙일 때 실제 통화 · 금액을 저장해야 정확해진다.
- 대시보드에 **개발 · 테스트 계정이 섞인다** (지금 가입 4명 = 모두 테스트).
- Caddy 설정을 바꾸면 배포 스크립트가 Caddy 를 다시 만든다 (파일 묶음은 git 이 바꾼 새 파일을 못 봄 — 2026-12-16 에 한 번 겪음).
- 이 PC 의 인터넷 회사 DNS 가 한동안 5defense.com 예전 주소를 기억했었다 (지금은 풀림).

## 5. 남은 일 (위에서부터)

### 5-1. Sign in with Apple — iOS 출시 필수 (Mac 필요)
Google 로그인을 넣은 앱은 앱스토어 규정상 Apple 로그인도 있어야 한다. 서버 쪽(토큰 확인 · Apple 알림)은 이미 있다. 남은 것: `native/ios` 플러그인(AuthenticationServices, nonce 의 sha256) · iOS Google 창(같은 플러그인에) · 계정 삭제 때 Apple 토큰 폐기 · `balance account.apple_audiences` = 번들 id `kr.signpost.fivemin`. docs/SERVER.md "2단계".

### 5-2. 실제 스토어 결제
지금 `backend.store = test`. Google Play Billing · StoreKit 붙이기 → 서버 영수증 확인(`server/src/stores.ts`) → 실제 통화 · 금액 저장 → 환불 알림. 그 뒤 `shop.test_purchase = false`.

### 5-3. 쿠폰 입력
사이트에 `5MIN-HEROES` 가 이미 공개돼 있다. 서버: 쿠폰 표 · `POST /v1/coupon/redeem` (계정마다 한 번 · 기간) → 우편으로 보상. 게임: 설정 창에 입력 칸. 보상 내용은 사용자 결정.

### 5-4. 오프닝 영상 (게임 플레이 녹화)
Godot `--write-movie` 로 실제 전투 녹화 (5:00 카운트다운 · 타워 짓기 · 보급 카드 · 보스) → 30초 티저로 편집 → 웹사이트 오프닝 · 스토어. 장면 구성안을 먼저 사용자에게 보인다.

### 5-5. 출시 직전 (작은 일 여러 개)
- **Google 보안 비밀번호 교체** (12-16 에 채팅에 한 번 붙었음) → 서버 `.env` · 배포. 사용자가 직접 하기로 함
- Google 콘솔 [앱 게시] (테스트 모드 풀기)
- 업로드 키 만들기 → 그 SHA-1 + Play 앱 서명 키 SHA-1 을 Google Android 클라이언트에 추가
- ~~앱 아이콘~~ 2026-12-17 바꿈 (피아 · 네바, iOS · Android 설정까지, `tools/app_icon.py`). 2026-12-19 Android 디버그 내보내기로 확인: 경고 없음, 앱 아이콘 · 둥근 아이콘 배경 정상.
  남은 것: Android 13+ 「테마 아이콘」(한 가지 색)은 아직 Godot 기본 로봇 모양 — 무엇으로 할지는 사용자가 정한다 · iOS 아이콘은 Mac 에서 내보낼 때 확인
- **APK 크기 약 500MB** → 줄이기 (가져온 그림 413MB, docs/PERFORMANCE.md)
- 대시보드에서 내부 · 테스트 계정 빼기 표시
- ~~로고 영 · 일 · 중 판~~ 2026-12-19 홈페이지 · 공유 그림에 언어별로 연결 (`art/app/raw/logo_{en,ja,zh}.png`)
- `python web/check.py --release` (약관 · 개인정보 · 환불의 노란 TODO)

## 6. 어디에 있나 (비밀 값은 적지 않는다)

| 무엇 | 위치 |
|---|---|
| 서버 접속 | `bash tools/server.sh ssh` (Host `5min`, docs/SERVER_OPS.md) |
| 서버 비밀 (DB · 운영자 키 · Google 비밀) | 서버 `/opt/5min/server/deploy/.env` |
| 운영자 키 이 PC 사본 | `C:\Users\hanbi\.5min\admin_key.txt` (저장소 밖, 본인만 읽기) |
| Google 클라이언트 JSON | 사용자가 받아 둔 파일 (저장소 밖) |
| Android 디버그 키 | `%APPDATA%\Godot\keystores\debug.keystore` (SHA-1 `D7:0E:87:…:10:D8`) |
| 배포 | `bash tools/server.sh deploy feature/hero-motion` (백업 먼저 뜬다) |
| 폰 설치 | `"$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe" install -r build/android/5min.apk` (내보내기는 Godot `--export-debug "Android"`) |
