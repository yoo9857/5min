// 쿠폰 (docs/SERVER.md "쿠폰"): 운영자가 만든 코드 → 계정마다 한 번 등록 → 보상 우편.
//   POST /v1/coupon/redeem            { request_id, code }  → { code, reward, mail_id }  (바꾸는 요청의 틀 mutate: 같은 request_id 는 처음 응답 그대로)
//   POST /v1/admin/coupons            (x-admin-key) 만들기: code 하나 또는 count 개를 무작위로 (prefix-XXXX-XXXX-XXXX)
//   GET  /v1/admin/coupons            (x-admin-key) 목록 + 상태 · 등록 수
//   POST /v1/admin/coupons/update     (x-admin-key) 끄기 · 켜기 · 기간 · 수량 · 메모 (보상은 바꾸지 않는다)
// 코드는 사람이 옮겨 적으므로 너그럽게 받는다: 전각 → 반각, 여러 가지 줄표 → '-', 띄어쓰기 · 보이지 않는 글자 빼기, 대문자. 하이픈은 비교에서 뺀다.
// 게임 쪽 같은 규칙: game/app/coupon_panel.gd normalize() — 둘을 함께 고친다 (테스트가 같은 예를 쓴다).
import type { FastifyInstance, FastifyReply, FastifyRequest } from "fastify";
import type { Db, Queryable } from "./db.ts";
import { ApiError } from "./errors.ts";
import { bal, itemExists, shopItems, shopTickets, type GameData, type Row } from "./gamedata.ts";
import { sendMail } from "./mail.ts";
import * as gacha from "./rules/gacha.ts";
import { body, num, randomCode, text } from "./util.ts";

type Mutate = (req: FastifyRequest, reply: FastifyReply, op: string, run: (q: Queryable, who: { playerId: string }, b: Row) => Promise<Row>) => Promise<FastifyReply>;

export interface CouponContext {
	db: Db;
	data: GameData;
	now: () => Date;
	adminKey: string;
	sameSecret(given: unknown, secret: string): boolean;
	mutate: Mutate;
}

export interface Reward {
	coins: number;
	gems: number;
	tickets: string;
	items: string;
}

/** 줄표처럼 보이는 글자 (NFKC 뒤에도 남는 것): ‐ ‑ ‒ – — ― − ー */
const DASHES = /[\u2010-\u2015\u2212\u30fc]/g;
/** 띄어쓰기 · 보이지 않는 글자 (zero-width · BOM · soft hyphen) */
const INVISIBLE = /[\s\u00ad\u200b-\u200d\u2060\ufeff]/g;
const SHAPE = /^[A-Z0-9-]+$/;
const MAX_LIST = 200;
const MAX_BATCH = 500;
const MAX_NOTE = 200;

/** 사람이 친 코드 → 보여 주는 모양 (모양이 틀려도 정리만 한다 — 검사는 couponKey) */
export function normalizeCoupon(raw: string): string {
	return raw.normalize("NFKC").replace(DASHES, "-").replace(INVISIBLE, "").toUpperCase();
}

/** 비교 열쇠 (하이픈 뺀 모양). 글자가 틀리거나 길이가 맞지 않으면 "" */
export function couponKey(data: GameData, raw: string): string {
	const shown = normalizeCoupon(raw);
	const key = shown.replaceAll("-", "");
	if (!SHAPE.test(shown) || shown.length > maxLength(data) || key.length < minLength(data)) return "";
	return key;
}

const minLength = (data: GameData) => Number(bal(data, "coupon.min_length", 4));
const maxLength = (data: GameData) => Number(bal(data, "coupon.max_length", 24));

/** 틀린 코드를 너무 많이 넣는 계정 (코드 맞히기): 통에 fail_burst 개, fail_refill_sec 마다 하나씩 다시 찬다. 맞는 코드 · 이미 쓴 코드는 세지 않는다 */
function makeFailGate(data: GameData, now: () => Date): { open(key: string): boolean; fail(key: string): void } {
	const burst = Number(bal(data, "coupon.fail_burst", 10));
	const refill = Math.max(1, Number(bal(data, "coupon.fail_refill_sec", 60)));
	const buckets = new Map<string, { tokens: number; at: number }>();
	const fill = (key: string) => {
		const t = now().getTime() / 1000;
		const b = buckets.get(key) ?? { tokens: burst, at: t };
		b.tokens = Math.min(burst, b.tokens + (t - b.at) / refill);
		b.at = t;
		if (buckets.size > 50_000) buckets.clear();
		buckets.set(key, b);
		return b;
	};
	return {
		open: (key) => fill(key).tokens >= 1,
		fail: (key) => { fill(key).tokens -= 1; },
	};
}

export function registerCoupon(app: FastifyInstance, ctx: CouponContext): void {
	const { db, data, now } = ctx;
	const gate = makeFailGate(data, now);
	const guard = (req: FastifyRequest) => {
		if (ctx.adminKey === "" || !ctx.sameSecret(req.headers["x-admin-key"], ctx.adminKey)) throw new ApiError(401, "unauthorized");
	};

	app.post("/v1/coupon/redeem", (req, reply) =>
		ctx.mutate(req, reply, "coupon.redeem", async (q, who, b) => {
			const raw = text(b, "code");
			if (!gate.open(who.playerId)) {
				req.log.info({ coupon: "-", result: "too_many_tries" }, "coupon");
				throw new ApiError(429, "too_many_tries");
			}
			try {
				const out = await redeem(q, who.playerId, raw);
				req.log.info({ coupon: out.code, result: "ok" }, "coupon");
				return out;
			} catch (err) {
				if (err instanceof ApiError) {
					if (err.code === "not_found" || err.code === "format") gate.fail(who.playerId);
					req.log.info({ coupon: normalizeCoupon(raw).slice(0, 32), result: err.code }, "coupon");
				}
				throw err;
			}
		}),
	);

	/** 규칙 순서: 모양 → 없음 → 이 계정이 이미 → 꺼짐 → 아직 → 끝남 → 다 나감. 어느 것이든 걸리면 아무것도 바뀌지 않는다 (mutate 의 트랜잭션) */
	async function redeem(q: Queryable, playerId: string, raw: string): Promise<Row> {
		const key = couponKey(data, raw);
		if (key === "") throw new ApiError(400, "format");
		// FOR UPDATE: 같은 쿠폰의 마지막 몇 장을 여러 사람이 동시에 받아도 max_uses 를 넘지 않게
		const c = (await q.query<Row>("SELECT * FROM coupons WHERE code_key = $1 FOR UPDATE", [key])).rows[0];
		if (c === undefined) throw new ApiError(404, "not_found");
		if ((await q.query("SELECT 1 FROM coupon_redemptions WHERE code_key = $1 AND player_id = $2", [key, playerId])).rows.length > 0) throw new ApiError(409, "already");
		if (c.active !== true) throw new ApiError(409, "closed");
		const t = now().getTime();
		if (t < new Date(c.starts_at as string).getTime()) throw new ApiError(409, "not_started");
		if (t >= new Date(c.ends_at as string).getTime()) throw new ApiError(409, "expired");
		if (c.max_uses !== null && Number(c.uses) >= Number(c.max_uses)) throw new ApiError(409, "sold_out");
		const reward = rewardOf(c);
		const code = String(c.code);
		const mailId = await sendMail(q, data, playerId, { kind: "coupon", title: { key: "mail.coupon.title" }, body: { key: "mail.coupon.body", args: [code] }, ...reward }, now());
		await q.query("INSERT INTO coupon_redemptions (code_key, player_id, mail_id, created_at) VALUES ($1, $2, $3, $4)", [key, playerId, mailId, now()]);
		await q.query("UPDATE coupons SET uses = uses + 1 WHERE code_key = $1", [key]);
		return { code, reward, mail_id: mailId };
	}

	app.post("/v1/admin/coupons", async (req) => {
		guard(req);
		const b = body(req);
		const reward = checkedReward(data, b);
		const startsAt = when(b, "starts_at");
		const endsAt = when(b, "ends_at");
		if (endsAt.getTime() <= startsAt.getTime()) throw new ApiError(400, "bad_request", "ends_at");
		const maxUses = b.max_uses === undefined || b.max_uses === null ? null : Math.floor(num(b, "max_uses", 1, 1e9));
		const note = b.note === undefined ? "" : text(b, "note").trim().slice(0, MAX_NOTE);
		const given = b.code === undefined ? "" : text(b, "code");
		const count = b.count === undefined ? 1 : Math.floor(num(b, "count", 1, MAX_BATCH));
		let codes: string[];
		if (given !== "") {
			if (count !== 1 || couponKey(data, given) === "") throw new ApiError(400, "bad_request", "code");
			codes = [normalizeCoupon(given)];
		} else {
			const prefix = b.prefix === undefined ? "" : normalizeCoupon(text(b, "prefix")).replaceAll("-", "");
			if (!/^[A-Z0-9]{0,8}$/.test(prefix)) throw new ApiError(400, "bad_request", "prefix");
			codes = Array.from({ length: count }, () => [prefix, randomCode(4), randomCode(4), randomCode(4)].filter(Boolean).join("-"));
		}
		const made = await db.tx(async (q) => {
			const out: Row[] = [];
			for (const code of codes) {
				const row = (
					await q.query<Row>(
						`INSERT INTO coupons (code_key, code, coins, gems, tickets, items, starts_at, ends_at, max_uses, note, created_at)
						 VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11) ON CONFLICT (code_key) DO NOTHING RETURNING *`,
						[couponKey(data, code), code, reward.coins, reward.gems, reward.tickets, reward.items, startsAt, endsAt, maxUses, note, now()],
					)
				).rows[0];
				if (row === undefined) throw new ApiError(409, "exists", code);
				out.push(view(row, 0));
			}
			return out;
		});
		req.log.info({ coupons: made.length, first: made[0].code }, "coupon created");
		return { coupons: made };
	});

	app.get("/v1/admin/coupons", async (req) => {
		guard(req);
		const { rows } = await db.query<Row>(
			`SELECT c.*, (SELECT count(*)::int FROM coupon_redemptions r WHERE r.code_key = c.code_key) AS accounts
			 FROM coupons c ORDER BY c.created_at DESC, c.code_key LIMIT $1`,
			[MAX_LIST],
		);
		return { coupons: rows.map((r) => view(r, Number(r.accounts))) };
	});

	app.post("/v1/admin/coupons/update", async (req) => {
		guard(req);
		const b = body(req);
		const key = couponKey(data, text(b, "code"));
		if (key === "") throw new ApiError(400, "bad_request", "code");
		return db.tx(async (q) => {
			const c = (await q.query<Row>("SELECT * FROM coupons WHERE code_key = $1 FOR UPDATE", [key])).rows[0];
			if (c === undefined) throw new ApiError(404, "not_found");
			const active = b.active === undefined ? c.active === true : bool(b, "active");
			const startsAt = b.starts_at === undefined ? new Date(c.starts_at as string) : when(b, "starts_at");
			const endsAt = b.ends_at === undefined ? new Date(c.ends_at as string) : when(b, "ends_at");
			if (endsAt.getTime() <= startsAt.getTime()) throw new ApiError(400, "bad_request", "ends_at");
			const maxUses = b.max_uses === undefined ? c.max_uses : b.max_uses === null ? null : Math.floor(num(b, "max_uses", 1, 1e9));
			const note = b.note === undefined ? String(c.note) : text(b, "note").trim().slice(0, MAX_NOTE);
			const row = (
				await q.query<Row>(
					"UPDATE coupons SET active = $2, starts_at = $3, ends_at = $4, max_uses = $5, note = $6 WHERE code_key = $1 RETURNING *",
					[key, active, startsAt, endsAt, maxUses, note],
				)
			).rows[0];
			const accounts = Number((await q.query<{ n: number }>("SELECT count(*)::int AS n FROM coupon_redemptions WHERE code_key = $1", [key])).rows[0].n);
			req.log.info({ coupon: row.code, active, ends_at: endsAt.toISOString() }, "coupon updated");
			return { coupon: view(row, accounts) };
		});
	});

	/** 운영자 화면 한 줄: status = scheduled(아직) · live(받는 중) · ended(기간 끝) · sold_out(다 나감) · off(끔) */
	function view(r: Row, accounts: number): Row {
		const t = now().getTime();
		const starts = new Date(r.starts_at as string);
		const ends = new Date(r.ends_at as string);
		const maxUses = r.max_uses === null ? null : Number(r.max_uses);
		const uses = Number(r.uses);
		const status = r.active !== true ? "off" : t < starts.getTime() ? "scheduled" : t >= ends.getTime() ? "ended" : maxUses !== null && uses >= maxUses ? "sold_out" : "live";
		return {
			code: r.code, ...rewardOf(r), starts_at: starts.toISOString(), ends_at: ends.toISOString(),
			max_uses: maxUses, uses, accounts, active: r.active === true, status, note: r.note, created_at: new Date(r.created_at as string).toISOString(),
		};
	}
}

function rewardOf(row: Row): Reward {
	return {
		coins: Math.max(0, Number(row.coins ?? 0) || 0),
		gems: Math.max(0, Number(row.gems ?? 0) || 0),
		tickets: typeof row.tickets === "string" ? row.tickets : "",
		items: typeof row.items === "string" ? row.items : "",
	};
}

/** 운영자가 넣은 보상: 정수 재화 · 있는 뽑기 표의 뽑기권 · 있는 물건만, 하나는 있어야 한다 (빈 쿠폰은 실수) */
function checkedReward(data: GameData, b: Row): Reward {
	const whole = (key: string) => (b[key] === undefined ? 0 : Math.floor(num(b, key, 0, 1e9)));
	const reward = { coins: whole("coins"), gems: whole("gems"), tickets: b.tickets === undefined ? "" : text(b, "tickets").trim(), items: b.items === undefined ? "" : text(b, "items").trim() };
	const items = shopItems(reward);
	const tickets = shopTickets(reward);
	for (const [pool, item] of items) if (!itemExists(data, pool, item)) throw new ApiError(400, "bad_request", `item ${pool}:${item}`);
	for (const [pool, n] of Object.entries(tickets)) if (!gacha.isPool(pool) || n <= 0) throw new ApiError(400, "bad_request", `tickets ${pool}`);
	if (reward.items !== "" && items.length !== reward.items.split(";").filter((s) => s.trim() !== "").length) throw new ApiError(400, "bad_request", "items");
	if (reward.tickets !== "" && Object.keys(tickets).length === 0) throw new ApiError(400, "bad_request", "tickets");
	if (reward.coins + reward.gems === 0 && items.length === 0 && Object.keys(tickets).length === 0) throw new ApiError(400, "bad_request", "empty reward");
	return reward;
}

function when(b: Row, key: string): Date {
	const v = text(b, key);
	const d = new Date(v);
	if (!/^\d{4}-\d{2}-\d{2}T/.test(v) || Number.isNaN(d.getTime())) throw new ApiError(400, "bad_request", key);
	return d;
}

function bool(b: Row, key: string): boolean {
	if (typeof b[key] !== "boolean") throw new ApiError(400, "bad_request", key);
	return b[key] as boolean;
}

