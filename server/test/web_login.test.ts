// Google 웹 로그인 (web_login.ts): start → 브라우저가 callback → 게임이 poll → link
import assert from "node:assert/strict";
import { after, before, describe, test } from "node:test";
import { harness, signJwt, type Harness } from "./helpers.ts";

const CLIENT = "1234-web.apps.googleusercontent.com";

describe("Google 웹 로그인", () => {
	let h: Harness;
	let off: Harness;
	const forms: Record<string, string>[] = [];
	let reply: () => { id_token?: string; error?: string } = () => ({});
	before(async () => {
		h = await harness({
			allowTestLogin: false,
			webLogin: {
				clientSecret: "secret",
				publicUrl: "https://api.example.com/",
				exchange: async (form) => {
					forms.push(form);
					return reply();
				},
			},
			data: (d) => {
				const account = d.balance.account as Record<string, unknown>;
				account.google_audiences = [CLIENT];
				account.google_server_client_id = CLIENT;
			},
		});
		off = await harness({ allowTestLogin: false });
	});
	after(async () => {
		await h.close();
		await off.close();
	});
	const nowSec = () => Math.floor(h.clock.now.getTime() / 1000);
	const callback = (query: string) => h.app.inject({ method: "GET", url: `/v1/account/google/callback?${query}`, headers: { "accept-language": "ko-KR" } });

	test("설정이 없으면 login_unavailable", async () => {
		const s = await off.login();
		const r = await off.call("POST", "/v1/account/google/start", s.token);
		assert.equal(r.status, 501);
		assert.equal(r.body.error, "login_unavailable");
	});

	test("start → callback → poll → link: 같은 Google 계정이 연결된다", async () => {
		const device = "web-login-device-abcdefgh";
		const s = await h.login(device);
		const start = await h.call("POST", "/v1/account/google/start", s.token);
		assert.equal(start.status, 200);
		const url = new URL(start.body.url);
		assert.equal(url.searchParams.get("client_id"), CLIENT);
		assert.equal(url.searchParams.get("redirect_uri"), "https://api.example.com/v1/account/google/callback");
		assert.equal(url.searchParams.get("code_challenge_method"), "S256");
		const nonce = url.searchParams.get("nonce") as string;
		const state = start.body.state as string;
		assert.equal((await h.call("POST", "/v1/account/google/poll", s.token, { state })).body.status, "pending");

		reply = () => ({ id_token: signJwt({ iss: "https://accounts.google.com", aud: CLIENT, sub: "g-555", exp: nowSec() + 600, nonce }) });
		const page = await callback(`state=${state}&code=abc`);
		assert.equal(page.statusCode, 200);
		assert.match(page.body, /로그인했어요/);
		assert.equal(forms.at(-1)?.code_verifier.length, 43);
		assert.equal(forms.at(-1)?.client_secret, "secret");
		assert.match((await callback(`state=${state}&code=abc`)).body, /못했어요/, "같은 state 는 한 번만");

		const other = await h.login();
		assert.equal((await h.call("POST", "/v1/account/google/poll", other.token, { state })).body.status, "expired", "남의 state 는 못 가져간다");
		const done = await h.call("POST", "/v1/account/google/poll", s.token, { state });
		assert.equal(done.body.status, "done");
		const link = await h.call("POST", "/v1/account/link", s.token, { provider: "google", token: done.body.token, device_id: device });
		assert.equal(link.body.result, "linked");
		assert.deepEqual(link.body.account.providers, ["google"]);
		assert.equal((await h.call("POST", "/v1/account/google/poll", s.token, { state })).body.status, "expired", "가져가면 지운다");
	});

	test("Google 창에서 취소 · 코드 바꾸기 실패 · 시간 초과", async () => {
		const s = await h.login();
		const a = (await h.call("POST", "/v1/account/google/start", s.token)).body.state as string;
		await callback(`state=${a}&error=access_denied`);
		assert.deepEqual((await h.call("POST", "/v1/account/google/poll", s.token, { state: a })).body, { status: "failed", error: "cancelled" });

		const b = (await h.call("POST", "/v1/account/google/start", s.token)).body.state as string;
		reply = () => ({ error: "invalid_grant" });
		await callback(`state=${b}&code=x`);
		assert.deepEqual((await h.call("POST", "/v1/account/google/poll", s.token, { state: b })).body, { status: "failed", error: "bad_login" });

		const c = (await h.call("POST", "/v1/account/google/start", s.token)).body.state as string;
		h.clock.now = new Date(h.clock.now.getTime() + 11 * 60_000);
		assert.equal((await h.call("POST", "/v1/account/google/poll", s.token, { state: c })).body.status, "expired");
		assert.match((await callback(`state=${c}&code=x`)).body, /못했어요/);
	});
});
