// 문 (src/gate.ts): 점검 · 옛 버전 막기 · 지나가는 길 · 운영자 값 검사 · 막힌 사이의 전투 결과가 나중에 들어가는지.
import assert from "node:assert/strict";
import { after, before, beforeEach, test } from "node:test";
import { older, outdated } from "../src/gate.ts";
import { harness, requestId, type Harness } from "./helpers.ts";

let h: Harness;
const ADMIN = { "x-admin-key": "test-admin-key" };
const set = async (payload: object, headers: Record<string, string> = ADMIN) => {
	const res = await h.app.inject({ method: "POST", url: "/v1/admin/gate", headers, payload });
	return { status: res.statusCode, body: res.json() };
};
const ask = async (token: string, app?: string) => {
	const res = await h.app.inject({ method: "GET", url: "/v1/state", headers: { authorization: `Bearer ${token}`, ...(app === undefined ? {} : { "x-app": app }) } });
	return { status: res.statusCode, body: res.json() };
};

before(async () => { h = await harness(); });
after(async () => { await h.close(); });
beforeEach(async () => { await set({ maintenance: false, min_android: "", min_ios: "" }); });

test("버전 비교: 자리마다 숫자로 (1.10 > 1.9), 빠진 자리는 0", () => {
	for (const [a, b, want] of [["1.9", "1.10", true], ["1.10", "1.9", false], ["1.0", "1.0.0", false], ["0.1.0", "0.1.1", true], ["2", "1.9.9", false]] as const) assert.equal(older(a, b), want, `${a} < ${b}`);
});

test("옛 버전 막기: 기기마다 따로, 머리글이 없는 옛 앱은 하나라도 정했으면 막고, PC 는 막지 않는다", () => {
	const gate = { min_android: "1.2.0", min_ios: "" };
	for (const [app, want] of [["android/1.1.9", true], ["android/1.2.0", false], ["android/1.10", false], ["ios/0.1", false], ["windows/0.1.0", false], [undefined, true], ["android/x", true]] as const) assert.equal(outdated(app, gate), want, String(app));
	assert.equal(outdated(undefined, { min_android: "", min_ios: "" }), false);
});

test("정한 버전보다 낮으면 426, 같거나 높으면 그대로", async () => {
	const me = await h.login();
	assert.equal((await ask(me.token)).status, 200);
	assert.equal((await set({ min_android: "0.2.0" })).body.min_android, "0.2.0");
	const old = await ask(me.token, "android/0.1.0");
	assert.deepEqual([old.status, old.body], [426, { error: "update_required" }]);
	assert.equal((await ask(me.token, "android/0.2.0")).status, 200);
	assert.equal((await ask(me.token, "ios/0.1.0")).status, 200);
	for (const url of ["/v1/account/apple/notify", "/v1/shop/apple/notify"]) assert.equal((await h.app.inject({ method: "POST", url, payload: {} })).statusCode, 400, `Apple 의 알림에는 앱 버전이 없다: ${url}`);
});

test("점검: 게임 요청은 503 과 예상 시각, 상태 확인 · 운영자 · 로그인 회사가 부르는 길은 열려 있다", async () => {
	const me = await h.login();
	const until = new Date(h.clock.now.getTime() + 3600_000).toISOString();
	assert.equal((await set({ maintenance: true, until })).body.until, until);
	const shut = await ask(me.token, "android/9.9.9");
	assert.deepEqual([shut.status, shut.body], [503, { error: "maintenance", until }]);
	assert.equal((await h.call("POST", "/v1/auth/device", "", { device_id: "gate-new-device" })).status, 503);
	assert.equal((await h.call("GET", "/v1/health", "")).status, 200);
	assert.equal((await h.app.inject({ method: "GET", url: "/admin" })).statusCode, 200);
	assert.equal((await h.app.inject({ method: "GET", url: "/v1/admin/stats", headers: ADMIN })).statusCode, 200);
	assert.notEqual((await h.app.inject({ method: "GET", url: "/v1/account/google/callback?state=x" })).statusCode, 503);
	for (const url of ["/v1/account/apple/notify", "/v1/shop/apple/notify"]) assert.equal((await h.app.inject({ method: "POST", url, payload: {} })).statusCode, 400, url);
	// 예상 시각이 지나도 저절로 열리지 않는다
	h.clock.now = new Date(h.clock.now.getTime() + 2 * 3600_000);
	assert.equal((await ask(me.token)).status, 503);
	const open = await set({ maintenance: false });
	assert.deepEqual([open.body.maintenance, open.body.until], [false, null]);
	assert.equal((await ask(me.token)).status, 200);
});

test("점검 사이에 끝난 판은 문이 열린 뒤 같은 요청으로 받아 준다", async () => {
	const me = await h.login();
	const battle = await h.call("POST", "/v1/battle/start", me.token, { stage_id: Object.keys(h.data.stages)[0], mode: "story" });
	assert.equal(battle.status, 200);
	h.clock.now = new Date(h.clock.now.getTime() + 310_000);
	const report = { battle_id: battle.body.battle_id, victory: true, survived_sec: 300, kills: 50, gold_earned: 200, circle_ratio: 1, request_id: requestId() };
	await set({ maintenance: true });
	assert.equal((await h.call("POST", "/v1/battle/report", me.token, report)).status, 503);
	h.clock.now = new Date(h.clock.now.getTime() + 1800_000);
	await set({ maintenance: false });
	const late = await h.call("POST", "/v1/battle/report", me.token, report);
	assert.deepEqual([late.status, late.body.first_clear], [200, true]);
});

test("운영자만, 바른 값만: 틀린 값은 아무것도 바꾸지 않는다", async () => {
	assert.equal((await set({ maintenance: true }, {})).status, 401);
	const past = new Date(h.clock.now.getTime() - 1000).toISOString();
	for (const bad of [{ maintenance: "yes" }, { min_android: "latest" }, { min_ios: 1 }, { maintenance: true, until: "soon" }, { maintenance: true, until: past }]) assert.equal((await set(bad)).status, 400, JSON.stringify(bad));
	const now = await h.app.inject({ method: "GET", url: "/v1/admin/gate", headers: ADMIN });
	assert.deepEqual(now.json(), { maintenance: false, from: null, until: null, min_android: "", min_ios: "", latest_android: "", latest_ios: "" });
});
