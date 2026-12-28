-- Google Play 결제 (src/google_play.ts): 지급했지만 구글에 「받았다」 를 아직 알리지 못한 구매. 사흘 안에 알리지 않으면 구글이 돈을 돌려준다
CREATE TABLE google_unsettled (
	token text PRIMARY KEY,
	item_id text NOT NULL,
	created_at timestamptz NOT NULL
);
