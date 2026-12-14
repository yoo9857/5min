-- 출석 체크 (docs/SERVER.md): 받은 날 수 · 마지막으로 받은 서버 날짜. 보상은 data/source/attendance.csv
CREATE TABLE attendance (
	player_id uuid PRIMARY KEY REFERENCES players(id) ON DELETE CASCADE,
	count integer NOT NULL DEFAULT 0 CHECK (count >= 0),
	last_day text NOT NULL DEFAULT '',
	updated_at timestamptz NOT NULL DEFAULT now()
);
