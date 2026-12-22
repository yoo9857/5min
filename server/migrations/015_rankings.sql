-- 랭킹 개편 (docs/RANKING.md): 점수는 늘 "클수록 앞" (보스 타임어택은 -경과 ms 로 넣는다).
-- tiebreak = 같은 점수일 때 클수록 앞 (보스 = 수호석 잔량, 무한 모드 = 처치 수), class_id = 그 기록을 세운 용사 (빈칸 = 모름)
ALTER TABLE rankings ADD COLUMN tiebreak double precision NOT NULL DEFAULT 0;
ALTER TABLE rankings ADD COLUMN class_id text NOT NULL DEFAULT '';
DROP INDEX rankings_order;
CREATE INDEX rankings_order ON rankings(board, score DESC, tiebreak DESC, updated_at ASC);

-- 운영자가 부정 기록을 순위에서 뺀다 (/v1/admin/ranking/hide). 기록 자체는 지우지 않는다
ALTER TABLE players ADD COLUMN rank_hidden boolean NOT NULL DEFAULT false;

-- 무한 모드 판을 시작할 때 고른 용사 (서버가 보유를 확인한 것만, 아니면 빈칸)
ALTER TABLE battles ADD COLUMN class_id text NOT NULL DEFAULT '';

-- 이야기 '가장 오래 버틴 시간' 판은 이기면 모두 5:00 이라 쓰지 않는다
DELETE FROM rankings WHERE board = 'survival';

-- 보스 역대 판: 지금까지의 승리 기록 (규칙 버전마다 따로). 용사는 그 기록을 낸 판에서 찾는다
INSERT INTO rankings (board, player_id, score, tiebreak, class_id, updated_at)
SELECT 'boss:' || r.raid_id || ':' || r.difficulty || ':' || r.rules_version, r.player_id, -r.best_ms, r.best_ratio,
       COALESCE((SELECT b.raid_config->>'class_id' FROM battles b
                  WHERE b.player_id = r.player_id AND b.mode = 'boss' AND b.raid_receipt IS NOT NULL
                    AND b.raid_config->>'raid_id' = r.raid_id AND b.raid_config->>'difficulty' = r.difficulty
                    AND (b.raid_config->>'rules_version')::int = r.rules_version AND (b.raid_result->>'elapsed_ms')::int = r.best_ms
                  ORDER BY b.reported_at ASC LIMIT 1), ''),
       COALESCE((SELECT min(b.reported_at) FROM battles b
                  WHERE b.player_id = r.player_id AND b.mode = 'boss' AND b.raid_receipt IS NOT NULL
                    AND (b.raid_result->>'elapsed_ms')::int = r.best_ms), now())
  FROM raid_records r WHERE r.best_ms IS NOT NULL
ON CONFLICT (board, player_id) DO NOTHING;
