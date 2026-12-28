// Google Play 결제: 구글에 묻고 · 지급하고 · 「받았다」 를 알리고 · 취소된 것을 거둔다. 구글은 흉내 낸 것이고, 서비스 계정의 서명은 진짜로 확인한다
import assert from "node:assert/strict";
import { generateKeyPairSync, verify } from "node:crypto";
import { after, before, beforeEach, describe, test } from "node:test";
import { makePlayStore, settleOwed } from "../src/google_play.ts";
import type { Ask } from "../src/outside.ts";
import { refundVoided } from "../src/refunds.ts";
import { harness, requestId, type Harness } from "./helpers.ts";

const APP = "kr.signpost.fivemin";
const pair = generateKeyPairSync("rsa", { modulusLength: 2048 });
const account = { client_email: "play@test.iam.gserviceaccount.com", private_key_id: "kid-1", private_key: pair.privateKey.export({ type: "pkcs8", format: "pem" }) };

interface Bought { item: string; state: string; test?: boolean; quantity?: number; acknowledged?: boolean; consumed?: boolean }
const shelf = new Map<string, Bought>();
let voided: string[] = [];
let asked: string[] = [];
let down = false;
let deaf = false;
let passes = 0;

const google: Ask = async (url, { method = "GET", bearer, form } = {}) => {
	if (down) throw new Error("offline");
	if (url === "https://oauth2.googleapis.com/token") {
		const [head, body, mark] = form!.assertion.split(".") as [string, string, string];
		assert.ok(verify("sha256", Buffer.from(`${head}.${body}`), pair.publicKey, Buffer.from(mark, "base64url")), "서비스 계정의 서명");
		assert.equal(JSON.parse(Buffer.from(body, "base64url").toString()).scope, "https://www.googleapis.com/auth/androidpublisher");
		return { status: 200, body: { access_token: `pass-${++passes}`, expires_in: 3600 } };
	}
	assert.equal(bearer, `pass-${passes}`);
	const path = url.slice(`https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${APP}/purchases/`.length);
	asked.push(`${method} ${path}`);
	if (path.startsWith("voidedpurchases")) {
		const second = path.includes("token=");
		return { status: 200, body: { voidedPurchases: voided.filter((_, i) => (i > 0) === second).map((purchaseToken) => ({ purchaseToken })), tokenPagination: second || voided.length < 2 ? undefined : { nextPageToken: "next/page" } } };
	}
	const found = /^products(?:v2\/|\/([^/]+)\/)tokens\/([^:]+)(?::(\w+))?$/.exec(path)!;
	const one = shelf.get(found[2]!);
	if (one === undefined) return { status: 404, body: {} };
	if (found[3] !== undefined) {
		assert.equal(found[1], `${APP}.${one.item}`);
		if (deaf) return { status: 503, body: {} };
		if (one.consumed) return { status: 400, body: { error: { message: "already" } } };
		one.acknowledged = true;
		one.consumed = found[3] === "consume";
		return { status: 204, body: {} };
	}
	return { status: 200, body: {
		productLineItem: [{ productId: `${APP}.${one.item}`, productOfferDetails: { quantity: one.quantity ?? 1, consumptionState: one.consumed ? "CONSUMPTION_STATE_CONSUMED" : "CONSUMPTION_STATE_YET_TO_BE_CONSUMED" } }],
		purchaseStateContext: { purchaseState: one.state }, testPurchaseContext: one.test ? { fopType: "TEST" } : undefined,
		purchaseCompletionTime: "2026-12-14T02:59:00Z", acknowledgementState: one.acknowledged ? "ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED" : "ACKNOWLEDGEMENT_STATE_PENDING",
	} };
};

let h: Harness;
const play = makePlayStore({ key: Buffer.from(JSON.stringify(account)).toString("base64"), app: APP, now: () => h?.clock.now ?? new Date("2026-12-14T03:00:00Z"), ask: google });
before(async () => { h = await harness({ allowTest: false, play }); });
after(async () => { await h.close(); });
beforeEach(() => { asked = []; voided = []; down = false; deaf = false; });

let serial = 0;
function sell(item: string, over: Partial<Bought> = {}): string {
	const token = `token-${String(++serial).padStart(20, "0")}.AO-J1_x`;
	shelf.set(token, { item, state: "PURCHASED", ...over });
	return token;
}
const guest = async () => (await h.call("POST", "/v1/auth/device", "", { device_id: `google-device-${String(++serial).padStart(16, "0")}` })).body.token as string;
const buy = (who: string, item: string, receipt: string, id = requestId()) => h.call("POST", "/v1/shop/buy", who, { request_id: id, item_id: item, store: "google", receipt });
const restore = (who: string, receipts: string[]) => h.call("POST", "/v1/shop/restore", who, { request_id: requestId(), store: "google", receipts });
const state = async (who: string) => (await h.call("GET", "/v1/state", who)).body.state;
const gems = async (who: string) => Number((await state(who)).wallet.gems);
const owed = async () => (await h.db.query("SELECT 1 FROM google_unsettled")).rows.length;
const settle = () => settleOwed(h.db, play, h.data, `${APP}.`, h.clock.now);
const told = async () => { for (let i = 0; i < 100 && (await owed()) > 0; i++) await new Promise((done) => setTimeout(done, 10)); };

describe("사기", () => {
	test("구글에 물어 확인하고 지급한 뒤 「썼다」 를 알린다. 같은 구매는 누구에게도 다시 주지 않는다", async () => {
		const [a, b] = [await guest(), await guest()];
		const token = sell("gems_300");
		assert.equal((await buy(a, "gems_300", token)).status, 200);
		assert.equal(await gems(a), 330);
		await told();
		assert.deepEqual([shelf.get(token)!.acknowledged, shelf.get(token)!.consumed], [true, true], "다시 살 수 있게");
		assert.equal((await buy(a, "gems_300", token)).body.error, "receipt_used");
		assert.equal((await buy(b, "gems_300", token)).body.error, "receipt_used");
		assert.equal(await gems(b), 0);
		assert.equal((await h.db.query("SELECT 1 FROM purchases WHERE store = 'google' AND store_tx = $1", [token])).rows.length, 1);
	});

	test("한 번만 사는 것은 「받았다」 만 알린다 (써 버리면 복원할 수 없다)", async () => {
		const a = await guest();
		const token = sell("vip");
		assert.equal((await buy(a, "vip", token)).status, 200);
		await told();
		assert.deepEqual([shelf.get(token)!.acknowledged, shelf.get(token)!.consumed], [true, false]);
		assert.deepEqual((await state(a)).shop.perks.sort(), ["no_ads", "speed_x2"]);
	});

	test("없는 구매 · 다른 상품 · 여러 개 · 이상한 번호 · 취소한 것 · 승인을 기다리는 것은 주지 않고, 구글에도 알리지 않는다", async () => {
		const a = await guest();
		assert.equal((await buy(a, "gems_300", "token-nobody-has-this-one")).body.error, "bad_receipt");
		assert.equal((await buy(a, "gems_6500", sell("gems_60"))).body.error, "bad_receipt");
		assert.equal((await buy(a, "gems_60", sell("gems_60", { quantity: 5 }))).body.error, "bad_receipt");
		assert.equal((await buy(a, "gems_60", sell("nothing_like_this"))).body.error, "bad_receipt");
		const before = asked.length;
		assert.equal((await buy(a, "gems_60", "../../../orders/GPA.1?x=1234567")).body.error, "bad_receipt");
		assert.equal(asked.length, before, "주소에 끼워 넣을 수 있는 글자는 구글에 묻지도 않는다");
		assert.equal((await buy(a, "gems_60", sell("gems_60", { state: "CANCELLED" }))).body.error, "refunded");
		assert.equal((await buy(a, "gems_60", sell("gems_60", { state: "PENDING" }))).body.error, "pay_pending");
		assert.equal(await gems(a), 0);
		assert.equal(await owed(), 0);
		assert.ok(!asked.some((one) => one.startsWith("POST")));
	});

	test("로그인하지 않은 사람의 번호로는 구글에 묻지 않는다", async () => {
		assert.equal((await buy("nobody", "gems_60", sell("gems_60"))).status, 401);
		assert.equal((await restore("nobody", [sell("vip")])).status, 401);
		assert.deepEqual(asked, []);
	});

	test("구글이 답하지 않으면 거절이 아니라 5xx (게임이 들고 있다가 다시 보낸다)", async () => {
		const a = await guest();
		const token = sell("gems_60");
		down = true;
		assert.equal((await buy(a, "gems_60", token)).status, 500);
		down = false;
		assert.equal((await buy(a, "gems_60", token)).status, 200);
		assert.equal(await gems(a), 60);
	});

	test("「받았다」 가 구글에 닿지 않으면 적어 두었다가 다시 알린다. 폰이 먼저 알렸으면 그것으로 끝", async () => {
		const a = await guest();
		const token = sell("gems_60");
		deaf = true;
		assert.equal((await buy(a, "gems_60", token)).status, 200);
		await assert.rejects(settle(), /알리지 못했다.*503/, "조용히 넘어가면 권한이 모자란 것을 아무도 모른다");
		assert.equal(await owed(), 1);
		deaf = false;
		Object.assign(shelf.get(token)!, { acknowledged: true, consumed: true });
		assert.equal(await settle(), 1);
		assert.equal(await owed(), 0);
	});

	test("지급한 뒤 답을 못 받고 꺼진 앱이 같은 구매를 다시 내밀면 「이미 받은 거래」 (폰이 닫는다). 다른 구매면 「품절」", async () => {
		const a = await guest();
		const token = sell("vip");
		assert.equal((await buy(a, "vip", token)).status, 200);
		assert.equal((await buy(a, "vip", token)).body.error, "receipt_used");
		assert.equal((await buy(a, "vip", sell("vip"))).body.error, "sold_out");
		await told();
	});

	test("끝내 알리지 못한 것은 그만두되 기록에 남긴다", async () => {
		await h.db.query("INSERT INTO google_unsettled (token, item_id, created_at) VALUES ('token-forgotten-long-ago', 'gems_60', $1)", [new Date(h.clock.now.getTime() - 40 * 86400_000)]);
		await assert.rejects(settle(), /1건은 30일/);
		assert.equal(await owed(), 0);
	});

	test("라이선스 테스터의 구매는 지급하되 매출 이름이 다르고 횟수가 있다", async () => {
		const a = await guest();
		const max = Number((h.data.balance.shop as { sandbox_max: number }).sandbox_max);
		for (let i = 0; i < max; i++) assert.equal((await buy(a, "gems_60", sell("gems_60", { test: true }))).status, 200);
		assert.equal((await buy(a, "gems_60", sell("gems_60", { test: true }))).body.error, "sold_out");
		assert.equal((await h.db.query("SELECT 1 FROM purchases WHERE store = 'google_sandbox'")).rows.length, max);
	});

	test("열쇠가 없는 서버는 501 (되풀이하지 않는다)", async () => {
		const closed = makePlayStore({ key: "", app: APP, now: () => new Date() });
		assert.equal(closed.ready, false);
		await assert.rejects(closed.find("x"), /store_unavailable/);
		assert.deepEqual([await closed.settle("x", "x", true), await closed.voided(0)], [false, []]);
		assert.equal(makePlayStore({ key: "잘못 붙여 넣은 열쇠", app: APP, now: () => new Date() }).ready, false, "서버는 켜진다");
	});
});

describe("복원과 환불", () => {
	test("새 계정에서 한 번만 사는 것은 돌아오고, 돈만 낸 것은 구매로 보내게 알려 준다", async () => {
		const [a, b] = [await guest(), await guest()];
		const [vip, pack] = [sell("vip"), sell("starter")];
		await buy(a, "vip", vip);
		const res = await restore(b, ["token-nobody-has-this-one", vip, sell("gems_60", { state: "PENDING" }), pack]);
		assert.deepEqual([res.body.restored, res.body.unclaimed], [["vip"], ["starter"]]);
		assert.deepEqual((await state(b)).shop.perks.sort(), ["no_ads", "speed_x2"]);
	});

	test("환불 목록을 끝까지 읽어 준 것을 거둔다. 복원한 계정의 것도, 되풀이해도 한 번만", async () => {
		const [a, b] = [await guest(), await guest()];
		const [vip, stones] = [sell("vip"), sell("gems_300")];
		await buy(a, "vip", vip);
		await buy(a, "gems_300", stones);
		await restore(b, [vip]);
		voided = ["token-of-someone-elses-app", vip, stones];
		const round = () => refundVoided(h.db, h.data, play, h.clock.now.getTime() - 86400_000, h.clock.now);
		assert.equal(await round(), 3);
		assert.equal(await round(), 0);
		assert.equal(await gems(a), 0);
		assert.deepEqual([(await state(a)).shop.perks, (await state(b)).shop.perks], [[], []]);
		assert.ok(asked.some((one) => one.endsWith("token=next%2Fpage")));
		shelf.get(vip)!.state = "CANCELLED";
		assert.deepEqual((await restore(b, [vip])).body.restored, [], "환불한 것은 복원되지 않는다");
		assert.equal((await buy(a, "vip", sell("vip"))).status, 200, "다시 살 수 있다");
	});
});
