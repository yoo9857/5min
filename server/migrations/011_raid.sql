-- 시작 시점 규칙, 판정 근거, 같은 판 재보고 시 돌려줄 원래 영수증
ALTER TABLE battles ADD COLUMN raid_config jsonb, ADD COLUMN raid_result jsonb, ADD COLUMN raid_receipt jsonb;

-- period = 'first' 또는 입장일 YYYY-MM-DD. 패치 버전은 지급 키에서 제외한다.
CREATE TABLE raid_grants (
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	raid_id text NOT NULL,
	difficulty text NOT NULL,
	period text NOT NULL,
	PRIMARY KEY (player_id, raid_id, difficulty, period)
);

-- 공개 랭킹과 공통 통계에서 분리한다. 승리 기록이 없을 때 best_ms 는 NULL.
CREATE TABLE raid_records (
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	raid_id text NOT NULL,
	difficulty text NOT NULL,
	rules_version integer NOT NULL,
	plays integer NOT NULL DEFAULT 0,
	wins integer NOT NULL DEFAULT 0,
	kills bigint NOT NULL DEFAULT 0,
	best_ms integer,
	best_ratio double precision NOT NULL DEFAULT 0,
	PRIMARY KEY (player_id, raid_id, difficulty, rules_version)
);
