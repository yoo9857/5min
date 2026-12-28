// 되풀이 · 겹치기 · 숨은 결제 막기 (migrations/023_fair_play.sql, app.ts): 2026-12-27 출시 전 점검에서 실제로 뚫린 길들
import assert from "node:assert/strict";
import { after, before, describe, test } from "node:test";
import { harness, requestId, type Harness } from "./helpers.ts";

let h: Harness;
before(async () => {
	h = await harness();
});
after(async () => h.close());

const later = (sec: number) => {
	h.clock.now = new Date(h.clock.now.getTime() + sec * 1000);
};
const start = async (token: string): Promise<string> => (await h.call("POST", "/v1/battle/start", token, { stage_id: "forest_1" })).body.battle_id;
const report = (token: string, battleId: string, survived: number, victory = false) =>
	h.call("POST", "/v1/battle/report", token, { request_id: requestId(), battle_id: battleId, victory, survived_sec: survived, kills: 5, gold_earned: 50, circle_ratio: 0.5 });
const pull = (token: string, expect?: string, id = requestId()) =>
	h.call("POST", "/v1/gacha/pull", token, { request_id: id, pool: "part", count: 1, ...(expect === undefined ? {} : { expect }) });
const gems = async (token: string): Promise<number> => (await h.call("GET", "/v1/state", token)).body.state.wallet.gems;

describe("친구 초대", () => {
	test("초대받은 계정을 지우고 다시 만들어도 초대한 수는 줄지 않고, 상한을 넘으면 보상 우편이 더 오지 않는다", async () => {
		const limit = Number((h.data.balance.invite as Record<string, unknown>).max_friends);
		const inviter = await h.login();
		const code = (await h.call("GET", "/v1/invite", inviter.token)).body.code;
		for (let i = 0; i < limit + 3; i += 1) {
			const friend = await h.login();
			assert.equal((await h.call("POST", "/v1/invite/redeem", friend.token, { request_id: requestId(), code })).status, 200);
			const run = await start(friend.token);
			later(300);
			assert.equal((await report(friend.token, run, 300, true)).status, 200);
			await h.call("DELETE", "/v1/account", friend.token, { confirm: "DELETE" });
		}
		const info = (await h.call("GET", "/v1/invite", inviter.token)).body;
		assert.equal(info.friends, limit + 3);
		assert.equal(info.list.length, 0);
		const sent = await h.db.query<{ n: number }>("SELECT count(*)::int AS n FROM mails WHERE player_id = $1 AND title->>'key' = 'mail.inviter.title'", [inviter.playerId]);
		assert.equal(sent.rows[0].n, limit);
	});

	test("코드만 등록하고 버린 계정은 세지 않는다: 새 기기를 아무리 만들어도 보상 우편이 없다", async () => {
		const inviter = await h.login();
		const code = (await h.call("GET", "/v1/invite", inviter.token)).body.code;
		for (let i = 0; i < 5; i += 1) {
			const fake = await h.login();
			assert.equal((await h.call("POST", "/v1/invite/redeem", fake.token, { request_id: requestId(), code })).status, 200);
			const run = await start(fake.token);
			later(100);
			assert.equal((await report(fake.token, run, 100)).status, 200, "진 판은 치지 않는다");
		}
		assert.equal((await h.call("GET", "/v1/invite", inviter.token)).body.friends, 0);
		const sent = await h.db.query<{ n: number }>("SELECT count(*)::int AS n FROM mails WHERE kind = 'invite' AND (player_id = $1 OR player_id IN (SELECT invitee_id FROM invites WHERE inviter_id = $1))", [inviter.playerId]);
		assert.equal(sent.rows[0].n, 0);
	});
});

describe("겹친 전투", () => {
	test("미리 여러 판을 시작해 두고 한꺼번에 보고하면 한 판만 받는다", async () => {
		const { token } = await h.login();
		const ids = [await start(token), await start(token), await start(token)];
		later(300);
		assert.equal((await report(token, ids[0], 300, true)).status, 200);
		for (const id of ids.slice(1)) assert.equal((await report(token, id, 300, true)).body.error, "implausible");
	});

	test("이어서 한 판들은 모두 받는다: 끝나자마자 다시 · 짧게 진 판 · 끊겼다가 나중에 한꺼번에 온 보고", async () => {
		const { token } = await h.login();
		const played: [string, number][] = [];
		for (const sec of [300, 4, 40, 300, 12]) {
			const id = await start(token);
			later(sec);
			played.push([id, sec]);
			later(3);
		}
		for (const [id, sec] of played.reverse()) assert.equal((await report(token, id, sec, sec === 300)).status, 200, `${sec}초`);
	});
});

describe("화면에 보인 값대로", () => {
	test("무료를 이미 썼으면 재화를 빼지 않고 changed, 값을 알고 누르면 뽑힌다", async () => {
		const { token } = await h.login();
		assert.equal((await pull(token, "free")).body.free, true);
		const before = await gems(token);
		const second = await pull(token, "free");
		assert.equal(second.status, 409);
		assert.equal(second.body.error, "changed");
		assert.equal(await gems(token), before);
	});

	test("같은 요청을 다시 보내면 같은 결과에 지금 상태가 온다 (옛 상태로 되돌리지 않는다)", async () => {
		const { token, playerId } = await h.login();
		const id = requestId();
		const first = await pull(token, "free", id);
		await h.call("PUT", "/v1/profile", token, { nickname: "나중이름" });
		const again = await pull(token, "free", id);
		assert.equal(again.body.replayed, true);
		assert.deepEqual(again.body.items, first.body.items);
		assert.equal(again.body.state.nickname, "나중이름");
		const row = await h.db.query<{ response: Record<string, unknown> }>("SELECT response FROM requests WHERE player_id = $1 AND request_id = $2", [playerId, id]);
		assert.equal("state" in row.rows[0].response, false, "상태는 적어 두지 않는다 (디스크)");
	});
});

test("요청 제한: 아무 토큰이나 붙여도 로그인 · 운영자 길은 IP 로 센다", async () => {
	const strict = await harness({ data: (d) => { ((d.balance.backend as Record<string, any>).rate as Record<string, number>).burst = 20; } });
	try {
		for (const [method, url, payload] of [["POST", "/v1/auth/device", { device_id: "x" }], ["GET", "/v1/state", undefined]] as const) {
			strict.clock.now = new Date(strict.clock.now.getTime() + 60_000);
			let limited = 0;
			for (let i = 0; i < 60; i += 1) if ((await strict.call(method, url, `fake-${i}`, payload)).status === 429) limited += 1;
			assert.ok(limited >= 35, `${url} ${limited}`);
		}
	} finally {
		await strict.close();
	}
});
