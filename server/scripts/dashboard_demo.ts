// 운영 대시보드 미리 보기 (개발용, 진짜 서버와 상관없음): 메모리 DB 에 가짜 30일치(가입 · 접속 · 결제 · 나라)를 채우고 띄운다.
//   node scripts/dashboard_demo.ts   → http://127.0.0.1:8790/admin  (열쇠 demo)
// 숫자는 모두 지어낸 것이다 — 화면 모양 확인용.
import { join } from "node:path";
import { buildApp } from "../src/app.ts";
import { migrate, openDb } from "../src/db.ts";
import { loadGameData } from "../src/gamedata.ts";
import { makeStoreVerifier } from "../src/stores.ts";

const root = join(import.meta.dirname, "..", "..");
const db = await openDb("", "");
await migrate(db, join(root, "server", "migrations"));
const data = loadGameData(root);
const app = await buildApp({ data, db, stores: makeStoreVerifier(true), adminKey: "demo" });

let seed = 7;
const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
const pick = <T,>(pairs: [T, number][]): T => { let r = rnd() * pairs.reduce((t, p) => t + p[1], 0); for (const [v, w] of pairs) if ((r -= w) <= 0) return v; return pairs[0][0]; };
const COUNTRIES: [string, number][] = [["KR", 46], ["JP", 18], ["US", 12], ["TW", 7], ["CN", 5], ["TH", 4], ["DE", 3], ["", 5]];
const ITEMS: [string, number][] = [["starter", 30], ["gems_300", 18], ["gems_60", 16], ["vip", 10], ["gems_650", 9], ["hero_tickets", 7], ["part_tickets", 5], ["all_in_one", 3], ["gems_1400", 2]];
const price = (id: string) => Number(data.shop[id]?.price ?? 0);
const DAY = 86400_000, now = Date.now();
for (let d = 44; d >= 0; d--) {
	const joins = Math.round(30 + (44 - d) * 2.2 + rnd() * 25);
	for (let k = 0; k < joins; k++) {
		const born = new Date(now - d * DAY - rnd() * 8 * 3600_000);
		const country = pick(COUNTRIES);
		const id = (await db.query<{ id: string }>("INSERT INTO players (country, created_at, last_seen) VALUES ($1, $2, $2) RETURNING id", [country, born])).rows[0].id;
		const stay = rnd();
		for (let a = 0; a <= d; a++) {
			const keep = a === 0 ? 1 : stay * Math.pow(0.93, a) + 0.03;
			if (rnd() < keep) await db.query("INSERT INTO player_days (player_id, day) VALUES ($1, ($2::timestamptz AT TIME ZONE 'UTC' + interval '9 hours')::date) ON CONFLICT DO NOTHING", [id, new Date(born.getTime() + a * DAY)]);
		}
		const payer = rnd() < (country === "JP" ? 0.07 : country === "KR" ? 0.05 : 0.03);
		if (payer) {
			const times = 1 + Math.floor(rnd() * 3);
			for (let t = 0; t < times; t++) {
				const item = pick(ITEMS), at = new Date(born.getTime() + rnd() * Math.max(1, d) * DAY);
				if (at.getTime() > now) continue;
				await db.query("INSERT INTO purchases (player_id, item_id, pay, price, store, store_tx, created_at) VALUES ($1, $2, 'krw', $3, $4, $5, $6)",
					[id, item, price(item), pick([["google", 6], ["apple", 4]]), `demo-${id}-${t}`, at]);
			}
		}
	}
}
await app.listen({ port: 8790, host: "127.0.0.1" });
console.log("ready http://127.0.0.1:8790/admin  (열쇠 demo)");
