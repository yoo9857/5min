# web — 5defense.com (게임 밖의 웹)

게임(Godot, 저장소 뿌리) · 서버(`server/`)와 나란히 있는 **웹사이트** 자리. Godot 은 이 폴더를 보지 않는다 (`.gdignore`).

```
web/
├─ README.md          ← 이 문서
├─ check.py           ← 배포 전 검사 (번역 키 · 링크 · TODO)
└─ landing/           ← https://5defense.com 의 뿌리. 빌드 없이 그대로 올라간다
   ├─ index.html      ← 출시 전 소개 페이지 (한국어가 원본)
   ├─ support/        ← 고객 지원 (App Store 「지원 URL」)
   ├─ privacy/        ← 개인정보 처리방침 (App Store · Google Play 필수, 한국어 + 영어)
   ├─ terms/          ← 이용약관 (한국어 + 영어)
   ├─ refund/         ← 환불 정책 (스토어 결제 기준, 한국어 + 영어). 약관과 서로 조 번호를 참조한다
   ├─ rates/          ← 뽑기 확률 정보 (게임산업법 공개 의무). 만든 파일 — tools/web_rates.tscn 이 게임 확률표로 만든다
   ├─ 404.html · robots.txt
   ├─ css/site.css    ← 색은 게임 UiTheme 와 같다 (밤하늘 · 하늘색 · 금색 · 양피지)
   ├─ js/i18n.js      ← 언어 바꾸기 (한 · 영 · 일 · 중)
   ├─ i18n/{en,ja,zh}.json
   └─ img/            ← 게임 그림을 웹용으로 줄인 사본 (아래 "그림")
```

## 사업자 정보

운영자는 xel.kr 과 같은 개인사업자 **사인포스트**다 (통신판매업 신고 · 호스팅 Akamai 도 같다). 모든 페이지 맨 아래 `<p class="biz">` 에 같은 줄이 있다 — 주소 · 전화 · 메일이 바뀌면 xel.kr 과 함께 모든 페이지를 고치고, 통신판매업 신고 사항이 바뀌면 변경신고도.
문의 메일은 `hello@signpost.kr`.

## 글 고치기

- **한국어**는 HTML 에 그대로 쓴다. 바뀔 글에는 `data-i18n="키"` (속성은 `data-i18n-attr="content:키"`).
- **다른 언어**는 `landing/i18n/<언어>.json` 의 같은 키. 게임에 이미 있는 말(이름 · 용어 · 줄거리)은 `data/source/texts.csv` 의 번역을 그대로 쓴다 — 게임과 웹이 다르게 부르지 않게.
- 고친 뒤 `python web/check.py` — 모든 언어에 키가 다 있는지, 안 쓰는 키 · 깨진 링크가 없는지.
- 개인정보 처리방침은 **서버가 실제로 저장하는 것**(`server/migrations`)과 맞아야 한다. 저장 항목을 더하면 여기도 고친다.

## 미리 보기

```bash
cd web/landing && python3 -m http.server 8765      # → http://127.0.0.1:8765  (?lang=en|ja|zh)
```

## 배포

서버의 Caddy 가 `web/landing` 을 그대로 내보낸다 (`server/deploy/docker-compose.yml` 의 `/srv/web`, `Caddyfile` 의 `{$WEB_DOMAIN}` 블록).
고친 것을 push → `bash tools/server.sh deploy` (게임 서버와 같은 길, docs/SERVER_OPS.md). 서버 `.env` 의 `WEB_DOMAIN=5defense.com` 이 비어 있으면 웹사이트는 꺼져 있다.

출시 직전: `python web/check.py --release` — 노란 TODO(운영자 이름 · 메일 · 시행일 · 법정 보관 기간)가 남아 있으면 실패한다.

## 그림

게임 그림의 사본이다 (원본을 고치면 다시 만든다, macOS `sips`):

| 웹 | 원본 |
|---|---|
| `img/kv/*` | `store/web_kv/final/*` (docs/WEB_LANDING.md 「첫 화면 키 비주얼」) |
| `img/logo/logo-ko-*` | `art/app/logo_ko.png` |
| `img/og.jpg`(1200×630, 공유 그림) | 첫 화면 그림 + 로고 → `store/web_kv/build_og.py` |
| `img/icon-*.png` | `art/app/raw/icon_square.png` → `tools/app_icon.py` (앱 아이콘과 같다: 머리말 · 휴대폰 홈 화면) |
| `favicon.ico` · `img/favicon-96.png` | `art/app/raw/logo_pia.png` → `tools/app_icon.py` (브라우저 탭만 피아 로고) |
| `en/` · `ja/` · `zh/` 첫 페이지 · `sitemap.xml` | `index.html` + `i18n/*.json` → `tools/web_pages.py` (검색 · AI 용, docs/WEB_LANDING.md 「검색」) |
| `img/og-{en,ja,zh}.jpg` | 첫 화면 그림 + 그 언어 로고 → `store/web_kv/build_og.py` |
| `img/shot-battle.jpg` · `shot-story.jpg` · `shot-tower.jpg` | `tools/verify/combat_shots` · `story_shots` 를 `--resolution 720x1280` 으로 찍은 `fight_2` · `story` · `tab_tower` |
| `img/heroes/*` (공개한 용사만) | `art/collection/*` |
| `fonts/*.woff2` (쓰는 글자만) | `art/fonts/Jua-Regular.ttf` · `art/fonts/web/*` → `tools/web_fonts.py` |

## 아직

- 출시 알림 받기(사전 등록): 메일을 받으면 개인정보 항목 · 동의가 늘어난다 → 할지 정한 뒤 서버 API + 처리방침을 같이.
- 스토어 단추: 출시되면 각 스토어의 공식 배지와 링크로 바꾼다 (지금은 "출시 예정" 표시만, 상표 그림 없음).
