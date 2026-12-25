// 업데이트 체계 (src/live.ts · gate.ts 점검 예고 · db.ts migrate): 표 지문 · 값이 다르면 막기 · 공지 · 새 버전 알림 · 옛 서버가 도는 동안의 DB 바꾸기.
import assert from "node:assert/strict";
import { mkdtempSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { after, before, test } from "node:test";
import { migrate, openDb } from "../src/db.ts";
import { hashFiles, makeBundle, newsRoles } from "../src/live.ts";
import { createPlayer, loadState } from "../src/state.ts";
import { harness, requestId, type Harness } from "./helpers.ts";

let h: Harness;
const ADMIN = { "x-admin-key": "test-admin-key" };
const send = async (method: "GET" | "POST", url: string, headers: Record<string, string> = {}, payload?: object) => {
	const res = await h.app.inject({ method, url, headers, payload });
	return { status: res.statusCode, body: res.json() as Record<string, any>, headers: res.headers };
};
const live = async (app = "android/0.1.0") => (await send("GET", "/v1/live", { "x-app": app })).body;
const MIGRATIONS = join(import.meta.dirname, "..", "migrations");

before(async () => { h = await harness(); });
after(async () => { await h.close(); });

test("표 묶음: 지문이 내용과 맞고, 이름 · 글자 하나만 달라도 바뀐다. 다른 지문을 물으면 404", async () => {
	const told = (await live()).data;
	const got = await send("GET", `/v1/live/data/${told.hash}`);
	assert.equal(got.status, 200);
	assert.equal(hashFiles(got.body.files), told.hash);
	assert.equal(got.body.app, h.data.app);
	assert.match(String(got.headers["cache-control"]), /immutable/);
	assert.ok(got.body.files["balance.json"] && got.body.files["texts.json"] && !got.body.files["manifest.json"]);
	assert.notEqual(hashFiles({ ...got.body.files, "shop.json": `${got.body.files["shop.json"]} ` }), told.hash);
	assert.notEqual(hashFiles({ a: "bc" }), hashFiles({ ab: "c" }));
	assert.equal(hashFiles({ "b.json": '{"가":2}', "a.json": "1" }), "bf14ff9698b0a67d74297e536620ae85385d70bc8c36789116953a90e53e25ac", "게임(tests/suites/updates.gd)과 같은 예");
	assert.equal((await send("GET", `/v1/live/data/${"0".repeat(64)}`)).status, 404);
});

test("값 지문: 확률 · 가격이 바뀌면 달라지고, 글자나 화면 숫자만 바뀌면 그대로", () => {
	const base = makeBundle(h.data);
	const look = structuredClone(h.data);
	(look.balance.visual as Record<string, unknown>).calm_light = 0.123;
	look.files["balance.json"] += " ";
	assert.equal(makeBundle(look).deals, base.deals);
	assert.notEqual(makeBundle(look).hash, base.hash);
	const price = structuredClone(h.data);
	price.shop.starter.price = 1;
	assert.notEqual(makeBundle(price).deals, base.deals);
	const odds = structuredClone(h.data);
	odds.gacha[0].weight = 12345;
	assert.notEqual(makeBundle(odds).deals, base.deals);
});

test("앱이 보여 준 값이 서버와 다르면 뽑기 · 강화 · 보석 구매를 막고 아무것도 쓰지 않는다. 같은 요청을 다시 보낸 것은 처음 결과 그대로", async () => {
	const me = await h.login();
	const here = (await live()).data.hash as string;
	const stale = "a".repeat(64), same = "b".repeat(64), stranger = "c".repeat(64);
	await h.db.query("INSERT INTO data_releases (hash, deals) VALUES ($1, 'old deals')", [stale]);
	await h.db.query("INSERT INTO data_releases (hash, deals) SELECT $1, deals FROM data_releases WHERE hash = $2", [same, here]);
	const pull = (hash: string, id = requestId()) => send("POST", "/v1/gacha/pull", { authorization: `Bearer ${me.token}`, ...(hash === "" ? {} : { "x-data": hash }) }, { pool: "weapon", count: 1, request_id: id });
	const no = await pull(stale);
	assert.deepEqual([no.status, no.body], [409, { error: "data_outdated" }]);
	const id = requestId();
	const first = await pull(here, id);
	assert.equal(first.status, 200);
	assert.equal(first.body.free, true, "막힌 뽑기가 오늘 무료 뽑기를 쓰지 않았다");
	const again = await pull(stale, id);
	assert.deepEqual([again.status, again.body.replayed, again.body.items], [200, true, first.body.items]);
	for (const ok of [same, stranger, "", "x"]) assert.notEqual((await pull(ok)).body.error, "data_outdated", ok.slice(0, 1));
	for (const [url, payload] of [["/v1/enhance", { pool: "weapon", item: "sword_basic" }], ["/v1/shop/buy", { item_id: "coins_55k", store: "test" }]] as const) {
		assert.equal((await send("POST", url, { authorization: `Bearer ${me.token}`, "x-data": stale }, { ...payload, request_id: requestId() })).body.error, "data_outdated", url);
	}
	const paid = await send("POST", "/v1/shop/buy", { authorization: `Bearer ${me.token}`, "x-data": stale }, { item_id: "starter", store: "test", receipt: "already-paid", request_id: requestId() });
	assert.equal(paid.status, 200, "이미 돈을 낸 영수증은 막지 않는다");
});

test("새 버전 알림: 그 기기의 새 버전보다 낮을 때만, 막지는 않는다", async () => {
	assert.equal((await send("POST", "/v1/admin/gate", ADMIN, { latest_android: "0.2.0" })).body.latest_android, "0.2.0");
	const me = await h.login();
	assert.equal((await live("android/0.1.9")).latest, "0.2.0");
	for (const app of ["android/0.2.0", "android/0.10.0", "ios/0.1.0", "windows/0.1.0", "???"]) assert.equal((await live(app)).latest, "", app);
	assert.equal((await send("GET", "/v1/state", { authorization: `Bearer ${me.token}`, "x-app": "android/0.1.0" })).status, 200);
	await send("POST", "/v1/admin/gate", ADMIN, { latest_android: "" });
});

test("점검 예고: 미리 알리고, 그때가 되면 저절로 닫히고, 여는 것은 사람이", async () => {
	const me = await h.login();
	const start = new Date(h.clock.now.getTime() + 3600_000), end = new Date(start.getTime() + 1800_000);
	const state = async () => (await send("GET", "/v1/state", { authorization: `Bearer ${me.token}` })).status;
	assert.equal((await send("POST", "/v1/admin/gate", ADMIN, { from: end.toISOString(), until: start.toISOString() })).status, 400, "끝이 시작보다 빠르면 안 된다");
	const set = await send("POST", "/v1/admin/gate", ADMIN, { from: start.toISOString(), until: end.toISOString() });
	assert.deepEqual([set.body.maintenance, set.body.from, set.body.until], [false, start.toISOString(), end.toISOString()]);
	assert.deepEqual((await live()).maintenance, { from: start.toISOString(), until: end.toISOString() });
	assert.equal(await state(), 200);
	const was = h.clock.now;
	h.clock.now = new Date(start.getTime() + 1000);
	const shut = await send("GET", "/v1/state", { authorization: `Bearer ${me.token}` });
	assert.deepEqual([shut.status, shut.body], [503, { error: "maintenance", until: end.toISOString() }]);
	assert.equal((await live()).maintenance, null, "이미 닫혔으면 예고가 아니다");
	h.clock.now = new Date(end.getTime() + 1000);
	assert.equal(await state(), 503, "예상 끝이 지나도 저절로 열리지 않는다");
	assert.equal((await send("POST", "/v1/admin/gate", ADMIN, { maintenance: false })).body.maintenance, false);
	assert.equal(await state(), 200);
	h.clock.now = was;
	assert.equal((await live()).maintenance, null, "연 뒤에는 지난 예고가 되살아나지 않는다");
});

test("공지: 기간 · 최소 버전 · 끄기 · 언어 검사, 열쇠가 없으면 거절", async () => {
	const at = (hours: number) => new Date(h.clock.now.getTime() + hours * 3600_000).toISOString();
	const say = (over: object = {}, headers: Record<string, string> = ADMIN) => send("POST", "/v1/admin/notices", headers, { kind: "notice", title: { ko: "제목" }, body: { ko: "내용", en: "Body" }, ends_at: at(24), ...over });
	assert.equal((await say({}, {})).status, 401);
	for (const bad of [{ title: { en: "no korean" } }, { title: "x" }, { ends_at: at(-1) }, { kind: "ad" }, { min_app: "v2" }, { body: { ko: "가".repeat(1501) } }, { popup: "yes" }]) assert.equal((await say(bad)).status, 400, JSON.stringify(bad).slice(0, 60));
	const now1 = (await say()).body.notice.id, later = (await say({ starts_at: at(2) })).body.notice.id, fresh = (await say({ kind: "update", min_app: "0.2.0" })).body.notice.id;
	const ids = async (app?: string) => (await live(app)).notices.map((n: { id: number }) => n.id);
	assert.deepEqual(await ids("android/0.1.0"), [now1]);
	assert.deepEqual(await ids("android/0.2.0"), [fresh, now1]);
	assert.deepEqual((await live()).notices[0].body, { ko: "내용", en: "Body" });
	const was = h.clock.now;
	h.clock.now = new Date(was.getTime() + 3 * 3600_000);
	assert.deepEqual(await ids(), [later, now1]);
	assert.equal((await send("POST", "/v1/admin/notices/update", ADMIN, { id: now1, active: false })).body.notice.open, false);
	assert.deepEqual(await ids(), [later]);
	h.clock.now = new Date(was.getTime() + 25 * 3600_000);
	assert.deepEqual(await ids("android/0.2.0"), []);
	h.clock.now = was;
	assert.equal((await send("POST", "/v1/admin/notices/update", ADMIN, { id: 999999, active: false })).status, 404);
});

test("공지를 디스코드에도: 켰을 때만, 아무도 멘션하지 않고, 디스코드가 안 되어도 게임 공지는 올라간다", async () => {
	const sent: any[] = [];
	let fine = true;
	const d = await harness({ discord: { hook: "https://hook.test/news" }, post: async (url, payload) => { sent.push([url, payload]); return fine; } });
	const say = async (over: object) => (await d.app.inject({ method: "POST", url: "/v1/admin/notices", headers: ADMIN, payload: { kind: "update", title: { ko: "제목", en: "Title" }, body: { ko: "@everyone 내용", en: "Body" }, ends_at: "2099-01-01T00:00:00Z", ...over } })).json();
	assert.equal((await say({})).discord, "off");
	assert.equal(sent.length, 0);
	assert.equal((await say({ discord: true })).discord, "sent");
	assert.equal(sent[0][0], "https://hook.test/news");
	assert.deepEqual([sent[0][1].embeds.length, sent[0][1].allowed_mentions], [2, { parse: [], roles: [] }]);
	fine = false;
	const failed = await say({ discord: true });
	assert.deepEqual([failed.discord, failed.notice.open], ["failed", true]);
	await d.close();
});

test("디스코드 소식: 새 버전과 공지는 다른 채널로, 그 알림을 고른 역할만 부른다", async () => {
	const roles = newsRoles("update:1585132200000000001, notice:1585132200000000002,event:3,update:x");
	assert.deepEqual(roles, { update: "1585132200000000001", notice: "1585132200000000002" });
	assert.deepEqual(newsRoles(""), {});
	const sent: any[] = [];
	const d = await harness({ discord: { hook: "https://hook.test/news", noticeHook: "https://hook.test/notice", roles }, post: async (url, payload) => { sent.push([url, payload]); return true; } });
	for (const kind of ["update", "notice"]) {
		const res = await d.app.inject({ method: "POST", url: "/v1/admin/notices", headers: ADMIN, payload: { kind, title: { ko: "제목" }, body: { ko: "@everyone <@&99999999999>" }, ends_at: "2099-01-01T00:00:00Z", discord: true } });
		assert.equal(res.json().discord, "sent");
	}
	assert.deepEqual(sent.map(([url, p]) => [url, p.content, p.allowed_mentions]), [
		["https://hook.test/news", "<@&1585132200000000001>", { parse: [], roles: ["1585132200000000001"] }],
		["https://hook.test/notice", "<@&1585132200000000002>", { parse: [], roles: ["1585132200000000002"] }],
	]);
	await d.close();
});

test("버전마다 들어온 사람: 하루에 한 사람은 한 번, 사람과 묶어 남기지 않는다", async () => {
	const count = async () => Object.fromEntries((await send("GET", "/v1/admin/live", ADMIN)).body.apps.map((a: { app: string; n: number }) => [a.app, a.n]));
	const before = (await count())["ios 3.1.4"] ?? 0;
	for (const device of ["version-device-0001", "version-device-0002", "version-device-0001"]) {
		const res = await send("POST", "/v1/auth/device", { "x-app": "ios/3.1.4" }, { device_id: device });
		await send("GET", "/v1/state", { authorization: `Bearer ${res.body.token}`, "x-app": "ios/3.1.4" });
	}
	assert.equal((await count())["ios 3.1.4"], before + 2);
	assert.deepEqual((await h.db.query<{ c: string }>("SELECT column_name AS c FROM information_schema.columns WHERE table_name = 'app_days' ORDER BY 1")).rows.map((r) => r.c), ["app", "day", "players"]);
});

test("준비 확인: DB 까지 닿을 때만 200, 끄는 중이면 503. 점검 중에도 열려 있다", async () => {
	assert.deepEqual([(await send("GET", "/v1/ready")).status, (await send("GET", "/v1/health")).body.ok], [200, true]);
	await send("POST", "/v1/admin/gate", ADMIN, { maintenance: true });
	for (const url of ["/v1/ready", "/v1/health", "/v1/live"]) assert.equal((await send("GET", url)).status, 200, url);
	await send("POST", "/v1/admin/gate", ADMIN, { maintenance: false });
});

test("DB 바꾸기: 둘이 함께 켜져도 파일마다 한 번만, 실패한 파일은 흔적이 없다", async () => {
	const db = await openDb("", "");
	const [a, b] = await Promise.all([migrate(db, MIGRATIONS), migrate(db, MIGRATIONS)]);
	const files = readdirSync(MIGRATIONS).filter((f) => f.endsWith(".sql")).sort();
	assert.deepEqual([...a, ...b].sort(), files);
	const dir = mkdtempSync(join(tmpdir(), "mig-"));
	writeFileSync(join(dir, "900_bad.sql"), "CREATE TABLE half (id int);\nSELECT nope FROM nowhere;");
	await assert.rejects(migrate(db, dir));
	assert.equal((await db.query("SELECT 1 FROM information_schema.tables WHERE table_name = 'half'")).rows.length, 0);
	await db.close();
});

test("DB 바꾸기: 뒤 번호(017)가 먼저 들어간 DB 에도 빠진 번호가 들어가고, 있던 지갑 · 강화는 그대로 (2026-12-25 운영 DB 의 모양)", async () => {
	const db = await openDb("", "");
	const dir = mkdtempSync(join(tmpdir(), "migrate-gap-"));
	const all = readdirSync(MIGRATIONS).filter((f) => f.endsWith(".sql")).sort();
	const early = all.filter((f) => f < "011" || f.startsWith("017"));
	for (const f of early) writeFileSync(join(dir, f), readFileSync(join(MIGRATIONS, f)));
	assert.deepEqual(await migrate(db, dir), early);
	const id = await createPlayer(db, "KR");
	await db.query("UPDATE wallets SET coins = 1234, gems = 56 WHERE player_id = $1", [id]);
	await db.query("INSERT INTO inventory (player_id, pool, item, count, level) VALUES ($1, 'character', 'swordsman', 3, 7)", [id]);
	assert.deepEqual(await migrate(db, MIGRATIONS), all.filter((f) => !early.includes(f)));
	const state = await loadState(db, id, "2026-12-25", new Date("2026-12-25T03:00:00Z"));
	assert.deepEqual([state.wallet, state.enhance.levels.character.swordsman, state.enhance.aura], [{ coins: 1234, gems: 56, claws: 0, scales: 0 }, 7, {}]);
	await db.close();
});

test("DB 를 바꾸는 파일은 옛 서버가 도는 동안에도 안전해야 한다 (늘리기만, 지우기 · 이름 바꾸기는 다음 배포에)", () => {
	const risky: [RegExp, string][] = [
		[/\bDROP\s+(TABLE|COLUMN)\b/i, "표 · 칸 지우기"],
		[/\bRENAME\b/i, "이름 바꾸기"],
		[/\bALTER\s+(COLUMN\s+)?\w+\s+(SET\s+DATA\s+)?TYPE\b/i, "칸의 형 바꾸기"],
		[/\bSET\s+NOT\s+NULL\b/i, "빈 값 막기"],
		[/\bADD\s+COLUMN\s+(?:(?!DEFAULT)[^,;])*\bNOT\s+NULL\b(?:(?!DEFAULT)[^,;])*(?=[,;])/i, "기본값 없는 NOT NULL 칸"],
	];
	const names = readdirSync(MIGRATIONS).filter((f) => f.endsWith(".sql"));
	assert.equal(new Set(names.map((f) => f.slice(0, 3))).size, names.length, "번호가 겹친다");
	for (const name of names) {
		const sql = readFileSync(join(MIGRATIONS, name), "utf-8");
		if (/^-- contract: \S/m.test(sql)) continue;
		const plain = sql.split("\n").filter((l) => !l.trim().startsWith("--")).join("\n");
		for (const [rule, what] of risky) assert.ok(!rule.test(plain), `${name}: ${what}. 옛 서버가 그 칸을 아직 쓴다 → 이번에는 늘리기만 하고, 다음 배포에서 "-- contract: 까닭" 을 적고 지운다 (docs/UPDATES.md)`);
	}
	assert.ok(risky[4][0].test("ALTER TABLE a ADD COLUMN b text NOT NULL;") && !risky[4][0].test("ALTER TABLE a ADD COLUMN b text NOT NULL DEFAULT '';"));
});
