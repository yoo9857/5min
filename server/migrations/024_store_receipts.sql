-- 스토어 결제 (src/apple_receipt.ts): 실제로 낸 돈(그 나라의 통화, 1/1000 단위)과 환불한 때. price 는 우리 가격표의 원화다
ALTER TABLE purchases ADD COLUMN paid_milli bigint;
ALTER TABLE purchases ADD COLUMN paid_currency text;
ALTER TABLE purchases ADD COLUMN refunded_at timestamptz;
