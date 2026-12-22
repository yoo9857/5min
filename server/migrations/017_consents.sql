-- 약관 동의 기록 (PUT /v1/consent): 어느 계정이 어느 버전(balance legal.terms_version)에 언제 동의했나.
-- 게임은 서버가 모르는 동의만 보내고, 같은 버전은 처음 받은 시각을 남긴다. 계정을 지우면 같이 지워진다
CREATE TABLE consents (
	player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	terms_version date NOT NULL,
	agreed_at timestamptz NOT NULL,
	PRIMARY KEY (player_id, terms_version)
);
