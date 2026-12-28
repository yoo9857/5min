// App Store 결제: 증명서 확인 · 지급 · 복원 · 환불. 가짜 뿌리로 서명한 증명서를 쓰고, 진짜 뿌리로는 그것이 모두 거절되는지도 본다
import assert from "node:assert/strict";
import { createPrivateKey, sign, X509Certificate } from "node:crypto";
import { readFileSync } from "node:fs";
import { after, before, describe, test } from "node:test";
import { APPLE_ROOT, readSigned } from "../src/apple_receipt.ts";
import { harness, requestId, type Harness } from "./helpers.ts";

const chain = JSON.parse(readFileSync(new URL("./fixtures/apple_chain.json", import.meta.url), "utf8")) as Record<string, string>;
const ROOT = new X509Certificate(Buffer.from(chain.root!, "base64")).fingerprint256;
const DAY = Date.parse("2027-01-05T00:00:00Z");
const b64 = (value: unknown) => Buffer.from(JSON.stringify(value)).toString("base64url");

function seal(claims: object, opts: { key?: string; x5c?: string[]; alg?: string } = {}): string {
	const text = `${b64({ alg: opts.alg ?? "ES256", x5c: opts.x5c ?? [chain.leaf, chain.middle, chain.root] })}.${b64({ signedDate: DAY, ...claims })}`;
	const key = createPrivateKey({ key: Buffer.from(opts.key ?? chain.leafKey!, "base64"), format: "der", type: "pkcs8" });
	return `${text}.${sign("sha256", Buffer.from(text), { key, dsaEncoding: "ieee-p1363" }).toString("base64url")}`;
}

let serial = 1000;
const deal = (item: string, over: object = {}) => {
	const id = String(++serial);
	return { transactionId: id, originalTransactionId: id, bundleId: "kr.signpost.fivemin", productId: `kr.signpost.fivemin.${item}`, environment: "Production", price: 5900000, currency: "KRW", ...over };
};

let h: Harness;
before(async () => { h = await harness({ allowTest: false, appleRoot: ROOT }); });
after(async () => { await h.close(); });

let guests = 0;
const guest = async () => (await h.call("POST", "/v1/auth/device", "", { device_id: `apple-device-${String(++guests).padStart(16, "0")}` })).body.token as string;
const buy = (token: string, item: string, receipt: string) => h.call("POST", "/v1/shop/buy", token, { request_id: requestId(), item_id: item, store: "apple", receipt });
const restore = (token: string, receipts: string[]) => h.call("POST", "/v1/shop/restore", token, { request_id: requestId(), receipts });
const notify = (kind: string, claims: object) => h.call("POST", "/v1/shop/apple/notify", "", { signedPayload: seal({ notificationType: kind, data: { signedTransactionInfo: seal(claims) } }) });
const gems = async (token: string) => Number((await h.call("GET", "/v1/state", token)).body.state.wallet.gems);
const perks = async (token: string) => (await h.call("GET", "/v1/state", token)).body.state.shop.perks as string[];

describe("증명서", () => {
	test("서명 · 인증서 줄 · 쓰임새 · 뿌리 가운데 하나라도 어긋나면 받지 않는다", () => {
		const good = seal(deal("gems_300"));
		assert.equal(readSigned(good, ROOT).bundleId, "kr.signpost.fivemin");
		const [head, body, mark] = good.split(".") as [string, string, string];
		const forged = b64({ ...JSON.parse(Buffer.from(body, "base64url").toString()), productId: "kr.signpost.fivemin.gems_6500" });
		const cases: Record<string, string> = {
			"내용을 바꿈": `${head}.${forged}.${mark}`,
			"다른 열쇠": seal(deal("gems_300"), { key: chain.otherKey }),
			"영수증용이 아닌 잎": seal(deal("gems_300"), { x5c: [chain.plain!, chain.middle!, chain.root!] }),
			"중간이 빠짐": seal(deal("gems_300"), { x5c: [chain.leaf!, chain.root!, chain.root!] }),
			"서명 방식을 none 으로": seal(deal("gems_300"), { alg: "none" }),
			"인증서가 태어나기 전에 서명": seal({ ...deal("gems_300"), signedDate: Date.parse("2001-01-01") }),
			"글이 아님": "a.b.c",
		};
		for (const [why, jws] of Object.entries(cases)) assert.throws(() => readSigned(jws, ROOT), /bad_receipt/, why);
		assert.throws(() => readSigned(good, APPLE_ROOT), /bad_receipt/, "진짜 뿌리로는 가짜를 받지 않는다");
	});
});

describe("사기", () => {
	test("한 번 지급하고, 낸 돈을 적고, 같은 증명서는 누구에게도 다시 주지 않는다", async () => {
		const a = await guest();
		const b = await guest();
		const paid = seal(deal("gems_300"));
		assert.equal((await buy(a, "gems_300", paid)).status, 200);
		assert.equal(await gems(a), 330);
		const row = (await h.db.query<{ paid_milli: string; paid_currency: string; store: string }>("SELECT paid_milli, paid_currency, store FROM purchases")).rows[0]!;
		assert.deepEqual([Number(row.paid_milli), row.paid_currency, row.store], [5900000, "KRW", "apple"]);
		assert.equal((await buy(a, "gems_300", paid)).body.error, "receipt_used");
		assert.equal((await buy(b, "gems_300", paid)).body.error, "receipt_used");
		assert.equal(await gems(b), 0);
	});

	test("싼 것의 증명서로 비싼 것을, 남의 앱 것으로, 환불한 것으로 살 수 없다", async () => {
		const a = await guest();
		assert.equal((await buy(a, "gems_6500", seal(deal("gems_60")))).body.error, "bad_receipt");
		assert.equal((await buy(a, "gems_60", seal(deal("gems_60", { bundleId: "com.other.game" })))).body.error, "bad_receipt");
		assert.equal((await buy(a, "gems_60", seal(deal("gems_60", { environment: "Xcode" })))).body.error, "bad_receipt");
		assert.equal((await buy(a, "gems_60", seal(deal("gems_60", { revocationDate: DAY })))).body.error, "refunded");
		assert.equal(await gems(a), 0);
	});

	test("계정을 지우고 새로 만들어 같은 증명서를 내도 보석을 또 받지 못한다", async () => {
		const a = await guest();
		const paid = seal(deal("gems_300"));
		await buy(a, "gems_300", paid);
		assert.equal((await h.call("DELETE", "/v1/account", a, { confirm: "DELETE" })).status, 200);
		const again = await guest();
		assert.equal((await buy(again, "gems_300", paid)).body.error, "receipt_used");
		assert.equal(await gems(again), 0);
	});

	test("심사관의 샌드박스 결제는 지급하되 매출 이름이 다르다", async () => {
		const a = await guest();
		assert.equal((await buy(a, "gems_60", seal(deal("gems_60", { environment: "Sandbox" })))).status, 200);
		assert.equal(await gems(a), 60);
		assert.equal((await h.db.query("SELECT 1 FROM purchases WHERE store = 'apple_sandbox'")).rows.length, 1);
	});
});

describe("복원과 환불", () => {
	test("새 계정에서 평생 혜택과 물건은 돌아오고 재화는 다시 주지 않는다", async () => {
		const a = await guest();
		const vip = seal(deal("vip"));
		const pack = seal(deal("starter"));
		await buy(a, "vip", vip);
		await buy(a, "starter", pack);
		assert.equal(await gems(a), 300);
		const b = await guest();
		const res = await restore(b, [vip, pack, seal(deal("gems_300"))]);
		assert.deepEqual(res.body.restored.sort(), ["starter", "vip"]);
		assert.deepEqual((await perks(b)).sort(), ["no_ads", "speed_x2"]);
		assert.equal(await gems(b), 0);
		assert.equal((await buy(b, "vip", seal(deal("vip")))).body.error, "sold_out");
		assert.deepEqual((await restore(b, [vip])).body.restored, ["vip"]);
		const count = await h.db.query("SELECT 1 FROM purchases WHERE item_id = 'vip' AND pay = 'restore'");
		assert.equal(count.rows.length, 1, "되풀이해도 한 줄");
	});

	test("환불하기 전에 받아 둔 증명서로는 되살리지 못하고, 한 번 산 것을 나눠 쓰는 계정 수는 정해져 있다", async () => {
		const a = await guest();
		const sold = deal("vip");
		await buy(a, "vip", seal(sold));
		h.clock.now = new Date(Math.max(h.clock.now.getTime(), DAY + 3600_000));
		await notify("REFUND", sold);
		const b = await guest();
		for (const who of [a, b]) {
			assert.deepEqual((await restore(who, [seal(sold)])).body.restored, []);
			assert.deepEqual(await perks(who), []);
		}
		const shared = deal("vip");
		await buy(await guest(), "vip", seal(shared));
		const got = [];
		for (let i = 0; i < 6; i++) got.push((await restore(await guest(), [seal(shared)])).body.restored.length);
		assert.deepEqual(got, [1, 1, 1, 1, 0, 0], "산 계정까지 다섯");
	});

	test("환불한 것을 다시 샀는데 처음 거래 번호가 그대로여도 지급한다. 같은 증명서로 두 번은 안 된다", async () => {
		const a = await guest();
		const first = deal("vip");
		await buy(a, "vip", seal(first));
		h.clock.now = new Date(Math.max(h.clock.now.getTime(), DAY + 3600_000));
		await notify("REFUND", first);
		const again = deal("vip", { originalTransactionId: first.transactionId, purchaseDate: h.clock.now.getTime() + 1000 });
		assert.equal((await buy(a, "vip", seal(deal("vip", { originalTransactionId: first.transactionId, purchaseDate: DAY - 1000 })))).body.error, "receipt_used", "환불하기 전의 거래");
		assert.equal((await buy(a, "vip", seal(again))).status, 200);
		assert.deepEqual((await perks(a)).sort(), ["no_ads", "speed_x2"]);
		assert.equal((await buy(await guest(), "vip", seal(again))).body.error, "receipt_used");
		await notify("REFUND", again);
		assert.deepEqual(await perks(a), []);
	});

	test("복원 때 이미 갖고 있어 받지 않은 용사는 환불해도 거두지 않는다", async () => {
		const a = await guest();
		const b = await guest();
		const heroes = deal("hero_bundle");
		(h.data.balance.gacha as Record<string, unknown>).own_everything = false;
		await buy(a, "hero_bundle", seal(heroes));
		const knights = async (token: string) => Number((await h.call("GET", "/v1/state", token)).body.state.gacha.owned.character?.knight ?? 0);
		await h.db.query("INSERT INTO inventory (player_id, pool, item, count) SELECT id, 'character', 'knight', 1 FROM players ORDER BY created_at DESC LIMIT 1");
		assert.equal(await knights(b), 1);
		assert.deepEqual((await restore(b, [seal(heroes)])).body.restored, ["hero_bundle"]);
		await notify("REFUND", heroes);
		assert.equal(await knights(a), 0);
		assert.equal(await knights(b), 1, "뽑아서 얻은 용사는 남는다");
	});

	test("돈이 들지 않는 샌드박스 결제는 한 계정이 받을 수 있는 횟수가 있다", async () => {
		const a = await guest();
		const start = await gems(a);
		const max = Number((h.data.balance.shop as { apple: { sandbox_max: number } }).apple.sandbox_max);
		for (let i = 0; i < max; i++) assert.equal((await buy(a, "gems_300", seal(deal("gems_300", { environment: "Sandbox" })))).status, 200);
		assert.equal((await buy(a, "gems_300", seal(deal("gems_300", { environment: "Sandbox" })))).body.error, "sold_out");
		assert.equal(await gems(a), start + 330 * max);
		assert.equal((await buy(a, "gems_300", seal(deal("gems_300")))).status, 200, "진짜 결제는 막지 않는다");
	});

	test("돈만 내고 지급되지 않은 것은 복원이 아니라 구매로 보내게 알려 준다", async () => {
		const a = await guest();
		const pack = seal(deal("starter"));
		const res = await restore(a, [pack]);
		assert.deepEqual([res.body.restored, res.body.unclaimed], [[], ["starter"]]);
		assert.equal((await buy(a, "starter", pack)).status, 200);
		assert.equal(await gems(a), 300);
	});

	test("환불하면 혜택을 거두고 다시 살 수 있다. 환불을 되돌리면 돌아온다", async () => {
		const a = await guest();
		const sold = deal("vip");
		await buy(a, "vip", seal(sold));
		assert.equal((await notify("REFUND", sold)).status, 200);
		assert.deepEqual(await perks(a), []);
		await notify("REFUND_REVERSED", sold);
		assert.deepEqual((await perks(a)).sort(), ["no_ads", "speed_x2"]);
		await notify("REFUND", sold);
		assert.equal((await buy(a, "vip", seal(deal("vip")))).status, 200);
	});

	test("환불하면 준 보석을 남은 만큼 거두고 (0 아래로는 안 내려간다), 되돌리면 거둔 만큼만. 같은 알림이 두 번 와도 한 번", async () => {
		const a = await guest();
		const start = await gems(a);
		const one = deal("gems_300");
		const two = deal("gems_300");
		await buy(a, "gems_300", seal(one));
		await buy(a, "gems_300", seal(two));
		assert.equal(await gems(a), start + 660);
		await notify("REFUND", one);
		await notify("REFUND", one);
		assert.equal(await gems(a), start + 330, "하나만 거둔다");
		await h.db.query("UPDATE wallets SET gems = 100 WHERE player_id = (SELECT player_id FROM purchases WHERE store_tx = $1)", [two.transactionId]);
		await notify("REFUND", two);
		assert.equal(await gems(a), 0, "쓴 것은 못 거두고 남은 100 만");
		await notify("REFUND_REVERSED", two);
		await notify("REFUND_REVERSED", two);
		assert.equal(await gems(a), 100);
	});

	test("환불하면 묶음의 용사 · 뽑기권도 거두고, 되돌리면 돌아온다", async () => {
		const a = await guest();
		const state = async () => (await h.call("GET", "/v1/state", a)).body.state.gacha as { owned: Record<string, Record<string, number>>; tickets: Record<string, number> };
		const heroes = deal("hero_bundle");
		const tickets = deal("hero_tickets");
		await buy(a, "hero_bundle", seal(heroes));
		await buy(a, "hero_tickets", seal(tickets));
		assert.equal((await state()).owned.character!.knight, 1);
		assert.equal((await state()).tickets.character, 10);
		await notify("REFUND", heroes);
		await notify("REFUND", tickets);
		assert.ok(!((await state()).owned.character?.knight));
		assert.ok(!((await state()).tickets.character));
		await notify("REFUND_REVERSED", heroes);
		await notify("REFUND_REVERSED", tickets);
		assert.equal((await state()).owned.character!.knight, 1);
		assert.equal((await state()).tickets.character, 10);
	});

	test("Apple 이 서명하지 않은 알림은 받지 않는다", async () => {
		const sold = deal("vip");
		const fake = seal({ notificationType: "REFUND", data: { signedTransactionInfo: seal(sold) } }, { key: chain.otherKey });
		assert.equal((await h.call("POST", "/v1/shop/apple/notify", "", { signedPayload: fake })).body.error, "bad_receipt");
	});
});
