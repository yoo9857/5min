-- 결과 화면의 광고 보상 배수 (docs/ADS.md · balance ad_reward)
-- 전투 결과를 적을 때 제안(ad_base = 그 판에 받은 코인, ad_mult = 2 · 잭팟 3, 0 = 제안 없음)을 그 판 줄에 적고,
-- 광고를 끝까지 본 뒤 받으면 ad_claimed_at · ad_day(서버 날짜)를 적는다 → 한 판에 한 번 · 하루 수는 ad_day 로 센다
ALTER TABLE battles
	ADD COLUMN ad_base integer NOT NULL DEFAULT 0,
	ADD COLUMN ad_mult smallint NOT NULL DEFAULT 0,
	ADD COLUMN ad_day text,
	ADD COLUMN ad_claimed_at timestamptz;
CREATE INDEX battles_ad_day ON battles(player_id, ad_day) WHERE ad_day IS NOT NULL;
