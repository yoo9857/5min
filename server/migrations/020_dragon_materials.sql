-- 잿불룡 재화: 용의 발톱(강화 +11 ~) · 용의 비늘(오로라). docs/DESIGN_BOSS.md 8장
ALTER TABLE wallets
	ADD COLUMN claws integer NOT NULL DEFAULT 0 CHECK (claws >= 0),
	ADD COLUMN scales integer NOT NULL DEFAULT 0 CHECK (scales >= 0);
ALTER TABLE ledger
	ADD COLUMN claws integer NOT NULL DEFAULT 0,
	ADD COLUMN scales integer NOT NULL DEFAULT 0;
-- 오로라 단계 (용사 · 무기마다)
ALTER TABLE inventory ADD COLUMN aura integer NOT NULL DEFAULT 0;
