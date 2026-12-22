-- 사전예약 쿠폰 5MIN-HEROES (웹사이트에 이미 공개한 코드) — 배포하면 저절로 생긴다 (docs/SERVER.md "쿠폰")
-- 보상 = 보석 300 + 용사 소환권 1장 (사용자 결정 2026-12-20). 보상은 만든 뒤 바꾸지 않는다
-- 기간 = 배포 때부터 ~ 2027-12-31 23:59 (KST, 사용자 확인 2026-12-20). 기간 · 끄기는 운영자 API (POST /v1/admin/coupons/update) 로 바꾼다
-- 운영자가 먼저 같은 코드를 만들어 두었으면 그대로 둔다
INSERT INTO coupons (code_key, code, gems, tickets, starts_at, ends_at, note)
VALUES ('5MINHEROES', '5MIN-HEROES', 300, 'character:1', '2026-12-01T00:00:00+09:00', '2027-12-31T23:59:59+09:00', '사전예약 (웹사이트 공개 코드)')
ON CONFLICT (code_key) DO NOTHING;
