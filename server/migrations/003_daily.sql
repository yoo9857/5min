-- 일일 미션 (docs/SERVER.md): 서버 날짜마다 진행 · 받은 미션 · 받은 점수 상자. 미션은 data/source/missions.csv, 상자는 balance missions.chests
CREATE TABLE daily_progress (
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	day text NOT NULL,
	event text NOT NULL,
	amount bigint NOT NULL DEFAULT 0 CHECK (amount >= 0),
	PRIMARY KEY (player_id, day, event)
);

CREATE TABLE daily_claims (
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	day text NOT NULL,
	mission_id text NOT NULL,
	claimed_at timestamptz NOT NULL DEFAULT now(),
	PRIMARY KEY (player_id, day, mission_id)
);

CREATE TABLE daily_chests (
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	day text NOT NULL,
	idx smallint NOT NULL,
	claimed_at timestamptz NOT NULL DEFAULT now(),
	PRIMARY KEY (player_id, day, idx)
);
