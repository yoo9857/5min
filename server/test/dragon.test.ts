import assert from "node:assert/strict";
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

test("계정 합치기: 발톱 · 비늘은 더하고 오로라는 높은 단계", async () => {
	const a = await hero(), b = await hero();
	await give(a.playerId, 2, 3, 0);
	await give(b.playerId, 5, 7, 0);
	for (const [id, step] of [[a.playerId, 3], [b.playerId, 1]] as const) {
		await h.db.query("INSERT INTO inventory (player_id, pool, item, count, aura) VALUES ($1, 'character', 'swordsman', 1, $2)", [id, step]);
	}
	const state = await h.db.tx(async (q) => {
		await lockPlayers(q, [a.playerId, b.playerId]);
		await mergeInto(q, a.playerId, b.playerId, h.clock.now);
		return loadState(q, b.playerId, "2026-12-25", h.clock.now);
	});
	assert.deepEqual([state.wallet.claws, state.wallet.scales, state.enhance.aura.character.swordsman], [7, 10, 3]);
});
