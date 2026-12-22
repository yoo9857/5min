// 주간 랭킹 보상 (docs/RANKING.md 6장): 지난주 판(무한 모드 · 보스 타임어택)을 월요일 0시(서버 날짜) 뒤 한 번 정산해 우편으로 보낸다.
//   언제: 월요일 0시 뒤 첫 요청 (onRequest — 서버마다 주에 한 번 DB 를 본다) · 운영자 POST /v1/admin/ranking/settle.
//   한 번만: 판마다 ranking_settlements 줄을 먼저 넣고 (ON CONFLICT DO NOTHING) 같은 트랜잭션에서 ranking_rewards(판 × 플레이어) · 우편을 쓴다.
//   순위 = 랭킹 창에 보이는 순서 그대로 (점수 → 동점 값 → 먼저 세운 쪽). 숨긴 계정(players.rank_hidden) · 기준 미달(무한 모드 고리 endless_min_ring 미만)은 빼고 센다.
//   구간 (balance.json ranking.rewards.tiers, 좋은 것부터): rank = 그 순위까지 · percent = 대상 인원 × % 를 올림한 순위까지. 한 사람은 처음 맞는 구간 하나.
//   정산한 판은 닫힌다: 일요일에 시작해 월요일 정산 뒤에 끝난 판은 지난주 판에 쓰이지만 보상은 바뀌지 않는다.
//
//   POST /v1/admin/ranking/settle   (x-admin-key) 밀린 정산을 지금 → { settled: [방금 한 것], recent: [살펴본 주의 정산 기록] }
import type { FastifyInstance, FastifyRequest } from "fastify";
import type { Db, Queryable } from "./db.ts";
import { ApiError } from "./errors.ts";
import { bal, type GameData, type Row } from "./gamedata.ts";
import { bossBoard, endlessBoard, ORDER, RAID_DIFFICULTIES, weekKey } from "./ranking.ts";

export interface RankingRewardsContext {
	db: Db;
	data: GameData;
	now: () => Date;
	adminKey: string;
	sameSecret(given: unknown, secret: string): boolean;
}

/** 보상 구간 하나 (balance.json ranking.rewards.tiers) */
export interface Tier {
	id: string;
	rank?: number;
	percent?: number;
	coins?: number;
	gems?: number;
	tickets?: string;
	items?: string;
}

export interface Settled {
	board: string;
	kind: string;
	week: string;
	total: number;
	rewarded: number;
}

const WEEK_MS = 7 * 86400_000;
const DAY_MS = 86400_000;
/** 정산이 실패하면 (DB 오류) 이만큼 뒤의 요청이 다시 해 본다 */
const RETRY_MS = 60_000;
const KINDS = ["endless", "boss"];

export function tiers(data: GameData): Tier[] {
	return bal<Tier[]>(data, "ranking.rewards.tiers", []);
}

/** 구간마다 '여기까지' 순위 (대상 인원 total 기준). 0.0000001 은 30 × 7 / 100 = 2.1000000000000001 같은 부동소수 꼬리를 떼려고 */
export function tierCuts(list: Tier[], total: number): number[] {
	return list.map((t) => (t.rank !== undefined ? Number(t.rank) : Math.max(0, Math.ceil((total * Number(t.percent ?? 0)) / 100 - 1e-7))));
}

/** 순위 → 받는 구간 (좋은 것부터 처음 맞는 것), 없으면 null */
export function rewardTier(list: Tier[], rank: number, total: number): Tier | null {
	const i = tierCuts(list, total).findIndex((cut) => rank <= cut);
	return i < 0 ? null : list[i];
}

function hasReward(t: Tier): boolean {
	return Number(t.coins ?? 0) > 0 || Number(t.gems ?? 0) > 0 || String(t.tickets ?? "") !== "" || String(t.items ?? "") !== "";
}

/** 우편 내용 글: 1위 · n위 · 상위 n% · 참가 (인자 = 순위 [, %]) */
function bodyKey(t: Tier): [string, number] {
	if (t.rank !== undefined) return [Number(t.rank) <= 1 ? "mail.ranking.first" : "mail.ranking.top", 0];
	const percent = Number(t.percent ?? 100);
	return percent >= 100 ? ["mail.ranking.join", 0] : ["mail.ranking.percent", percent];
}

/** 보상 대상이 되는 가장 낮은 점수 (무한 모드 = 고리 endless_min_ring 에 닿은 초), 없으면 null */
export function minScore(data: GameData, kind: string): number | null {
	if (kind !== "endless") return null;
	const ring = Number(bal(data, "ranking.rewards.endless_min_ring", 1));
	return Math.max(0, ring - 1) * Math.max(1, Number(bal(data, "endless.ring_sec", 60)));
}

/** 판 이름 → 종류 · 주 (주간 판이 아니면 null) */
export function weeklyBoard(board: string): { kind: string; week: string } | null {
	const kind = board.slice(0, board.indexOf(":"));
	const week = board.slice(board.lastIndexOf(":") + 1);
	return KINDS.includes(kind) && /^\d{4}-W\d{2}$/.test(week) ? { kind, week } : null;
}

/** 아직 정산하지 않은 지난 주들의 판 (ranking.rewards.catch_up_weeks 주 전까지). 기록이 없는 지금 판도 넣어 닫는다 */
async function pendingBoards(q: Queryable, data: GameData, at: Date): Promise<string[]> {
	const kinds = bal<string[]>(data, "ranking.rewards.boards", []).filter((k) => KINDS.includes(k));
	const back = Math.max(1, Number(bal(data, "ranking.rewards.catch_up_weeks", 2)));
	const weeks: string[] = [];
	for (let i = 1; i <= back; i += 1) weeks.push(weekKey(data, new Date(at.getTime() - i * WEEK_MS)));
	const patterns: string[] = [];
	const expected: string[] = [];
	for (const week of weeks) {
		if (kinds.includes("endless")) {
			patterns.push(endlessBoard(week));
			expected.push(endlessBoard(week));
		}
		if (kinds.includes("boss")) {
			patterns.push(`boss:%:${week}`);
			const raid = String(bal(data, "boss.id", "bell_warden"));
			for (const d of RAID_DIFFICULTIES) expected.push(bossBoard(raid, d, Number(bal(data, "boss.rules_version", 1)), week));
		}
	}
	if (patterns.length === 0) return [];
	const found = (await q.query<{ board: string }>("SELECT DISTINCT board FROM rankings WHERE board LIKE ANY($1::text[])", [patterns])).rows.map((r) => r.board);
	const boards = [...new Set([...expected, ...found])].filter((b) => weeklyBoard(b) !== null);
	const done = new Set((await q.query<{ board: string }>("SELECT board FROM ranking_settlements WHERE board = ANY($1::text[])", [boards])).rows.map((r) => r.board));
	return boards.filter((b) => !done.has(b)).sort((a, b) => (weeklyBoard(a)?.week ?? "").localeCompare(weeklyBoard(b)?.week ?? "") || a.localeCompare(b));
}

/** 판 하나 정산 (트랜잭션 하나). 이미 정산한 판이면 null */
export async function settleBoard(db: Db, data: GameData, board: string, at: Date): Promise<Settled | null> {
	const info = weeklyBoard(board);
	if (info === null) throw new Error(`주간 판이 아님: ${board}`);
	const { kind, week } = info;
	return db.tx(async (q) => {
		const claim = await q.query(
			"INSERT INTO ranking_settlements (board, kind, week, total, rewarded, settled_at) VALUES ($1, $2, $3, 0, 0, $4) ON CONFLICT DO NOTHING RETURNING board",
			[board, kind, week, at],
		);
		if (claim.rows.length === 0) return null;
		const min = minScore(data, kind);
		const where = "r.board = $1 AND NOT p.rank_hidden AND ($2::double precision IS NULL OR r.score >= $2::double precision)";
		const total = Number((await q.query<{ n: number }>(
			`SELECT count(*)::int AS n FROM rankings r JOIN players p ON p.id = r.player_id WHERE ${where}`, [board, min],
		)).rows[0].n);
		const list = tiers(data);
		await q.query(
			`INSERT INTO ranking_rewards (board, player_id, kind, week, rank, total, tier, created_at)
			 SELECT $1, x.player_id, $3, $4, x.rank, $5,
			        COALESCE((SELECT t.id FROM unnest($6::int[], $7::text[]) WITH ORDINALITY AS t(cut, id, n) WHERE x.rank <= t.cut ORDER BY t.n LIMIT 1), ''), $8
			 FROM (SELECT r.player_id, (row_number() OVER (ORDER BY ${ORDER}))::int AS rank
			       FROM rankings r JOIN players p ON p.id = r.player_id WHERE ${where}) x
			 ON CONFLICT DO NOTHING`,
			[board, min, kind, week, total, tierCuts(list, total), list.map((t) => t.id), at],
		);
		const expires = new Date(at.getTime() + Number(bal(data, "mail.expire_days", 30)) * DAY_MS);
		let rewarded = 0;
		for (const t of list) {
			if (!hasReward(t)) continue;
			const [key, percent] = bodyKey(t);
			const sent = await q.query(
				`WITH sent AS (
				   INSERT INTO mails (player_id, kind, title, body, coins, gems, tickets, items, created_at, expires_at)
				   SELECT w.player_id, 'ranking', $2::jsonb,
				          jsonb_build_object('key', $3::text, 'args', CASE WHEN $4::int > 0 THEN jsonb_build_array(w.rank, $4::int) ELSE jsonb_build_array(w.rank) END),
				          $5, $6, $7, $8, $9, $10
				   FROM ranking_rewards w WHERE w.board = $1 AND w.tier = $11 AND w.mail_id IS NULL
				   RETURNING id, player_id)
				 UPDATE ranking_rewards w SET mail_id = sent.id FROM sent WHERE w.board = $1 AND w.player_id = sent.player_id RETURNING w.player_id`,
				[board, JSON.stringify({ key: `mail.ranking.title.${kind}` }), key, percent,
					Math.max(0, Number(t.coins ?? 0)), Math.max(0, Number(t.gems ?? 0)), String(t.tickets ?? ""), String(t.items ?? ""), at, expires, t.id],
			);
			rewarded += sent.rows.length;
		}
		await q.query("UPDATE ranking_settlements SET total = $2, rewarded = $3 WHERE board = $1", [board, total, rewarded]);
		return { board, kind, week, total, rewarded };
	});
}

/** 밀린 정산을 모두 (오래된 주부터) → 방금 정산한 판들 */
export async function settlePending(db: Db, data: GameData, at: Date): Promise<Settled[]> {
	const out: Settled[] = [];
	for (const board of await pendingBoards(db, data, at)) {
		const done = await settleBoard(db, data, board, at);
		if (done !== null) out.push(done);
	}
	return out;
}

export function registerRankingRewards(app: FastifyInstance, ctx: RankingRewardsContext): void {
	const { db, data, now } = ctx;
	// 이 서버가 정산을 확인한 주: 같은 주에는 다시 DB 를 보지 않는다. 다른 요청이 정산 중이면 기다리지 않고 지나간다
	let checkedWeek = "";
	let busy = false;
	let retryAt = 0;
	app.addHook("onRequest", async () => {
		const at = now();
		const week = weekKey(data, at);
		if (week === checkedWeek || busy || at.getTime() < retryAt) return;
		busy = true;
		try {
			const done = await settlePending(db, data, at);
			checkedWeek = week;
			if (done.length > 0) app.log.info({ settled: done }, "주간 랭킹 정산");
		} catch (err) {
			app.log.error(err);
			retryAt = at.getTime() + RETRY_MS;
		} finally {
			busy = false;
		}
	});

	app.post("/v1/admin/ranking/settle", async (req: FastifyRequest) => {
		if (ctx.adminKey === "" || !ctx.sameSecret(req.headers["x-admin-key"], ctx.adminKey)) throw new ApiError(401, "unauthorized");
		const at = now();
		const settled = await settlePending(db, data, at);
		const back = Math.max(1, Number(bal(data, "ranking.rewards.catch_up_weeks", 2)));
		const weeks: string[] = [];
		for (let i = 1; i <= back; i += 1) weeks.push(weekKey(data, new Date(at.getTime() - i * WEEK_MS)));
		const recent = (await db.query<Row>(
			"SELECT board, kind, week, total, rewarded, settled_at FROM ranking_settlements WHERE week = ANY($1::text[]) ORDER BY week DESC, board", [weeks],
		)).rows.map((r) => ({ ...r, total: Number(r.total), rewarded: Number(r.rewarded), settled_at: new Date(r.settled_at as string).toISOString() }));
		return { settled, recent };
	});
}
