-- 친구 초대 보상을 준 때 (src/invites.ts): 초대받은 사람이 첫 스테이지를 깬 뒤에 준다. 이미 있는 초대는 등록할 때 주었다.
-- 기본값 now(): 배포하는 동안 아직 도는 옛 서버는 등록할 때 바로 주므로, 그 줄은 준 것으로 적힌다 (새 서버는 NULL 을 적는다)
ALTER TABLE invites ADD COLUMN paid_at timestamptz DEFAULT now();
