// 약관 동의 기록 (PUT /v1/consent): 상태의 terms · 처음 시각 유지 · 없는 버전 거절 · 합치기 · 계정 삭제.
import assert from "node:assert/strict";
import { after, before, test } from "node:test";
import { harness, type Harness } from "./helpers.ts";

let h: Harness;
const agree = (token: string, terms_version: unknown) => h.call("PUT", "/v1/consent", token, { terms_version });
const terms = async (token: string) => (await h.call("GET", "/v1/state", token)).body.state.terms;
const rows = async (playerId: string) =>
	(await h.db.query<{ v: string; agreed_at: Date }>("SELECT terms_version::text AS v, agreed_at FROM consents WHERE player_id = $1 ORDER BY 1", [playerId])).rows;

before(async () => {
	h = await harness({ allowTestLogin: true });
});
after(async () => {
	await h.close();
});

test("동의하면 버전과 서버 시각이 남고, 다시 보내도 처음 시각 그대로", async () => {
	const current = String((h.data.balance.legal as { terms_version: string }).terms_version);
	const me = await h.login("consent-device-one");
	assert.equal(me.state.terms, "");
	const first = h.clock.now.getTime();
	assert.equal((await agree(me.token, current)).status, 200);
	assert.equal(await terms(me.token), current);
	h.clock.now = new Date(first + 60_000);
	assert.equal((await agree(me.token, current)).status, 200);
	const saved = await rows(me.playerId);
	assert.deepEqual(saved.map((r) => [r.v, new Date(r.agreed_at).getTime()]), [[current, first]]);
});

test("서버가 모르는 새 버전 · 날짜가 아닌 값 · 로그인 전에는 남기지 않는다", async () => {
	const me = await h.login("consent-device-two");
	for (const bad of ["9999-01-01", "2026-02-31", "2026-13-01", "latest", "", 20261216, null]) assert.equal((await agree(me.token, bad)).status, 400, String(bad));
	assert.equal((await agree("no-such-token", "2026-12-16")).status, 401);
	assert.equal(await terms(me.token), "");
});

test("합치면 버전마다 먼저 동의한 시각으로 모이고, 계정을 지우면 같이 지워진다", async () => {
	const current = String((h.data.balance.legal as { terms_version: string }).terms_version);
	const link = async (s: { token: string }, device_id: string) => {
		const nonce = (await h.call("POST", "/v1/account/nonce", s.token)).body.nonce;
		return h.call("POST", "/v1/account/link", s.token, { provider: "test", token: `test.consent-merge.${nonce}`, device_id });
	};
	const guest = await h.login("consent-guest-device");
	const early = h.clock.now.getTime();
	await agree(guest.token, current);
	await agree(guest.token, "2026-01-01");
	h.clock.now = new Date(early + 60_000);
	const main = await h.login("consent-main-device");
	await agree(main.token, current);
	await link(main, "consent-main-device");
	await h.db.query("UPDATE wallets SET coins = 1 WHERE player_id = $1", [main.playerId]);
	assert.equal((await h.call("POST", "/v1/gacha/pull", guest.token, { request_id: "consent-merge-pull-0001", pool: "character", count: 1 })).status, 200);
	const conflict = await link(guest, "consent-guest-device");
	const merged = await h.call("POST", "/v1/account/resolve", guest.token, { ticket: conflict.body.ticket, choice: "merge" });
	assert.equal(merged.body.result, "merged", JSON.stringify(merged.body));
	assert.deepEqual((await rows(main.playerId)).map((r) => [r.v, new Date(r.agreed_at).getTime()]), [["2026-01-01", early], [current, early]]);
	assert.equal((await h.call("DELETE", "/v1/account", merged.body.token, { confirm: "DELETE" })).status, 200);
	assert.equal((await rows(main.playerId)).length, 0);
});
