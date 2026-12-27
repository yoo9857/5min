// 랭킹 (docs/RANKING.md): 보스 타임어택 · 무한 모드 · 이야기 별, 이번 주 / 역대.
//   점수는 서버가 검증한 결과에서만 쓴다 (전투 보고와 같은 트랜잭션). 게임이 보낸 순위 · 점수를 그대로 쓰는 길은 없다.
//   표 하나(rankings)에 판 이름으로 나눈다. 점수는 늘 "클수록 앞" — 보스는 -경과 ms. 같으면 tiebreak 가 클수록, 그래도 같으면 먼저 세운 쪽.
//   판 이름: stars · endless_best(역대) · endless:2026-W52 · boss:<보스>:<난이도>:<규칙 버전> · boss:<보스>:<난이도>:<규칙 버전>:2026-W52
//   한 주 = 서버 날짜(backend.day_offset_hours)의 월요일 0시부터. 판이 '시작된' 주에 들어간다.
//
//   GET  /v1/ranking?board=boss|endless|stars&period=week|all&limit=   → { board, period, ends_in, total, top, me, around, last_week }
//        last_week (이번 주 판만) = 지난주 정산에서 내 자리 { rank, total, tier, mailed } | null — 정산 · 보상은 ranking_rewards.ts
//   POST /v1/ranking/report { board, period, ref }                      그 이름을 신고하고 내 화면에서 가린다 (지침 1.2). ref = 순위 줄에 담긴 표 (계정 번호는 내보내지 않는다)
//   GET  /v1/admin/ranking/names                                        (x-admin-key) 신고된 이름 · POST /v1/admin/ranking/name { player_id, keep } 괜찮음(신고를 거둠) / 이름을 비움
//   GET  /v1/admin/ranking?board=&period=                               (x-admin-key) 위 100명 + 숨긴 사람 + 이상 기록 표시
//   POST /v1/admin/ranking/hide { player_id, hidden }                   (x-admin-key) 순위에서 빼기 · 되돌리기 (기록은 남는다)
import { createHash } from "node:crypto";
import type { FastifyInstance, FastifyRequest } from "fastify";
import type { Db, Queryable } from "./db.ts";
import { ApiError } from "./errors.ts";
import { bal, type GameData, type Row } from "./gamedata.ts";
import { body } from "./util.ts";

export interface RankingContext {
	db: Db;
	data: GameData;
	now: () => Date;
	adminKey: string;
	sameSecret(given: unknown, secret: string): boolean;
	auth(req: FastifyRequest): Promise<{ playerId: string }>;
}

/** 보스 판을 나누는 난이도 (raid.ts 의 입장 검사와 같은 목록) */
export const RAID_DIFFICULTIES = ["normal"];
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const AROUND = 2;

type Kind = "boss" | "endless" | "stars";
type Period = "week" | "all";

/** 서버 날짜의 ISO 주 (월요일 시작): "2026-W52" */
export function weekKey(data: GameData, at: Date): string {
	return weekOfDay(localMidnight(data, at).toISOString().slice(0, 10));
}

/** 날짜(YYYY-MM-DD)의 ISO 주 */
export function weekOfDay(day: string): string {
	const local = new Date(`${day}T00:00:00Z`);
	const weekday = (local.getUTCDay() + 6) % 7;
	const thursday = new Date(local.getTime() + (3 - weekday) * 86400_000);
	const yearStart = Date.UTC(thursday.getUTCFullYear(), 0, 1);
	const week = Math.floor((thursday.getTime() - yearStart) / 86400_000 / 7) + 1;
	return `${thursday.getUTCFullYear()}-W${String(week).padStart(2, "0")}`;
}

/** 이번 주가 끝나는 때 (다음 월요일 0시, 서버 날짜) */
export function weekEnd(data: GameData, at: Date): Date {
	const local = localMidnight(data, at);
	const weekday = (local.getUTCDay() + 6) % 7;
	return new Date(local.getTime() + (7 - weekday) * 86400_000 - offsetMs(data));
}

function offsetMs(data: GameData): number {
	return Number(bal(data, "backend.day_offset_hours", 9)) * 3600_000;
}

/** 서버 날짜의 그날 0시를 UTC 날짜처럼 담은 값 (요일 · 날짜 셈용) */
function localMidnight(data: GameData, at: Date): Date {
	const shifted = new Date(at.getTime() + offsetMs(data));
	return new Date(Date.UTC(shifted.getUTCFullYear(), shifted.getUTCMonth(), shifted.getUTCDate()));
}

export function bossBoard(raid: string, difficulty: string, version: number, week = ""): string {
	return `boss:${raid}:${difficulty}:${version}` + (week === "" ? "" : `:${week}`);
}

export function endlessBoard(week = ""): string {
	return week === "" ? "endless_best" : `endless:${week}`;
}

/** 더 좋은 기록일 때만 바꾼다 (점수 → tiebreak 순) */
export async function submitScore(q: Queryable, board: string, playerId: string, score: number, tiebreak: number, classId: string, at: Date): Promise<void> {
	await q.query(
		`INSERT INTO rankings (board, player_id, score, tiebreak, class_id, updated_at) VALUES ($1, $2, $3, $4, $5, $6)
		 ON CONFLICT (board, player_id) DO UPDATE SET score = $3, tiebreak = $4, class_id = $5, updated_at = $6
		 WHERE rankings.score < $3 OR (rankings.score = $3 AND rankings.tiebreak < $4)`,
		[board, playerId, score, tiebreak, classId, at],
	);
}

/** 무한 모드 한 판 (검증을 지난 보고): 이번 주 판(시작한 주) + 역대 판. 점수 = 버틴 초, 같으면 처치 */
export async function recordEndless(q: Queryable, data: GameData, playerId: string, battle: { started_at: Date; class_id: string }, survived: number, kills: number, at: Date): Promise<void> {
	if (survived <= 0) return;
	const week = weekKey(data, new Date(battle.started_at));
	for (const board of [endlessBoard(week), endlessBoard()]) await submitScore(q, board, playerId, survived, kills, battle.class_id, at);
}

/** 보스 승리 (raid.ts 가 검증한 판): 규칙 버전별 역대 판 + 입장한 날(start_day)의 주 판. 점수 = -경과 ms, 같으면 수호석 잔량 */
export async function recordRaid(q: Queryable, playerId: string,
	rules: { raid_id: string; difficulty: string; rules_version: number; start_day: string; class_id?: string }, ms: number, ratio: number, at: Date): Promise<void> {
	for (const w of ["", weekOfDay(rules.start_day)]) {
		await submitScore(q, bossBoard(rules.raid_id, rules.difficulty, rules.rules_version, w), playerId, -ms, ratio, String(rules.class_id ?? ""), at);
	}
}

// ── 닉네임 금칙어 (balance.json nickname) ─────────────────────────────────────────
// 게임(game/net/nickname_rules.gd)도 같은 정리 규칙으로 미리 막는다. 정하는 것은 서버다.
const STRIP = new Set([..." \t\n\r!\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~·・\u3000\u200b\u200c\u200d\u2060\ufeff0123456789"]);

/** 금칙어와 견줄 모양: 전각 영문 → 반각, 소문자, 빈칸 · 기호 · 숫자 · 보이지 않는 글자 빼기 */
export function nicknameKey(name: string): string {
	let out = "";
	for (const ch of name) {
		const code = ch.codePointAt(0) ?? 0;
		const half = code >= 0xff01 && code <= 0xff5e ? String.fromCodePoint(code - 0xfee0) : ch;
		const low = half.toLowerCase();
		if (!STRIP.has(low)) out += low;
	}
	return out;
}

export function nicknameBanned(data: GameData, name: string): boolean {
	const key = nicknameKey(name);
	if (key === "") return false;
	if (bal<string[]>(data, "nickname.reserved", []).some((word) => nicknameKey(word) === key)) return true;
	return bal<string[]>(data, "nickname.banned", []).some((word) => {
		const w = nicknameKey(word);
		return w !== "" && key.includes(w);
	});
}

// ── 판 고르기 · 읽기 ─────────────────────────────────────────────────────────────

interface Pick {
	kind: Kind;
	period: Period;
	board: string;
	endsAt: Date | null;
}

function pick(data: GameData, query: Row, at: Date): Pick {
	const raw = String(query.board ?? "");
	// 옛 게임: endless_best = 무한 모드 역대
	const kind = (raw === "endless_best" ? "endless" : raw) as Kind;
	if (!["boss", "endless", "stars"].includes(kind)) throw new ApiError(400, "bad_request", "board");
	let period: Period = "all";
	if (query.period !== undefined && query.period !== "all") {
		if (query.period !== "week") throw new ApiError(400, "bad_request", "period");
		// 별 · 옛 endless_best 는 역대만 있다
		if (kind !== "stars" && raw !== "endless_best") period = "week";
	}
	const week = period === "week" ? weekKey(data, at) : "";
	let board = "stars";
	if (kind === "endless") board = endlessBoard(week);
	if (kind === "boss") {
		const raid = query.raid === undefined ? String(bal(data, "boss.id", "bell_warden")) : String(query.raid);
		const difficulty = query.difficulty === undefined ? RAID_DIFFICULTIES[0] : String(query.difficulty);
		if (raid !== String(bal(data, "boss.id", "bell_warden")) || !RAID_DIFFICULTIES.includes(difficulty)) throw new ApiError(400, "bad_request", "raid");
		board = bossBoard(raid, difficulty, Number(bal(data, "boss.rules_version", 1)), week);
	}
	return { kind, period, board, endsAt: period === "week" ? weekEnd(data, at) : null };
}

interface Line {
	player_id: string;
	nickname: string;
	loadout_class: string | null;
	score: number;
	tiebreak: number;
	class_id: string;
	updated_at: Date;
	reports: number;
}

/** 판의 순서 (랭킹 창 · 주간 보상 정산 ranking_rewards.ts 가 같이 쓴다) */
export const ORDER = "r.score DESC, r.tiebreak DESC, r.updated_at ASC, r.player_id ASC";
const COLUMNS = "r.player_id, p.nickname, p.loadout->>'selected_class' AS loadout_class, r.score, r.tiebreak, r.class_id, r.updated_at, (SELECT count(*)::int FROM name_reports n WHERE n.target_id = r.player_id AND n.nickname = p.nickname AND NOT n.cleared) AS reports";

/** 게임에 보낼 한 줄: 보스는 ms 로 되돌린다. 금칙어에 걸린 옛 닉네임은 비운다 (게임이 기본 이름을 쓴다). 용사를 모르면 그 사람이 고른 용사 */
function line(data: GameData, kind: Kind, r: Line, rank: number, me: string, blocked = NOBODY): Row {
	const mine = r.player_id === me;
	const held = Number(r.reports) >= Number(bal(data, "ranking.report_hide", 3));
	const nickname = nicknameBanned(data, r.nickname) || held || blocked.has(r.player_id) ? "" : r.nickname;
	const hero = r.class_id !== "" ? r.class_id : String(r.loadout_class ?? "");
	return {
		rank,
		nickname,
		score: kind === "boss" ? -Number(r.score) : Number(r.score),
		tiebreak: Number(r.tiebreak),
		class_id: Object.hasOwn(data.classes, hero) ? hero : "",
		me: mine,
		ref: mine || nickname === "" ? "" : rankRef(r.player_id),
	};
}

const NOBODY: ReadonlySet<string> = new Set();

/** 신고할 때 그 줄을 가리키는 표. 계정 번호(무작위 122비트)를 되짚을 수 없다 */
export function rankRef(playerId: string): string {
	return createHash("sha256").update(`rank-ref:${playerId}`).digest("hex").slice(0, 24);
}

export function registerRanking(app: FastifyInstance, ctx: RankingContext): void {
	const { db, data, now } = ctx;
	const guard = (req: FastifyRequest) => {
		if (ctx.adminKey === "" || !ctx.sameSecret(req.headers["x-admin-key"], ctx.adminKey)) throw new ApiError(401, "unauthorized");
	};

	// 위에서 limit 명 + 내 순위 · 전체 인원 · 내가 limit 밖이면 내 앞뒤 2명씩. 숨긴 사람은 세지 않는다
	app.get("/v1/ranking", async (req) => {
		const who = await ctx.auth(req);
		const query = (req.query ?? {}) as Row;
		const at = now();
		const p = pick(data, query, at);
		const limit = Math.min(100, Math.max(1, Math.floor(Number(query.limit ?? 50)) || 50));
		const visible = "r.board = $1 AND NOT p.rank_hidden";
		const top = await db.query<Line>(`SELECT ${COLUMNS} FROM rankings r JOIN players p ON p.id = r.player_id WHERE ${visible} ORDER BY ${ORDER} LIMIT $2`, [p.board, limit]);
		const blocked = new Set((await db.query<{ target_id: string }>("SELECT target_id FROM name_reports WHERE reporter_id = $1", [who.playerId])).rows.map((r) => r.target_id));
		const total = Number((await db.query<{ n: number }>(`SELECT count(*)::int AS n FROM rankings r JOIN players p ON p.id = r.player_id WHERE ${visible}`, [p.board])).rows[0].n);
		const mine = (await db.query<Line & { rank_hidden: boolean }>(
			`SELECT ${COLUMNS}, p.rank_hidden FROM rankings r JOIN players p ON p.id = r.player_id WHERE r.board = $1 AND r.player_id = $2`, [p.board, who.playerId],
		)).rows[0];
		let me: Row | null = null;
		let around: Row[] = [];
		if (mine !== undefined && mine.rank_hidden) {
			me = { ...line(data, p.kind, mine, 0, who.playerId, blocked), hidden: true };
		} else if (mine !== undefined) {
			const ahead = await db.query<{ n: number }>(
				`SELECT count(*)::int AS n FROM rankings r JOIN players p ON p.id = r.player_id WHERE ${visible}
				 AND (r.score > $2 OR (r.score = $2 AND (r.tiebreak > $3 OR (r.tiebreak = $3 AND (r.updated_at < $4 OR (r.updated_at = $4 AND r.player_id < $5))))))`,
				[p.board, mine.score, mine.tiebreak, mine.updated_at, mine.player_id],
			);
			const rank = Number(ahead.rows[0].n) + 1;
			me = line(data, p.kind, mine, rank, who.playerId, blocked);
			if (rank > limit) {
				const from = Math.max(limit + 1, rank - AROUND);
				const near = await db.query<Line>(
					`SELECT ${COLUMNS} FROM rankings r JOIN players p ON p.id = r.player_id WHERE ${visible} ORDER BY ${ORDER} OFFSET $2 LIMIT $3`,
					[p.board, from - 1, rank + AROUND - from + 1],
				);
				around = near.rows.map((r, i) => line(data, p.kind, r, from + i, who.playerId, blocked));
			}
		}
		let lastWeek: Row | null = null;
		if (p.period === "week") {
			const previous = pick(data, query, new Date(at.getTime() - 7 * 86400_000)).board;
			const got = (await db.query<{ rank: number; total: number; tier: string; mail_id: number | null }>(
				"SELECT rank, total, tier, mail_id FROM ranking_rewards WHERE board = $1 AND player_id = $2", [previous, who.playerId],
			)).rows[0];
			if (got !== undefined) lastWeek = { rank: Number(got.rank), total: Number(got.total), tier: got.tier, mailed: got.mail_id !== null };
		}
		return {
			board: p.board,
			kind: p.kind,
			period: p.period,
			ends_in: p.endsAt === null ? 0 : Math.max(0, Math.round((p.endsAt.getTime() - at.getTime()) / 1000)),
			total,
			top: top.rows.map((r, i) => line(data, p.kind, r, i + 1, who.playerId, blocked)),
			me,
			around,
			last_week: lastWeek,
		};
	});

	// 운영자: 위 100명 (숨긴 사람 포함). suspicious = 이번 주 판에서 지난주 1위보다 크게 앞선 기록 (ranking.flag_endless_ratio 배 넘게 버팀 · 보스는 flag_boss_ratio 배보다 빠름)
	app.post("/v1/ranking/report", async (req) => {
		const who = await ctx.auth(req);
		const b = body(req);
		const ref = typeof b.ref === "string" && /^[0-9a-f]{24}$/.test(b.ref) ? b.ref : "";
		if (ref === "") throw new ApiError(400, "bad_request", "ref");
		const at = now();
		const p = pick(data, b, at);
		const today = (await db.query<{ n: number }>("SELECT count(*)::int AS n FROM name_reports WHERE reporter_id = $1 AND created_at > $2", [who.playerId, new Date(at.getTime() - 86400_000)])).rows[0].n;
		if (Number(today) >= Number(bal(data, "ranking.report_daily", 20))) throw new ApiError(429, "too_many_tries");
		const target = (await db.query<{ player_id: string; nickname: string }>(
			// rankRef 와 같은 셈을 DB 에서 (판의 사람을 모두 가져오지 않게)
			"SELECT r.player_id, p.nickname FROM rankings r JOIN players p ON p.id = r.player_id WHERE r.board = $1 AND left(encode(sha256(convert_to('rank-ref:' || r.player_id::text, 'UTF8')), 'hex'), 24) = $2", [p.board, ref])).rows[0];
		if (target === undefined || target.player_id === who.playerId) throw new ApiError(404, "not_found");
		await db.query(
			`INSERT INTO name_reports (target_id, reporter_id, nickname, created_at) VALUES ($1, $2, $3, $4)
			 ON CONFLICT (target_id, reporter_id) DO UPDATE SET nickname = $3, created_at = $4, cleared = false WHERE name_reports.nickname <> $3`,
			[target.player_id, who.playerId, target.nickname, at],
		);
		return { reported: true };
	});

	app.get("/v1/admin/ranking/names", async (req) => {
		guard(req);
		const rows = await db.query(
			`SELECT n.target_id AS player_id, p.nickname, count(*)::int AS reports, max(n.created_at) AS last FROM name_reports n JOIN players p ON p.id = n.target_id
			 WHERE n.nickname = p.nickname AND NOT n.cleared GROUP BY n.target_id, p.nickname ORDER BY reports DESC, last DESC LIMIT 100`,
		);
		return { hide_at: Number(bal(data, "ranking.report_hide", 3)), rows: rows.rows };
	});

	app.post("/v1/admin/ranking/name", async (req) => {
		guard(req);
		const b = body(req);
		const playerId = typeof b.player_id === "string" && UUID.test(b.player_id) ? b.player_id : "";
		if (playerId === "" || typeof b.keep !== "boolean") throw new ApiError(400, "bad_request");
		const done = b.keep
			? await db.query("UPDATE name_reports SET cleared = true WHERE target_id = $1 RETURNING target_id", [playerId])
			: await db.query("UPDATE players SET nickname = '' WHERE id = $1 RETURNING id", [playerId]);
		if (done.rows.length === 0) throw new ApiError(404, "not_found");
		return { player_id: playerId, keep: b.keep };
	});

	app.get("/v1/admin/ranking", async (req) => {
		guard(req);
		const query = (req.query ?? {}) as Row;
		const at = now();
		const p = pick(data, query, at);
		const rows = (await db.query<Line & { rank_hidden: boolean }>(
			`SELECT ${COLUMNS}, p.rank_hidden FROM rankings r JOIN players p ON p.id = r.player_id WHERE r.board = $1 ORDER BY ${ORDER} LIMIT 100`, [p.board],
		)).rows;
		let previous: number | null = null;
		if (p.period === "week") {
			const last = pick(data, query, new Date(at.getTime() - 7 * 86400_000)).board;
			const best = (await db.query<{ score: number }>(
				"SELECT r.score FROM rankings r JOIN players p ON p.id = r.player_id WHERE r.board = $1 AND NOT p.rank_hidden ORDER BY r.score DESC LIMIT 1", [last],
			)).rows[0];
			if (best !== undefined) previous = p.kind === "boss" ? -Number(best.score) : Number(best.score);
		}
		const endlessRatio = Number(bal(data, "ranking.flag_endless_ratio", 2));
		const bossRatio = Number(bal(data, "ranking.flag_boss_ratio", 0.8));
		return {
			board: p.board,
			previous_best: previous,
			rows: rows.map((r, i) => {
				const out = line(data, p.kind, r, i + 1, "");
				const score = Number(out.score);
				const suspicious = previous !== null && previous > 0 && (p.kind === "boss" ? score < previous * bossRatio : p.kind === "endless" && score > previous * endlessRatio);
				return { ...out, player_id: r.player_id, nickname: r.nickname, hidden: r.rank_hidden, suspicious, updated_at: new Date(r.updated_at).toISOString() };
			}),
		};
	});

	app.post("/v1/admin/ranking/hide", async (req) => {
		guard(req);
		const b = body(req);
		const playerId = typeof b.player_id === "string" && UUID.test(b.player_id) ? b.player_id : "";
		if (playerId === "" || typeof b.hidden !== "boolean") throw new ApiError(400, "bad_request");
		const done = await db.query("UPDATE players SET rank_hidden = $2 WHERE id = $1 RETURNING id", [playerId, b.hidden]);
		if (done.rows.length === 0) throw new ApiError(404, "not_found");
		return { player_id: playerId, hidden: b.hidden };
	});
}
