// 테스트 도우미: 메모리 PGlite(진짜 PostgreSQL) + 실제 게임 데이터 + 시계 · 난수를 손에 쥔 서버
import { createSign, generateKeyPairSync } from "node:crypto";
import { join } from "node:path";
import { buildApp } from "../src/app.ts";
import { migrate, openDb, type Db } from "../src/db.ts";
import { loadGameData, type GameData } from "../src/gamedata.ts";
import type { AppleLogin } from "../src/apple_login.ts";
import { makeIdentityVerifier, type Jwk } from "../src/identity.ts";
import type { PlayStore } from "../src/google_play.ts";
import { makeStoreVerifier } from "../src/stores.ts";
import type { WebLoginOptions } from "../src/web_login.ts";
import type { FastifyInstance } from "fastify";
import type { DiscordNews } from "../src/live.ts";

const ROOT = join(import.meta.dirname, "..", "..");

export interface Harness {
	app: FastifyInstance;
	db: Db;
	data: GameData;
	clock: { now: Date };
	randoms: number[];
	close(): Promise<void>;
	login(device?: string): Promise<{ token: string; playerId: string; state: Record<string, any> }>;
	call(method: "GET" | "POST" | "PUT" | "DELETE", url: string, token: string, payload?: object): Promise<{ status: number; body: Record<string, any> }>;
}

let seq = 0;

// 로그인 토큰 테스트용 RSA 열쇠 (Apple · Google 의 공개 키 자리에 이것을 넣는다)
const SIGNER = generateKeyPairSync("rsa", { modulusLength: 2048 });
export const TEST_KID = "test-kid";
export const TEST_JWK: Jwk = { ...(SIGNER.publicKey.export({ format: "jwk" }) as Jwk), kid: TEST_KID, alg: "RS256", use: "sig" };

/** RS256 JWT (header 를 바꿔 alg · kid 를 속여 볼 수 있다). key 를 주면 그 열쇠로 서명 (가짜 서명) */
export function signJwt(claims: object, header: object = {}, key = SIGNER.privateKey): string {
	const h = Buffer.from(JSON.stringify({ alg: "RS256", kid: TEST_KID, ...header })).toString("base64url");
	const p = Buffer.from(JSON.stringify(claims)).toString("base64url");
	return `${h}.${p}.${createSign("RSA-SHA256").update(`${h}.${p}`).sign(key).toString("base64url")}`;
}

export const OTHER_KEY = generateKeyPairSync("rsa", { modulusLength: 2048 }).privateKey;

export function requestId(): string {
	seq += 1;
	return `req-${process.pid}-${seq}-${Math.random().toString(36).slice(2, 10)}`;
}

export async function harness(opts: { allowTest?: boolean; apple?: AppleLogin; appleRoot?: string; play?: PlayStore; allowTestLogin?: boolean; devUnlock?: boolean; webLogin?: WebLoginOptions; data?: (d: GameData) => void; discord?: DiscordNews; post?: (url: string, payload: object) => Promise<boolean> } = {}): Promise<Harness> {
	const db = await openDb("", "");
	await migrate(db, join(ROOT, "server", "migrations"));
	const data = loadGameData(ROOT);
	((data.balance.backend as Record<string, unknown>).rate as Record<string, number>).burst = 1e9;
	// 출시 설정은 아무것도 안 가진 채 시작한다. 시험은 저마다 필요한 것을 가졌다고 보고, 「안 가진 것」 은 그 시험이 끈다
	(data.balance.gacha as Record<string, unknown>).own_everything = true;
	opts.data?.(data);
	const clock = { now: new Date("2026-12-14T03:00:00Z") };
	const randoms: number[] = [];
	const app = await buildApp({
		data,
		db,
		stores: makeStoreVerifier(opts.allowTest ?? true, data, { appleRoot: opts.appleRoot, play: opts.play, now: () => clock.now }),
		identity: makeIdentityVerifier({ data, allowTest: opts.allowTestLogin ?? true, now: () => clock.now, fetchJwks: async () => ({ keys: [TEST_JWK] }) }),
		random: () => (randoms.length > 0 ? (randoms.shift() as number) : 0.5),
		now: () => clock.now,
		apple: opts.apple,
		devUnlock: opts.devUnlock ?? false,
		adminKey: "test-admin-key",
		webLogin: opts.webLogin,
		discord: opts.discord,
		post: opts.post,
	});
	const call: Harness["call"] = async (method, url, token, payload) => {
		const res = await app.inject({ method, url, headers: token === "" ? {} : { authorization: `Bearer ${token}` }, payload });
		return { status: res.statusCode, body: res.json() };
	};
	return {
		app,
		db,
		data,
		clock,
		randoms,
		call,
		async close() {
			await app.close();
			await db.close();
		},
		async login(device = `device-${requestId()}`) {
			const res = await call("POST", "/v1/auth/device", "", { device_id: device });
			if (res.status !== 200) throw new Error(`login ${res.status} ${JSON.stringify(res.body)}`);
			return { token: res.body.token, playerId: res.body.player_id, state: res.body.state };
		},
	};
}

/** 지갑을 직접 채운다 (테스트 준비용 — 게임에는 이런 API 가 없다) */
export async function fund(h: Harness, playerId: string, coins: number, gems: number): Promise<void> {
	await h.db.query("UPDATE wallets SET coins = coins + $2, gems = gems + $3 WHERE player_id = $1", [playerId, coins, gems]);
}
