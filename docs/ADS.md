# 결과 화면 보상 · 광고 보상 배수

판(이야기 스테이지 · 자유 전투 · 긴 밤)이 끝나면 결과 창에 **이번 판 보상**이 한 줄씩 나타나며 숫자가 0 에서 올라가고,
보상형 광고를 끝까지 보면 그 판 보상을 **2배**(가끔 **잭팟 3배**) 받는다. 광고는 고르는 것이다 — 안 보고 [다시 하기] · [이야기 계속] · [로비로] 를 누르면 기본 보상만 (이미 받았다).
보스 레이드(메아리 골짜기)의 정산 화면은 따로다 (`hud_raid_result.gd`, 이 기능 밖).

## 1. 화면 흐름

1. 결과 창: 기록 두 칸(버틴 시간 · 처치) → 「이번 판 보상」: 번 골드 · 첫 클리어 보상 · (둘 이상이면) 합계. 줄마다 0.3초 간격으로 나타나고 숫자가 올라간다.
2. 숫자가 다 올라가고 광고 보상 제안이 와 있으면 단추가 자라며 나타난다.
   - 보통: 깊은 청록 판 **[광고 보고 2배 받기 / +N 골드 더]** — 받을 양을 단추에 미리 적는다 (Google Play 보상형 광고 정책: 사용자가 고르고, 보상을 미리 안다).
   - 잭팟: 호박색 판 + 금 테 **[잭팟! 광고 보고 3배]**, 금빛 그림자가 천천히 숨 쉬고 빛 한 줄이 지나간다 (`reward_sweep.gdshader`). 반짝이 · 스티커 장식은 쓰지 않는다.
   - 단추 아래: "광고를 끝까지 보면 받아요 · 잭팟(3배) 확률 10%" (`show_odds`).
   - VIP(광고 제거 `no_ads`, `vip_free`): **[VIP 혜택으로 2배 받기]** — 광고 없이 바로.
3. 광고를 끝까지 봄 → 받기 요청 → 단추 대신 "2배 보상을 받았어요!", 제목 옆 「2배」, 숫자가 배수만큼 다시 올라간다.
   중간에 닫음 → "광고를 끝까지 봐야 보상을 받아요" (다시 누를 수 있음). 못 불러옴 → "광고를 불러오지 못했어요…" (다시 누를 수 있음).
4. 광고 · 받기 요청 중에는 나가는 단추를 막는다.

## 2. 규칙 (`data/config/balance.json` `ad_reward`)

| 키 | 지금 | 뜻 |
|---|---|---|
| `enabled` | `true` | 끄면 게임 · 서버 모두 제안하지 않는다 |
| `mult` · `jackpot_mult` | 2 · 3 | 배수 |
| `jackpot_chance` | 0.1 | 결과를 기록할 때 잭팟이 될 확률 (서버가 굴린다) |
| `daily_limit` | 10 | 하루(서버 날짜, `backend.day_offset_hours`)에 받을 수 있는 광고 보상 수 |
| `jackpot_daily_limit` | 3 | 그중 잭팟 수 — 다 쓰면 잭팟이 나오지 않는다 (이미 보여 준 잭팟은 지킨다) |
| `min_base` | 10 | 이보다 적게 받은 판은 단추를 띄우지 않는다 |
| `vip_free` | `true` | 광고 제거 혜택이면 광고 없이 바로 |
| `show_odds` | `true` | 잭팟 확률을 단추 아래에 적는다 (**공개 여부는 사용자 결정 대기**) |
| `fake_ad_sec` | 3.0 | 디버그 빌드의 가짜 광고 길이 |

- **base** = 이번 판에 실제로 지갑에 들어간 코인 = 번 골드 + 첫 클리어 보상. 더 주는 양 = base × (배수 − 1).
- 제안은 판마다 하나, **받기는 한 번**. 게임 규칙 `game/net/ad_reward_rules.gd` ↔ 서버 `server/src/ad_reward.ts` 는 같은 규칙이다 (함께 고친다, 두 테스트가 같은 예를 쓴다).

## 3. 어디서 무엇을

| 곳 | 하는 일 |
|---|---|
| `Backend.report_battle` → `ad_offer { id, base, mult }` | local: `LocalBackend._offer_ad` (장부 `Profile.data.ad_bonus`, 다음 판 결과가 오면 이전 제안은 사라짐) · http: 서버 `/v1/battle/report` 가 `battles.ad_base · ad_mult` 에 적고 응답에 담는다 |
| `Backend.claim_ad_bonus(id)` → `{ bonus, mult }` | local: 장부 확인 → 코인 → 저장 (실패하면 되돌림) · http: `POST /v1/battle/ad_bonus` (`battles.ad_claimed_at · ad_day`, 마이그레이션 014) |
| `AdService` (`game/ads/ad_service.gd`) | 광고 자리. `show_rewarded(host, placement, done)` → `completed · skipped · failed · unavailable` 중 하나를 꼭 한 번 |
| `FakeAd` (`game/ads/fake_ad.gd`) | 디버그 빌드만: 화면을 덮고 "테스트 광고" · 초 세기 · [닫기] / [보상 받기] |
| `HudRewardPanel` (`game/ui/hud/hud_reward_panel.gd`) | 보상 줄 · 숫자 · 광고 단추 · 상태(NONE → READY → WATCHING → CLAIMING → DONE / CLOSED) |
| `HudResultSheet` · `Hud.ad_offer` · `Battle._on_reported` | 결과 창 조립, 제안 전달 (http 는 결과 창이 열린 뒤에 올 수 있다) |

### 한 번만 · 실패 · 중간 종료

- **두 번 받기**: 단추는 상태로 막고(연타 무시), 서버는 판마다 `ad_claimed_at` 하나 · 같은 `request_id` 는 처음 응답 그대로 · 다른 id 면 `claimed`.
- **광고 실패 · 중간에 닫음**: 보상 없음, 단추가 그대로 남아 다시 볼 수 있다.
- **광고 중 앱이 꺼짐**: 받기 전이므로 기본 보상만 (기본 보상은 결과를 기록할 때 이미 들어갔다).
- **광고를 다 봤는데 끊김 · 앱이 꺼짐 (http)**: 받기 본문을 보내기 **전에** 세션 파일(`pending_ads`)에 적고, 답을 받으면 지운다. 끊기면 다음 `sync` 때 같은 `request_id` 로 다시 보낸다 → 잃지도 두 번 받지도 않는다. 화면은 "연결되면 보상이 들어와요".
- **받기가 결과보다 먼저 닿음**: 서버 `not_reported` → 목록에 남겨 다음 sync 때.
- **하루 수**: 다 쓰면 새 판에는 제안이 없고, 쌓아 둔 제안도 `limit`.
- **결과가 기록되지 않음**: `report_battle` 의 답이 `ok` 가 아니면 — 끊겨서 대기열에 남았으면(`pending`, 다음 sync 때 보냄) 보상 줄 아래 "연결되면 결과와 보상이 기록돼요", 서버가 거절했거나(`implausible` · `already_reported` · `locked` 등) 전투 시작을 서버에 못 알린 판이면 보상 줄을 흐리게 · 제목 옆 [기록 실패] · "보상은 들어오지 않았어요" · 상자와 광고 단추 없음 (`HudResultSheet.reported` → `HudRewardPanel.set_record`).
- **보이는 양 = 받는 양**: 보상 줄은 결과 창이 열릴 때 게임이 셈한 값(`Profile.stage_outcome`), 제안의 `base` 는 기록한 쪽(서버)이 정한 값. 둘이 다르면(다른 기기에서 이미 깬 스테이지 · 기기에서 받은 첫 클리어 등) 단추를 띄우지 않는다 → 화면의 배수와 실제로 들어오는 양이 늘 같다.

## 4. 검사

- 게임: `tests/ad_reward_checks.gd` (규칙 · local · http 대기열 · 결과 창 · 가짜 광고 · 4개 언어 글)
- 서버: `server/test/ad_reward.test.ts` (제안 · 잭팟 · 한 번 · request_id 다시 · 하루 수 · 쌓아 둔 제안 · 남의 판 · 결과 전 · 끄기)
- 화면: `<godot> --path . res://tools/verify/reward_shots.tscn [-- quick]` → `evidence/reward_<시각>/` 언어 4개 × 10장면 + 글자 넘침 검사(`summary.json` issues, 종료 코드 = 어긋난 수)

## 5. 실제 광고 SDK 붙이기 (출시 전에)

지금 게임에는 광고 SDK 가 없다. 출시 빌드(디버그 아님)는 `AdService.provider() == "none"` 이라 **광고 단추가 나오지 않는다** (VIP 의 광고 없는 2배만 나온다). 붙이려면:

1. **AdMob 계정 · 앱 등록 · 보상형 광고 단위** (Android · iOS 각각) — 사용자가 직접 가입 · 약관 동의. 광고 단위 ID 는 `balance` 나 내보내기 설정에 둔다 (코드에 쓰지 않는다).
2. **Godot 4 용 AdMob 플러그인** (Android AAR · iOS xcframework, Godot 4.7 과 맞는 버전인지 확인). Android 는 이미 gradle 빌드(`android/build`)라 플러그인 + `AndroidManifest` 의 `com.google.android.gms.ads.APPLICATION_ID`. iOS 는 `Info.plist` 의 `GADApplicationIdentifier` · `SKAdNetworkItems`.
3. **`AdService` 에 공급자 하나 추가**: 결과 창이 열릴 때 미리 불러 두고(load), 누르면 show. 콜백 → 보상 받음 = `completed`, 보상 없이 닫음 = `skipped`, 불러오기 · 보여 주기 실패 = `failed`. 개발 중에는 Google 의 테스트 광고 단위 ID 를 쓴다. 광고가 떠 있는 동안 게임 소리(음악 · 효과음)를 끄고 닫히면 되돌린다.
4. **서버 확인(SSV)**: 지금 서버는 "광고를 다 봤다" 는 게임의 말을 믿는다. AdMob 보상형 SSV 콜백(서명 검증, `custom_data` = battle_id)을 받는 서버 경로를 만들고, `/v1/battle/ad_bonus` 는 확인된 판만 주도록 바꾼다 (VIP 는 확인 없이).
5. **동의 · 정책**: Google UMP 동의(유럽 · 영국) — 처음 동의 창과 잇기 · iOS ATT(맞춤 광고를 쓸 때) · Play Console 「광고 포함」 · 광고 ID 선언 · 데이터 보안 양식 · 개인정보 처리방침(`legal`)에 광고 항목 · App Store 개인정보 라벨.
   - 지금 개인정보 처리방침(`web/landing/privacy/index.html`, 한 · 영)은 "광고 ID 와 분석 도구는 쓰지 않습니다" · 아동도 이용할 수 있다 · 맞춤 광고를 쓰지 않는다고 적혀 있다 → 실제 광고를 켜기 **전에** 고친다.
   - 나이는 서로 다른 두 가지다 (하나를 고르는 문제가 아니다):
     ① **Play 타겟층** = 누구를 위해 만들었나 (Play Console 에서 고른다). 13세 미만을 넣으면 가족 정책 — 가족 인증 광고 SDK 만 · 아동 광고 ID 금지 · 심사가 까다롭다. 스토어 메모(`docs/STORE_LISTING_GLOBAL.md`)는 13세 이상(미국 COPPA 기준).
     ② **콘텐츠 등급** = 내용 설문(IARC)의 결과 (고르는 것이 아니다). **전체이용가 목표** (2026-12-21 사용자 결정 — 히로인 원화를 노출 없는 판으로, 벨라 카드부터).
     광고에 남는 것: 타겟에 13~15세가 들어가므로 나이를 모르는 사람에게는 비맞춤 광고 (유럽은 나라에 따라 16세 미만 동의 나이, 한국은 만 14세 미만 보호자 동의) — AdMob `tag_for_under_age_of_consent` 또는 전부 비맞춤. 광고 내용 최대 등급(`max_ad_content_rating`)은 전체이용가 게임에 맞춰 G (docs/RATING.md).
6. 긴 밤의 광고 부활(docs/DESIGN_ENDLESS.md — 설계만 있고 아직 게임에 없다)도 같은 `AdService` 로 붙일 수 있다.

## 6. 사용자 결정 남음

- 잭팟 확률을 화면에 적을지 (`show_odds`, 지금 공개 — 권장).
- 수치: 잭팟 10% · 잭팟 하루 3번 · 광고 보상 하루 10번 · 적게 번 판 기준 10.
- VIP(광고 제거)가 광고 없이 2배를 받는 것 (지금은 무료. 긴 밤 부활 설계도 VIP 무료라 같은 방향 — 부활 자체는 아직 게임에 없다).
- Play 타겟층(권장: 13세 이상 = 13–15 · 16–17 · 18+)과 맞춤 광고를 쓸지(나이를 모르면 비맞춤) — 처리방침 · Play 선언과 함께 정한다. 콘텐츠 등급은 설문 결과라 따로 정할 것이 없다.
- 첫 클리어 보상까지 2배로 할지 (지금은 판 보상 전체).
