-- 무기 오로라 → 계정에 하나뿐인 타격 축복(pool strike · item all). 무기마다 쓴 비늘 · 코인은 우편으로 모두 돌려준다. docs/DESIGN_BOSS.md 8.1.1
-- 값은 2026-12-25 의 balance.json aura: 비늘 3 · 6 · 12, 코인 1000 · 3000 · 8000 (단계마다의 합)
INSERT INTO mails (player_id, kind, title, body, scales, coins, created_at, expires_at)
SELECT player_id, 'aura', '{"key":"mail.aura.title"}'::jsonb, '{"key":"mail.aura.body"}'::jsonb,
       sum((ARRAY[3, 9, 21])[LEAST(aura, 3)]), sum((ARRAY[1000, 4000, 12000])[LEAST(aura, 3)]), now(), now() + interval '90 days'
FROM inventory WHERE pool = 'weapon' AND aura > 0 GROUP BY player_id;
UPDATE inventory SET aura = 0 WHERE pool = 'weapon' AND aura > 0;
