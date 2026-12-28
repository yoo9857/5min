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
	const PC = "http://127.0.0.1:49321/login";
	const PHONE = "fivemin://login";
	const begin = (token: string, return_to = PC) => h.call("POST", "/v1/account/google/start", token, { return_to });
	const poll = (token: string, body: object) => h.call("POST", "/v1/account/google/poll", token, body);
	const claimOf = (text: string) => /claim=([\w-]{43})/.exec(text)?.[1] ?? "";
	const callback = (query: string) => h.app.inject({ method: "GET", url: `/v1/account/google/callback?${query}`, headers: { "accept-language": "ko-KR" } });

	test("설정이 없으면 login_unavailable", async () => {
		const s = await off.login();
		const r = await off.call("POST", "/v1/account/google/start", s.token, { return_to: PC });
		assert.equal(r.status, 501);
		assert.equal(r.body.error, "login_unavailable");
	});

	test("start → callback → poll → link: 같은 Google 계정이 연결된다", async () => {
		const device = "web-login-device-abcdefgh";
		const s = await h.login(device);
		const start = await begin(s.token);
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
		assert.ok(page.body.includes(`url=${PC}?claim=`), "브라우저는 이 기기의 게임으로 간다");
		const claim = claimOf(page.body);
		assert.equal(forms.at(-1)?.code_verifier.length, 43);
		assert.equal(forms.at(-1)?.client_secret, "secret");
		assert.match((await callback(`state=${state}&code=abc`)).body, /못했어요/, "같은 state 는 한 번만");

		const other = await h.login();
		assert.equal((await h.call("POST", "/v1/account/google/poll", other.token, { state, claim })).body.status, "expired", "남의 state 는 못 가져간다");
		const done = await poll(s.token, { state, claim });
		assert.equal(done.body.status, "done");
		const link = await h.call("POST", "/v1/account/link", s.token, { provider: "google", token: done.body.token, device_id: device });
		assert.equal(link.body.result, "linked");
		assert.deepEqual(link.body.account.providers, ["google"]);
		assert.equal((await poll(s.token, { state, claim })).body.status, "expired", "가져가면 지운다");
	});

	test("주소를 남에게 보내 로그인하게 해도, 그 브라우저가 받은 값 없이는 결과를 가져가지 못한다", async () => {
		const thief = await h.login();
		for (const where of [PC, PHONE]) {
			const start = await begin(thief.token, where);
			const state = start.body.state as string;
			reply = () => ({ id_token: signJwt({ iss: "https://accounts.google.com", aud: CLIENT, sub: "victim", exp: nowSec() + 600, nonce: new URL(start.body.url).searchParams.get("nonce") }) });
			const seen = await callback(`state=${state}&code=abc`);
			for (const claim of [undefined, "", "x".repeat(43), state]) assert.deepEqual((await poll(thief.token, { state, claim })).body, { status: "pending" });
			assert.equal((await poll(thief.token, { state, claim: claimOf(seen.body + String(seen.headers.location ?? "")) })).body.status, "done", "제 브라우저였다면 된다");
		}
	});

	test("아이폰의 로그인 창은 게임으로 바로 돌아가고, 바깥 주소나 옛 앱은 시작하지 못한다", async () => {
		const s = await h.login();
		const state = (await begin(s.token, PHONE)).body.state as string;
		reply = () => ({ id_token: "a.b.c" });
		const back = await callback(`state=${state}&code=abc`);
		assert.equal(back.statusCode, 302);
		assert.match(String(back.headers.location), /^fivemin:\/\/login\?claim=[\w-]{43}$/);
		for (const bad of ["", "https://evil.example/login", "http://127.0.0.1:80/login", "http://127.0.0.1.evil.example:4000/login", "http://127.0.0.1:4000/login?x=1", "fivemin://login\nx"]) {
			assert.equal((await begin(s.token, bad)).body.error, "login_unavailable", bad);
		}
		assert.equal((await h.call("POST", "/v1/account/google/start", s.token)).body.error, "login_unavailable");
	});

	test("Google 창에서 취소 · 코드 바꾸기 실패 · 시간 초과", async () => {
		const s = await h.login();
		const a = (await begin(s.token)).body.state as string;
		await callback(`state=${a}&error=access_denied`);
		assert.deepEqual((await h.call("POST", "/v1/account/google/poll", s.token, { state: a })).body, { status: "failed", error: "cancelled" });

		const b = (await begin(s.token)).body.state as string;
		reply = () => ({ error: "invalid_grant" });
		await callback(`state=${b}&code=x`);
		assert.deepEqual((await h.call("POST", "/v1/account/google/poll", s.token, { state: b })).body, { status: "failed", error: "bad_login" });

		const c = (await begin(s.token)).body.state as string;
		h.clock.now = new Date(h.clock.now.getTime() + 11 * 60_000);
		assert.equal((await h.call("POST", "/v1/account/google/poll", s.token, { state: c })).body.status, "expired");
		assert.match((await callback(`state=${c}&code=x`)).body, /못했어요/);
	});
});
