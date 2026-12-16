-- 웹 로그인 (docs/SERVER.md "계정"): 게임이 브라우저로 Google 로그인 페이지를 열고, Google 이 서버(/v1/account/google/callback)로 돌려보낸다.
-- 서버가 코드를 ID 토큰으로 바꿔 여기 잠깐 두면 게임이 /v1/account/google/poll 로 가져가 /v1/account/link 에 보낸다 (확인은 거기서 늘 하던 대로).
-- state = 브라우저 주소에 실리는 임의 값 (sha256 만 저장), verifier = PKCE 원문 (Google 에 코드를 바꿀 때 한 번 쓰고 지운다)
CREATE TABLE web_logins (
	state_hash text PRIMARY KEY,
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	provider text NOT NULL,
	verifier text NOT NULL,
	id_token text,
	error text,
	expires_at timestamptz NOT NULL
);
CREATE INDEX web_logins_player ON web_logins(player_id);
