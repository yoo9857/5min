-- 계정을 지워도 남기는 구매 기록 (전자상거래법: 대금 결제 · 재화 공급 기록 5년). 사업자 xel.kr 의 withdrawn_accounts 와 같은 방식:
-- 계정 · 기기와 이어지는 값 없이 결제 확인에 필요한 최소 정보만 따로 두고, 5년이 지나면 cleanup 이 지운다 (web/landing/privacy 2번).
CREATE TABLE purchase_archive (
	id bigserial PRIMARY KEY,
	item_id text NOT NULL,
	pay text NOT NULL,
	price integer NOT NULL,
	store text NOT NULL,
	store_tx text NOT NULL,
	purchased_at timestamptz NOT NULL,
	archived_at timestamptz NOT NULL DEFAULT now(),
	UNIQUE (store, store_tx)
);
CREATE INDEX purchase_archive_age ON purchase_archive(purchased_at);
