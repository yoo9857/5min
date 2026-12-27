import assert from "node:assert/strict";
import { after, before, test } from "node:test";
import { mergeInto, lockPlayers } from "../src/merge.ts";
import { harness, requestId, type Harness } from "./helpers.ts";

let h: Harness;
before(async () => { h = await harness(); });
after(async () => { await h.close(); });
const base = { mode: "boss", raid_id: "bell_warden", difficulty: "normal" };
const version = () => Number((h.data.balance.boss as Record<string, number>).rules_version);
const fullHp = () => ((h.data.balance.boss as Record<string, unknown>).shell_hp as number[]).reduce((a, b) => a + b, 0);
const rounds = [
	{ pads_ms: [4400], success: true, broken: true },
	{ pads_ms: [36000], success: true, broken: true },
	{ pads_ms: [66000, 69500], success: true, broken: true },
];
const win = { ...base, victory: true, outcome: "victory", elapsed_ms: 80000, circle_ratio: 0.8, hero_ratio: 0.5,
	boss_hp: 0, phase: 3, echoes: 3, attempts: 3, kills: 15, gold_earned: 0, rounds };
const start = (token: string, extra: object = {}) =>
	h.call("POST", "/v1/battle/start", token, { ...base, stage_id: "", request_id: requestId(), class_id: "swordsman", ...extra });
const report = (token: string, battle: string, extra: object = {}) =>
	h.call("POST", "/v1/battle/report", token, { ...win, request_id: requestId(), battle_id: battle, ...extra });
const tick = (ms = 80000) => { h.clock.now = new Date(h.clock.now.getTime() + ms); };
async function unlocked() {
	const player = await h.login();
	await h.db.query("INSERT INTO story_stars (player_id, stage_id, stars) VALUES ($1, 'forest_10', 1)", [player.playerId]);
	return player;
}
async function run(token: string, extra: object = {}) {
	const res = await start(token, extra);
	assert.equal(res.status, 200, JSON.stringify(res.body));
	tick();
	return res.body.battle_id as string;
}

test("승인 전에 모드·1-10·용사 확인, 같은 요청만 같은 판으로 복구", async () => {
	const locked = await h.login();
	assert.equal((await start(locked.token)).body.error, "locked");
	const { token } = await unlocked();
	for (const bad of [{ mode: "boss2" }, { stage_id: "forest_10" }, { class_id: "constructor" }, { difficulty: "hard" }, { raid_id: "unknown" }]) {
		assert.equal((await start(token, bad)).status, 400);
	}
	const request_id = requestId();
	const res = await start(token, { request_id });
	assert.equal(res.status, 200);
	assert.equal(res.body.first_side, "left");
	assert.equal((await start(token, { request_id })).body.battle_id, res.body.battle_id);
	assert.equal((await start(token, { request_id, class_id: "mage" })).body.error, "request_reused");
	assert.equal((await report(locked.token, res.body.battle_id)).status, 404);
	const story = await h.call("POST", "/v1/battle/start", token, { stage_id: "forest_1" });
	assert.equal((await report(token, story.body.battle_id)).status, 400);
});

test("운영 중단 스위치: 새 입장만 막고 진행 중인 판은 정산", async () => {
	const { token } = await unlocked();
	const battle = await run(token);
	const boss = h.data.balance.boss as Record<string, unknown>;
	boss.enabled = false;
	try {
		const closed = await start(token);
		assert.equal(closed.status, 503);
		assert.equal(closed.body.error, "unavailable");
		const settled = await report(token, battle);
		assert.equal(settled.status, 200, JSON.stringify(settled.body));
		assert.equal(settled.body.reward, 600);
	} finally {
		boss.enabled = true;
	}
	assert.equal((await start(token)).status, 200);
});

test("버전과 출전 덱을 검증하고 입장 시점의 종판 시각·마물 수를 고정", async () => {
	const { token } = await unlocked();
	const tower = Object.keys(h.data.heroTowers)[0];
	assert.equal((await start(token, { rules_version: 0 })).body.error, "version_mismatch");
	for (const deck of [["unknown"], [tower, tower], "invalid", [null]]) {
		assert.equal((await start(token, { deck })).status, 400);
	}
	assert.equal((await start(token, { rules_version: 1 })).body.error, "version_mismatch");
	const battle = await run(token, { deck: [tower], rules_version: version() });
	const saved = (await h.db.query<{ raid_config: { deck: string[]; spawns: number[] } }>(
		"SELECT raid_config FROM battles WHERE id = $1", [battle])).rows[0].raid_config;
	assert.deepEqual(saved.deck, [tower]);
	assert.deepEqual(saved.spawns, [4, 6, 8]);
	const rules = h.data.balance.boss as Record<string, number>;
	const hold = rules.hold_sec;
	try {
		rules.hold_sec = 1;
		assert.equal((await report(token, battle)).body.reward, 600);
		assert.equal((await report(token, await run(token))).body.error, "implausible");
	} finally { rules.hold_sec = hold; }
});

test("실경과·배속·종판 순서·껍질·승패·전투 골드 검증 후 원래 판을 정상 정산", async () => {
	const { token, playerId } = await unlocked();
	const first = (await start(token)).body;
	assert.equal(first.speed_cap, 1);
	await h.db.query("INSERT INTO perks (player_id, perk) VALUES ($1, 'speed_x2')", [playerId]);
	const fast = (await start(token)).body;
	assert.equal(fast.speed_cap, 2);
	tick(40000);
	assert.equal((await report(token, first.battle_id)).body.error, "implausible");
	assert.equal((await report(token, fast.battle_id)).body.reward, 600);
	tick(40000);
	for (const bad of [
		{ elapsed_ms: 74999 }, { gold_earned: 1 }, { reward: 5000 }, { echoes: 2 }, { attempts: 4 }, { kills: 19 },
		{ boss_hp: 1 }, { victory: false }, { circle_ratio: 0 }, { hero_ratio: 0 }, { outcome: "quit" }, { phase: 2 },
		{ rounds: [{ ...rounds[0], pads_ms: [4399] }, ...rounds.slice(1)] },
		{ rounds: [rounds[0], { ...rounds[1], broken: false }, rounds[2]] },
		{ rounds: [...rounds.slice(0, 2), { ...rounds[2], pads_ms: [70000, 68000] }] },
		{ rounds: [...rounds.slice(0, 2), { ...rounds[2], pads_ms: [70000, 72001] }] },
	]) assert.equal((await report(token, first.battle_id, bad)).status, 422, JSON.stringify(bad));
	assert.equal((await report(token, first.battle_id)).body.reward, 0);
});

test("별·무한·일일·이벤트·공개 순위 분리, 동시 승리와 중복 영수증, 동점 우선순위", async () => {
	const { token, playerId } = await unlocked();
	const before = (await h.call("GET", "/v1/state", token)).body.state;
	const a = await run(token), b = await run(token);
	const request_id = requestId();
	const [one, two] = await Promise.all([report(token, a, { request_id }), report(token, b)]);
	assert.equal(one.body.reward + two.body.reward, 600);
	assert.equal(Number(one.body.new_record) + Number(two.body.new_record), 1);
	assert.equal((await report(token, a, { request_id, circle_ratio: 0.9 })).body.error, "request_reused");
	assert.equal((await report(token, a)).body.reward, one.body.reward);
	const right = await start(token);
	assert.equal(right.body.first_side, "right");
	tick();
	const better = await report(token, right.body.battle_id, { circle_ratio: 0.9 });
	assert.equal(better.body.new_record, true);
	const repeat = await run(token, { first_side: "right" });
	assert.equal((await report(token, repeat, { circle_ratio: 0.9 })).body.new_record, false);
	const replay = (await report(token, a, { request_id })).body;
	assert.equal(replay.replayed, true);
	assert.equal(replay.reward, one.body.reward);
	assert.equal(replay.state.wallet.coins, 600);
	assert.deepEqual(replay.state.raid.records[version()], { best_ms: 80000, best_ratio: 0.9, plays: 4, wins: 4, kills: 60 });
	for (const key of ["story", "stats", "endless", "daily", "events"]) assert.deepEqual(replay.state[key], before[key]);
	// 공개 순위는 보스 판에만 (규칙 버전 역대 · 이번 주, docs/RANKING.md) — 별 · 무한 모드 판에는 섞지 않는다
	const boards = (await h.db.query<{ board: string; score: number; tiebreak: number }>("SELECT board, score, tiebreak FROM rankings WHERE player_id = $1 ORDER BY board", [playerId])).rows;
	assert.deepEqual(boards.map((r) => [r.board.split(":").slice(0, 4).join(":"), Number(r.score), Number(r.tiebreak)]),
		[[`boss:bell_warden:normal:${version()}`, -80000, 0.9], [`boss:bell_warden:normal:${version()}`, -80000, 0.9]]);
	assert.equal((await h.db.query("SELECT * FROM ledger WHERE player_id = $1 AND reason IN ('raid_first', 'raid_daily')", [playerId])).rows.length, 2);
	assert.equal((await h.db.query("SELECT * FROM ledger WHERE player_id = $1 AND reason = 'raid_clear'", [playerId])).rows.length, 3, "네 번 이겨도 하루 세 번까지");
});

test("자정과 패치를 걸치면 입장일·입장 버전·당시 금액을 적용, 다음 날만 다시 지급", async () => {
	h.clock.now = new Date("2026-12-15T14:59:40Z");
	const { token } = await unlocked();
	const battle = await run(token);
	const rules = h.data.balance.boss as Record<string, number>;
	const old = { ...rules };
	try {
		rules.rules_version = old.rules_version + 1;
		rules.first_coins = 900;
		const first = (await report(token, battle)).body;
		assert.equal(first.reward, 600);
		assert.equal(first.start_day, "2026-12-15");
		assert.equal(first.state.day, "2026-12-16");
		assert.equal(first.state.raid.daily_day, "");
		const second = (await report(token, await run(token))).body;
		assert.equal(second.reward, 100);
		assert.equal(second.new_record, true);
		assert.equal(second.state.raid.daily_day, "2026-12-16");
		assert.deepEqual(Object.keys(second.state.raid.records), [String(old.rules_version), String(version())]);
		assert.equal((await report(token, await run(token))).body.reward, 0);
	} finally { Object.assign(rules, old); }
});

test("포기·패배 무보상, 24시간 뒤 미정산 거절, 정산된 판은 재조회 가능", async () => {
	const { token } = await unlocked();
	const lost = await run(token);
	const quit = await report(token, lost, { elapsed_ms: 3200, rounds: [], attempts: 0, echoes: 0,
		kills: 0, phase: 1, boss_hp: fullHp(), victory: false, outcome: "quit" });
	assert.equal(quit.body.reward, 0);
	assert.equal(quit.body.state.raid.first_won, false);
	const defeat = await report(token, await run(token), { circle_ratio: 0, hero_ratio: 0, victory: false, outcome: "stone" });
	assert.equal(defeat.body.reward, 0);
	assert.equal(defeat.body.state.raid.records[version()].best_ms, 0);
	const expired = await run(token);
	tick(7 * 86400000);
	assert.equal((await report(token, expired)).body.error, "expired");
	assert.equal((await report(token, lost)).body.reward, 0);
});

test("계정 병합 후 최초·일일 지급 이력 합집합과 더 빠른 개인 기록", async () => {
	const guest = await unlocked(), main = await unlocked();
	await report(guest.token, await run(guest.token), { elapsed_ms: 77000, circle_ratio: 0.3 });
	await report(main.token, await run(main.token));
	await h.db.tx(async (q) => {
		await lockPlayers(q, [guest.playerId, main.playerId]);
		await mergeInto(q, h.data, guest.playerId, main.playerId, h.clock.now);
	});
	const after = (await report(main.token, await run(main.token))).body;
	assert.equal(after.reward, 0);
	assert.deepEqual(after.state.raid.records[version()], { best_ms: 77000, best_ratio: 0.3, plays: 3, wins: 3, kills: 45 });
});
