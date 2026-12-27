// 플레이어 상태 읽기 · 바꾸기 (항상 트랜잭션 안의 q 로). 게임에 보내는 모양은 Profile.data 와 같은 키:
// wallet · gacha{owned,pity,free,tickets} · enhance{levels,spent} · story{stars,chests} · shop{bought,perks} · stats · nickname · loadout · day
import type { Queryable } from "./db.ts";
import { ApiError } from "./errors.ts";
import { itemExists, shopItems, shopTickets, type GameData, type Row } from "./gamedata.ts";

export type Nested = Record<string, Record<string, number>>;

export interface Wallet {
	coins: number;
	gems: number;
	/** 용의 발톱 · 용의 비늘 (잿불룡) */
	claws: number;
	scales: number;
}

export interface PlayerState {
	wallet: Wallet;
	gacha: { owned: Nested; pity: Record<string, number>; free: Record<string, string>; tickets: Record<string, number> };
	enhance: { levels: Nested; spent: Nested; aura: Nested };
	story: { stars: Record<string, number>; chests: Record<string, number[]> };
	shop: { bought: Record<string, number>; perks: string[] };
	attendance: { count: number; last_day: string };
	daily: { day: string; progress: Record<string, number>; claimed: string[]; chests: number[] };
	events: Record<string, { progress: Record<string, number>; claimed: string[]; login: { count: number; last_day: string } }>;
	stats: { plays: number; wins: number; best_sec: number; total_kills: number; total_gold: number };
	nickname: string;
	loadout: Record<string, unknown>;
	/** 이 계정이 동의한 가장 새 약관 버전 ("" = 기록 없음) */
	terms: string;
	day: string;
	/** 이 상태를 읽은 서버 시각 (ISO): 게임이 기기 시계의 어긋남을 바로잡는다 */
	now: string;
	mail_unclaimed: number;
	endless: { best_sec: number; best_ring: number; plays: number };
	raid: { first_won: boolean; daily_day: string; clears: Record<string, number>; records: Record<string, { best_ms: number; best_ratio: number; plays: number; wins: number; kills: number }> };
}

export async function createPlayer(q: Queryable, country: string): Promise<string> {
	const { rows } = await q.query<{ id: string }>("INSERT INTO players (country) VALUES ($1) RETURNING id", [country]);
	const id = rows[0].id;
	await q.query("INSERT INTO wallets (player_id) VALUES ($1)", [id]);
	await q.query("INSERT INTO stats (player_id) VALUES ($1)", [id]);
	return id;
}

/** 이 플레이어의 변경을 한 줄로 세운다 (같은 플레이어의 요청 두 개가 동시에 지갑 · 천장을 읽고 쓰지 않게) */
export async function lockPlayer(q: Queryable, playerId: string): Promise<void> {
	const { rows } = await q.query("SELECT id FROM players WHERE id = $1 FOR UPDATE", [playerId]);
	if (rows.length === 0) throw new ApiError(401, "unauthorized");
}

/** 지갑을 바꾸고 장부에 남긴다. 모자라면 아무것도 안 바꾸고 short */
export async function addCurrency(q: Queryable, playerId: string, coins: number, gems: number, reason: string, ref = "", dragon: { claws?: number; scales?: number } = {}): Promise<void> {
	const { claws = 0, scales = 0 } = dragon;
	if (coins === 0 && gems === 0 && claws === 0 && scales === 0) return;
	const { rows } = await q.query(
		`UPDATE wallets SET coins = coins + $2, gems = gems + $3, claws = claws + $4, scales = scales + $5, updated_at = now()
		 WHERE player_id = $1 AND coins + $2 >= 0 AND gems + $3 >= 0 AND claws + $4 >= 0 AND scales + $5 >= 0 RETURNING coins`,
		[playerId, coins, gems, claws, scales],
	);
	if (rows.length === 0) throw new ApiError(409, "short");
	await q.query("INSERT INTO ledger (player_id, coins, gems, reason, ref, claws, scales) VALUES ($1, $2, $3, $4, $5, $6, $7)", [playerId, coins, gems, reason, ref, claws, scales]);
}

export async function wallet(q: Queryable, playerId: string): Promise<Wallet> {
	const { rows } = await q.query<Wallet>("SELECT coins, gems, claws, scales FROM wallets WHERE player_id = $1", [playerId]);
	return rows[0] ?? { coins: 0, gems: 0, claws: 0, scales: 0 };
}

/** 하나 얻는다 → 얻은 뒤의 수 */
export async function gain(q: Queryable, playerId: string, pool: string, item: string): Promise<number> {
	const { rows } = await q.query<{ count: number }>(
		`INSERT INTO inventory (player_id, pool, item, count) VALUES ($1, $2, $3, 1)
		 ON CONFLICT (player_id, pool, item) DO UPDATE SET count = inventory.count + 1 RETURNING count`,
		[playerId, pool, item],
	);
	return Number(rows[0].count);
}

export async function inventoryRow(q: Queryable, playerId: string, pool: string, item: string): Promise<{ count: number; level: number; spent_dupes: number; aura: number }> {
	const { rows } = await q.query<{ count: number; level: number; spent_dupes: number; aura: number }>(
		"SELECT count, level, spent_dupes, aura FROM inventory WHERE player_id = $1 AND pool = $2 AND item = $3",
		[playerId, pool, item],
	);
	return rows[0] ?? { count: 0, level: 0, spent_dupes: 0, aura: 0 };
}

export async function gachaRow(q: Queryable, playerId: string, pool: string): Promise<{ pity: number; free_day: string; tickets: number }> {
	const { rows } = await q.query<{ pity: number; free_day: string; tickets: number }>(
		"SELECT pity, free_day, tickets FROM gacha_state WHERE player_id = $1 AND pool = $2",
		[playerId, pool],
	);
	return rows[0] ?? { pity: 0, free_day: "", tickets: 0 };
}

export async function saveGachaRow(q: Queryable, playerId: string, pool: string, row: { pity: number; free_day: string; tickets: number }): Promise<void> {
	await q.query(
		`INSERT INTO gacha_state (player_id, pool, pity, free_day, tickets) VALUES ($1, $2, $3, $4, $5)
		 ON CONFLICT (player_id, pool) DO UPDATE SET pity = $3, free_day = $4, tickets = $5`,
		[playerId, pool, row.pity, row.free_day, row.tickets],
	);
}

export async function hasPerk(q: Queryable, playerId: string, perk: string): Promise<boolean> {
	return (await q.query("SELECT 1 FROM perks WHERE player_id = $1 AND perk = $2", [playerId, perk])).rows.length > 0;
}

function put(nested: Nested, a: string, b: string, value: number): void {
	(nested[a] ??= {})[b] = value;
}

export async function loadState(q: Queryable, playerId: string, day: string, now: Date): Promise<PlayerState> {
	const state: PlayerState = {
		wallet: await wallet(q, playerId),
		gacha: { owned: {}, pity: {}, free: {}, tickets: {} },
		enhance: { levels: {}, spent: {}, aura: {} },
		story: { stars: {}, chests: {} },
		shop: { bought: {}, perks: [] },
		attendance: { count: 0, last_day: "" },
		daily: { day, progress: {}, claimed: [], chests: [] },
		events: {},
		stats: { plays: 0, wins: 0, best_sec: 0, total_kills: 0, total_gold: 0 },
		nickname: "",
		loadout: {},
		terms: "",
		day,
		now: now.toISOString(),
		mail_unclaimed: 0,
		endless: { best_sec: 0, best_ring: 0, plays: 0 },
		raid: { first_won: false, daily_day: "", clears: {}, records: {} },
	};
	const inv = await q.query<{ pool: string; item: string; count: number; level: number; spent_dupes: number; aura: number }>(
		"SELECT pool, item, count, level, spent_dupes, aura FROM inventory WHERE player_id = $1 ORDER BY pool, item",
		[playerId],
	);
	for (const r of inv.rows) {
		if (r.count > 0) put(state.gacha.owned, r.pool, r.item, r.count);
		if (r.level > 0) put(state.enhance.levels, r.pool, r.item, r.level);
		if (r.spent_dupes > 0) put(state.enhance.spent, r.pool, r.item, r.spent_dupes);
		if (r.aura > 0) put(state.enhance.aura, r.pool, r.item, r.aura);
	}
	const gacha = await q.query<{ pool: string; pity: number; free_day: string; tickets: number }>(
		"SELECT pool, pity, free_day, tickets FROM gacha_state WHERE player_id = $1",
		[playerId],
	);
	for (const r of gacha.rows) {
		state.gacha.pity[r.pool] = r.pity;
		if (r.free_day !== "") state.gacha.free[r.pool] = r.free_day;
		if (r.tickets > 0) state.gacha.tickets[r.pool] = r.tickets;
	}
	for (const r of (await q.query<{ stage_id: string; stars: number }>("SELECT stage_id, stars FROM story_stars WHERE player_id = $1", [playerId])).rows) {
		state.story.stars[r.stage_id] = r.stars;
	}
	for (const r of (await q.query<{ chapter_id: string; idx: number }>("SELECT chapter_id, idx FROM story_chests WHERE player_id = $1 ORDER BY idx", [playerId])).rows) {
		(state.story.chests[r.chapter_id] ??= []).push(r.idx);
	}
	for (const r of (await q.query<{ item_id: string; n: number }>("SELECT item_id, count(*)::int AS n FROM purchases WHERE player_id = $1 AND refunded_at IS NULL GROUP BY item_id", [playerId])).rows) {
		state.shop.bought[r.item_id] = Number(r.n);
	}
	state.shop.perks = (await q.query<{ perk: string }>("SELECT perk FROM perks WHERE player_id = $1 ORDER BY perk", [playerId])).rows.map((r) => r.perk);
	const stats = (await q.query<PlayerState["stats"]>("SELECT plays, wins, best_sec, total_kills, total_gold FROM stats WHERE player_id = $1", [playerId])).rows[0];
	if (stats) state.stats = { plays: stats.plays, wins: stats.wins, best_sec: Number(stats.best_sec), total_kills: Number(stats.total_kills), total_gold: Number(stats.total_gold) };
	for (const r of (await q.query<{ event: string; amount: number }>("SELECT event, amount FROM daily_progress WHERE player_id = $1 AND day = $2", [playerId, day])).rows) {
		state.daily.progress[r.event] = Number(r.amount);
	}
	state.daily.claimed = (
		await q.query<{ mission_id: string }>("SELECT mission_id FROM daily_claims WHERE player_id = $1 AND day = $2 ORDER BY mission_id", [playerId, day])
	).rows.map((r) => r.mission_id);
	state.daily.chests = (await q.query<{ idx: number }>("SELECT idx FROM daily_chests WHERE player_id = $1 AND day = $2 ORDER BY idx", [playerId, day])).rows.map(
		(r) => r.idx,
	);
	const book = (id: string) => (state.events[id] ??= { progress: {}, claimed: [], login: { count: 0, last_day: "" } });
	for (const r of (await q.query<{ event_id: string; action: string; amount: number }>("SELECT event_id, action, amount FROM event_progress WHERE player_id = $1", [playerId])).rows) {
		book(r.event_id).progress[r.action] = Number(r.amount);
	}
	for (const r of (await q.query<{ event_id: string; mission_id: string }>("SELECT event_id, mission_id FROM event_claims WHERE player_id = $1 ORDER BY mission_id", [playerId]))
		.rows) {
		book(r.event_id).claimed.push(r.mission_id);
	}
	for (const r of (await q.query<{ event_id: string; count: number; last_day: string }>("SELECT event_id, count, last_day FROM event_login WHERE player_id = $1", [playerId]))
		.rows) {
		book(r.event_id).login = { count: r.count, last_day: r.last_day };
	}
	state.mail_unclaimed = Number(
		(await q.query<{ n: number }>("SELECT count(*)::int AS n FROM mails WHERE player_id = $1 AND claimed_at IS NULL AND expires_at > $2", [playerId, now])).rows[0].n,
	);
	const endless = (await q.query<{ best_sec: number; best_ring: number; plays: number }>("SELECT best_sec, best_ring, plays FROM endless_records WHERE player_id = $1", [playerId]))
		.rows[0];
	if (endless) state.endless = { best_sec: Number(endless.best_sec), best_ring: endless.best_ring, plays: endless.plays };
	const raid = [playerId, "bell_warden", "normal"];
	for (const { period } of (await q.query<{ period: string }>(
		"SELECT period FROM raid_grants WHERE player_id = $1 AND raid_id = $2 AND difficulty = $3 AND period IN ('first', $4)", [...raid, day],
	)).rows) {
		if (period === "first") state.raid.first_won = true;
		else state.raid.daily_day = period;
	}
	const cleared = Number((await q.query<{ n: number }>(
		"SELECT count(*)::int AS n FROM raid_grants WHERE player_id = $1 AND raid_id = $2 AND difficulty = $3 AND period LIKE $4", [...raid, day + "#%"],
	)).rows[0].n);
	if (cleared > 0) state.raid.clears[day] = cleared;
	for (const row of (await q.query<{ rules_version: number; best_ms: number | null; best_ratio: number; plays: number; wins: number; kills: number }>(
		"SELECT rules_version, best_ms, best_ratio, plays, wins, kills FROM raid_records WHERE player_id = $1 AND raid_id = $2 AND difficulty = $3", raid,
	)).rows) {
		state.raid.records[String(row.rules_version)] = { best_ms: row.best_ms ?? 0, best_ratio: Number(row.best_ratio), plays: row.plays, wins: row.wins, kills: Number(row.kills) };
	}
	const att = (await q.query<{ count: number; last_day: string }>("SELECT count, last_day FROM attendance WHERE player_id = $1", [playerId])).rows[0];
	if (att) state.attendance = { count: att.count, last_day: att.last_day };
	const player = (await q.query<{ nickname: string; loadout: Record<string, unknown> }>("SELECT nickname, loadout FROM players WHERE id = $1", [playerId])).rows[0];
	if (player) {
		state.nickname = player.nickname;
		state.loadout = player.loadout ?? {};
	}
	state.terms = (await q.query<{ v: string | null }>("SELECT max(terms_version)::text AS v FROM consents WHERE player_id = $1", [playerId])).rows[0].v ?? "";
	return state;
}

/** 일일 미션 진행을 센다 (행동이 받아들여진 같은 트랜잭션에서) */
export async function bumpDaily(q: Queryable, playerId: string, day: string, event: string, amount: number): Promise<void> {
	if (amount <= 0) return;
	await q.query(
		`INSERT INTO daily_progress (player_id, day, event, amount) VALUES ($1, $2, $3, $4)
		 ON CONFLICT (player_id, day, event) DO UPDATE SET amount = daily_progress.amount + $4`,
		[playerId, day, event, amount],
	);
}

/** 보상 한 묶음 지급: coins · gems · tickets(pool:장수) · items(pool:id) → 지급한 것 (출석 · 미션 · 이벤트 · 우편이 같이 쓴다) */
export async function grantReward(q: Queryable, data: GameData, playerId: string, reward: Row, reason: string, ref: string): Promise<Row> {
	const coins = Number(reward.coins ?? 0);
	const gems = Number(reward.gems ?? 0);
	const claws = Number(reward.claws ?? 0);
	const scales = Number(reward.scales ?? 0);
	const tickets = shopTickets(reward);
	await addCurrency(q, playerId, coins, gems, reason, ref, { claws, scales });
	for (const [pool, n] of Object.entries(tickets)) {
		const g = await gachaRow(q, playerId, pool);
		await saveGachaRow(q, playerId, pool, { ...g, tickets: g.tickets + n });
	}
	const items: string[] = [];
	for (const [pool, item] of shopItems(reward)) {
		if (!itemExists(data, pool, item)) continue;
		await gain(q, playerId, pool, item);
		items.push(`${pool}:${item}`);
	}
	return { coins, gems, claws, scales, tickets, items };
}

