-- 지우고 다시 만들기 · 겹쳐 시작하기로 보상을 되풀이하지 못하게
-- 초대한 사람 수: 초대받은 계정이 지워져도 줄지 않는다 (상한과 누적 보상은 이 수로 센다)
ALTER TABLE players ADD COLUMN invited integer NOT NULL DEFAULT 0;
UPDATE players p SET invited = i.n FROM (SELECT inviter_id, count(*)::int AS n FROM invites GROUP BY inviter_id) i WHERE i.inviter_id = p.id;
-- 그 판에 적어도 걸렸을 시간 (초, 서버 시계). 한 사람의 판들은 이 시간이 겹칠 수 없다
ALTER TABLE battles ADD COLUMN span_sec real NOT NULL DEFAULT 0;
