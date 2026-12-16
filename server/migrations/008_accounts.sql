-- 계정 잇기 (docs/SERVER.md "계정"): 게스트(기기 id 뿐) 계정에 Apple · Google 로그인이나 인계 코드를 붙여 폰을 바꿔도 이어지게.

-- 로그인 수단 하나 = 한 줄. 같은 수단(provider, subject)은 한 플레이어에만, 한 플레이어에 같은 provider 는 하나만.
-- subject = 그 서비스가 주는 계정 번호(sub). 이메일 · 이름은 저장하지 않는다 (개인정보 처리방침 2번)
CREATE TABLE identities (
	provider text NOT NULL,
	subject text NOT NULL,
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	created_at timestamptz NOT NULL DEFAULT now(),
	PRIMARY KEY (provider, subject),
	UNIQUE (player_id, provider)
);

-- 인계 코드: 계정마다 하나 (다시 만들면 바뀌고, 한 번 쓰면 없어진다). 원문은 저장하지 않는다 (sha256 만)
CREATE TABLE transfer_codes (
	player_id uuid PRIMARY KEY REFERENCES players(id) ON DELETE CASCADE,
	code_hash text NOT NULL UNIQUE,
	created_at timestamptz NOT NULL DEFAULT now()
);

-- 로그인 요청에 붙이는 일회용 값: 서버가 주고, 돌아온 토큰의 nonce 가 이것이어야 받는다 (훔친 토큰을 다시 쓰지 못하게)
CREATE TABLE login_nonces (
	nonce_hash text PRIMARY KEY,
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	expires_at timestamptz NOT NULL
);
CREATE INDEX login_nonces_player ON login_nonces(player_id);

-- '합칠까요?' 창의 대기표: 로그인은 확인됐고 사람이 고르기를 기다린다 (그사이 토큰이 만료돼도 다시 로그인하지 않게).
-- via = apple · google · test · transfer, ref = 그 로그인의 subject 또는 인계 코드의 해시 — 고를 때 아직 같은 계정을 가리켜야 한다
CREATE TABLE account_tickets (
	ticket_hash text PRIMARY KEY,
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	target_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	device_id text NOT NULL,
	via text NOT NULL,
	ref text NOT NULL,
	expires_at timestamptz NOT NULL
);

-- 합치기 기록 (본 계정마다 merge_cooldown_days 에 한 번 · 운영자 확인). 합쳐진 게스트는 지워지므로 그 id 는 값으로만 남는다
CREATE TABLE account_merges (
	id bigserial PRIMARY KEY,
	into_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	from_id uuid NOT NULL,
	summary jsonb NOT NULL,
	created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX account_merges_into ON account_merges(into_id, created_at);
