-- 쿠폰 (docs/SERVER.md "쿠폰"): 운영자가 만든 코드를 계정마다 한 번 등록 → 보상은 우편으로
-- code_key = 하이픈을 뺀 대문자 코드 (5MIN-HEROES · 5minheroes · ５ＭＩＮ－ＨＥＲＯＥＳ 가 모두 같은 쿠폰), code = 보여 주는 모양
-- max_uses: 비우면 수량 제한 없음 (선착순 쿠폰만 수를 넣는다). uses = 지금까지 등록된 수 (계정을 지워도 줄지 않는다)
-- active: 운영자가 끄면 그 자리에서 막힌다 (코드가 새어 나갔을 때). 보상은 만든 뒤 바꾸지 않는다 (먼저 받은 사람과 달라지지 않게)
CREATE TABLE coupons (
	code_key text PRIMARY KEY,
	code text NOT NULL,
	coins bigint NOT NULL DEFAULT 0,
	gems bigint NOT NULL DEFAULT 0,
	tickets text NOT NULL DEFAULT '',
	items text NOT NULL DEFAULT '',
	starts_at timestamptz NOT NULL,
	ends_at timestamptz NOT NULL,
	max_uses integer,
	uses integer NOT NULL DEFAULT 0,
	active boolean NOT NULL DEFAULT true,
	note text NOT NULL DEFAULT '',
	created_at timestamptz NOT NULL DEFAULT now(),
	CHECK (ends_at > starts_at),
	CHECK (max_uses IS NULL OR max_uses > 0),
	CHECK (coins >= 0 AND gems >= 0 AND uses >= 0)
);
CREATE INDEX coupons_created ON coupons(created_at DESC);

-- 누가 어느 쿠폰을 등록했나 (계정마다 한 번). mail_id = 보상 우편 (계정을 합칠 때 같은 쿠폰 우편이 두 통이 되지 않게)
CREATE TABLE coupon_redemptions (
	code_key text NOT NULL REFERENCES coupons(code_key) ON DELETE CASCADE,
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	mail_id bigint,
	created_at timestamptz NOT NULL DEFAULT now(),
	PRIMARY KEY (code_key, player_id)
);
CREATE INDEX coupon_redemptions_player ON coupon_redemptions(player_id);
