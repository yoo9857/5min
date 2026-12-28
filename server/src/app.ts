// 게임 서버 API (docs/SERVER.md). 재화 · 보유 · 진행을 바꾸는 요청은 모두 같은 틀을 지난다:
//   로그인 확인 → 트랜잭션 → 같은 request_id 면 처음 응답 그대로 → 플레이어 잠금 → 규칙 확인 · 변경 → 새 상태를 응답에 담아 기록.
import { createHash, randomBytes, timingSafeEqual } from "node:crypto";
import Fastify, { type FastifyInstance, type FastifyReply, type FastifyRequest } from "fastify";
import { registerAccount } from "./account.ts";
import { flushRevocations, makeAppleLogin, queueRevocation, type AppleLogin } from "./apple_login.ts";
import { offerAdBonus, registerAdReward } from "./ad_reward.ts";
import { registerAdmin } from "./admin.ts";
import { registerCoupon } from "./coupon.ts";
import { registerWebLogin, type WebLoginOptions } from "./web_login.ts";
import type { Db, Queryable } from "./db.ts";
import { ApiError } from "./errors.ts";
import { appOf, registerGate } from "./gate.ts";
import { registerLive, type DiscordNews } from "./live.ts";
import { bal, itemExists, nextStage, openEvents, rewardOf, shopItems, shopPerks, shopTickets, stageCode, stageIds, starterOwned, type GameData, type Row } from "./gamedata.ts";
import { makeIdentityVerifier, type IdentityVerifier } from "./identity.ts";
import { claimAllMail, claimMail, deliverBroadcasts, listMail, sendMail, type MailText } from "./mail.ts";
import { raidOperation, startRaid, reportRaid } from "./raid.ts";
import { nicknameBanned, recordEndless, registerRanking, submitScore } from "./ranking.ts";
import { registerRankingRewards } from "./ranking_rewards.ts";
import * as aura from "./rules/aura.ts";
import * as enhance from "./rules/enhance.ts";
import * as gacha from "./rules/gacha.ts";
import {
	addCurrency,
	bumpDaily,
	createPlayer,
	gachaRow,
	gain,
	grantReward as grantRewardRow,
	hasPerk,
	inventoryRow,
	loadState,
	lockPlayer,
	saveGachaRow,
	wallet,
} from "./state.ts";
import { readSigned } from "./apple_receipt.ts";
import type { AppleReceipt, StoreReceipt, StoreVerifier } from "./stores.ts";
import { body, DEVICE_PATTERN, makeLimiter, num, randomCode, sha256, text } from "./util.ts";

export interface AppOptions {
	data: GameData;
	db: Db;
	stores: StoreVerifier;
	/** 로그인 토큰 확인 (Apple · Google · test). 기본 = 진짜 공개 키로, test 로그인은 끔 */
	identity?: IdentityVerifier;
	/** 계정을 지울 때 Apple 로그인을 끊는 열쇠 (없으면 끊지 않는다) */
	apple?: AppleLogin;
	/** 0 이상 1 미만 난수 (기본 = 암호학적 난수). 테스트가 정해진 수열을 넣는다 */
	random?: gacha.Random;
	/** 지금 시각 (테스트가 하루 넘기기 · 전투 시간을 흉내 낸다) */
	now?: () => Date;
	logger?: boolean;
	/** 개발 서버: 잠긴 스테이지도 받는다 (게임의 개발자 모드와 짝). 출시 서버는 false */
	devUnlock?: boolean;
	/** 운영자 API 열쇠 (x-admin-key). 비우면 운영자 API 가 없다 */
	adminKey?: string;
	/** 앞에 HTTPS 프록시(Caddy)가 있으면 true → 요청 IP 를 X-Forwarded-For 에서 (요청 수 제한이 프록시 하나로 뭉치지 않게) */
	trustProxy?: boolean;
	/** Google 웹 로그인 (web_login.ts). 없으면 그 길이 501 login_unavailable */
	webLogin?: WebLoginOptions;
	/** 공지를 같이 올릴 디스코드 · 보내는 길 (테스트가 바꾼다) */
	discord?: DiscordNews;
	post?: (url: string, payload: object) => Promise<boolean>;
	/** 손님을 받을 차례인가 (끄는 중 · 옆자리에서 기다리는 중이면 false → /v1/ready 가 503, 앞의 Caddy 가 이 서버로 보내지 않는다) */
	serving?: () => boolean;
}

const ID_PATTERN = /^[A-Za-z0-9_-]{8,64}$/;
const COUNTRY_PATTERN = /^[A-Z]{2}$/;
const TERMS_PATTERN = /^\d{4}-(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])$/;
const LOADOUT_MAX_BYTES = 16384;

interface Authed {
	playerId: string;
}

/** 암호학적 난수 0 이상 1 미만 (48비트) — 뽑기 결과를 예측할 수 없게 */
export function cryptoRandom(): number {
	return randomBytes(6).readUIntBE(0, 6) / 2 ** 48;
}

/** 비밀 비교는 걸린 시간으로 앞 글자를 알아내지 못하게 (같은 길이의 해시끼리 비교) */
function sameSecret(given: unknown, secret: string): boolean {
	if (typeof given !== "string") return false;
	return timingSafeEqual(createHash("sha256").update(given).digest(), createHash("sha256").update(secret).digest());
}

/** 서버의 "오늘" (YYYY-MM-DD): 하루가 바뀌는 때 = UTC + backend.day_offset_hours 의 자정 (기본 9 = 한국 · 일본 자정) */
export function serverDay(data: GameData, now: Date): string {
	const offset = Number(bal(data, "backend.day_offset_hours", 9));
	return new Date(now.getTime() + offset * 3600_000).toISOString().slice(0, 10);
}

export async function buildApp(opts: AppOptions): Promise<FastifyInstance> {
	const { data, db, stores } = opts;
	const random = opts.random ?? cryptoRandom;
	const now = opts.now ?? (() => new Date());
	// 요청 기록에는 방법 · 길만, 주소의 ? 뒤는 빼고 (Google 로그인 코드 · state 가 실린다). IP 는 Caddy 접속 기록에만 두고 90일 뒤 지운다 — 개인정보 처리방침 2번
	const logger = opts.logger ? { serializers: { req: (r: { method: string; url: string }) => ({ method: r.method, url: r.url.split("?")[0] }) } } : false;
	const app = Fastify({ logger, bodyLimit: 64 * 1024, trustProxy: opts.trustProxy ?? false });
	const limiter = makeLimiter(Number(bal(data, "backend.rate.per_sec", 8)), Number(bal(data, "backend.rate.burst", 40)), now);
	app.addHook("onRequest", async (req) => {
		// 로그인한 요청은 사람(토큰)마다, 로그인 전은 IP 마다 — 통신사 공유 IP(CGNAT) 뒤의 여러 사람이 서로를 막지 않게.
		// 로그인 · 운영자 길은 토큰이 있어도 IP 로 센다 (아무 토큰이나 붙여 제한을 피하지 못하게). 없는 토큰은 auth() 가 IP 로 센다
		const auth = req.headers.authorization ?? "";
		const known = auth.startsWith("Bearer ") && !/^\/v1\/(auth|admin)\//.test(req.url);
		if (!limiter(known ? `t:${sha256(auth).slice(0, 24)}` : `ip:${req.ip}`)) throw new ApiError(429, "rate_limited");
	});
	const gate = await registerGate(app, { db, now, adminKey: opts.adminKey ?? "", sameSecret });

	app.setErrorHandler((err: Error & { statusCode?: number }, _req, reply) => {
		if (err instanceof ApiError) return reply.status(err.status).send({ error: err.code });
		if (err.statusCode !== undefined && err.statusCode < 500) return reply.status(err.statusCode).send({ error: "bad_request" });
		app.log.error(err);
		return reply.status(500).send({ error: "server" });
	});

	async function auth(req: FastifyRequest): Promise<Authed> {
		const header = req.headers.authorization ?? "";
		const token = header.startsWith("Bearer ") ? header.slice(7) : "";
		if (token === "") throw new ApiError(401, "unauthorized");
		const { rows } = await db.query<{ player_id: string }>(
			"SELECT player_id FROM sessions WHERE token_hash = $1 AND expires_at > $2",
			[sha256(token), now()],
		);
		if (rows.length === 0) {
			if (!limiter(`ip:${req.ip}`)) throw new ApiError(429, "rate_limited");
			throw new ApiError(401, "unauthorized");
		}
		await markActive(rows[0].player_id, req);
		return { playerId: rows[0].player_id };
	}

	// 그날 처음 온 요청만 적는다 (운영 대시보드의 날마다 들어온 사람 수). 서버 한 대 기준 — 같은 날 다시 와도 DB 를 두드리지 않게
	const activeToday = new Set<string>();
	let activeDay = "";
	async function markActive(playerId: string, req: FastifyRequest): Promise<void> {
		const day = serverDay(data, now());
		if (day !== activeDay) { activeDay = day; activeToday.clear(); }
		if (activeToday.has(playerId)) return;
		activeToday.add(playerId);
		await countDay(db, playerId, day, req);
	}

	/** 그날 들어온 사람 + (그날 처음이면) 앱 버전마다의 수. 버전은 사람과 묶지 않고 합계만 남긴다 */
	async function countDay(q: Queryable, playerId: string, day: string, req: FastifyRequest): Promise<void> {
		const first = await q.query("INSERT INTO player_days (player_id, day) VALUES ($1, $2) ON CONFLICT DO NOTHING RETURNING day", [playerId, day]);
		const app = appOf(req.headers["x-app"]);
		if (first.rows.length === 0 || app === null) return;
		await q.query("INSERT INTO app_days (day, app, players) VALUES ($1, $2, 1) ON CONFLICT (day, app) DO UPDATE SET players = app_days.players + 1", [day, `${app.os} ${app.version}`]);
	}

	/** 바꾸는 요청의 틀: 같은 request_id 는 한 번만 실행되고, 다시 오면 처음 응답을 그대로 (replayed: true) */
	async function mutate(req: FastifyRequest, reply: FastifyReply, op: string, run: (q: Queryable, who: Authed, b: Row) => Promise<Row>): Promise<FastifyReply> {
		const who = await auth(req);
		const b = body(req);
		const requestId = text(b, "request_id", ID_PATTERN);
		const raid = op === "boss.start" || (op === "battle.report" && b.mode === "boss");
		if (raid) op = raidOperation(op, b);
		const out = await db.tx(async (q) => {
			// 잠그고 나서 적는다: 적는 것도 그 사람의 줄을 (외래 키로) 붙들므로, 순서가 거꾸로면 한 사람의 두 요청이 서로를 기다리다 하나가 죽는다
			await lockPlayer(q, who.playerId);
			const fresh = await q.query(
				"INSERT INTO requests (player_id, request_id, op) VALUES ($1, $2, $3) ON CONFLICT DO NOTHING RETURNING request_id",
				[who.playerId, requestId, op],
			);
			if (fresh.rows.length === 0) {
				const prior = await q.query<{ op: string; response: Row | null }>(
					"SELECT op, response FROM requests WHERE player_id = $1 AND request_id = $2",
					[who.playerId, requestId],
				);
				if (prior.rows[0]?.op !== op || prior.rows[0].response === null) throw new ApiError(409, "request_reused");
				// 그 요청의 결과는 그대로, 지갑과 오늘 수령 상태는 다시 물은 때의 것으로 (옛 상태가 그 뒤의 일을 덮지 않게)
				return { ...prior.rows[0].response, state: await loadState(q, who.playerId, serverDay(data, now()), now()), replayed: true };
			}
			const result = await run(q, who, b);
			// 상태는 적어 두지 않는다: 요청마다 몇 KB 라 디스크를 채우고, 다시 물으면 어차피 새로 읽는다
			await q.query("UPDATE requests SET response = $3 WHERE player_id = $1 AND request_id = $2", [who.playerId, requestId, JSON.stringify(result)]);
			return { ...result, state: await loadState(q, who.playerId, serverDay(data, now()), now()) };
		});
		return reply.send(out);
	}

	function owns(count: number, pool: string, item: string): boolean {
		return count > 0 || Boolean(bal(data, "gacha.own_everything", false)) || starterOwned(data, pool, item);
	}

	/** 새 로그인 토큰: 모두에게 보낸 우편의 내 몫을 만들고 마지막 접속을 적는다. 토큰 원문은 저장하지 않는다 (sha256 만) */
	async function openSession(q: Queryable, playerId: string): Promise<string> {
		const token = randomBytes(32).toString("base64url");
		const days = Number(bal(data, "backend.session_days", 90));
		await deliverBroadcasts(q, playerId, now());
		await q.query("INSERT INTO sessions (token_hash, player_id, expires_at) VALUES ($1, $2, $3)", [sha256(token), playerId, new Date(now().getTime() + days * 86400_000)]);
		await q.query("UPDATE players SET last_seen = $2 WHERE id = $1", [playerId, now()]);
		return token;
	}

	const live = await registerLive(app, { db, data, now, adminKey: opts.adminKey ?? "", sameSecret, gate, discord: opts.discord ?? { hook: "" }, post: opts.post });
	const release = process.env.RELEASE ?? "";
	app.get("/v1/health", async () => ({ ok: true, day: serverDay(data, now()), release }));
	// 받을 준비: DB 까지 닿고(able) 받을 차례(serving)일 때만 200. Caddy 가 1초마다 이것을 보고 보낼 곳을 정한다
	app.get("/v1/ready", async (_req, reply) => {
		const able = await db.query("SELECT 1").then(() => true, () => false);
		const ready = able && (opts.serving?.() ?? true);
		return reply.status(ready ? 200 : 503).send({ ready, able, release, data: live.hash });
	});

	const apple = opts.apple ?? makeAppleLogin({ teamId: "", keyId: "", key: "", clientId: "", now });
	registerAccount(app, {
		db,
		data,
		now,
		apple,
		identity: opts.identity ?? makeIdentityVerifier({ data, allowTest: false, now }),
		auth,
		openSession,
		state: (q, playerId) => loadState(q, playerId, serverDay(data, now()), now()),
	});
	registerWebLogin(app, { db, data, now, auth }, opts.webLogin ?? { clientSecret: "", publicUrl: "" });
	registerAdmin(app, { db, data, now, adminKey: opts.adminKey ?? "", sameSecret });
	registerCoupon(app, { db, data, now, adminKey: opts.adminKey ?? "", sameSecret, mutate });
	registerAdReward(app, { data, now, serverDay: (at) => serverDay(data, at), mutate });
	registerRanking(app, { db, data, now, adminKey: opts.adminKey ?? "", sameSecret, auth });
	registerRankingRewards(app, { db, data, now, adminKey: opts.adminKey ?? "", sameSecret });

	// 게스트 로그인: 기기 id 로 계정을 찾거나 만들고 새 토큰을 준다
	app.post("/v1/auth/device", async (req, reply) => {
		const b = body(req);
		const deviceId = text(b, "device_id", DEVICE_PATTERN);
		const country = typeof b.country === "string" && COUNTRY_PATTERN.test(b.country) ? b.country : "";
		const out = await db.tx(async (q) => {
			const found = await q.query<{ player_id: string }>("SELECT player_id FROM devices WHERE device_id = $1", [deviceId]);
			let playerId = found.rows[0]?.player_id ?? "";
			const created = playerId === "";
			if (created) {
				playerId = await createPlayer(q, country);
				await q.query("INSERT INTO devices (device_id, player_id) VALUES ($1, $2)", [deviceId, playerId]);
				const welcome = bal<Row>(data, "mail.welcome", {});
				await sendMail(q, data, playerId, { kind: "welcome", title: { key: "mail.welcome.title" }, body: { key: "mail.welcome.body" }, ...rewardOf(welcome) }, now());
			}
			const token = await openSession(q, playerId);
			await countDay(q, playerId, serverDay(data, now()), req);
			return { token, player_id: playerId, created, state: await loadState(q, playerId, serverDay(data, now()), now()) };
		});
		return reply.send(out);
	});

	app.get("/v1/state", async (req) => {
		const who = await auth(req);
		await deliverBroadcasts(db, who.playerId, now());
		return { state: await loadState(db, who.playerId, serverDay(data, now()), now()) };
	});

	// 우편함: 목록 (열 때 모두에게 보낸 우편의 내 몫을 만든다) · 하나 받기 · 모두 받기
	app.get("/v1/mail", async (req) => {
		const who = await auth(req);
		await deliverBroadcasts(db, who.playerId, now());
		return { mails: await listMail(db, data, who.playerId, now()) };
	});

	app.post("/v1/mail/claim", (req, reply) =>
		mutate(req, reply, "mail.claim", async (q, who, b) => claimMail(q, data, who.playerId, Math.floor(num(b, "mail_id", 1, Number.MAX_SAFE_INTEGER)), now())),
	);

	app.post("/v1/mail/claim_all", (req, reply) =>
		mutate(req, reply, "mail.claim_all", async (q, who) => {
			await deliverBroadcasts(q, who.playerId, now());
			return claimAllMail(q, data, who.playerId, now());
		}),
	);

	// 친구 초대: 내 코드 · 초대한 친구 · 누적 보상 단계 · 내가 코드를 등록할 수 있나
	app.get("/v1/invite", async (req) => {
		const who = await auth(req);
		const code = await inviteCode(db, who.playerId, Number(bal(data, "invite.code_length", 8)));
		const friends = (
			await db.query<{ nickname: string; created_at: Date }>(
				"SELECT p.nickname, i.created_at FROM invites i JOIN players p ON p.id = i.invitee_id WHERE i.inviter_id = $1 ORDER BY i.created_at DESC LIMIT 100",
				[who.playerId],
			)
		).rows;
		const mine = (await db.query("SELECT 1 FROM invites WHERE invitee_id = $1", [who.playerId])).rows.length > 0;
		const { created_at: created, invited } = (await db.query<{ created_at: Date; invited: number }>("SELECT created_at, invited FROM players WHERE id = $1", [who.playerId])).rows[0];
		const until = new Date(new Date(created).getTime() + Number(bal(data, "invite.redeem_days", 30)) * 86400_000);
		const sent = new Set((await db.query<{ friends: number }>("SELECT friends FROM invite_milestones WHERE player_id = $1", [who.playerId])).rows.map((r) => r.friends));
		return {
			code,
			friends: invited,
			list: friends.map((f) => ({ nickname: f.nickname, joined: new Date(f.created_at).toISOString() })),
			redeemed: mine,
			can_redeem: !mine && now().getTime() < until.getTime(),
			redeem_until: until.toISOString(),
			max_friends: Number(bal(data, "invite.max_friends", 50)),
			invitee: rewardOf(bal<Row>(data, "invite.invitee", {})),
			inviter: rewardOf(bal<Row>(data, "invite.inviter", {})),
			milestones: bal<Row[]>(data, "invite.milestones", []).map((m) => ({ friends: Number(m.friends), ...rewardOf(m), sent: sent.has(Number(m.friends)) })),
		};
	});

	// 초대 코드 등록 (초대받은 사람이 한 번): 두 사람에게 보상 우편, 초대한 사람의 누적 보상 단계도 우편으로
	app.post("/v1/invite/redeem", (req, reply) =>
		mutate(req, reply, "invite.redeem", async (q, who, b) => {
			const code = text(b, "code").trim().toUpperCase();
			const inviter = (await q.query<{ id: string; nickname: string }>("SELECT id, nickname FROM players WHERE invite_code = $1", [code])).rows[0];
			if (inviter === undefined) throw new ApiError(404, "not_found");
			if (inviter.id === who.playerId) throw new ApiError(409, "self");
			if ((await q.query("SELECT 1 FROM invites WHERE invitee_id = $1", [who.playerId])).rows.length > 0) throw new ApiError(409, "already");
			const me = (await q.query<{ nickname: string; created_at: Date }>("SELECT nickname, created_at FROM players WHERE id = $1", [who.playerId])).rows[0];
			if (now().getTime() - new Date(me.created_at).getTime() > Number(bal(data, "invite.redeem_days", 30)) * 86400_000) throw new ApiError(409, "expired");
			const devices = (await q.query<{ device_id: string }>("SELECT device_id FROM devices WHERE player_id = $1", [who.playerId])).rows.map((r) => sha256(r.device_id));
			for (const hash of devices) {
				const fresh = await q.query("INSERT INTO invite_devices (device_hash) VALUES ($1) ON CONFLICT DO NOTHING RETURNING device_hash", [hash]);
				if (fresh.rows.length === 0) throw new ApiError(409, "device_used");
			}
			await q.query("INSERT INTO invites (invitee_id, inviter_id, created_at) VALUES ($1, $2, $3)", [who.playerId, inviter.id, now()]);
			await sendMail(q, data, who.playerId, {
				kind: "invite",
				title: { key: "mail.invitee.title" },
				body: { key: "mail.invitee.body", args: [inviter.nickname] },
				...rewardOf(bal<Row>(data, "invite.invitee", {})),
			}, now());
			const count = (await q.query<{ invited: number }>("UPDATE players SET invited = invited + 1 WHERE id = $1 RETURNING invited", [inviter.id])).rows[0].invited;
			if (count <= Number(bal(data, "invite.max_friends", 50))) {
				await sendMail(q, data, inviter.id, {
					kind: "invite",
					title: { key: "mail.inviter.title" },
					body: { key: "mail.inviter.body", args: [me.nickname] },
					...rewardOf(bal<Row>(data, "invite.inviter", {})),
				}, now());
			}
			for (const m of bal<Row[]>(data, "invite.milestones", [])) {
				const need = Number(m.friends);
				if (count < need) continue;
				const fresh = await q.query("INSERT INTO invite_milestones (player_id, friends) VALUES ($1, $2) ON CONFLICT DO NOTHING RETURNING friends", [inviter.id, need]);
				if (fresh.rows.length === 0) continue;
				await sendMail(q, data, inviter.id, {
					kind: "invite",
					title: { key: "mail.milestone.title", args: [need] },
					body: { key: "mail.milestone.body", args: [need] },
					...rewardOf(m),
				}, now());
			}
			return { inviter: inviter.nickname };
		}),
	);

	// 운영자: 우편 보내기 (x-admin-key). to = 플레이어 id · 초대 코드 · "all"(모두에게, 우편함을 열 때 받아 간다)
	app.post("/v1/admin/mail", async (req) => {
		const key = opts.adminKey ?? "";
		if (key === "") throw new ApiError(404, "not_found");
		if (!sameSecret(req.headers["x-admin-key"], key)) throw new ApiError(401, "unauthorized");
		const b = body(req);
		const to = text(b, "to");
		const title = langText(b.title);
		const bodyText = langText(b.body);
		const days = b.expire_days === undefined ? Number(bal(data, "mail.expire_days", 30)) : num(b, "expire_days", 1, 365);
		const reward = rewardOf(b);
		for (const [pool, item] of shopItems(reward)) if (!itemExists(data, pool, item)) throw new ApiError(400, "bad_request", `item ${pool}:${item}`);
		for (const pool of Object.keys(shopTickets(reward))) if (!gacha.isPool(pool)) throw new ApiError(400, "bad_request", `tickets ${pool}`);
		if (String(b.items ?? "").trim() !== "" && shopItems(reward).length === 0) throw new ApiError(400, "bad_request", "items");
		if (String(b.tickets ?? "").trim() !== "" && Object.keys(shopTickets(reward)).length === 0) throw new ApiError(400, "bad_request", "tickets");
		if (to === "all") {
			const { rows } = await db.query<{ id: number }>(
				"INSERT INTO mail_broadcasts (title, body, coins, gems, claws, scales, tickets, items, created_at, expires_at) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10) RETURNING id",
				[JSON.stringify(title), JSON.stringify(bodyText), reward.coins, reward.gems, reward.claws, reward.scales, reward.tickets, reward.items, now(), new Date(now().getTime() + days * 86400_000)],
			);
			return { broadcast_id: Number(rows[0].id) };
		}
		const target = (await db.query<{ id: string }>("SELECT id FROM players WHERE id::text = $1 OR invite_code = $2", [to, to.toUpperCase()])).rows[0];
		if (target === undefined) throw new ApiError(404, "not_found");
		const id = await db.tx((q) => sendMail(q, data, target.id, { kind: "admin", title, body: bodyText, ...reward, expireDays: days }, now()));
		return { mail_id: id, player_id: target.id };
	});

	// 뽑기: 오늘 무료(1회) → 뽑기권 → 재화 순으로 치르고, 서버 난수로 뽑는다
	app.post("/v1/gacha/pull", (req, reply) =>
		mutate(req, reply, "gacha.pull", async (q, who, b) => {
			await live.checkDeals(req, q);
			const pool = text(b, "pool");
			const count = num(b, "count", 1, 100);
			if (!gacha.isPool(pool) || !gacha.validCount(data, count)) throw new ApiError(400, "bad_request", "pool/count");
			const day = serverDay(data, now());
			if (gacha.rows(data, pool, day).length === 0) throw new ApiError(400, "bad_request", "empty pool");
			const row = await gachaRow(q, who.playerId, pool);
			const free = count === 1 && Boolean(bal(data, "gacha.free_daily", false)) && row.free_day !== day;
			const ticket = !free && row.tickets >= count;
			// 화면이 「무료」 · 「뽑기권」 이라고 보였는데 이미 썼으면 재화로 바꿔 받지 않는다 (더 싸게 되는 것은 괜찮다)
			const ways = ["free", "ticket", "pay"];
			if (b.expect !== undefined && ways.indexOf(free ? "free" : ticket ? "ticket" : "pay") > ways.indexOf(String(b.expect))) throw new ApiError(409, "changed");
			if (ticket) {
				row.tickets -= count;
			} else if (!free) {
				const price = gacha.cost(data, pool, count);
				const kind = gacha.currency(data, pool);
				await addCurrency(q, who.playerId, kind === "coins" ? -price : 0, kind === "gems" ? -price : 0, "gacha", `${pool}x${count}`);
			}
			const rolled = gacha.roll(data, pool, count, day, row.pity, random);
			const items = [];
			for (const got of rolled.items) {
				const n = await gain(q, who.playerId, pool, got.item);
				items.push({ ...got, new: n === 1, count: n });
			}
			await saveGachaRow(q, who.playerId, pool, { pity: rolled.pity, free_day: free ? day : row.free_day, tickets: row.tickets });
			await bumpActions(q, who.playerId, day, "pull", count);
			return { items, free, ticket };
		}),
	);

	// 상점: 원(krw) 상품은 스토어 확인 뒤, 보석(gems) 상품은 보석을 빼고 지급
	app.post("/v1/shop/buy", (req, reply) =>
		mutate(req, reply, "shop.buy", async (q, who, b) => {
			const itemId = text(b, "item_id");
			const row = data.shop[itemId];
			if (row === undefined) throw new ApiError(404, "not_found");
			const bought = await q.query("SELECT 1 FROM purchases WHERE player_id = $1 AND item_id = $2 AND refunded_at IS NULL LIMIT 1", [who.playerId, itemId]);
			if (row.once === true && bought.rows.length > 0) throw new ApiError(409, "sold_out");
			const pay = String(row.pay ?? "krw");
			const price = Number(row.price ?? 0);
			// 스토어에서 이미 돈을 낸 영수증은 표가 달라도 막지 않는다
			if (pay === "gems" || typeof b.receipt !== "string" || b.receipt === "") await live.checkDeals(req, q);
			let paid: StoreReceipt | AppleReceipt = { itemId, store: "gems", storeTx: `gems:${text(b, "request_id")}`, paidMilli: null, currency: null };
			if (pay === "gems") {
				await addCurrency(q, who.playerId, 0, -price, "shop", itemId);
			} else {
				paid = await stores.verify(text(b, "store"), itemId, typeof b.receipt === "string" ? b.receipt : "", text(b, "request_id"));
			}
			await checkSandbox(q, who.playerId, paid.store);
			if (!(await claim(q, who.playerId, itemId, pay, price, paid)) && !(await claimAgain(q, who.playerId, itemId, pay, price, paid))) throw new ApiError(409, "receipt_used");
			await grantPerks(q, who.playerId, row);
			await addCurrency(q, who.playerId, Number(row.coins ?? 0), Number(row.gems ?? 0) + Number(row.bonus ?? 0), "shop", itemId);
			for (const [pool, item] of shopItems(row)) if (itemExists(data, pool, item)) await gain(q, who.playerId, pool, item);
			for (const [pool, n] of Object.entries(shopTickets(row))) {
				const g = await gachaRow(q, who.playerId, pool);
				await saveGachaRow(q, who.playerId, pool, { ...g, tickets: g.tickets + n });
			}
			return { item_id: itemId };
		}),
	);

	/** 이 거래를 이 사람의 것으로 적는다. 이미 누군가 받은 거래면 false — 지운 계정이 받은 것도 센다 (안 세면 계정을 지우고 같은 영수증으로 보석을 또 받는다) */
	async function claim(q: Queryable, playerId: string, itemId: string, pay: string, price: number, paid: Pick<StoreReceipt, "store" | "storeTx" | "paidMilli" | "currency">): Promise<boolean> {
		if ((await q.query("SELECT 1 FROM purchase_archive WHERE store = $1 AND store_tx = $2", [paid.store, paid.storeTx])).rows.length > 0) return false;
		const mine = await q.query(
			`INSERT INTO purchases (player_id, item_id, pay, price, store, store_tx, paid_milli, paid_currency) VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
			 ON CONFLICT (store, store_tx) DO NOTHING RETURNING id`,
			[playerId, itemId, pay, price, paid.store, paid.storeTx, paid.paidMilli, paid.currency],
		);
		return mine.rows.length > 0;
	}

	/** 환불한 뒤 다시 샀는데 Apple 이 처음 거래 번호를 그대로 주는 경우: 환불보다 나중에 산 새 거래면 받아 준다 (안 그러면 돈만 내고 못 받는다). 같은 새 거래도 한 번만 */
	async function claimAgain(q: Queryable, playerId: string, itemId: string, pay: string, price: number, paid: StoreReceipt | AppleReceipt): Promise<boolean> {
		if (!("tx" in paid) || paid.tx === paid.storeTx) return false;
		const ended = await q.query("SELECT 1 FROM purchases WHERE store = $1 AND store_tx = $2 AND refunded_at < $3", [paid.store, paid.storeTx, new Date(paid.purchasedAt)]);
		return ended.rows.length > 0 && claim(q, playerId, itemId, pay, price, { ...paid, storeTx: `${paid.storeTx}:${paid.tx}` });
	}

	/** 심사관 · 시험하는 사람의 샌드박스 결제는 돈이 들지 않는다 → 한 계정이 받을 수 있는 횟수를 정해 둔다. 넘으면 이미 끝난 거래로 답해 장터가 닫게 한다 */
	async function checkSandbox(q: Queryable, playerId: string, store: string): Promise<void> {
		if (store !== "apple_sandbox") return;
		const { rows } = await q.query<{ n: string }>("SELECT count(*) AS n FROM purchases WHERE player_id = $1 AND store = $2", [playerId, store]);
		if (Number(rows[0].n) >= Number(bal(data, "shop.apple.sandbox_max", 30))) throw new ApiError(409, "sold_out");
	}

	async function grantPerks(q: Queryable, playerId: string, row: Row): Promise<void> {
		for (const perk of shopPerks(row)) await q.query("INSERT INTO perks (player_id, perk) VALUES ($1, $2) ON CONFLICT DO NOTHING", [playerId, perk]);
	}

	// 산 것 복원 (App Store 심사 지침 3.1.1): 스토어 계정이 산 「한 번만 사는 것」을 지금 계정에서 다시 쓰게 한다. 평생 혜택과 물건만 — 재화와 뽑기권은 처음 산 계정이 이미 받았다.
	// 돈은 냈는데 지급되기 전에 끊긴 것이 섞여 있을 수 있다: 그것은 아직 아무도 받지 않았으므로 여기서 다루지 않고 /shop/buy 로 보내게 돌려준다 (unclaimed)
	app.post("/v1/shop/restore", (req, reply) =>
		mutate(req, reply, "shop.restore", async (q, who, b) => {
			if (!Array.isArray(b.receipts) || b.receipts.length > 30 || b.receipts.some((one) => typeof one !== "string")) throw new ApiError(400, "bad_request", "receipts");
			const restored: string[] = [];
			const unclaimed: string[] = [];
			for (const jws of b.receipts as string[]) {
				const paid = stores.apple(jws);
				const row = data.shop[paid.itemId] as Row;
				if (paid.revoked || row.once !== true || restored.includes(paid.itemId)) continue;
				if ((await q.query("SELECT 1 FROM purchases WHERE player_id = $1 AND item_id = $2 AND refunded_at IS NULL LIMIT 1", [who.playerId, paid.itemId])).rows.length > 0) {
					restored.push(paid.itemId);
					continue;
				}
				const taken = await q.query("SELECT 1 FROM purchases WHERE store = $1 AND store_tx = $2 UNION ALL SELECT 1 FROM purchase_archive WHERE store = $1 AND store_tx = $2", [paid.store, paid.storeTx]);
				if (taken.rows.length === 0) {
					unclaimed.push(paid.itemId);
					continue;
				}
				// 환불하기 전에 서명한 글이면 환불한 것을 되살리는 셈이다. 한 사람이 산 것을 아무 계정에나 나눠 주지도 못하게 계정 수를 정해 둔다
				const uses = (await q.query<{ refunded_at: Date | null }>("SELECT refunded_at FROM purchases WHERE store = $1 AND (store_tx = $2 OR store_tx LIKE $2 || ':%')", [paid.store, paid.storeTx])).rows;
				if (uses.some((one) => one.refunded_at !== null && paid.signedAt <= new Date(one.refunded_at).getTime())) continue;
				if (uses.filter((one) => one.refunded_at === null).length >= Number(bal(data, "shop.apple.restore_accounts", 5))) continue;
				const restoredTx = `${paid.storeTx}:${who.playerId}`;
				if (!(await claim(q, who.playerId, paid.itemId, "restore", 0, { ...paid, storeTx: restoredTx }))) continue;
				await grantPerks(q, who.playerId, row);
				const granted: [string, string][] = [];
				for (const [pool, item] of shopItems(row)) {
					if (!itemExists(data, pool, item) || owns((await inventoryRow(q, who.playerId, pool, item)).count, pool, item)) continue;
					await gain(q, who.playerId, pool, item);
					granted.push([pool, item]);
				}
				await q.query("UPDATE purchases SET granted = $3 WHERE store = $1 AND store_tx = $2", [paid.store, restoredTx, JSON.stringify(granted)]);
				restored.push(paid.itemId);
			}
			return { restored, unclaimed };
		}),
	);

	/** 환불한 상품에서 준 것을 거둔다 (환불 정책 제6조): 남아 있는 만큼만 — 지갑은 0 아래로 내려가지 않고, 강화에 써 버린 중복은 두고 간다. 돌려주는 값 = 실제로 거둔 것.
	 *  복원으로 받은 줄(pay = restore)은 재화를 받은 적이 없으므로 물건만, 그것도 그때 새로 준 것(granted)만 */
	async function takeBack(q: Queryable, playerId: string, itemId: string, pay: string, granted: [string, string][] | null): Promise<Row> {
		const row = (data.shop[itemId] ?? {}) as Row;
		const out = { coins: 0, gems: 0, tickets: {} as Record<string, number>, items: [] as [string, string][] };
		if (pay !== "restore") {
			const have = await wallet(q, playerId);
			out.coins = Math.min(Number(have.coins), Number(row.coins ?? 0));
			out.gems = Math.min(Number(have.gems), Number(row.gems ?? 0) + Number(row.bonus ?? 0));
			await addCurrency(q, playerId, -out.coins, -out.gems, "refund", itemId);
			for (const [pool, n] of Object.entries(shopTickets(row))) {
				const g = await gachaRow(q, playerId, pool);
				out.tickets[pool] = Math.min(g.tickets, n);
				await saveGachaRow(q, playerId, pool, { ...g, tickets: g.tickets - out.tickets[pool] });
			}
		}
		for (const [pool, item] of granted ?? shopItems(row)) {
			const taken = await q.query(
				"UPDATE inventory SET count = count - 1 WHERE player_id = $1 AND pool = $2 AND item = $3 AND count > 0 AND (count = 1 OR count - 1 > spent_dupes) RETURNING item",
				[playerId, pool, item],
			);
			if (taken.rows.length > 0) out.items.push([pool, item]);
		}
		return out;
	}

	/** 환불이 되돌려졌다: 거둔 만큼 다시 준다 */
	async function giveBack(q: Queryable, playerId: string, itemId: string, taken: Row): Promise<void> {
		await addCurrency(q, playerId, Number(taken.coins ?? 0), Number(taken.gems ?? 0), "refund_reversed", itemId);
		for (const [pool, n] of Object.entries((taken.tickets ?? {}) as Record<string, number>)) {
			const g = await gachaRow(q, playerId, pool);
			await saveGachaRow(q, playerId, pool, { ...g, tickets: g.tickets + Number(n) });
		}
		for (const [pool, item] of (taken.items ?? []) as [string, string][]) await gain(q, playerId, pool, item);
	}

	// App Store 서버 알림 (Version 2): 환불하면 그 상품으로 준 것을 거두고, 환불이 되돌려지면 다시 준다. 서명한 것이 Apple 이므로 로그인은 없다. 같은 알림이 또 와도 한 번만
	app.post("/v1/shop/apple/notify", async (req) => {
		const note = readSigned(text(body(req), "signedPayload", /^[\w.\-]{20,60000}$/), stores.appleRoot);
		const kind = String(note.notificationType ?? "");
		const inside = (note.data ?? {}) as Row;
		if (!["REFUND", "REVOKE", "REFUND_REVERSED"].includes(kind) || typeof inside.signedTransactionInfo !== "string") return { ok: true };
		const paid = stores.apple(inside.signedTransactionInfo);
		await db.tx(async (q) => {
			const back = kind === "REFUND_REVERSED";
			await q.query(
				"SELECT id FROM players WHERE id IN (SELECT player_id FROM purchases WHERE store = $1 AND (store_tx = $2 OR store_tx LIKE $2 || ':%')) ORDER BY id FOR UPDATE",
				[paid.store, paid.storeTx],
			);
			const hit = await q.query<{ id: number; player_id: string; pay: string; reclaimed: Row | null; granted: [string, string][] | null }>(
				`UPDATE purchases SET refunded_at = ${back ? "NULL" : "$3"} WHERE store = $1 AND (store_tx = $2 OR store_tx LIKE $2 || ':%') AND refunded_at IS ${back ? "NOT NULL" : "NULL"} RETURNING id, player_id, pay, reclaimed, granted`,
				back ? [paid.store, paid.storeTx] : [paid.store, paid.storeTx, now()],
			);
			for (const { id, player_id, pay, reclaimed, granted } of hit.rows) {
				if (!back) await q.query("UPDATE purchases SET reclaimed = $2 WHERE id = $1", [id, JSON.stringify(await takeBack(q, player_id, paid.itemId, pay, granted))]);
				if (back) {
					await giveBack(q, player_id, paid.itemId, reclaimed ?? {});
					await q.query("UPDATE purchases SET reclaimed = NULL WHERE id = $1", [id]);
					await grantPerks(q, player_id, data.shop[paid.itemId] as Row);
					continue;
				}
				const kept = new Set<string>();
				for (const other of (await q.query<{ item_id: string }>("SELECT item_id FROM purchases WHERE player_id = $1 AND refunded_at IS NULL", [player_id])).rows) {
					for (const perk of shopPerks(data.shop[other.item_id] ?? {})) kept.add(perk);
				}
				for (const perk of shopPerks(data.shop[paid.itemId] as Row)) if (!kept.has(perk)) await q.query("DELETE FROM perks WHERE player_id = $1 AND perk = $2", [player_id, perk]);
			}
		});
		return { ok: true };
	});

	// 강화: 항상 성공. 코인 + (정해진 단계에서) 중복
	app.post("/v1/enhance", (req, reply) =>
		mutate(req, reply, "enhance", async (q, who, b) => {
			await live.checkDeals(req, q);
			const pool = text(b, "pool");
			const item = text(b, "item");
			if ((pool !== "character" && pool !== "weapon") || !itemExists(data, pool, item)) throw new ApiError(400, "bad_request", "pool/item");
			const inv = await inventoryRow(q, who.playerId, pool, item);
			if (!owns(inv.count, pool, item)) throw new ApiError(409, "locked");
			if (inv.level >= enhance.maxLevel(data)) throw new ApiError(409, "max");
			const price = enhance.cost(data, pool, item, inv.level);
			const dupes = enhance.dupesNeeded(data, inv.level);
			if (Math.max(0, inv.count - 1 - inv.spent_dupes) < dupes) throw new ApiError(409, "dupes");
			const claws = enhance.clawsNeeded(data, inv.level);
			if ((await wallet(q, who.playerId)).claws < claws) throw new ApiError(409, "claws");
			await addCurrency(q, who.playerId, -price, 0, "enhance", `${pool}:${item}:${inv.level + 1}`, { claws: -claws });
			await q.query(
				`INSERT INTO inventory (player_id, pool, item, count, level, spent_dupes) VALUES ($1, $2, $3, 0, 1, $4)
				 ON CONFLICT (player_id, pool, item) DO UPDATE SET level = inventory.level + 1, spent_dupes = inventory.spent_dupes + $4`,
				[who.playerId, pool, item, dupes],
			);
			await bumpActions(q, who.playerId, serverDay(data, now()), "enhance", 1);
			return { level: inv.level + 1 };
		}),
	);

	// 신의 축복: 몸 오로라(용사마다) · 타격 축복(계정에 하나) 한 단계. 항상 성공. 용의 비늘 + 코인
	app.post("/v1/aura", (req, reply) =>
		mutate(req, reply, "aura", async (q, who, b) => {
			await live.checkDeals(req, q);
			const pool = text(b, "pool");
			const item = text(b, "item");
			const shared = pool === aura.STRIKE && item === aura.SHARED;
			if (!shared && (pool !== "character" || !itemExists(data, pool, item))) throw new ApiError(400, "bad_request", "pool/item");
			const inv = await inventoryRow(q, who.playerId, pool, item);
			if (!shared && !owns(inv.count, pool, item)) throw new ApiError(409, "locked");
			if (inv.aura >= aura.maxStep(data)) throw new ApiError(409, "max");
			const scales = aura.scales(data, inv.aura);
			if ((await wallet(q, who.playerId)).scales < scales) throw new ApiError(409, "scales");
			await addCurrency(q, who.playerId, -aura.coins(data, inv.aura), 0, "aura", `${pool}:${item}:${inv.aura + 1}`, { scales: -scales });
			await q.query(
				`INSERT INTO inventory (player_id, pool, item, count, aura) VALUES ($1, $2, $3, 0, 1)
				 ON CONFLICT (player_id, pool, item) DO UPDATE SET aura = inventory.aura + 1`,
				[who.playerId, pool, item],
			);
			return { step: inv.aura + 1 };
		}),
	);

	// 전투 시작: 서버 시각을 적어 둔다 (보고 때 "실제로 그만큼 시간이 지났나" 를 본다)
	app.post("/v1/battle/start", async (req, reply) => {
		const b = body(req);
		if (b.mode === "boss") {
			return mutate(req, reply, "boss.start", async (q, who, input) => {
				const started = now();
				return startRaid(q, data, who.playerId, input, started, serverDay(data, started), owns);
			});
		}
		const who = await auth(req);
		const mode = b.mode === undefined ? "story" : b.mode;
		if (mode !== "story" && mode !== "endless") throw new ApiError(400, "bad_request", "mode");
		const stageId = mode === "endless" ? "" : typeof b.stage_id === "string" ? b.stage_id : "";
		if (stageId !== "" && data.stages[stageId] === undefined) throw new ApiError(400, "bad_request", "stage_id");
		if (!(await stageOpen(db, who.playerId, stageId))) throw new ApiError(409, "locked");
		if (mode === "endless" && !(await endlessOpen(db, who.playerId))) throw new ApiError(409, "locked");
		// 랭킹 줄에 보일 용사: 무한 모드만, 가진 용사일 때만 (아니면 빈칸 — 판은 그대로 시작)
		const hero = mode === "endless" && typeof b.class_id === "string" && Object.hasOwn(data.classes, b.class_id) ? b.class_id : "";
		const classId = hero !== "" && owns((await inventoryRow(db, who.playerId, "character", hero)).count, "character", hero) ? hero : "";
		const { rows } = await db.query<{ id: string }>("INSERT INTO battles (player_id, stage_id, mode, started_at, class_id) VALUES ($1, $2, $3, $4, $5) RETURNING id", [
			who.playerId,
			stageId,
			mode,
			now(),
			classId,
		]);
		return { battle_id: rows[0].id };
	});

	// 전투 결과: 말이 되는지 보고 별 · 첫 클리어 보상 · 번 코인 · 기록 · 랭킹을 적는다
	app.post("/v1/battle/report", (req, reply) =>
		mutate(req, reply, "battle.report", async (q, who, b) => {
			const battleId = text(b, "battle_id", /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/);
			const kind = (await q.query<{ mode: string }>("SELECT mode FROM battles WHERE id = $1 AND player_id = $2", [battleId, who.playerId])).rows[0]?.mode;
			if (!kind) throw new ApiError(404, "not_found");
			if (b.mode !== undefined && b.mode !== kind) throw new ApiError(400, "bad_request", "mode");
			if (kind === "boss") return reportRaid(q, who.playerId, battleId, b, now());
			const endlessRun = kind === "endless";
			const duration = Number(bal(data, "battle_duration_sec", 300));
			const survived = num(b, "survived_sec", 0, endlessRun ? ENDLESS_MAX_SEC : duration + 1);
			const kills = Math.floor(num(b, "kills", 0, 1e6));
			const gold = Math.floor(num(b, "gold_earned", 0, 1e9));
			const ratio = num(b, "circle_ratio", 0, 1);
			const victory = b.victory === true;
			const battle = (
				await q.query<{ stage_id: string; started_at: Date; reported_at: Date | null; class_id: string }>(
					"SELECT stage_id, started_at, reported_at, class_id FROM battles WHERE id = $1 AND player_id = $2 FOR UPDATE",
					[battleId, who.playerId],
				)
			).rows[0];
			if (battle === undefined) throw new ApiError(404, "not_found");
			if (battle.reported_at !== null) throw new ApiError(409, "already_reported");
			if (!(await stageOpen(q, who.playerId, battle.stage_id))) throw new ApiError(409, "locked");
			const caps = bal<Row>(data, "backend.battle", {});
			const capMul = endlessRun ? Number(bal(data, "endless.report_caps", 2)) : 1;
			const speed = (await hasPerk(q, who.playerId, "speed_x2")) ? Number(bal(data, "shop.battle_speed", 2)) : 1;
			const realSec = (now().getTime() - new Date(battle.started_at).getTime()) / 1000;
			const needSec = (survived / speed) * Number(caps.time_ratio ?? 0.9) - Number(caps.time_slack_sec ?? 5);
			const tooMany =
				kills > Math.max(1, survived) * Number(caps.kills_per_sec ?? 10) * capMul || gold > Math.max(1, survived) * Number(caps.gold_per_sec ?? 60) * capMul;
			if (realSec < needSec || tooMany || (victory && (endlessRun || survived < duration - 1))) throw new ApiError(422, "implausible");
			// 한 사람이 두 판을 함께 할 수는 없다: 여러 판을 미리 시작해 두고 한꺼번에 보고하는 것을 막는다
			const span = Math.max(needSec, survived / speed / 2);
			const overlap = await q.query(
				`SELECT 1 FROM battles WHERE player_id = $1 AND id <> $2 AND reported_at IS NOT NULL AND span_sec > 0
				 AND started_at < $3::timestamptz + $4::float8 * interval '1 second' AND started_at + span_sec * interval '1 second' > $3::timestamptz LIMIT 1`,
				[who.playerId, battleId, battle.started_at, span],
			);
			if (overlap.rows.length > 0) throw new ApiError(422, "implausible");
			await q.query("UPDATE battles SET reported_at = $2, span_sec = $3 WHERE id = $1", [battleId, now(), span]);
			const stageId = battle.stage_id;
			const out: Row = { stars: 0, first_clear: false, reward: 0, next: "" };
			if (victory && stageId !== "") {
				let stars = 1;
				for (const need of bal<number[]>(data, "story.star_circle", [])) if (ratio >= Number(need)) stars += 1;
				const before = (await q.query<{ stars: number }>("SELECT stars FROM story_stars WHERE player_id = $1 AND stage_id = $2", [who.playerId, stageId])).rows[0];
				out.stars = Math.min(3, stars);
				out.first_clear = before === undefined;
				await q.query(
					`INSERT INTO story_stars (player_id, stage_id, stars) VALUES ($1, $2, $3)
					 ON CONFLICT (player_id, stage_id) DO UPDATE SET stars = GREATEST(story_stars.stars, $3)`,
					[who.playerId, stageId, out.stars],
				);
				if (before === undefined) {
					out.reward = Number(data.stages[stageId]?.reward ?? 0);
					out.next = nextStage(data, stageId);
					await addCurrency(q, who.playerId, Number(out.reward), 0, "first_clear", stageId);
					// 축하 선물 우편 (balance story.clear_gifts): 처음 깬 모두에게 한 번. 스토어 리뷰와 엮지 않는다 (Play 정책)
					const gift = bal<Record<string, Row>>(data, "story.clear_gifts", {})[stageId];
					if (gift !== undefined) {
						const args = [stageCode(data, stageId)];
						await sendMail(q, data, who.playerId, { kind: "clear", title: { key: "mail.clear.title", args }, body: { key: "mail.clear.body", args }, ...rewardOf(gift) }, now());
					}
				}
			}
			await q.query(
				`UPDATE stats SET plays = plays + 1, wins = wins + $2, best_sec = GREATEST(best_sec, $3), total_kills = total_kills + $4, total_gold = total_gold + $5
				 WHERE player_id = $1`,
				[who.playerId, victory ? 1 : 0, endlessRun ? 0 : survived, kills, gold],
			);
			if (endlessRun) {
				const ringSec = Math.max(1, Number(bal(data, "endless.ring_sec", 60)));
				const reached = Math.floor(survived / ringSec) + 1;
				const before = (await q.query<{ best_sec: number }>("SELECT best_sec FROM endless_records WHERE player_id = $1", [who.playerId])).rows[0];
				await q.query(
					`INSERT INTO endless_records (player_id, best_sec, best_ring, plays, updated_at) VALUES ($1, $2, $3, 1, $4)
					 ON CONFLICT (player_id) DO UPDATE SET best_sec = GREATEST(endless_records.best_sec, $2), best_ring = GREATEST(endless_records.best_ring, $3),
					 plays = endless_records.plays + 1, updated_at = $4`,
					[who.playerId, survived, reached, now()],
				);
				out.ring = reached;
				out.new_record = survived > Number(before?.best_sec ?? 0);
				await recordEndless(q, data, who.playerId, battle, survived, kills, now());
			}
			await addCurrency(q, who.playerId, gold, 0, "battle", battleId);
			await updateRankings(q, who.playerId);
			const today = serverDay(data, now());
			const adOffer = await offerAdBonus(q, data, who.playerId, battleId, gold + Number(out.reward), today, random());
			if (adOffer !== null) out.ad_offer = adOffer;
			for (const [event, amount] of [
				["battle", 1],
				["win", victory ? 1 : 0],
				["kills", kills],
				["gold", gold],
			] as const) {
				await bumpActions(q, who.playerId, today, event, amount);
			}
			return out;
		}),
	);

	// 챕터 별 보상 상자
	app.post("/v1/story/chest", (req, reply) =>
		mutate(req, reply, "story.chest", async (q, who, b) => {
			const chapterId = text(b, "chapter_id");
			const index = num(b, "index", 0, 99);
			const chests = bal<Row[]>(data, "story.chests", []);
			if (data.chapters[chapterId] === undefined || !Number.isInteger(index) || index >= chests.length) throw new ApiError(400, "bad_request", "chest");
			const ids = stageIds(data, chapterId);
			const have = (
				await q.query<{ n: number }>("SELECT COALESCE(sum(stars), 0)::int AS n FROM story_stars WHERE player_id = $1 AND stage_id = ANY($2)", [who.playerId, ids])
			).rows[0].n;
			if (Number(have) < Number(chests[index].stars ?? 0)) throw new ApiError(409, "locked");
			const fresh = await q.query("INSERT INTO story_chests (player_id, chapter_id, idx) VALUES ($1, $2, $3) ON CONFLICT DO NOTHING RETURNING idx", [
				who.playerId,
				chapterId,
				index,
			]);
			if (fresh.rows.length === 0) throw new ApiError(409, "sold_out");
			const coins = Number(chests[index].coins ?? 0);
			await addCurrency(q, who.playerId, coins, 0, "chest", `${chapterId}:${index}`);
			return { coins };
		}),
	);

	// 출석 체크: 서버 날짜로 하루 한 번. 받은 날 수를 세어 표(attendance.csv)를 차례로 (빠진 날은 처음으로 돌리지 않는다)
	app.post("/v1/attendance/claim", (req, reply) =>
		mutate(req, reply, "attendance.claim", async (q, who) => {
			if (data.attendance.length === 0) throw new ApiError(404, "not_found");
			const day = serverDay(data, now());
			const row = (await q.query<{ count: number; last_day: string }>("SELECT count, last_day FROM attendance WHERE player_id = $1", [who.playerId])).rows[0] ?? {
				count: 0,
				last_day: "",
			};
			if (row.last_day === day) throw new ApiError(409, "already");
			const reward = data.attendance[row.count % data.attendance.length];
			const coins = Number(reward.coins ?? 0);
			const gems = Number(reward.gems ?? 0);
			const tickets = shopTickets(reward);
			await addCurrency(q, who.playerId, coins, gems, "attendance", `${day}:${Number(reward.day)}`);
			for (const [pool, n] of Object.entries(tickets)) {
				const g = await gachaRow(q, who.playerId, pool);
				await saveGachaRow(q, who.playerId, pool, { ...g, tickets: g.tickets + n });
			}
			await q.query(
				`INSERT INTO attendance (player_id, count, last_day, updated_at) VALUES ($1, $2, $3, $4)
				 ON CONFLICT (player_id) DO UPDATE SET count = $2, last_day = $3, updated_at = $4`,
				[who.playerId, row.count + 1, day, now()],
			);
			await bumpActions(q, who.playerId, day, "attendance", 1);
			return { day: Number(reward.day), coins, gems, tickets };
		}),
	);

	/** 행동 하나를 센다: 일일 미션 + 그날 열린 미션 이벤트 (행동이 받아들여진 같은 트랜잭션에서) */
	async function bumpActions(q: Queryable, playerId: string, day: string, action: string, amount: number): Promise<void> {
		if (amount <= 0) return;
		await bumpDaily(q, playerId, day, action, amount);
		for (const id of openEvents(data, day)) {
			if (String(data.events[id].kind) !== "missions") continue;
			await q.query(
				`INSERT INTO event_progress (player_id, event_id, action, amount) VALUES ($1, $2, $3, $4)
				 ON CONFLICT (player_id, event_id, action) DO UPDATE SET amount = event_progress.amount + $4`,
				[playerId, id, action, amount],
			);
		}
	}

	// 일일 미션: 오늘(서버 날짜) 진행이 goal 이상인 미션의 보상 · 모은 점수로 여는 상자
	const grantReward = (q: Queryable, playerId: string, reward: Row, reason: string, ref: string) => grantRewardRow(q, data, playerId, reward, reason, ref);

	async function dailyPoints(q: Queryable, playerId: string, day: string): Promise<number> {
		const ids = (await q.query<{ mission_id: string }>("SELECT mission_id FROM daily_claims WHERE player_id = $1 AND day = $2", [playerId, day])).rows;
		return ids.reduce((sum, r) => sum + Number(data.missions[r.mission_id]?.points ?? 0), 0);
	}

	app.post("/v1/daily/claim", (req, reply) =>
		mutate(req, reply, "daily.claim", async (q, who, b) => {
			const missionId = text(b, "mission_id");
			const mission = data.missions[missionId];
			if (mission === undefined) throw new ApiError(404, "not_found");
			const day = serverDay(data, now());
			const progress = (
				await q.query<{ amount: number }>("SELECT amount FROM daily_progress WHERE player_id = $1 AND day = $2 AND event = $3", [
					who.playerId,
					day,
					String(mission.event),
				])
			).rows[0];
			if (Number(progress?.amount ?? 0) < Number(mission.goal)) throw new ApiError(409, "not_done");
			const fresh = await q.query("INSERT INTO daily_claims (player_id, day, mission_id) VALUES ($1, $2, $3) ON CONFLICT DO NOTHING RETURNING mission_id", [
				who.playerId,
				day,
				missionId,
			]);
			if (fresh.rows.length === 0) throw new ApiError(409, "already");
			return grantReward(q, who.playerId, mission, "daily", `${day}:${missionId}`);
		}),
	);

	app.post("/v1/daily/chest", (req, reply) =>
		mutate(req, reply, "daily.chest", async (q, who, b) => {
			const index = num(b, "index", 0, 99);
			const chests = bal<Row[]>(data, "missions.chests", []);
			if (!Number.isInteger(index) || index >= chests.length) throw new ApiError(400, "bad_request", "index");
			const day = serverDay(data, now());
			if ((await dailyPoints(q, who.playerId, day)) < Number(chests[index].points ?? 0)) throw new ApiError(409, "locked");
			const fresh = await q.query("INSERT INTO daily_chests (player_id, day, idx) VALUES ($1, $2, $3) ON CONFLICT DO NOTHING RETURNING idx", [
				who.playerId,
				day,
				index,
			]);
			if (fresh.rows.length === 0) throw new ApiError(409, "already");
			return grantReward(q, who.playerId, chests[index], "daily_chest", `${day}:${index}`);
		}),
	);

	// 이벤트: 기간 안에서만. 미션 이벤트는 누적 진행이 goal 이상이면 한 번, 출석 이벤트는 하루 한 번씩 표 끝까지
	function openEvent(eventId: string, kind: string): Row {
		const row = data.events[eventId];
		if (row === undefined || String(row.kind) !== kind) throw new ApiError(404, "not_found");
		if (!openEvents(data, serverDay(data, now())).includes(eventId)) throw new ApiError(409, "closed");
		return row;
	}

	app.post("/v1/event/claim", (req, reply) =>
		mutate(req, reply, "event.claim", async (q, who, b) => {
			const eventId = text(b, "event_id");
			const missionId = text(b, "mission_id");
			openEvent(eventId, "missions");
			const mission = data.eventMissions.find((m) => String(m.event_id) === eventId && String(m.id) === missionId);
			if (mission === undefined) throw new ApiError(404, "not_found");
			const have = (
				await q.query<{ amount: number }>("SELECT amount FROM event_progress WHERE player_id = $1 AND event_id = $2 AND action = $3", [
					who.playerId,
					eventId,
					String(mission.event),
				])
			).rows[0];
			if (Number(have?.amount ?? 0) < Number(mission.goal)) throw new ApiError(409, "not_done");
			const fresh = await q.query(
				"INSERT INTO event_claims (player_id, event_id, mission_id) VALUES ($1, $2, $3) ON CONFLICT DO NOTHING RETURNING mission_id",
				[who.playerId, eventId, missionId],
			);
			if (fresh.rows.length === 0) throw new ApiError(409, "already");
			return grantReward(q, who.playerId, mission, "event", `${eventId}:${missionId}`);
		}),
	);

	app.post("/v1/event/login", (req, reply) =>
		mutate(req, reply, "event.login", async (q, who, b) => {
			const eventId = text(b, "event_id");
			openEvent(eventId, "login");
			const day = serverDay(data, now());
			const days = data.eventLogin.filter((r) => String(r.event_id) === eventId);
			const row = (await q.query<{ count: number; last_day: string }>("SELECT count, last_day FROM event_login WHERE player_id = $1 AND event_id = $2", [who.playerId, eventId]))
				.rows[0] ?? { count: 0, last_day: "" };
			if (row.last_day === day || row.count >= days.length) throw new ApiError(409, "already");
			const reward = days[row.count];
			await q.query(
				`INSERT INTO event_login (player_id, event_id, count, last_day) VALUES ($1, $2, $3, $4)
				 ON CONFLICT (player_id, event_id) DO UPDATE SET count = $3, last_day = $4`,
				[who.playerId, eventId, row.count + 1, day],
			);
			return { ...(await grantReward(q, who.playerId, reward, "event_login", `${eventId}:${row.count + 1}`)), day: row.count + 1 };
		}),
	);

	// 닉네임 · 장착(돈이 걸리지 않은 것) 저장
	app.put("/v1/profile", async (req) => {
		const who = await auth(req);
		const b = body(req);
		const max = Number(bal(data, "backend.nickname_max", 8));
		if (b.nickname !== undefined) {
			const name = typeof b.nickname === "string" ? b.nickname.trim() : "";
			if ([...name].length > max || /[\u0000-\u001f\u007f]/.test(name)) throw new ApiError(400, "bad_request", "nickname");
			// 랭킹 · 친구 초대에서 다른 사람에게 보이는 이름이다 (balance.json nickname)
			if (nicknameBanned(data, name)) throw new ApiError(400, "nickname_banned");
			await db.query("UPDATE players SET nickname = $2 WHERE id = $1", [who.playerId, name]);
		}
		if (b.loadout !== undefined) {
			const json = JSON.stringify(b.loadout);
			if (b.loadout === null || typeof b.loadout !== "object" || Array.isArray(b.loadout) || json.length > LOADOUT_MAX_BYTES) {
				throw new ApiError(400, "bad_request", "loadout");
			}
			await db.query("UPDATE players SET loadout = $2 WHERE id = $1", [who.playerId, json]);
		}
		return { state: await loadState(db, who.playerId, serverDay(data, now()), now()) };
	});

	// 약관 동의를 남긴다 (버전마다 처음 받은 시각). 서버가 아는 버전보다 새것은 받지 않는다 — 없는 버전에 동의했다고 남지 않게
	app.put("/v1/consent", async (req) => {
		const who = await auth(req);
		const version = text(body(req), "terms_version", TERMS_PATTERN);
		const day = new Date(`${version}T00:00:00Z`);
		const real = !Number.isNaN(day.getTime()) && day.toISOString().startsWith(version);
		if (!real || version > String(bal(data, "legal.terms_version", ""))) throw new ApiError(400, "bad_request", "terms_version");
		await db.query("INSERT INTO consents (player_id, terms_version, agreed_at) VALUES ($1, $2, $3) ON CONFLICT DO NOTHING", [who.playerId, version, now()]);
		return { terms: version };
	});

	// 계정 삭제 (스토어 정책: 앱 안에서 지울 수 있어야 한다). 지갑 · 보유 · 기록을 모두 지운다.
	// 현금 구매 기록만은 계정과 잇는 값 없이 purchase_archive 로 옮겨 5년 둔다 (전자상거래법, 개인정보 처리방침 2번)
	app.delete("/v1/account", async (req) => {
		const who = await auth(req);
		const b = body(req);
		if (b.confirm !== "DELETE") throw new ApiError(400, "bad_request", "confirm");
		await db.tx(async (q) => {
			await q.query(
				`INSERT INTO purchase_archive (item_id, pay, price, store, store_tx, purchased_at)
				 SELECT item_id, pay, price, store, store_tx, created_at FROM purchases WHERE player_id = $1 AND pay = 'krw'
				 ON CONFLICT (store, store_tx) DO NOTHING`,
				[who.playerId],
			);
			await queueRevocation(q, who.playerId, now());
			await q.query("DELETE FROM players WHERE id = $1", [who.playerId]);
		});
		// Apple 쪽 연결도 끊는다 (지침 5.1.1). 지금 안 되면 한 시간마다 다시 한다
		await flushRevocations(db, apple).catch((err: unknown) => req.log.error(err));
		return { deleted: true };
	});

	// 랭킹 읽기 · 운영자 숨기기는 ranking.ts (registerRanking)

	/** 열린 스테이지: 이야기의 첫 스테이지거나 바로 앞을 깼을 때 (Profile.stage_open 과 같다). "" = 이야기 밖 판 */
	async function stageOpen(q: Queryable, playerId: string, stageId: string): Promise<boolean> {
		if (stageId === "" || opts.devUnlock === true) return true;
		const ids = stageIds(data);
		const at = ids.indexOf(stageId);
		if (at <= 0) return at === 0;
		return (await q.query("SELECT 1 FROM story_stars WHERE player_id = $1 AND stage_id = $2", [playerId, ids[at - 1]])).rows.length > 0;
	}

	/** 무한 모드가 열렸나: endless.unlock_stage 를 깼거나 개발 서버 */
	async function endlessOpen(q: Queryable, playerId: string): Promise<boolean> {
		if (opts.devUnlock === true) return true;
		const stage = String(bal(data, "endless.unlock_stage", ""));
		return stage === "" || (await q.query("SELECT 1 FROM story_stars WHERE player_id = $1 AND stage_id = $2", [playerId, stage])).rows.length > 0;
	}

	/** 이야기 별 판: 합친 별이 늘었을 때만 (점수만, 같은 별이면 먼저 모은 사람이 앞) */
	async function updateRankings(q: Queryable, playerId: string): Promise<void> {
		const stars = Number((await q.query<{ n: number }>("SELECT COALESCE(sum(stars), 0)::int AS n FROM story_stars WHERE player_id = $1", [playerId])).rows[0].n);
		if (stars > 0) await submitScore(q, "stars", playerId, stars, 0, "", now());
	}

	return app;
}

/** 무한 모드 한 판의 최대 (8시간 — 그보다 긴 보고는 받지 않는다) */
const ENDLESS_MAX_SEC = 8 * 3600;

/** 보상 칸만 골라낸다 (coins · gems · tickets · items) */

/** 운영자가 쓴 우편 글: { ko, en, ja, zh } 중 하나 이상 (각 200자까지) */
function langText(value: unknown): MailText {
	if (value === null || typeof value !== "object" || Array.isArray(value)) throw new ApiError(400, "bad_request", "text");
	const out: Record<string, string> = {};
	for (const lang of ["ko", "en", "ja", "zh"]) {
		const v = (value as Row)[lang];
		if (typeof v === "string" && v.trim() !== "" && v.length <= 200) out[lang] = v.trim();
	}
	if (Object.keys(out).length === 0) throw new ApiError(400, "bad_request", "text");
	return out;
}

/** 내 초대 코드 (없으면 만든다 — 헷갈리는 글자 0 O 1 I 는 빼고) */
async function inviteCode(q: Queryable, playerId: string, length: number): Promise<string> {
	const have = (await q.query<{ invite_code: string | null }>("SELECT invite_code FROM players WHERE id = $1", [playerId])).rows[0]?.invite_code;
	if (have) return have;
	for (let tries = 0; tries < 20; tries++) {
		const code = randomCode(length);
		if ((await q.query("SELECT 1 FROM players WHERE invite_code = $1", [code])).rows.length > 0) continue;
		const set = await q.query<{ invite_code: string }>("UPDATE players SET invite_code = COALESCE(invite_code, $2) WHERE id = $1 RETURNING invite_code", [playerId, code]);
		return set.rows[0].invite_code;
	}
	throw new ApiError(500, "server");
}

/** 계정을 지운 뒤 구매 기록을 두는 햇수 (전자상거래법 시행령 6조: 대금 결제 · 재화 공급 기록 5년) */
const ARCHIVE_YEARS = 5;

/** 쌓이기만 하는 표 정리 (서버가 한 시간마다): 오래된 요청 기록 · 만료된 세션 · 로그인 일회용 값 · 합치기 대기표 · 보고 없이 오래된 전투 · 5년 지난 보관 구매 기록 → 지운 줄 수 */
export async function cleanup(db: Queryable, now: Date): Promise<{ requests: number; sessions: number; battles: number; archive: number }> {
	const day = 86400_000;
	const archiveAge = new Date(now);
	archiveAge.setUTCFullYear(archiveAge.getUTCFullYear() - ARCHIVE_YEARS);
	const archive = await db.query("DELETE FROM purchase_archive WHERE purchased_at < $1 RETURNING id", [archiveAge]);
	const requests = await db.query("DELETE FROM requests WHERE created_at < $1 RETURNING request_id", [new Date(now.getTime() - 30 * day)]);
	const sessions = await db.query("DELETE FROM sessions WHERE expires_at < $1 RETURNING token_hash", [now]);
	const battles = await db.query("DELETE FROM battles WHERE reported_at IS NULL AND started_at < $1 RETURNING id", [new Date(now.getTime() - 7 * day)]);
	await db.query("DELETE FROM login_nonces WHERE expires_at < $1", [now]);
	await db.query("DELETE FROM account_tickets WHERE expires_at < $1", [now]);
	await db.query("DELETE FROM web_logins WHERE expires_at < $1", [now]);
	// 접속한 날짜는 400일 (개인정보 처리방침 2번)
	await db.query("DELETE FROM player_days WHERE day < $1::date", [new Date(now.getTime() - 400 * day).toISOString().slice(0, 10)]);
	const oldDay = new Date(now.getTime() - 14 * day).toISOString().slice(0, 10);
	for (const table of ["daily_progress", "daily_claims", "daily_chests"]) await db.query(`DELETE FROM ${table} WHERE day < $1`, [oldDay]);
	return { requests: requests.rows.length, sessions: sessions.rows.length, battles: battles.rows.length, archive: archive.rows.length };
}
