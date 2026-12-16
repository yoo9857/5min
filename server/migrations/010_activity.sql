-- 운영 대시보드 (/admin): 날마다 들어온 사람 수 · 다시 온 비율을 세려고 플레이어가 그날 한 번이라도 요청했는지만 적는다.
-- day = 서버의 "오늘" (backend.day_offset_hours, 한국 · 일본 자정). 계정을 지우면 같이 지워진다
CREATE TABLE player_days (
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	day date NOT NULL,
	PRIMARY KEY (player_id, day)
);
CREATE INDEX player_days_day ON player_days(day);
