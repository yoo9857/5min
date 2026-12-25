// 운영 대시보드 (admin.ts): 날마다 들어온 사람 · 번 돈 · 상품 · 나라별 · 다시 온 비율 · 열쇠
import assert from "node:assert/strict";
import { after, before, describe, test } from "node:test";
import { cleanup } from "../src/app.ts";
import { harness, requestId, type Harness } from "./helpers.ts";

describe("운영 대시보드", () => {
	let h: Harness;
	before(async () => { h = await harness({ allowTest: true }); h.clock.now = new Date(); });
	after(async () => { await h.close(); });
	const KEY = { "x-admin-key": "test-admin-key" };
	const stats = async (qs = "") => {
		const res = await h.app.inject({ method: "GET", url: `/v1/admin/stats?test=1${qs}`, headers: KEY });
		assert.equal(res.statusCode, 200, res.body);
		return res.json();
	};
	const join = async (country: string) => {
		const res = await h.call("POST", "/v1/auth/device", "", { device_id: `admin-${requestId()}-device`, country });
		return res.body.token as string;
	};
	const buy = (token: string, item: string) => h.call("POST", "/v1/shop/buy", token, { request_id: requestId(), item_id: item, store: "test" });

	test("열쇠가 없으면 401, 화면은 열쇠 없이 열린다", async () => {
		assert.equal((await h.app.inject({ method: "GET", url: "/v1/admin/stats" })).statusCode, 401);
		assert.equal((await h.app.inject({ method: "GET", url: "/v1/admin/stats", headers: { "x-admin-key": "wrong" } })).statusCode, 401);
		const page = await h.app.inject({ method: "GET", url: "/admin" });
		assert.equal(page.statusCode, 200);
		assert.match(page.headers["content-type"] as string, /html/);
	});

	test("가입 · 접속 · 결제 · 상품 · 나라별 · 테스트 결제 빼기", async () => {
		const kr1 = await join("KR"), kr2 = await join("KR"), jp = await join("JP");
		await join("");
		assert.equal((await buy(kr1, "starter")).status, 200);
		assert.equal((await buy(kr1, "gems_60")).status, 200);
		assert.equal((await buy(jp, "vip")).status, 200);
		await h.call("GET", "/v1/state", kr2);

		const price = (id: string) => Number(h.data.shop[id].price);
		const s = await stats("&days=7");
		const today = s.daily.at(-1);
		assert.equal(s.daily.length, 7);
		assert.ok(today.new >= 4 && today.active >= 4, JSON.stringify(today));
		assert.equal(s.current.revenue, price("starter") + price("gems_60") + price("vip"));
		assert.equal(s.current.buyers, 2);
		assert.equal(s.current.orders, 3);
		assert.equal(Math.round(s.current.arppu), Math.round((price("starter") + price("gems_60") + price("vip")) / 2));
		assert.deepEqual(s.products.map((p: { item_id: string }) => p.item_id), ["vip", "starter", "gems_60"]);
		const kr = s.countries.find((c: { country: string }) => c.country === "KR");
		assert.equal(kr.revenue, price("starter") + price("gems_60")); assert.equal(kr.buyers, 1); assert.ok(kr.players >= 2);
		assert.ok(s.countries.some((c: { country: string }) => c.country === "unknown"));
		assert.equal(s.recent[0].item_id, "vip");

		const onlyJp = await stats("&days=7&country=JP");
		assert.equal(onlyJp.current.revenue, price("vip"));
		assert.deepEqual(onlyJp.products.map((p: { item_id: string }) => p.item_id), ["vip"]);

		const real = await h.app.inject({ method: "GET", url: "/v1/admin/stats?days=7", headers: KEY });
		assert.equal(real.json().current.revenue, 0, "테스트 결제는 test=1 일 때만");
	});

	test("다시 온 비율: 어제 가입해 오늘 온 사람", async () => {
		const start = h.clock.now;
		const token = await join("KR");
		const other = await join("KR");
		h.clock.now = new Date(start.getTime() + 24 * 3600_000);
		await h.call("GET", "/v1/state", token);
		const s = await stats("&days=3&country=KR");
		assert.ok(s.retention.d1.base >= 2);
		assert.ok(s.retention.d1.rate > 0 && s.retention.d1.rate < 1, JSON.stringify(s.retention));
		assert.equal(s.previous.revenue >= 0, true);
		void other;
		h.clock.now = start;
	});

	test("접속한 날짜는 400일 뒤 정리", async () => {
		const token = await join("KR");
		void token;
		await h.db.query("INSERT INTO player_days (player_id, day) SELECT id, '2000-01-01' FROM players LIMIT 1");
		await cleanup(h.db, h.clock.now);
		assert.equal((await h.db.query("SELECT 1 FROM player_days WHERE day = '2000-01-01'")).rows.length, 0);
		assert.ok((await h.db.query("SELECT 1 FROM player_days")).rows.length > 0, "최근 기록은 남는다");
	});
});
