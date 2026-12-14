// 테스트 도우미: 메모리 PGlite(진짜 PostgreSQL) + 실제 게임 데이터 + 시계 · 난수를 손에 쥔 서버
import { join } from "node:path";
import { buildApp } from "../src/app.ts";
import { migrate, openDb, type Db } from "../src/db.ts";
import { loadGameData, type GameData } from "../src/gamedata.ts";
import { makeStoreVerifier } from "../src/stores.ts";
import type { FastifyInstance } from "fastify";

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

export function requestId(): string {
	seq += 1;
	return `req-${process.pid}-${seq}-${Math.random().toString(36).slice(2, 10)}`;
}

export async function harness(opts: { allowTest?: boolean; devUnlock?: boolean; data?: (d: GameData) => void } = {}): Promise<Harness> {
	const db = await openDb("", "");
	await migrate(db, join(ROOT, "server", "migrations"));
	const data = loadGameData(ROOT);
	((data.balance.backend as Record<string, unknown>).rate as Record<string, number>).burst = 1e9;
	opts.data?.(data);
	const clock = { now: new Date("2026-12-14T03:00:00Z") };
	const randoms: number[] = [];
	const app = await buildApp({
		data,
		db,
		stores: makeStoreVerifier(opts.allowTest ?? true),
		random: () => (randoms.length > 0 ? (randoms.shift() as number) : 0.5),
		now: () => clock.now,
		devUnlock: opts.devUnlock ?? false,
		adminKey: "test-admin-key",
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
