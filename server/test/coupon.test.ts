// 쿠폰 (coupon.ts): 운영자 만들기 · 코드 정리 · 계정마다 한 번 · 기간 · 수량 · 끄기 · 다시 보내기 · 코드 맞히기 막기 · 계정 합치기
import assert from "node:assert/strict";
import { after, before, describe, test } from "node:test";
import { couponKey, normalizeCoupon } from "../src/coupon.ts";
import { harness, requestId, type Harness } from "./helpers.ts";

let h: Harness;
const KEY = { "x-admin-key": "test-admin-key" };

before(async () => {
	h = await harness();
});

after(async () => {
	await h.close();
});

const iso = (offsetDays: number) => new Date(h.clock.now.getTime() + offsetDays * 86400_000).toISOString();

async function make(payload: object) {
	return h.app.inject({ method: "POST", url: "/v1/admin/coupons", headers: KEY, payload: { starts_at: iso(-1), ends_at: iso(30), ...payload } });
}

async function created(payload: object): Promise<Record<string, any>> {
	const res = await make(payload);
	assert.equal(res.statusCode, 200, res.body);
	return res.json().coupons[0];
}

const redeem = (token: string, code: string, id = requestId()) => h.call("POST", "/v1/coupon/redeem", token, { request_id: id, code });

describe("쿠폰 코드 정리 (게임 coupon_panel.gd normalize 와 같은 예)", () => {
	test("전각 · 여러 줄표 · 띄어쓰기 · 보이지 않는 글자 · 소문자", () => {
		assert.equal(normalizeCoupon("  5min-heroes "), "5MIN-HEROES");
		assert.equal(normalizeCoupon("５ＭＩＮ－ＨＥＲＯＥＳ"), "5MIN-HEROES");
		assert.equal(normalizeCoupon("5MIN\u2013HEROES"), "5MIN-HEROES");
		assert.equal(normalizeCoupon("5MIN\u2212HEROES"), "5MIN-HEROES");
		assert.equal(normalizeCoupon("5MINーHEROES"), "5MIN-HEROES");
		assert.equal(normalizeCoupon("5MINｰHEROES"), "5MIN-HEROES");
		assert.equal(normalizeCoupon("5MIN HEROES\u3000"), "5MINHEROES");
		assert.equal(normalizeCoupon("5MIN\u200b-HEROES\ufeff"), "5MIN-HEROES");
	});

	test("열쇠: 하이픈은 비교에서 빠지고, 글자 · 길이가 틀리면 빈 값", () => {
		assert.equal(couponKey(h.data, "5min-heroes"), "5MINHEROES");
		assert.equal(couponKey(h.data, "5MIN HEROES"), "5MINHEROES");
		assert.equal(couponKey(h.data, "not a code!"), "");
		assert.equal(couponKey(h.data, ""), "");
		assert.equal(couponKey(h.data, "AB-C"), "", "하이픈 빼고 4글자 미만");
		assert.equal(couponKey(h.data, "A".repeat(25)), "", "24글자 넘음");
		assert.equal(couponKey(h.data, "쿠폰1234"), "");
	});
});

describe("쿠폰 등록", () => {
	test("사전예약 쿠폰 5MIN-HEROES 는 마이그레이션(013)이 만든다: 보석 300 + 용사 소환권 1장, 2027년 말까지, 운영자가 다시 만들면 exists", async () => {
		const row = (await h.db.query<Record<string, any>>("SELECT * FROM coupons WHERE code_key = '5MINHEROES'")).rows[0];
		assert.ok(row, "배포만 하면 있다 (웹사이트에 이미 공개한 코드)");
		assert.equal(row.code, "5MIN-HEROES");
		assert.deepEqual([Number(row.coins), Number(row.gems), row.tickets, row.items], [0, 300, "character:1", ""]);
		assert.equal(row.max_uses, null, "수량 제한 없음");
		assert.equal(row.active, true);
		assert.ok(new Date(row.starts_at) <= h.clock.now, "배포 때부터 쓸 수 있다");
		assert.equal(new Date(row.ends_at).toISOString(), "2027-12-31T14:59:59.000Z", "2027-12-31 23:59:59 KST");
		const again = await make({ code: "5min-heroes", gems: 1 });
		assert.equal(again.statusCode, 409);
		assert.equal(again.json().error, "exists");
	});

	test("등록 → 보상 우편 한 통 (받으면 지갑에), 같은 계정은 already, 다른 계정은 된다 · 하이픈 없이 · 전각으로 쳐도 같은 쿠폰", async () => {
		const me = await h.login();
		const before = me.state.mail_unclaimed as number;
		const r = await redeem(me.token, "  ５ｍｉｎｈｅｒｏｅｓ ");
		assert.equal(r.status, 200, JSON.stringify(r.body));
		assert.equal(r.body.code, "5MIN-HEROES");
		assert.deepEqual(r.body.reward, { coins: 0, gems: 300, claws: 0, scales: 0, tickets: "character:1", items: "" });
		assert.equal(r.body.state.mail_unclaimed, before + 1, "보상은 우편으로 (응답의 state 에 새 우편 수)");
		const mails = (await h.call("GET", "/v1/mail", me.token)).body.mails as Record<string, any>[];
		const mail = mails.find((m) => m.kind === "coupon");
		assert.ok(mail, "쿠폰 우편");
		assert.deepEqual(mail.title, { key: "mail.coupon.title" });
		assert.deepEqual(mail.body, { key: "mail.coupon.body", args: ["5MIN-HEROES"] });
		assert.equal(mail.id, r.body.mail_id);
		const gems = r.body.state.wallet.gems as number;
		const claim = await h.call("POST", "/v1/mail/claim", me.token, { request_id: requestId(), mail_id: mail.id });
		assert.equal(claim.status, 200);
		assert.equal(claim.body.state.wallet.gems, gems + 300);
		assert.equal(claim.body.state.gacha.tickets.character, (r.body.state.gacha.tickets.character ?? 0) + 1, "용사 소환권 1장");

		const again = await redeem(me.token, "5MIN-HEROES");
		assert.equal(again.status, 409);
		assert.equal(again.body.error, "already");
		const other = await h.login();
		assert.equal((await redeem(other.token, "5min-heroes")).status, 200);
		const used = await h.db.query<{ uses: number }>("SELECT uses FROM coupons WHERE code_key = '5MINHEROES'");
		assert.equal(used.rows[0].uses, 2);
	});

	test("같은 request_id 로 다시 보내면 (응답을 못 받은 재시도) 처음 응답 그대로 · 우편은 한 통", async () => {
		await created({ code: "RETRY-ONCE", coins: 1000 });
		const me = await h.login();
		const id = requestId();
		const first = await redeem(me.token, "RETRY-ONCE", id);
		const replay = await redeem(me.token, "RETRY-ONCE", id);
		assert.equal(first.status, 200);
		assert.equal(replay.status, 200);
		assert.equal(replay.body.replayed, true);
		assert.equal(replay.body.mail_id, first.body.mail_id);
		const n = await h.db.query<{ n: number }>("SELECT count(*)::int AS n FROM mails WHERE player_id = $1 AND kind = 'coupon'", [me.playerId]);
		assert.equal(n.rows[0].n, 1);
	});

	test("모양 · 없음 · 아직 · 끝남 · 다 나감 · 꺼짐 — 실패하면 아무것도 바뀌지 않는다", async () => {
		const me = await h.login();
		const bad = await redeem(me.token, "no way!");
		assert.equal(bad.status, 400);
		assert.equal(bad.body.error, "format");
		const unknown = await redeem(me.token, "NOPE-NOPE");
		assert.equal(unknown.status, 404);
		assert.equal(unknown.body.error, "not_found");

		await created({ code: "LATER-GIFT", gems: 10, starts_at: iso(2), ends_at: iso(9) });
		assert.equal((await redeem(me.token, "LATER-GIFT")).body.error, "not_started");
		await created({ code: "OLD-GIFT", gems: 10, starts_at: iso(-9), ends_at: iso(-1) });
		assert.equal((await redeem(me.token, "OLD-GIFT")).body.error, "expired");

		await created({ code: "FIRST-ONE", gems: 10, max_uses: 1 });
		assert.equal((await redeem((await h.login()).token, "FIRST-ONE")).status, 200);
		const late = await redeem(me.token, "FIRST-ONE");
		assert.equal(late.status, 409);
		assert.equal(late.body.error, "sold_out");

		await created({ code: "LEAKED-1", gems: 10 });
		const off = await h.app.inject({ method: "POST", url: "/v1/admin/coupons/update", headers: KEY, payload: { code: "leaked-1", active: false } });
		assert.equal(off.statusCode, 200, off.body);
		assert.equal(off.json().coupon.status, "off");
		assert.equal((await redeem(me.token, "LEAKED-1")).body.error, "closed");

		const mails = await h.db.query<{ n: number }>("SELECT count(*)::int AS n FROM mails WHERE player_id = $1 AND kind = 'coupon'", [me.playerId]);
		assert.equal(mails.rows[0].n, 0, "실패한 등록은 우편도 기록도 남기지 않는다");
		const rows = await h.db.query<{ n: number }>("SELECT count(*)::int AS n FROM coupon_redemptions WHERE player_id = $1", [me.playerId]);
		assert.equal(rows.rows[0].n, 0);
	});

	test("이미 쓴 쿠폰은 기간이 끝나도 already (더 맞는 안내)", async () => {
		await created({ code: "SHORT-WEEK", gems: 5, ends_at: iso(1) });
		const me = await h.login();
		assert.equal((await redeem(me.token, "SHORT-WEEK")).status, 200);
		const saved = h.clock.now;
		h.clock.now = new Date(saved.getTime() + 3 * 86400_000);
		try {
			assert.equal((await redeem(me.token, "SHORT-WEEK")).body.error, "already");
		} finally {
			h.clock.now = saved;
		}
	});

	test("없는 코드를 몰아 넣으면 too_many_tries, 시간이 지나면 다시 · 맞는 · 이미 쓴 코드는 세지 않는다", async () => {
		await created({ code: "REAL-CODE", gems: 1 });
		const me = await h.login();
		const burst = Number((h.data.balance.coupon as Record<string, number>).fail_burst);
		for (let i = 0; i < burst; i++) assert.equal((await redeem(me.token, `GUESS-${i}AAA`)).body.error, "not_found");
		const locked = await redeem(me.token, "REAL-CODE");
		assert.equal(locked.status, 429);
		assert.equal(locked.body.error, "too_many_tries");
		const other = await h.login();
		assert.equal((await redeem(other.token, "REAL-CODE")).status, 200, "다른 계정은 막히지 않는다");
		for (let i = 0; i < burst + 2; i++) assert.equal((await redeem(other.token, "REAL-CODE")).body.error, "already", "이미 쓴 코드는 세지 않는다");
		const saved = h.clock.now;
		h.clock.now = new Date(saved.getTime() + Number((h.data.balance.coupon as Record<string, number>).fail_refill_sec) * 1000);
		try {
			assert.equal((await redeem(me.token, "REAL-CODE")).status, 200);
		} finally {
			h.clock.now = saved;
		}
	});

	test("로그인 없이는 401, code 가 없으면 400", async () => {
		assert.equal((await h.call("POST", "/v1/coupon/redeem", "", { request_id: requestId(), code: "5MIN-HEROES" })).status, 401);
		const me = await h.login();
		assert.equal((await h.call("POST", "/v1/coupon/redeem", me.token, { request_id: requestId() })).status, 400);
	});
});

describe("쿠폰 운영자 API", () => {
	test("열쇠가 없거나 틀리면 401", async () => {
		assert.equal((await h.app.inject({ method: "GET", url: "/v1/admin/coupons" })).statusCode, 401);
		assert.equal((await h.app.inject({ method: "POST", url: "/v1/admin/coupons", headers: { "x-admin-key": "wrong" }, payload: { code: "X-1234", gems: 1, starts_at: iso(0), ends_at: iso(1) } })).statusCode, 401);
	});

	test("만들기 검사: 같은 코드(하이픈 · 대소문자만 달라도) exists · 빈 보상 · 없는 물건 · 뽑기권 · 기간 · 코드 모양", async () => {
		await created({ code: "DUP-CHECK", gems: 1 });
		const dup = await make({ code: "dupcheck", gems: 1 });
		assert.equal(dup.statusCode, 409);
		assert.equal(dup.json().error, "exists");
		for (const bad of [
			{ code: "EMPTY-1" },
			{ code: "ITEM-1", items: "character:nobody" },
			{ code: "ITEM-2", items: "nonsense" },
			{ code: "TICKET-1", tickets: "moon:3" },
			{ code: "TICKET-2", tickets: "character:x" },
			{ code: "NEG-1", gems: -5 },
			{ code: "DATE-1", gems: 1, starts_at: iso(3), ends_at: iso(1) },
			{ code: "DATE-2", gems: 1, ends_at: "next week" },
			{ code: "bad code!", gems: 1 },
			{ code: "COUNT-1", gems: 1, count: 3 },
		]) {
			const res = await make(bad);
			assert.equal(res.statusCode, 400, `${JSON.stringify(bad)} → ${res.body}`);
		}
	});

	test("무작위 여러 개: prefix-XXXX-XXXX-XXXX, 헷갈리는 글자 없이, 모두 다르고 바로 등록된다", async () => {
		const res = await make({ prefix: "gift", count: 20, coins: 500, max_uses: 1, note: "방송 이벤트" });
		assert.equal(res.statusCode, 200, res.body);
		const coupons = res.json().coupons as Record<string, any>[];
		assert.equal(coupons.length, 20);
		assert.equal(new Set(coupons.map((c) => c.code)).size, 20);
		for (const c of coupons) {
			assert.match(c.code, /^GIFT-[A-HJ-NP-Z2-9]{4}-[A-HJ-NP-Z2-9]{4}-[A-HJ-NP-Z2-9]{4}$/);
			assert.equal(c.max_uses, 1);
			assert.equal(c.status, "live");
		}
		const me = await h.login();
		assert.equal((await redeem(me.token, coupons[0].code.toLowerCase())).status, 200);
	});

	test("목록: 상태 · 등록 수 · 메모, 고치기: 기간 · 수량 · 다시 켜기 (보상은 그대로)", async () => {
		await created({ code: "LIST-ME", gems: 50, note: "목록 확인" });
		const me = await h.login();
		assert.equal((await redeem(me.token, "LIST-ME")).status, 200);
		const list = await h.app.inject({ method: "GET", url: "/v1/admin/coupons", headers: KEY });
		assert.equal(list.statusCode, 200);
		const row = (list.json().coupons as Record<string, any>[]).find((c) => c.code === "LIST-ME");
		assert.ok(row);
		assert.equal(row.uses, 1);
		assert.equal(row.accounts, 1);
		assert.equal(row.status, "live");
		assert.equal(row.note, "목록 확인");
		assert.equal(row.gems, 50);

		const ended = await h.app.inject({ method: "POST", url: "/v1/admin/coupons/update", headers: KEY, payload: { code: "LIST-ME", ends_at: iso(-0.01), gems: 99999 } });
		assert.equal(ended.statusCode, 200, ended.body);
		assert.equal(ended.json().coupon.status, "ended");
		assert.equal(ended.json().coupon.gems, 50, "보상은 고치지 않는다");
		const back = await h.app.inject({ method: "POST", url: "/v1/admin/coupons/update", headers: KEY, payload: { code: "LIST-ME", ends_at: iso(5), max_uses: 1 } });
		assert.equal(back.json().coupon.status, "sold_out");
		const open = await h.app.inject({ method: "POST", url: "/v1/admin/coupons/update", headers: KEY, payload: { code: "LIST-ME", max_uses: null } });
		assert.equal(open.json().coupon.status, "live");
		assert.equal((await h.app.inject({ method: "POST", url: "/v1/admin/coupons/update", headers: KEY, payload: { code: "NO-SUCH-1" } })).statusCode, 404);
		assert.equal((await h.app.inject({ method: "POST", url: "/v1/admin/coupons/update", headers: KEY, payload: { code: "LIST-ME", active: "no" } })).statusCode, 400);
	});
});

describe("쿠폰 · 계정 합치기 · 삭제", () => {
	let seq = 0;
	const nonce = async (token: string) => (await h.call("POST", "/v1/account/nonce", token)).body.nonce as string;
	const phone = async () => {
		const device = `coupon-phone-${process.pid}-${++seq}-${Math.random().toString(36).slice(2, 10)}`;
		const s = await h.login(device);
		return { ...s, device };
	};
	const link = async (s: { token: string; device: string }, subject: string) =>
		h.call("POST", "/v1/account/link", s.token, { provider: "test", token: `test.${subject}.${await nonce(s.token)}`, device_id: s.device });

	test("두 계정이 같은 쿠폰을 썼으면 합친 뒤 그 쿠폰 우편은 한 통 · 게스트만 쓴 쿠폰은 기록 · 우편이 본 계정으로 와서 다시 쓸 수 없다", async () => {
		await created({ code: "BOTH-USED", gems: 70 });
		await created({ code: "GUEST-ONLY", gems: 30 });
		const main = await phone();
		const sub = `coupon-merge-${seq}`;
		await link(main, sub);
		assert.equal((await redeem(main.token, "BOTH-USED")).status, 200);
		const guest = await phone();
		assert.equal((await h.call("POST", "/v1/gacha/pull", guest.token, { request_id: requestId(), pool: "character", count: 1 })).status, 200);
		assert.equal((await redeem(guest.token, "BOTH-USED")).status, 200);
		assert.equal((await redeem(guest.token, "GUEST-ONLY")).status, 200);
		const r = await link(guest, sub);
		assert.equal(r.body.result, "conflict", JSON.stringify(r.body));
		const m = await h.call("POST", "/v1/account/resolve", guest.token, { ticket: r.body.ticket, choice: "merge" });
		assert.equal(m.body.result, "merged", JSON.stringify(m.body));
		const mails = (await h.call("GET", "/v1/mail", m.body.token)).body.mails as Record<string, any>[];
		const coupons = mails.filter((x) => x.kind === "coupon").map((x) => (x.body.args as string[])[0]).sort();
		assert.deepEqual(coupons, ["BOTH-USED", "GUEST-ONLY"]);
		assert.equal((await redeem(m.body.token, "GUEST-ONLY")).body.error, "already");
	});

	test("계정을 지워도 쓴 수(uses)는 줄지 않는다 (선착순 자리가 다시 생기지 않게)", async () => {
		await created({ code: "SEAT-ONE", gems: 1, max_uses: 1 });
		const me = await h.login();
		assert.equal((await redeem(me.token, "SEAT-ONE")).status, 200);
		const del = await h.call("DELETE", "/v1/account", me.token, { confirm: "DELETE" });
		assert.equal(del.status, 200, JSON.stringify(del.body));
		const row = await h.db.query<{ uses: number }>("SELECT uses FROM coupons WHERE code_key = 'SEATONE'");
		assert.equal(row.rows[0].uses, 1);
		assert.equal((await redeem((await h.login()).token, "SEAT-ONE")).body.error, "sold_out");
	});
});
