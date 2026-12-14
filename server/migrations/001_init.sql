-- 5분만 버텨! 게임 서버 첫 스키마 (docs/SERVER.md "DB 표").
-- 규칙: 재화 · 보유 · 진행은 서버만 바꾼다. 돈이 오간 일은 ledger · purchases 에 남는다 (고객 문의 · 환불 대응).

-- 플레이어 (게스트로 시작, 나중에 구글 · 애플 계정을 잇는다)
CREATE TABLE players (
	id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
	nickname text NOT NULL DEFAULT '',
	country text NOT NULL DEFAULT '',
	loadout jsonb NOT NULL DEFAULT '{}'::jsonb,
	created_at timestamptz NOT NULL DEFAULT now(),
	last_seen timestamptz NOT NULL DEFAULT now()
);

-- 기기 = 게스트 로그인 열쇠 (기기에서 만든 임의의 긴 id)
CREATE TABLE devices (
	device_id text PRIMARY KEY,
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	created_at timestamptz NOT NULL DEFAULT now()
);

-- 세션: 토큰 원문은 저장하지 않는다 (sha256 만)
CREATE TABLE sessions (
	token_hash text PRIMARY KEY,
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	created_at timestamptz NOT NULL DEFAULT now(),
	expires_at timestamptz NOT NULL
);
CREATE INDEX sessions_player ON sessions(player_id);

-- 지갑: 음수가 될 수 없다 (DB 가 마지막으로 막는다)
CREATE TABLE wallets (
	player_id uuid PRIMARY KEY REFERENCES players(id) ON DELETE CASCADE,
	coins bigint NOT NULL DEFAULT 0 CHECK (coins >= 0),
	gems bigint NOT NULL DEFAULT 0 CHECK (gems >= 0),
	updated_at timestamptz NOT NULL DEFAULT now()
);

-- 보유 (뽑기로 얻은 수) · 강화 단계 · 강화에 쓴 중복 수
CREATE TABLE inventory (
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	pool text NOT NULL,
	item text NOT NULL,
	count integer NOT NULL DEFAULT 0 CHECK (count >= 0),
	level integer NOT NULL DEFAULT 0 CHECK (level >= 0),
	spent_dupes integer NOT NULL DEFAULT 0 CHECK (spent_dupes >= 0),
	PRIMARY KEY (player_id, pool, item)
);

-- 뽑기 종류마다: 천장 횟수 · 무료를 쓴 날 · 뽑기권
CREATE TABLE gacha_state (
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	pool text NOT NULL,
	pity integer NOT NULL DEFAULT 0 CHECK (pity >= 0),
	free_day text NOT NULL DEFAULT '',
	tickets integer NOT NULL DEFAULT 0 CHECK (tickets >= 0),
	PRIMARY KEY (player_id, pool)
);

-- 이야기: 스테이지 별 · 받은 별 상자
CREATE TABLE story_stars (
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	stage_id text NOT NULL,
	stars smallint NOT NULL CHECK (stars BETWEEN 1 AND 3),
	cleared_at timestamptz NOT NULL DEFAULT now(),
	PRIMARY KEY (player_id, stage_id)
);

CREATE TABLE story_chests (
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	chapter_id text NOT NULL,
	idx smallint NOT NULL,
	claimed_at timestamptz NOT NULL DEFAULT now(),
	PRIMARY KEY (player_id, chapter_id, idx)
);

-- 누적 기록 (랭킹 창 "내 기록")
CREATE TABLE stats (
	player_id uuid PRIMARY KEY REFERENCES players(id) ON DELETE CASCADE,
	plays integer NOT NULL DEFAULT 0,
	wins integer NOT NULL DEFAULT 0,
	best_sec real NOT NULL DEFAULT 0,
	total_kills bigint NOT NULL DEFAULT 0,
	total_gold bigint NOT NULL DEFAULT 0
);

-- 상점 구매 기록. 스토어 거래 번호는 한 번만 지급 (같은 영수증 두 번 = 거절)
CREATE TABLE purchases (
	id bigserial PRIMARY KEY,
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	item_id text NOT NULL,
	pay text NOT NULL,
	price integer NOT NULL,
	store text NOT NULL,
	store_tx text NOT NULL,
	created_at timestamptz NOT NULL DEFAULT now(),
	UNIQUE (store, store_tx)
);
CREATE INDEX purchases_player ON purchases(player_id, item_id);

-- 평생 혜택 (no_ads · speed_x2)
CREATE TABLE perks (
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	perk text NOT NULL,
	granted_at timestamptz NOT NULL DEFAULT now(),
	PRIMARY KEY (player_id, perk)
);

-- 재화 장부: 지갑이 바뀔 때마다 한 줄 (이유 · 근거)
CREATE TABLE ledger (
	id bigserial PRIMARY KEY,
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	coins bigint NOT NULL,
	gems bigint NOT NULL,
	reason text NOT NULL,
	ref text NOT NULL DEFAULT '',
	created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ledger_player ON ledger(player_id, created_at);

-- 같은 요청 두 번 = 처음 응답을 그대로 (모바일 재전송 · 연타로 두 번 지급되지 않게)
CREATE TABLE requests (
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	request_id text NOT NULL,
	op text NOT NULL,
	response jsonb,
	created_at timestamptz NOT NULL DEFAULT now(),
	PRIMARY KEY (player_id, request_id)
);

-- 전투: 시작 시각을 서버가 적어 두고, 보고가 너무 빠르면 거절한다
CREATE TABLE battles (
	id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	stage_id text NOT NULL DEFAULT '',
	started_at timestamptz NOT NULL DEFAULT now(),
	reported_at timestamptz
);
CREATE INDEX battles_player ON battles(player_id, started_at);

-- 랭킹: 판마다 점수 (같은 점수면 먼저 낸 사람이 위)
CREATE TABLE rankings (
	board text NOT NULL,
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	score double precision NOT NULL,
	updated_at timestamptz NOT NULL DEFAULT now(),
	PRIMARY KEY (board, player_id)
);
CREATE INDEX rankings_order ON rankings(board, score DESC, updated_at ASC);
