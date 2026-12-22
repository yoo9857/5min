-- 주간 랭킹 보상 (docs/RANKING.md 6장): 월요일 0시(서버 날짜) 뒤 첫 요청 · 운영자 API 가 지난주 판을 한 번 정산해 우편으로 보낸다.
-- ranking_settlements = 정산을 마친 판 (판 이름에 주가 들어 있다: endless:2026-W51 · boss:<보스>:<난이도>:<규칙 버전>:2026-W51).
--   이 줄이 있으면 다시 정산하지 않는다. total = 보상 대상 인원 (숨긴 계정 · 기준 미달 제외), rewarded = 우편을 받은 사람 수
CREATE TABLE ranking_settlements (
	board text PRIMARY KEY,
	kind text NOT NULL,
	week text NOT NULL,
	total integer NOT NULL,
	rewarded integer NOT NULL,
	settled_at timestamptz NOT NULL
);

-- 판 × 주 × 플레이어 한 번: 정산 때의 순위 · 구간 (구간이 없으면 tier = '') · 보낸 우편
CREATE TABLE ranking_rewards (
	board text NOT NULL,
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	kind text NOT NULL,
	week text NOT NULL,
	rank integer NOT NULL,
	total integer NOT NULL,
	tier text NOT NULL,
	mail_id bigint,
	created_at timestamptz NOT NULL,
	PRIMARY KEY (board, player_id)
);
CREATE INDEX ranking_rewards_player ON ranking_rewards(player_id);
