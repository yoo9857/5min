-- 우편함 · 친구 초대 (docs/SERVER.md)
-- 우편: 한 사람에게 (mails) · 모두에게 (mail_broadcasts → 우편함을 열 때 그 사람 몫을 mails 에 만든다, broadcast_id 로 한 번만)
-- title · body: {"key": 글자 표 키, "args": [...]} 또는 {"ko": …, "en": …, "ja": …, "zh": …} (운영자가 쓴 글)
CREATE TABLE mail_broadcasts (
	id bigserial PRIMARY KEY,
	title jsonb NOT NULL,
	body jsonb NOT NULL,
	coins bigint NOT NULL DEFAULT 0,
	gems bigint NOT NULL DEFAULT 0,
	tickets text NOT NULL DEFAULT '',
	items text NOT NULL DEFAULT '',
	created_at timestamptz NOT NULL DEFAULT now(),
	expires_at timestamptz NOT NULL
);

CREATE TABLE mails (
	id bigserial PRIMARY KEY,
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	broadcast_id bigint REFERENCES mail_broadcasts(id) ON DELETE SET NULL,
	kind text NOT NULL DEFAULT 'system',
	title jsonb NOT NULL,
	body jsonb NOT NULL,
	coins bigint NOT NULL DEFAULT 0,
	gems bigint NOT NULL DEFAULT 0,
	tickets text NOT NULL DEFAULT '',
	items text NOT NULL DEFAULT '',
	created_at timestamptz NOT NULL DEFAULT now(),
	expires_at timestamptz NOT NULL,
	claimed_at timestamptz,
	UNIQUE (player_id, broadcast_id)
);
CREATE INDEX mails_player ON mails(player_id, claimed_at, expires_at);

-- 초대 코드 (처음 볼 때 만든다)
ALTER TABLE players ADD COLUMN invite_code text UNIQUE;

-- 누가 누구를 초대했나 (초대받은 사람마다 한 번)
CREATE TABLE invites (
	invitee_id uuid PRIMARY KEY REFERENCES players(id) ON DELETE CASCADE,
	inviter_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX invites_inviter ON invites(inviter_id);

-- 초대 코드를 한 번이라도 등록한 기기 (계정을 지워도 남는다 — 지우고 다시 만들어 보상을 되풀이하지 못하게)
CREATE TABLE invite_devices (
	device_hash text PRIMARY KEY,
	created_at timestamptz NOT NULL DEFAULT now()
);

-- 초대 누적 보상을 보낸 기록 (단계마다 한 번)
CREATE TABLE invite_milestones (
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	friends integer NOT NULL,
	sent_at timestamptz NOT NULL DEFAULT now(),
	PRIMARY KEY (player_id, friends)
);
