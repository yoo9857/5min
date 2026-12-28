// 계정 잇기 API (docs/SERVER.md "계정"): 게스트(기기 id 뿐)에 Apple · Google 로그인이나 인계 코드를 붙여 폰을 바꿔도 이어지게.
// 이미 다른 계정에 붙은 로그인 · 코드를 쓰면: 이 기기가 빈 게스트면 묻지 않고 그 계정으로 옮기고, 아니면 대기표를 주고 사람이 고른다 (합치기 · 옮기기).
// Apple 계정과 Google 계정이 따로 있어도 하나로 모인다: 한쪽이 비었으면 묻지 않고, 둘 다 진행이 있으면 [합치기]. 같은 종류의 로그인이 겹칠 때만 옮기기뿐이다.
//   GET  /v1/account                → { account }
//   POST /v1/account/nonce          → { nonce }                    로그인 요청에 붙이는 일회용 값 (nonce_minutes 동안 한 번)
//   POST /v1/account/link           { provider, token, device_id, code? } → { result: linked | switched | conflict, ... }
//   POST /v1/account/resolve        { ticket, choice: merge | switch } → { result: merged | switched, token, player_id, state, merged? }
//   POST /v1/account/unlink         { provider, force? }           → { account }  (마지막 수단이면 force 없이는 last_login)
//   POST /v1/account/transfer_code  → { code, account }            새로 만들면 예전 코드는 무효
//   POST /v1/account/transfer       { code, device_id }            → link 와 같은 결과. 인계 = 옮기기: 코드를 쓰면 없어지고 그 계정의 다른 기기는 로그아웃
//   POST /v1/account/apple/notify   { payload }                    Apple 이 보내는 계정 알림 (동의 철회 · Apple 계정 삭제 → 연결을 끊는다)
import { randomBytes } from "node:crypto";
import type { FastifyInstance, FastifyRequest } from "fastify";
import { flushRevocations, queueRevocation, type AppleLogin } from "./apple_login.ts";
import type { Db, Queryable } from "./db.ts";
import { ApiError } from "./errors.ts";
import { bal, type GameData, type Row } from "./gamedata.ts";
import type { IdentityVerifier } from "./identity.ts";
import { absorbBlank, accountFacts, accountSummary, isBlank, lockPlayers, loginsClash, mergeInto, mergeReadyAt, type AccountFacts } from "./merge.ts";
import type { PlayerState } from "./state.ts";
import { body, CODE_ALPHABET, DEVICE_PATTERN, makeLimiter, randomCode, sha256, text } from "./util.ts";

export interface AccountContext {
	db: Db;
	data: GameData;
	identity: IdentityVerifier;
	apple: AppleLogin;
	now: () => Date;
	auth(req: FastifyRequest): Promise<{ playerId: string }>;
	/** 새 로그인 토큰 (세션) */
	openSession(q: Queryable, playerId: string): Promise<string>;
	state(q: Queryable, playerId: string): Promise<PlayerState>;
}

const PROVIDER_PATTERN = /^(apple|google|test)$/;
const TICKET_PATTERN = /^[A-Za-z0-9_-]{20,64}$/;
const TRANSFER = "transfer";

/** 사람이 옮겨 적은 코드 → 비교할 모양 (대문자, 코드 글자 밖은 뺀다: 띄어쓰기 · 붙임표) */
export function normalizeCode(raw: string): string {
	return [...raw.toUpperCase()].filter((c) => CODE_ALPHABET.includes(c)).join("");
}

/** 보여 줄 모양: 네 글자씩 붙임표 */
export function formatCode(code: string): string {
	return code.match(/.{1,4}/g)?.join("-") ?? code;
}

export function registerAccount(app: FastifyInstance, ctx: AccountContext): void {
	const { db, data, identity, now } = ctx;
	const tries = bal<Row>(data, "account.transfer_tries", {});
	const transferLimiter = makeLimiter(Number(tries.per_hour ?? 10) / 3600, Number(tries.burst ?? 10), now);
	const minutes = (key: string, fallback: number) => new Date(now().getTime() + Number(bal(data, key, fallback)) * 60_000);
	const cooldown = () => Number(bal(data, "account.merge_cooldown_days", 30));

	async function info(q: Queryable, playerId: string): Promise<Row> {
		const providers = (await q.query<{ provider: string }>("SELECT provider FROM identities WHERE player_id = $1 ORDER BY provider", [playerId])).rows.map((r) => r.provider);
		const code = (await q.query("SELECT 1 FROM transfer_codes WHERE player_id = $1", [playerId])).rows.length > 0;
		const ready = await mergeReadyAt(q, playerId, cooldown(), now());
		return {
			player_id: playerId,
			guest: providers.length === 0 && !code,
			providers,
			transfer_code: code,
			available: identity.providers(),
			merge_ready_at: ready === null ? null : ready.toISOString(),
		};
	}

	/** 토큰에 든 nonce 가 이 사람에게 준 일회용 값인가 (Apple 은 그 sha256 을, Google 은 그대로 담는다) — 맞으면 써 버린다 */
	async function useNonce(q: Queryable, playerId: string, tokenNonce: string): Promise<void> {
		const hit = await q.query(
			"DELETE FROM login_nonces WHERE player_id = $1 AND expires_at > $2 AND nonce_hash IN ($3, $4) RETURNING nonce_hash",
			[playerId, now(), sha256(tokenNonce), tokenNonce],
		);
		if (hit.rows.length === 0) throw new ApiError(401, "bad_login");
	}

	async function requireDevice(q: Queryable, deviceId: string, playerId: string): Promise<void> {
		const mine = await q.query("SELECT 1 FROM devices WHERE device_id = $1 AND player_id = $2", [deviceId, playerId]);
		if (mine.rows.length === 0) throw new ApiError(400, "bad_request", "device_id");
	}

	/** 합칠 수 있나 · 언제부터: 게스트거나, 로그인으로 왔고 두 계정의 로그인이 겹치지 않는 본 계정. 기간 제한은 두 계정 가운데 늦은 쪽 (결제한 게스트는 받지 않는다) */
	async function mergeRule(q: Queryable, me: string, target: string, via: string, mine: AccountFacts): Promise<{ joinable: boolean; can: boolean; ready: Date | null }> {
		const joinable = mine.guest || (via !== TRANSFER && !(await loginsClash(q, me, target)));
		const waits = [await mergeReadyAt(q, target, cooldown(), now()), mine.guest ? null : await mergeReadyAt(q, me, cooldown(), now())].filter((d) => d !== null);
		const ready = waits.length === 0 ? null : new Date(Math.max(...waits.map((d) => d.getTime())));
		return { joinable, can: joinable && (ready === null || (mine.guest && mine.paid)), ready };
	}

	/** 그 로그인 · 코드가 아직 이 계정을 가리키나 (잠근 뒤에 본다) */
	async function stillOwns(q: Queryable, target: string, via: string, ref: string): Promise<boolean> {
		const hit =
			via === TRANSFER
				? await q.query("SELECT 1 FROM transfer_codes WHERE player_id = $1 AND code_hash = $2", [target, ref])
				: await q.query("SELECT 1 FROM identities WHERE provider = $1 AND subject = $2 AND player_id = $3", [via, ref, target]);
		return hit.rows.length > 0;
	}

	/** 이미 주인이 있는 로그인 · 코드를 썼다: 빈 게스트면 바로 옮기고, 한쪽이 빈 계정이면 로그인을 모으고, 아니면 대기표 */
	async function outcome(q: Queryable, me: string, token: string, target: string, deviceId: string, via: string, ref: string): Promise<Row> {
		await lockPlayers(q, [me, target]);
		if (!(await stillOwns(q, target, via, ref))) throw new ApiError(409, "busy");
		await requireDevice(q, deviceId, me);
		const mine = await accountFacts(q, me);
		if (mine.guest && mine.empty) return finish(q, me, token, target, deviceId, via, "switch");
		const rule = await mergeRule(q, me, target, via, mine);
		if (via !== TRANSFER && rule.joinable) {
			if (!mine.guest && (await isBlank(q, me, now()))) return finish(q, me, token, target, deviceId, via, "absorb");
			if (await isBlank(q, target, now())) {
				await absorbBlank(q, target, me);
				return { result: "linked", account: await info(q, me) };
			}
		}
		const ticket = randomBytes(24).toString("base64url");
		await q.query("DELETE FROM account_tickets WHERE player_id = $1", [me]);
		await q.query(
			"INSERT INTO account_tickets (ticket_hash, player_id, target_id, device_id, via, ref, expires_at) VALUES ($1, $2, $3, $4, $5, $6, $7)",
			[sha256(ticket), me, target, deviceId, via, ref, minutes("account.ticket_minutes", 15)],
		);
		return {
			result: "conflict",
			ticket,
			via,
			guest: mine.guest,
			can_merge: rule.can,
			must_merge: mine.guest && mine.paid,
			merge_ready_at: rule.joinable && rule.ready !== null ? rule.ready.toISOString() : null,
			mine: await accountSummary(q, me),
			other: await accountSummary(q, target),
		};
	}

	/** 고른 대로: merge = 이 계정을 target 에 붓고 지운다 (로그인도 옮긴다) / absorb = 빈 이 계정의 로그인만 옮긴다 / switch = 이 기기를 target 으로 (게스트였으면 지운다). 새 토큰을 준다 */
	async function finish(q: Queryable, me: string, token: string, target: string, deviceId: string, via: string, choice: string): Promise<Row> {
		const mine = await accountFacts(q, me);
		let merged: Row | null = null;
		if (choice === "merge") {
			const rule = await mergeRule(q, me, target, via, mine);
			if (!rule.joinable) throw new ApiError(409, "not_guest");
			if (!rule.can) throw new ApiError(409, "merge_locked");
			merged = { ...(await mergeInto(q, data, me, target, now())) };
		} else if (choice === "absorb") {
			await absorbBlank(q, me, target);
		} else {
			if (mine.guest && mine.paid) throw new ApiError(409, "must_merge");
			await q.query("UPDATE devices SET player_id = $2 WHERE device_id = $1", [deviceId, target]);
			if (mine.guest) await q.query("DELETE FROM players WHERE id = $1", [me]);
			else await q.query("DELETE FROM sessions WHERE player_id = $1 AND token_hash = $2", [me, sha256(token)]);
		}
		if (via === TRANSFER) {
			await q.query("DELETE FROM transfer_codes WHERE player_id = $1", [target]);
			await q.query("DELETE FROM devices WHERE player_id = $1 AND device_id <> $2", [target, deviceId]);
			await q.query("DELETE FROM sessions WHERE player_id = $1", [target]);
		}
		const fresh = await ctx.openSession(q, target);
		return {
			result: merged === null ? "switched" : "merged",
			token: fresh,
			player_id: target,
			merged,
			account: await info(q, target),
			state: await ctx.state(q, target),
		};
	}

	const bearer = (req: FastifyRequest) => (req.headers.authorization ?? "").slice(7);

	app.get("/v1/account", async (req) => {
		const who = await ctx.auth(req);
		return { account: await info(db, who.playerId) };
	});

	app.post("/v1/account/nonce", async (req) => {
		const who = await ctx.auth(req);
		const nonce = randomBytes(32).toString("base64url");
		await db.query("DELETE FROM login_nonces WHERE player_id = $1 AND expires_at <= $2", [who.playerId, now()]);
		await db.query("INSERT INTO login_nonces (nonce_hash, player_id, expires_at) VALUES ($1, $2, $3)", [sha256(nonce), who.playerId, minutes("account.nonce_minutes", 10)]);
		return { nonce };
	});

	app.post("/v1/account/link", async (req) => {
		const who = await ctx.auth(req);
		const b = body(req);
		const provider = text(b, "provider", PROVIDER_PATTERN);
		const token = text(b, "token");
		const deviceId = text(b, "device_id", DEVICE_PATTERN);
		const login = await identity.verify(provider, token);
		// Apple 이 함께 준 코드 → 나중에 연결을 끊을 때 쓰는 값. 못 받아도 로그인은 된다
		const code = provider === "apple" && typeof b.code === "string" && b.code.length <= 2048 ? b.code : "";
		const refresh = code === "" ? "" : await ctx.apple.exchange(code);
		return db.tx(async (q) => {
			const result = await join(q);
			if (refresh !== "") await q.query("UPDATE identities SET apple_refresh = $2 WHERE provider = 'apple' AND subject = $1", [login.subject, refresh]);
			return result;
		});

		async function join(q: Queryable): Promise<Row> {
			const owner = (await q.query<{ player_id: string }>("SELECT player_id FROM identities WHERE provider = $1 AND subject = $2", [provider, login.subject])).rows[0]?.player_id;
			// 답을 못 받아 게임이 같은 토큰을 다시 보냈다: 이미 이 계정의 것이라 바뀔 것이 없다 (일회용 값은 처음에 써 버렸다)
			if (owner === who.playerId) return { result: "linked", account: await info(q, who.playerId) };
			await useNonce(q, who.playerId, login.nonce);
			if (owner !== undefined) return outcome(q, who.playerId, bearer(req), owner, deviceId, provider, login.subject);
			await lockPlayers(q, [who.playerId]);
			if ((await q.query("SELECT 1 FROM identities WHERE player_id = $1 AND provider = $2", [who.playerId, provider])).rows.length > 0) {
				throw new ApiError(409, "provider_taken");
			}
			const added = await q.query(
				"INSERT INTO identities (provider, subject, player_id, created_at) VALUES ($1, $2, $3, $4) ON CONFLICT DO NOTHING RETURNING provider",
				[provider, login.subject, who.playerId, now()],
			);
			if (added.rows.length === 0) throw new ApiError(409, "busy");
			return { result: "linked", account: await info(q, who.playerId) };
		}
	});

	app.post("/v1/account/resolve", async (req) => {
		const who = await ctx.auth(req);
		const b = body(req);
		const ticket = text(b, "ticket", TICKET_PATTERN);
		const choice = text(b, "choice", /^(merge|switch)$/);
		return db.tx(async (q) => {
			const t = (
				await q.query<{ target_id: string; device_id: string; via: string; ref: string; expires_at: Date }>(
					"DELETE FROM account_tickets WHERE ticket_hash = $1 AND player_id = $2 RETURNING target_id, device_id, via, ref, expires_at",
					[sha256(ticket), who.playerId],
				)
			).rows[0];
			if (t === undefined || new Date(t.expires_at).getTime() <= now().getTime()) throw new ApiError(409, "ticket_expired");
			await lockPlayers(q, [who.playerId, t.target_id]);
			if (!(await stillOwns(q, t.target_id, t.via, t.ref))) throw new ApiError(409, "ticket_expired");
			return finish(q, who.playerId, bearer(req), t.target_id, t.device_id, t.via, choice);
		});
	});

	app.post("/v1/account/unlink", async (req) => {
		const who = await ctx.auth(req);
		const b = body(req);
		const provider = text(b, "provider", PROVIDER_PATTERN);
		const out = await db.tx(async (q) => {
			await lockPlayers(q, [who.playerId]);
			const has = await q.query("SELECT 1 FROM identities WHERE player_id = $1 AND provider = $2", [who.playerId, provider]);
			if (has.rows.length === 0) throw new ApiError(404, "not_found");
			const left = (
				await q.query<{ n: number }>(
					`SELECT (SELECT count(*)::int FROM identities WHERE player_id = $1 AND provider <> $2)
					      + (SELECT count(*)::int FROM transfer_codes WHERE player_id = $1) AS n`,
					[who.playerId, provider],
				)
			).rows[0].n;
			if (Number(left) === 0 && b.force !== true) throw new ApiError(409, "last_login");
			if (provider === "apple") await queueRevocation(q, who.playerId, now());
			await q.query("DELETE FROM identities WHERE player_id = $1 AND provider = $2", [who.playerId, provider]);
			return { account: await info(q, who.playerId) };
		});
		if (provider === "apple") await flushRevocations(db, ctx.apple).catch((err: unknown) => req.log.error(err));
		return out;
	});

	app.post("/v1/account/transfer_code", async (req) => {
		const who = await ctx.auth(req);
		const code = randomCode(Number(bal(data, "account.transfer_code_length", 16)));
		return db.tx(async (q) => {
			await lockPlayers(q, [who.playerId]);
			await q.query(
				`INSERT INTO transfer_codes (player_id, code_hash, created_at) VALUES ($1, $2, $3)
				 ON CONFLICT (player_id) DO UPDATE SET code_hash = $2, created_at = $3`,
				[who.playerId, sha256(code), now()],
			);
			return { code: formatCode(code), account: await info(q, who.playerId) };
		});
	});

	app.post("/v1/account/transfer", async (req) => {
		const who = await ctx.auth(req);
		const b = body(req);
		const raw = text(b, "code");
		const deviceId = text(b, "device_id", DEVICE_PATTERN);
		// 틀리기 제한: 사람마다 · IP 마다 (게스트를 새로 만들어 가며 맞혀 보지 못하게)
		if (!transferLimiter(`p:${who.playerId}`) || !transferLimiter(`ip:${req.ip}`)) throw new ApiError(429, "too_many_tries");
		const code = normalizeCode(raw);
		const hash = sha256(code);
		return db.tx(async (q) => {
			const target = (await q.query<{ player_id: string }>("SELECT player_id FROM transfer_codes WHERE code_hash = $1", [hash])).rows[0]?.player_id;
			if (target === undefined) throw new ApiError(404, "not_found");
			if (target === who.playerId) throw new ApiError(409, "self");
			return outcome(q, who.playerId, bearer(req), target, deviceId, TRANSFER, hash);
		});
	});

	app.post("/v1/account/apple/notify", async (req) => {
		const notice = await identity.appleNotice(text(body(req), "payload"));
		if (notice.type === "consent-revoked" || notice.type === "account-delete") {
			// 늦게 온 옛 알림이 그 뒤에 다시 이은 연결을 끊지 않게, 그 일보다 먼저 이은 것만
			await db.query("DELETE FROM identities WHERE provider = 'apple' AND subject = $1 AND ($2::timestamptz IS NULL OR created_at <= $2)", [notice.subject, notice.at]);
		}
		return { ok: true };
	});
}
