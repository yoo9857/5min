// Apple 로그인 끊기 (src/apple_login.ts, 지침 5.1.1): 서명한 열쇠 · 로그인 때 값 받기 · 계정 삭제 / 연결 해제 때 끊기 · Apple 이 답하지 않으면 다시
import assert from "node:assert/strict";
import { createHash, createPublicKey, generateKeyPairSync, verify } from "node:crypto";
import { after, before, describe, test } from "node:test";
import { flushRevocations, makeAppleLogin } from "../src/apple_login.ts";
import { harness, signJwt, type Harness } from "./helpers.ts";

const pair = generateKeyPairSync("ec", { namedCurve: "P-256" });
const pem = pair.privateKey.export({ type: "pkcs8", format: "pem" }).toString();
const APPLE = "kr.signpost.fivemin";
const sent: { url: string; form: Record<string, string> }[] = [];
let down = false;
let h: Harness;
const now = () => h?.clock.now ?? new Date("2026-12-14T03:00:00Z");
const apple = makeAppleLogin({ teamId: "TEAM", keyId: "KEY", key: Buffer.from(pem).toString("base64"), clientId: APPLE, now, send: async (url, form) => {
	sent.push({ url, form });
	if (down) throw new Error("offline");
	return url.endsWith("/token") ? { status: form.code === "good" ? 200 : 400, body: { refresh_token: `refresh-${sent.length}` } } : { status: 200, body: {} };
} });

before(async () => { h = await harness({ apple, data: (d) => { (d.balance.account as Record<string, unknown>).apple_audiences = [APPLE]; } }); });
after(async () => { await h.close(); });

async function linked(subject: string, code: string) {
	const device = `device-${subject}-0000`;
	const p = await h.login(device);
	const nonce = (await h.call("POST", "/v1/account/nonce", p.token)).body.nonce as string;
	const sec = Math.floor(now().getTime() / 1000);
	const token = signJwt({ iss: "https://appleid.apple.com", aud: APPLE, sub: subject, exp: sec + 600, iat: sec, nonce: createHash("sha256").update(nonce).digest("hex") });
	const res = await h.call("POST", "/v1/account/link", p.token, { provider: "apple", token, device_id: device, code });
	assert.equal(res.body.result, "linked", JSON.stringify(res.body));
	return p;
}
const refresh = async (subject: string) => (await h.db.query<{ apple_refresh: string | null }>("SELECT apple_refresh FROM identities WHERE subject = $1", [subject])).rows[0]?.apple_refresh;
const waiting = async () => (await h.db.query("SELECT 1 FROM apple_revocations")).rows.length;
const revoked = () => sent.filter((s) => s.url.endsWith("/revoke")).map((s) => s.form.token);

describe("Apple 로그인 끊기", () => {
	test("우리 열쇠로 서명한 청 (ES256, 5분, 앱 이름)", async () => {
		await linked("sub-a", "good");
		const jwt = sent[0].form.client_secret.split(".");
		const claims = JSON.parse(Buffer.from(jwt[1], "base64url").toString());
		assert.deepEqual([claims.iss, claims.sub, claims.aud, claims.exp - claims.iat], ["TEAM", APPLE, "https://appleid.apple.com", 300]);
		assert.equal(JSON.parse(Buffer.from(jwt[0], "base64url").toString()).kid, "KEY");
		assert.ok(verify("sha256", Buffer.from(`${jwt[0]}.${jwt[1]}`), { key: createPublicKey(pair.publicKey.export({ type: "spki", format: "pem" }).toString()), dsaEncoding: "ieee-p1363" }, Buffer.from(jwt[2], "base64url")));
		assert.equal(await refresh("sub-a"), "refresh-1");
	});

	test("코드가 틀려도 로그인은 된다 (끊을 값만 없다)", async () => {
		const p = await linked("sub-b", "expired");
		assert.equal(await refresh("sub-b"), null);
		assert.equal((await h.call("DELETE", "/v1/account", p.token, { confirm: "DELETE" })).status, 200);
		assert.equal(await waiting(), 0);
	});

	test("계정 삭제 · 연결 해제 → 바로 끊는다", async () => {
		const a = await linked("sub-c", "good"), key = await refresh("sub-c");
		assert.equal((await h.call("DELETE", "/v1/account", a.token, { confirm: "DELETE" })).status, 200);
		assert.ok(revoked().includes(key as string));
		const b = await linked("sub-d", "good"), other = await refresh("sub-d");
		assert.equal((await h.call("POST", "/v1/account/unlink", b.token, { provider: "apple", force: true })).status, 200);
		assert.ok(revoked().includes(other as string));
		assert.equal(await waiting(), 0);
	});

	test("Apple 이 답하지 않아도 계정은 지워지고, 나중에 다시 끊는다", async () => {
		const p = await linked("sub-e", "good"), key = await refresh("sub-e");
		down = true;
		assert.equal((await h.call("DELETE", "/v1/account", p.token, { confirm: "DELETE" })).status, 200);
		assert.equal(await waiting(), 1);
		down = false;
		assert.equal(await flushRevocations(h.db, apple), 1);
		assert.ok(revoked().includes(key as string));
		assert.equal(await waiting(), 0);
	});

	test("열쇠가 없는 서버: 로그인도 삭제도 되고 Apple 에 묻지 않는다", async () => {
		const none = makeAppleLogin({ teamId: "", keyId: "", key: "", clientId: APPLE, now });
		assert.deepEqual([none.ready, await none.exchange("good"), await flushRevocations(h.db, none)], [false, "", 0]);
	});
});
