-- 이벤트 (docs/SERVER.md): 미션 이벤트는 기간 동안 누적된 진행 · 받은 미션, 출석 이벤트는 받은 날 수 · 마지막 날. 표는 data/source/events.csv · event_missions.csv · event_login.csv
CREATE TABLE event_progress (
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	event_id text NOT NULL,
	action text NOT NULL,
	amount bigint NOT NULL DEFAULT 0 CHECK (amount >= 0),
	PRIMARY KEY (player_id, event_id, action)
);

CREATE TABLE event_claims (
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	event_id text NOT NULL,
	mission_id text NOT NULL,
	claimed_at timestamptz NOT NULL DEFAULT now(),
	PRIMARY KEY (player_id, event_id, mission_id)
);

CREATE TABLE event_login (
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	event_id text NOT NULL,
	count integer NOT NULL DEFAULT 0 CHECK (count >= 0),
	last_day text NOT NULL DEFAULT '',
	PRIMARY KEY (player_id, event_id)
);
