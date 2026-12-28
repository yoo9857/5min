// 운영 대시보드 (docs/SERVER_OPS.md "대시보드"): 몇 명이 들어왔는지 · 번 돈 · 무엇이 팔렸는지 · 나라별.
//   GET /admin                                         대시보드 화면 (server/admin/index.html). 열쇠는 화면에서 넣는다
//   GET /v1/admin/stats?days=30&test=0&country=KR      (x-admin-key) → { summary, previous, daily, products, countries, retention, recent }
// 돈 = 현금 결제(pay = krw)만. 보석으로 산 코인 묶음은 게임 안 재화라 뺀다. 지운 계정의 결제(purchase_archive)는 나라를 모르므로 나라를 고르지 않았을 때만 넣는다.
// test=1 이면 테스트 결제(store = test)도 센다 (개발 서버 확인용). "하루" = 서버의 오늘 (backend.day_offset_hours).
// 나라 = 처음 가입할 때 기기 설정의 국가 코드 (players.country, 모르면 "").
import { readFileSync } from "node:fs";
import { join } from "node:path";
import type { FastifyInstance, FastifyRequest } from "fastify";
import type { Db } from "./db.ts";
import { ApiError } from "./errors.ts";
import { bal, shopName, type GameData } from "./gamedata.ts";

export interface AdminContext {
	db: Db;
	data: GameData;
	now: () => Date;
	adminKey: string;
	sameSecret(given: unknown, secret: string): boolean;
}

const PAGE = join(import.meta.dirname, "..", "admin", "index.html");
const MAX_DAYS = 180;
const COUNTRY = /^([A-Z]{2}|unknown)$/;

type Num = number | string | null;
const n = (v: Num) => Number(v ?? 0);

export function registerAdmin(app: FastifyInstance, ctx: AdminContext): void {
	const { db, data, now } = ctx;
	const guard = (req: FastifyRequest) => {
		if (ctx.adminKey === "" || !ctx.sameSecret(req.headers["x-admin-key"], ctx.adminKey)) throw new ApiError(401, "unauthorized");
	};

	app.get("/admin", async (_req, reply) =>
		reply.type("text/html; charset=utf-8").header("cache-control", "no-store").header("x-robots-tag", "noindex").send(readFileSync(PAGE, "utf-8")),
	);

	app.get("/v1/admin/stats", async (req) => {
		return stats(req);
	});
	async function stats(req: FastifyRequest) {
		guard(req);
		const q = (req.query ?? {}) as Record<string, unknown>;
		const days = Math.max(1, Math.min(MAX_DAYS, Math.floor(Number(q.days ?? 30)) || 30));
		const withTest = q.test === "1";
		const country = typeof q.country === "string" && COUNTRY.test(q.country) ? q.country : "";
		const offset = Number(bal(data, "backend.day_offset_hours", 9));
		const today = new Date(now().getTime() + offset * 3600_000).toISOString().slice(0, 10);
		// $1 오프셋(시) · $2 오늘 · $3 기간(일) · $4 테스트 결제 포함 · $5 나라("" = 전체, "unknown" = 모름)
		const args = [offset, today, days, withTest, country];
		const DAY = (col: string) => `((${col} AT TIME ZONE 'UTC') + make_interval(hours => $1::int))::date`;
		const inCountry = (col: string) => `($5::text = '' OR ${col} = CASE WHEN $5::text = 'unknown' THEN '' ELSE $5::text END)`;
		const base = `
			WITH prm AS (SELECT $1::int AS off, $2::date AS today, $3::int AS days),
			     pl AS (SELECT id, country, created_at FROM players WHERE ${inCountry("country")}),
			     act AS (SELECT d.player_id, d.day FROM player_days d JOIN pl ON pl.id = d.player_id),
			     pay AS (
				SELECT p.player_id, p.item_id, p.price, p.store, p.created_at, pl.country FROM purchases p JOIN pl ON pl.id = p.player_id
				 WHERE p.pay = 'krw' AND p.refunded_at IS NULL AND (p.store NOT IN ('test', 'apple_sandbox', 'google_sandbox') OR $4::boolean)
				UNION ALL
				SELECT NULL::uuid, item_id, price, store, purchased_at, NULL FROM purchase_archive
				 WHERE $5::text = '' AND pay = 'krw' AND (store NOT IN ('test', 'apple_sandbox', 'google_sandbox') OR $4::boolean))`;
		// 기간 안 = (오늘 - from, 오늘 - to] — 지금 기간은 from = days, to = 0 · 앞 기간은 from = 2 × days, to = days
		const inSpan = (col: string, from: string, to: string) => `${col} > $2::date - ${from} AND ${col} <= $2::date - ${to}`;

		const daily = (
			await db.query<{ day: string; new_players: Num; active: Num; revenue: Num; orders: Num; buyers: Num }>(
				`${base}, span AS (SELECT generate_series($2::date - ($3::int - 1), $2::date, '1 day')::date AS day),
				      j AS (SELECT ${DAY("created_at")} AS day, count(*) AS c FROM pl GROUP BY 1),
				      a AS (SELECT day, count(*) AS c FROM act WHERE day > $2::date - $3::int GROUP BY 1),
				      m AS (SELECT ${DAY("created_at")} AS day, sum(price) AS revenue, count(*) AS orders, count(DISTINCT player_id) AS buyers FROM pay GROUP BY 1)
				 SELECT to_char(s.day, 'YYYY-MM-DD') AS day, COALESCE(j.c, 0) AS new_players, COALESCE(a.c, 0) AS active,
				        COALESCE(m.revenue, 0) AS revenue, COALESCE(m.orders, 0) AS orders, COALESCE(m.buyers, 0) AS buyers
				   FROM span s LEFT JOIN j ON j.day = s.day LEFT JOIN a ON a.day = s.day LEFT JOIN m ON m.day = s.day ORDER BY s.day`,
				args,
			)
		).rows.map((r) => ({ day: r.day, new: n(r.new_players), active: n(r.active), revenue: n(r.revenue), orders: n(r.orders), buyers: n(r.buyers) }));

		const period = async (from: string, to: string) => {
			const r = (
				await db.query<{ active: Num; buyers: Num; revenue: Num; orders: Num; new_players: Num }>(
					`${base}
					 SELECT (SELECT count(DISTINCT player_id) FROM act WHERE ${inSpan("day", from, to)}) AS active,
					        (SELECT count(DISTINCT player_id) FROM pay WHERE ${inSpan(DAY("created_at"), from, to)}) AS buyers,
					        (SELECT COALESCE(sum(price), 0) FROM pay WHERE ${inSpan(DAY("created_at"), from, to)}) AS revenue,
					        (SELECT count(*) FROM pay WHERE ${inSpan(DAY("created_at"), from, to)}) AS orders,
					        (SELECT count(*) FROM pl WHERE ${inSpan(DAY("created_at"), from, to)}) AS new_players`,
					args,
				)
			).rows[0];
			const active = n(r.active), buyers = n(r.buyers), revenue = n(r.revenue);
			return {
				active, buyers, revenue, orders: n(r.orders), new: n(r.new_players),
				conversion: active > 0 ? buyers / active : 0,
				arpu: active > 0 ? revenue / active : 0,
				arppu: buyers > 0 ? revenue / buyers : 0,
			};
		};
		const current = await period("$3::int", "0");
		const previous = await period("2 * $3::int", "$3::int");

		const products = (
			await db.query<{ item_id: string; orders: Num; revenue: Num; buyers: Num }>(
				`${base} SELECT item_id, count(*) AS orders, sum(price) AS revenue, count(DISTINCT player_id) AS buyers FROM pay
				  WHERE ${inSpan(DAY("created_at"), "$3::int", "0")} GROUP BY item_id ORDER BY sum(price) DESC, item_id`,
				args,
			)
		).rows.map((r) => ({ item_id: r.item_id, name: shopName(data, r.item_id), orders: n(r.orders), revenue: n(r.revenue), buyers: n(r.buyers) }));

		// 나라별 (나라 필터와 상관없이 늘 전체 나라를 보여 준다 — 고른 나라는 화면이 강조한다)
		const countries = (
			await db.query<{ country: string; players: Num; new_players: Num; active: Num; buyers: Num; revenue: Num; orders: Num }>(
				`WITH a AS (SELECT DISTINCT player_id FROM player_days WHERE ${inSpan("day", "$3::int", "0")}),
				      m AS (SELECT player_id, sum(price) AS revenue, count(*) AS orders FROM purchases
				             WHERE pay = 'krw' AND refunded_at IS NULL AND (store NOT IN ('test', 'apple_sandbox', 'google_sandbox') OR $4::boolean) AND ${inSpan(DAY("created_at"), "$3::int", "0")} GROUP BY 1)
				 SELECT CASE WHEN pl.country = '' THEN 'unknown' ELSE pl.country END AS country,
				        count(*) AS players,
				        count(*) FILTER (WHERE ${inSpan(DAY("pl.created_at"), "$3::int", "0")}) AS new_players,
				        count(a.player_id) AS active,
				        count(m.player_id) AS buyers,
				        COALESCE(sum(m.revenue), 0) AS revenue,
				        COALESCE(sum(m.orders), 0) AS orders
				   FROM players pl LEFT JOIN a ON a.player_id = pl.id LEFT JOIN m ON m.player_id = pl.id
				  GROUP BY 1 ORDER BY 6 DESC, 4 DESC, 1 LIMIT 60`,
				[offset, today, days, withTest],
			)
		).rows.map((r) => {
			const active = n(r.active), buyers = n(r.buyers), revenue = n(r.revenue);
			return {
				country: r.country, players: n(r.players), new: n(r.new_players), active, buyers, revenue, orders: n(r.orders),
				conversion: active > 0 ? buyers / active : 0, arppu: buyers > 0 ? revenue / buyers : 0,
			};
		});

		// 다시 온 비율: 기간 안에 처음 온 사람 중 1 · 7 · 30일 뒤에도 온 사람 (그 날이 아직 안 지난 사람은 빼고 센다)
		const ret = (
			await db.query<Record<string, Num>>(
				`${base}, c AS (SELECT id, ${DAY("created_at")} AS d0 FROM pl WHERE ${inSpan(DAY("created_at"), "$3::int", "0")})
				 SELECT ${[1, 7, 30]
						.map((k) => `count(*) FILTER (WHERE d0 + ${k} <= $2::date) AS b${k},
				        count(*) FILTER (WHERE d0 + ${k} <= $2::date AND EXISTS (SELECT 1 FROM player_days x WHERE x.player_id = c.id AND x.day = d0 + ${k})) AS r${k}`)
						.join(",")}
				   FROM c`,
				args,
			)
		).rows[0];
		const retention = Object.fromEntries(
			[1, 7, 30].map((k) => [`d${k}`, { rate: n(ret[`b${k}`]) > 0 ? n(ret[`r${k}`]) / n(ret[`b${k}`]) : null, base: n(ret[`b${k}`]) }]),
		);

		const recent = (
			await db.query<{ at: Date; item_id: string; price: Num; store: string; player: string | null; country: string | null }>(
				`${base} SELECT created_at AS at, item_id, price, store, left(player_id::text, 8) AS player, country FROM pay ORDER BY created_at DESC LIMIT 20`,
				args,
			)
		).rows.map((r) => ({ at: new Date(r.at).toISOString(), item_id: r.item_id, name: shopName(data, r.item_id), price: n(r.price), store: r.store, player: r.player ?? "", country: r.country === null ? "" : r.country || "unknown" }));

		const totals = (
			await db.query<{ players: Num; all_revenue: Num; all_buyers: Num }>(
				`${base} SELECT (SELECT count(*) FROM pl) AS players, (SELECT COALESCE(sum(price), 0) FROM pay) AS all_revenue, (SELECT count(DISTINCT player_id) FROM pay) AS all_buyers`,
				args,
			)
		).rows[0];
		const t = daily[daily.length - 1] ?? { new: 0, active: 0, revenue: 0, orders: 0, buyers: 0 };
		const y = daily[daily.length - 2] ?? { new: 0, active: 0, revenue: 0, orders: 0, buyers: 0 };

		return {
			generated_at: now().toISOString(),
			today, days, test: withTest, country,
			summary: { players: n(totals.players), all_revenue: n(totals.all_revenue), all_buyers: n(totals.all_buyers), today: t, yesterday: y },
			current, previous, retention, daily, products, countries, recent,
		};
	}
}
