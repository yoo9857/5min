import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { after, before, test } from "node:test";
import { lockPlayers, mergeInto } from "../src/merge.ts";
import { loadState } from "../src/state.ts";
import { harness, requestId, type Harness } from "./helpers.ts";

let h: Harness;
before(async () => { h = await harness(); });
after(async () => { await h.close(); });

const boss = () => h.data.balance.boss as { clears_per_day: number; clear_reward: { claws: number; scales: number; gems: number } };
const win = { mode: "boss", raid_id: "bell_warden", difficulty: "normal", victory: true, outcome: "victory", elapsed_ms: 80000, circle_ratio: 0.8,
	hero_ratio: 0.5, boss_hp: 0, phase: 3, echoes: 3, attempts: 3, kills: 15, gold_earned: 0, rounds: [
		{ pads_ms: [4400], success: true, broken: true }, { pads_ms: [36000], success: true, broken: true }, { pads_ms: [66000, 69500], success: true, broken: true }] };

async function begin(token: string): Promise<string> {
	const res = await h.call("POST", "/v1/battle/start", token,
		{ mode: "boss", raid_id: "bell_warden", difficulty: "normal", stage_id: "", request_id: requestId(), class_id: "swordsman" });
	assert.equal(res.status, 200, JSON.stringify(res.body));
	h.clock.now = new Date(h.clock.now.getTime() + 80000);
	return res.body.battle_id;
}
const report = (token: string, battle: string, extra: object = {}) =>
	h.call("POST", "/v1/battle/report", token, { ...win, request_id: requestId(), battle_id: battle, ...extra });
const raise = (token: string, pool: string, item: string) => h.call("POST", "/v1/aura", token, { request_id: requestId(), pool, item });
async function hero() {
	const p = await h.login();
	await h.db.query("INSERT INTO story_stars (player_id, stage_id, stars) VALUES ($1, 'forest_10', 1)", [p.playerId]);
	return p;
}
const give = (id: string, claws: number, scales: number, coins: number) =>
	h.db.query("UPDATE wallets SET claws = $2, scales = $3, coins = $4 WHERE player_id = $1", [id, claws, scales, coins]);

test("잿불룡: 이길 때마다 발톱 · 비늘 · 보석, 하루 정해진 번수까지, 다시 보고해도 한 번", async () => {
	const { token, playerId } = await hero();
	const { claws, scales, gems } = boss().clear_reward;
	const most = boss().clears_per_day;
	let last = "";
	for (let i = 1; i <= most + 1; i++) {
		last = await begin(token);
		const { body } = await report(token, last);
		const paid = i <= most;
		assert.deepEqual([body.claws, body.scales, body.gems], paid ? [claws, scales, gems] : [0, 0, 0], `${i}번째 승리`);
		if (i === 1) assert.equal((await report(token, last)).body.claws, claws, "같은 판의 영수증은 그대로 돌려준다");
	}
	const { state } = (await h.call("GET", "/v1/state", token)).body;
	assert.deepEqual([state.wallet.claws, state.wallet.scales, state.wallet.gems], [claws * most, scales * most, gems * most]);
	assert.deepEqual(Object.values(state.raid.clears), [most]);
	const sums = (await h.db.query<{ c: number; s: number; g: number }>(
		"SELECT sum(claws)::int AS c, sum(scales)::int AS s, sum(gems)::int AS g FROM ledger WHERE player_id = $1", [playerId])).rows[0];
	assert.deepEqual([sums.c, sums.s, sums.g], [claws * most, scales * most, gems * most], "장부 합 = 지갑");
	h.clock.now = new Date(h.clock.now.getTime() + 86400_000);
	assert.equal((await report(token, await begin(token))).body.claws, claws, "다음 날 다시 받는다");
});

test("잿불룡: 지면 재화가 없다", async () => {
	const { token } = await hero();
	const { body } = await report(token, await begin(token), { victory: false, outcome: "hero", hero_ratio: 0 });
	assert.deepEqual([body.reward, body.claws, body.scales, body.gems], [0, 0, 0, 0]);
});

test("오로라: 비늘과 코인으로 끝 단계까지, 모자라면 아무것도 안 바뀐다", async () => {
	const { token, playerId } = await hero();
	const rule = h.data.balance.aura as { max: number; scales: number[]; coins: number[] };
	const total = (row: number[]) => row.reduce((a, b) => a + b, 0);
	assert.equal((await raise(token, "character", "swordsman")).body.error, "scales");
	await give(playerId, 0, total(rule.scales), 0);
	assert.equal((await raise(token, "character", "swordsman")).body.error, "short");
	await give(playerId, 0, total(rule.scales), total(rule.coins));
	for (let step = 1; step <= rule.max; step++) assert.equal((await raise(token, "character", "swordsman")).body.step, step);
	const done = await raise(token, "character", "swordsman");
	assert.equal(done.body.error, "max");
	const { state } = (await h.call("GET", "/v1/state", token)).body;
	assert.equal(state.enhance.aura.character.swordsman, rule.max);
	assert.deepEqual([state.wallet.scales, state.wallet.coins], [0, 0]);
	assert.equal((await raise(token, "part", "base_oak")).status, 400);
});

test("타격 축복: 계정에 하나, 무기 오로라는 더 올릴 수 없다", async () => {
	const { token, playerId } = await hero();
	const rule = h.data.balance.aura as { max: number; scales: number[]; coins: number[] };
	const total = (row: number[]) => row.reduce((a, b) => a + b, 0);
	await give(playerId, 0, total(rule.scales), total(rule.coins));
	assert.equal((await raise(token, "weapon", "dawn_saber")).status, 400);
	assert.equal((await raise(token, "strike", "swordsman")).status, 400);
	for (let step = 1; step <= rule.max; step++) assert.equal((await raise(token, "strike", "all")).body.step, step);
	assert.equal((await raise(token, "strike", "all")).body.error, "max");
	const { state } = (await h.call("GET", "/v1/state", token)).body;
	assert.deepEqual([state.enhance.aura, state.wallet.scales, state.wallet.coins], [{ strike: { all: rule.max } }, 0, 0]);
});

test("무기 오로라를 없앤 마이그레이션: 쓴 비늘 · 코인을 우편 한 통으로 돌려주고, 다시 돌려도 더 주지 않는다", async () => {
	const { token, playerId } = await hero();
	const rule = h.data.balance.aura as { scales: number[]; coins: number[] };
	const spent = (row: number[], step: number) => row.slice(0, step).reduce((a, b) => a + b, 0);
	const put = (pool: string, item: string, aura: number) =>
		h.db.query("INSERT INTO inventory (player_id, pool, item, count, level, aura) VALUES ($1, $2, $3, 1, 7, $4)", [playerId, pool, item, aura]);
	await put("weapon", "dawn_saber", 3);
	await put("weapon", "inferno_core", 1);
	await put("character", "swordsman", 2);
	const sql = readFileSync(new URL("../migrations/022_strike_blessing.sql", import.meta.url), "utf8");
	for (let i = 0; i < 2; i++) await h.db.tx(async (q) => { for (const part of sql.split(";\n")) if (part.replace(/--.*/g, "").trim()) await q.query(part); });
	const { rows } = await h.db.query<{ id: string; scales: number; coins: string }>("SELECT id, scales, coins FROM mails WHERE player_id = $1 AND kind = 'aura'", [playerId]);
	assert.deepEqual(rows.map((r) => [Number(r.scales), Number(r.coins)]), [[spent(rule.scales, 3) + spent(rule.scales, 1), spent(rule.coins, 3) + spent(rule.coins, 1)]]);
	const { state } = (await h.call("GET", "/v1/state", token)).body;
	assert.deepEqual([state.enhance.aura, state.enhance.levels.weapon], [{ character: { swordsman: 2 } }, { dawn_saber: 7, inferno_core: 7 }], "몸 오로라와 강화 단계는 그대로");
});

test("강화 +11 부터: 용의 발톱이 든다", async () => {
	const { token, playerId } = await hero();
	const rule = h.data.balance.enhance as { max: number; claws: Record<string, number> };
	await h.db.query("INSERT INTO inventory (player_id, pool, item, count, level) VALUES ($1, 'character', 'swordsman', 1, 10)", [playerId]);
	const up = () => h.call("POST", "/v1/enhance", token, { request_id: requestId(), pool: "character", item: "swordsman" });
	const need = Object.values(rule.claws).reduce((a, b) => a + b, 0);
	await give(playerId, 0, 0, 1_000_000);
	assert.equal((await up()).body.error, "claws");
	assert.equal((await h.call("GET", "/v1/state", token)).body.state.wallet.coins, 1_000_000, "발톱이 모자라면 코인도 그대로");
	await give(playerId, need, 0, 1_000_000);
	for (let level = 11; level <= rule.max; level++) assert.equal((await up()).body.level, level);
	assert.equal((await up()).body.error, "max");
	assert.equal((await h.call("GET", "/v1/state", token)).body.state.wallet.claws, 0);
});

test("계정 합치기: 발톱 · 비늘은 더하고 오로라는 높은 단계, 낮은 쪽에 쓴 재료는 돌려받는다", async () => {
	const a = await hero(), b = await hero();
	await give(a.playerId, 2, 3, 0);
	await give(b.playerId, 5, 7, 0);
	const put = (id: string, item: string, level: number, aura: number) =>
		h.db.query("INSERT INTO inventory (player_id, pool, item, count, level, aura) VALUES ($1, 'character', $2, 1, $3, $4)", [id, item, level, aura]);
	// 검사: 둘 다 가짐 (+13 · 오로라 1 과 +12 · 오로라 2) · 마법사: 한쪽만 가짐 (돌려줄 것 없음)
	await put(a.playerId, "swordsman", 13, 1);
	await put(b.playerId, "swordsman", 12, 2);
	await put(a.playerId, "mage", 11, 3);
	const claws = (h.data.balance.enhance as { claws: Record<string, number> }).claws;
	const scales = (h.data.balance.aura as { scales: number[] }).scales;
	const before = async (id: string) => (await h.db.query<{ c: number; s: number }>("SELECT COALESCE(sum(claws), 0)::int AS c, COALESCE(sum(scales), 0)::int AS s FROM ledger WHERE player_id = $1", [id])).rows[0];
	const books = [await before(a.playerId), await before(b.playerId)];
	const state = await h.db.tx(async (q) => {
		await lockPlayers(q, [a.playerId, b.playerId]);
		await mergeInto(q, h.data, a.playerId, b.playerId, h.clock.now);
		return loadState(q, b.playerId, "2026-12-25", h.clock.now);
	});
	const back = [claws["11"] + claws["12"], scales[0]];
	assert.deepEqual([state.wallet.claws, state.wallet.scales], [7 + back[0], 10 + back[1]]);
	assert.deepEqual([state.enhance.levels.character, state.enhance.aura.character], [{ mage: 11, swordsman: 13 }, { mage: 3, swordsman: 2 }]);
	const after = await before(b.playerId);
	assert.deepEqual([after.c - books[0].c - books[1].c, after.s - books[0].s - books[1].s], back, "돌려준 재료도 장부에 남는다");
});

const admin = (path: string, payload: object) =>
	h.app.inject({ method: "POST", url: path, headers: { "x-admin-key": "test-admin-key" }, payload }).then((r) => ({ status: r.statusCode, body: r.json() }));
const purse = async (token: string) => {
	const { claws, scales } = (await h.call("GET", "/v1/state", token)).body.state.wallet;
	return [claws, scales];
};

test("우편: 용의 발톱 · 비늘을 한 사람에게도 모두에게도 보내고, 하나씩 또는 한꺼번에 받는다", async () => {
	const p = await h.login();
	const letter = { title: { ko: "보상" }, body: { ko: "기다려 줘서 고마워요" } };
	assert.equal((await admin("/v1/admin/mail", { to: p.playerId, ...letter, claws: 2, scales: 5 })).status, 200);
	const mail = (await h.call("GET", "/v1/mail", p.token)).body.mails.find((m: { kind: string }) => m.kind === "admin");
	assert.deepEqual([mail.claws, mail.scales], [2, 5], "목록에 보인다");
	const got = (await h.call("POST", "/v1/mail/claim", p.token, { request_id: requestId(), mail_id: mail.id })).body;
	assert.deepEqual([got.claws, got.scales, await purse(p.token)], [2, 5, [2, 5]]);
	await admin("/v1/admin/mail", { to: "all", ...letter, claws: 1, scales: 3 });
	await admin("/v1/admin/mail", { to: p.playerId, ...letter, claws: 4 });
	const all = (await h.call("POST", "/v1/mail/claim_all", p.token, { request_id: requestId() })).body;
	assert.deepEqual([all.claws, all.scales, await purse(p.token)], [5, 3, [7, 8]]);
});

test("쿠폰: 용의 발톱 · 비늘만 든 쿠폰도 만들고 우편으로 받는다", async () => {
	const p = await h.login();
	const span = { starts_at: new Date(h.clock.now.getTime() - 1000).toISOString(), ends_at: new Date(h.clock.now.getTime() + 86400_000).toISOString() };
	const made = await admin("/v1/admin/coupons", { code: "DRAGON-GIFT", ...span, claws: 3, scales: 6 });
	assert.deepEqual([made.status, made.body.coupons?.[0]?.claws, made.body.coupons?.[0]?.scales], [200, 3, 6]);
	const used = await h.call("POST", "/v1/coupon/redeem", p.token, { request_id: requestId(), code: "dragon gift" });
	assert.deepEqual([used.status, used.body.reward.claws, used.body.reward.scales], [200, 3, 6]);
	await h.call("POST", "/v1/mail/claim", p.token, { request_id: requestId(), mail_id: used.body.mail_id });
	assert.deepEqual(await purse(p.token), [3, 6]);
});
