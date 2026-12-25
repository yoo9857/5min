-- 업데이트 · 공지 (src/live.ts, docs/UPDATES.md)
-- maintenance_from = 점검 예고: 그때가 되면 저절로 닫힌다 (여는 것은 사람이). latest_* = 스토어에 올라간 새 버전 (막지 않고 알리기만)
ALTER TABLE gate
	ADD COLUMN maintenance_from timestamptz,
	ADD COLUMN latest_android text NOT NULL DEFAULT '',
	ADD COLUMN latest_ios text NOT NULL DEFAULT '';
-- 공지 · 바뀐 점. title · body = { ko, en, ja, zh } (ko 는 꼭, 빈 언어는 영어 → 한국어로 대신 보인다). min_app = 이 버전부터 보인다 ('' = 모두)
CREATE TABLE notices (
	id bigserial PRIMARY KEY,
	kind text NOT NULL CHECK (kind IN ('notice', 'update')),
	title jsonb NOT NULL,
	body jsonb NOT NULL,
	popup boolean NOT NULL DEFAULT true,
	min_app text NOT NULL DEFAULT '',
	starts_at timestamptz NOT NULL,
	ends_at timestamptz NOT NULL,
	active boolean NOT NULL DEFAULT true,
	created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX notices_open ON notices (ends_at) WHERE active;
-- 운영에 나간 적이 있는 표 묶음. deals = 값 · 확률만의 지문: 앱이 든 표와 다르면 뽑기 · 강화 · 보석 구매를 막고 새로 받게 한다
CREATE TABLE data_releases (
	hash text PRIMARY KEY,
	deals text NOT NULL,
	app text NOT NULL DEFAULT '',
	first_seen timestamptz NOT NULL DEFAULT now()
);
-- 날마다 어느 앱 버전이 몇 명 들어왔나 (사람을 적지 않는 합계). 최소 버전을 올리기 전에 본다
CREATE TABLE app_days (
	day date NOT NULL,
	app text NOT NULL,
	players integer NOT NULL DEFAULT 0,
	PRIMARY KEY (day, app)
);
