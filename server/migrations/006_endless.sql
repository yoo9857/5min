-- 무한 모드 「긴 밤」 (docs/DESIGN_ENDLESS.md): 전투가 어느 모드였나 · 내 최고 기록
ALTER TABLE battles ADD COLUMN mode text NOT NULL DEFAULT 'story';

CREATE TABLE endless_records (
	player_id uuid PRIMARY KEY REFERENCES players(id) ON DELETE CASCADE,
	best_sec double precision NOT NULL DEFAULT 0,
	best_ring integer NOT NULL DEFAULT 0,
	plays integer NOT NULL DEFAULT 0,
	updated_at timestamptz NOT NULL DEFAULT now()
);
