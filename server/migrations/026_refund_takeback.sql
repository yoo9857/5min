-- 환불 (docs/SERVER.md "결제 검증"): 그 결제로 준 것 가운데 실제로 거둔 것. 이미 쓴 만큼은 거두지 못하므로 적어 두었다가, 환불이 되돌려지면 이만큼만 다시 준다
ALTER TABLE purchases ADD COLUMN reclaimed jsonb;
