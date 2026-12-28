-- 웹 로그인 (src/web_login.ts): 로그인을 마친 브라우저가 돌아갈 곳과, 그 브라우저에만 건넨 한 번짜리 값의 sha256. 이 값을 가진 게임만 로그인 결과를 가져간다
ALTER TABLE web_logins ADD COLUMN return_to text NOT NULL DEFAULT '';
ALTER TABLE web_logins ADD COLUMN claim_hash text;
-- 복원 (src/app.ts): 복원 때 실제로 준 물건 [[무리, 이름], ...]. 이미 갖고 있어 주지 않은 것까지 환불 때 거두지 않게
ALTER TABLE purchases ADD COLUMN granted jsonb;
