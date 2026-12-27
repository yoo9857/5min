-- App Store 지침 1.2 (남에게 보이는 닉네임): 신고하면 그 사람에게는 늘 가리고, ranking.report_hide 명이 신고한 이름은 모두에게 가린다 (이름을 바꾸면 풀린다).
-- cleared = 운영자가 괜찮다고 본 신고 (모두에게 가리는 셈에서만 빠지고, 신고한 사람에게는 계속 가린다)
CREATE TABLE name_reports (
	target_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	reporter_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
	nickname text NOT NULL,
	cleared boolean NOT NULL DEFAULT false,
	created_at timestamptz NOT NULL,
	PRIMARY KEY (target_id, reporter_id)
);
CREATE INDEX name_reports_reporter ON name_reports (reporter_id, created_at);
-- 지침 5.1.1(v): 계정을 지우거나 연결을 풀 때 Apple 쪽 연결도 끊는다 (src/apple_login.ts). 이 값은 우리 열쇠 없이는 쓸 수 없다
ALTER TABLE identities ADD COLUMN apple_refresh text;
-- 끊어야 할 것. Apple 이 잠시 답하지 않아도 한 시간마다 다시 한다
CREATE TABLE apple_revocations (
	token text PRIMARY KEY,
	created_at timestamptz NOT NULL,
	tries integer NOT NULL DEFAULT 0
);
