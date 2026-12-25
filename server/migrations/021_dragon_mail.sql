-- 우편 · 모두에게 보내기 · 쿠폰으로도 용의 발톱 · 비늘을 보낸다 (보상과 사고 뒤 되돌려 주기). docs/SERVER.md 「우편함」
ALTER TABLE mails
	ADD COLUMN claws integer NOT NULL DEFAULT 0 CHECK (claws >= 0),
	ADD COLUMN scales integer NOT NULL DEFAULT 0 CHECK (scales >= 0);
ALTER TABLE mail_broadcasts
	ADD COLUMN claws integer NOT NULL DEFAULT 0 CHECK (claws >= 0),
	ADD COLUMN scales integer NOT NULL DEFAULT 0 CHECK (scales >= 0);
ALTER TABLE coupons
	ADD COLUMN claws integer NOT NULL DEFAULT 0 CHECK (claws >= 0),
	ADD COLUMN scales integer NOT NULL DEFAULT 0 CHECK (scales >= 0);
