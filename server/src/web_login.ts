// 웹 로그인 (docs/SERVER.md "계정" · 2단계): 네이티브 플러그인 없이 어느 기기에서나 Google 로그인.
//   POST /v1/account/google/start    { return_to } → { url, state }   게임이 url 을 브라우저로 연다 (nonce 는 서버가 만들어 login_nonces 에 넣는다)
//   GET  /v1/account/google/callback ?state&code       Google 이 브라우저를 돌려보내는 곳 → 코드를 ID 토큰으로 바꿔 둔다 → 브라우저를 return_to?claim=… 으로 보낸다
//   POST /v1/account/google/poll     { state, claim? } → { status: pending | done | failed | expired, token?, error? }
// claim = 로그인을 마친 바로 그 브라우저에만 건네는 한 번짜리 값. return_to 는 그 기기 안의 게임뿐이다 (아이폰의 로그인 창 fivemin:// · 같은 기기의 127.0.0.1).
// 이것이 없으면 남에게 로그인 주소를 보내 로그인하게 하고 그 계정을 가져갈 수 있다: 주소를 보낸 쪽은 state 는 알아도 claim 은 받지 못한다.
// done 의 token 은 게임이 그대로 /v1/account/link 에 보낸다 — 서명 · aud · nonce 확인은 거기서 (identity.ts · account.ts).
// 코드 → 토큰은 서버가 클라이언트 비밀(GOOGLE_CLIENT_SECRET)과 PKCE 로 바꾸므로, 주소창의 코드를 훔쳐도 쓸 수 없다.
import { createHash, randomBytes } from "node:crypto";
import type { FastifyInstance, FastifyRequest } from "fastify";
import type { Db } from "./db.ts";
import { ApiError } from "./errors.ts";
import { bal, type GameData, type Row } from "./gamedata.ts";
import { body, sha256, text } from "./util.ts";

/** Google 토큰 창구에 코드를 보내 받은 응답 (테스트가 가짜를 넣는다) */
export type TokenExchange = (form: Record<string, string>) => Promise<{ id_token?: string; error?: string }>;

export interface WebLoginOptions {
	/** Google 웹 클라이언트의 비밀. 비우면 웹 로그인이 없다 */
	clientSecret: string;
	/** 이 서버의 바깥 주소 (https://api.5defense.com) — 돌아올 주소를 만든다. Google 콘솔의 "승인된 리디렉션 URI" 와 같아야 한다 */
	publicUrl: string;
	exchange?: TokenExchange;
}

export interface WebLoginContext {
	db: Db;
	data: GameData;
	now: () => Date;
	auth(req: FastifyRequest): Promise<{ playerId: string }>;
}

const AUTH_URL = "https://accounts.google.com/o/oauth2/v2/auth";
const TOKEN_URL = "https://oauth2.googleapis.com/token";
const CALLBACK = "/v1/account/google/callback";
const STATE_PATTERN = /^[A-Za-z0-9_-]{20,64}$/;
/** 돌아갈 수 있는 곳 (game/net/login_return.gd). 바깥 주소는 하나도 받지 않는다 */
const IN_APP = "fivemin://login";
const RETURN_PATTERN = /^(fivemin:\/\/login|http:\/\/127\.0\.0\.1:[1-9]\d{3,4}\/login)$/;

async function googleExchange(form: Record<string, string>): Promise<{ id_token?: string; error?: string }> {
	const res = await fetch(TOKEN_URL, { method: "POST", body: new URLSearchParams(form), signal: AbortSignal.timeout(8000) });
	return (await res.json()) as { id_token?: string; error?: string };
}

/** 브라우저에 보이는 마지막 페이지 (게임 밖이라 게임의 글자 표를 못 쓴다 → 여기 4개 언어) */
const PAGE: Record<string, Record<string, string>> = {
	ko: { done: "로그인했어요. 게임으로 돌아가 주세요.", failed: "로그인하지 못했어요. 게임으로 돌아가 다시 해 주세요." },
	en: { done: "Signed in. Please return to the game.", failed: "Sign-in failed. Please return to the game and try again." },
	ja: { done: "ログインしました。ゲームに戻ってください。", failed: "ログインできませんでした。ゲームに戻ってもう一度お試しください。" },
	zh: { done: "登录成功，请返回游戏。", failed: "登录失败，请返回游戏重试。" },
};

/** next = 이 페이지를 띄운 채 브라우저가 이어서 갈 곳 */
function page(req: FastifyRequest, kind: "done" | "failed", next = ""): string {
	const lang = (req.headers["accept-language"] ?? "").slice(0, 2).toLowerCase();
	const msg = (PAGE[lang] ?? PAGE.en)[kind];
	return `<!DOCTYPE html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>5min</title>${next === "" ? "" : `<meta http-equiv="refresh" content="0;url=${next}">`}</head>` +
		`<body style="font-family:sans-serif;text-align:center;padding:64px 24px;background:#1b2140;color:#f3e7c9"><p style="font-size:20px">${msg}</p></body></html>`;
}

export function registerWebLogin(app: FastifyInstance, ctx: WebLoginContext, opts: WebLoginOptions): void {
	const { db, data, now } = ctx;
	const exchange = opts.exchange ?? googleExchange;
	const redirectUri = opts.publicUrl.replace(/\/+$/, "") + CALLBACK;
	const clientId = () => String(bal(data, "account.google_server_client_id", ""));
	const on = () => opts.clientSecret !== "" && opts.publicUrl !== "" && clientId() !== "";
	const later = (key: string, fallback: number) => new Date(now().getTime() + Number(bal(data, key, fallback)) * 60_000);

	app.post("/v1/account/google/start", async (req) => {
		const who = await ctx.auth(req);
		// 돌아갈 곳을 모르는 옛 앱에는 이 로그인이 없다
		const returnTo = String(((req.body ?? {}) as Row).return_to ?? "");
		if (!on() || !RETURN_PATTERN.test(returnTo)) throw new ApiError(501, "login_unavailable");
		const nonce = randomBytes(32).toString("base64url");
		const state = randomBytes(24).toString("base64url");
		const verifier = randomBytes(32).toString("base64url");
		const expires = later("account.nonce_minutes", 10);
		await db.tx(async (q) => {
			await q.query("DELETE FROM web_logins WHERE player_id = $1", [who.playerId]);
			await q.query("INSERT INTO login_nonces (nonce_hash, player_id, expires_at) VALUES ($1, $2, $3)", [sha256(nonce), who.playerId, expires]);
			await q.query("INSERT INTO web_logins (state_hash, player_id, provider, verifier, expires_at, return_to) VALUES ($1, $2, 'google', $3, $4, $5)", [sha256(state), who.playerId, verifier, expires, returnTo]);
		});
		const url = new URL(AUTH_URL);
		url.search = new URLSearchParams({
			client_id: clientId(),
			redirect_uri: redirectUri,
			response_type: "code",
			scope: "openid",
			prompt: "select_account",
			nonce,
			state,
			code_challenge: createHash("sha256").update(verifier).digest("base64url"),
			code_challenge_method: "S256",
		}).toString();
		return { url: url.toString(), state };
	});

	app.get(CALLBACK, async (req, reply) => {
		const query = (req.query ?? {}) as Row;
		const state = typeof query.state === "string" ? query.state : "";
		const send = (kind: "done" | "failed", next = "") => reply.type("text/html; charset=utf-8").header("cache-control", "no-store").header("referrer-policy", "no-referrer").send(page(req, kind, next));
		if (!STATE_PATTERN.test(state)) return send("failed");
		const row = (
			await db.query<{ verifier: string; return_to: string }>(
				"SELECT verifier, return_to FROM web_logins WHERE state_hash = $1 AND expires_at > $2 AND id_token IS NULL AND error IS NULL",
				[sha256(state), now()],
			)
		).rows[0];
		if (row === undefined) return send("failed");
		const code = typeof query.code === "string" ? query.code : "";
		let token = "";
		let error = typeof query.error === "string" ? "cancelled" : "";
		if (error === "" && code !== "") {
			try {
				const res = await exchange({ code, client_id: clientId(), client_secret: opts.clientSecret, redirect_uri: redirectUri, grant_type: "authorization_code", code_verifier: row.verifier });
				token = typeof res.id_token === "string" ? res.id_token : "";
			} catch (err) {
				app.log.warn({ err }, "google token exchange");
			}
		}
		if (token === "" && error === "") error = "bad_login";
		const claim = randomBytes(32).toString("base64url");
		const kept = await db.query(
			"UPDATE web_logins SET id_token = $2, error = $3, claim_hash = $4, verifier = '' WHERE state_hash = $1 AND id_token IS NULL AND error IS NULL RETURNING state_hash",
			[sha256(state), token === "" ? null : token, error === "" ? null : error, sha256(claim)],
		);
		if (token === "" || kept.rows.length === 0) return send("failed");
		const next = `${row.return_to}?claim=${claim}`;
		// 아이폰의 로그인 창은 이 이동을 보고 스스로 닫힌다. 브라우저는 "게임으로 돌아가세요" 를 띄운 채 게임에 건넨다
		if (row.return_to === IN_APP) return reply.header("cache-control", "no-store").redirect(next, 302);
		return send("done", next);
	});

	app.post("/v1/account/google/poll", async (req) => {
		const who = await ctx.auth(req);
		const b = body(req);
		const hash = sha256(text(b, "state", STATE_PATTERN));
		const claim = typeof b.claim === "string" ? sha256(b.claim) : "";
		const row = (
			await db.query<{ id_token: string | null; error: string | null; expires_at: Date; claim_hash: string | null }>(
				"SELECT id_token, error, expires_at, claim_hash FROM web_logins WHERE state_hash = $1 AND player_id = $2",
				[hash, who.playerId],
			)
		).rows[0];
		if (row === undefined) return { status: "expired" };
		// 끝났어도 그 브라우저가 건넨 값이 없으면 아직이라고 답한다
		if (row.error === null && (row.id_token === null || claim === "" || claim !== row.claim_hash)) {
			if (new Date(row.expires_at).getTime() > now().getTime()) return { status: "pending" };
			await db.query("DELETE FROM web_logins WHERE state_hash = $1", [hash]);
			return { status: "expired" };
		}
		await db.query("DELETE FROM web_logins WHERE state_hash = $1", [hash]);
		return row.id_token !== null ? { status: "done", token: row.id_token } : { status: "failed", error: row.error };
	});
}
