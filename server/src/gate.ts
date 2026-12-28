// 문: 점검 중이거나 앱이 너무 옛 버전이면 모든 요청을 앞에서 막는다 (docs/SERVER.md "문").
//   점검      → 503 { error: "maintenance", until }     until = 예상 끝 시각 (모르면 null)
//   옛 버전   → 426 { error: "update_required" }        게임은 x-app: android/1.2.0 을 늘 보낸다
// 규칙 · 확률 · 가격은 앱과 서버에 같이 들어 있어서, 서버만 바뀌면 옛 앱은 틀린 값을 보여 준다 → 그 버전을 막는다.
//   GET  /v1/admin/gate   (x-admin-key) 지금 값
//   POST /v1/admin/gate   { maintenance?, from?, until?, min_*?, latest_*? } 준 것만 바꾼다. 배포 없이 바로 듣는다
// 점검 예고: from 을 적어 두면 게임이 미리 알리고(src/live.ts), 그때가 되면 저절로 닫힌다. 여는 것은 늘 사람이 한다.
import type { FastifyInstance, FastifyRequest } from "fastify";
import type { Db } from "./db.ts";
import { ApiError } from "./errors.ts";
import { body } from "./util.ts";

export interface GateContext {
	db: Db;
	now: () => Date;
	adminKey: string;
	sameSecret(given: unknown, secret: string): boolean;
}

interface Gate {
	maintenance: boolean;
	maintenance_from: Date | null;
	maintenance_until: Date | null;
	min_android: string;
	min_ios: string;
	latest_android: string;
	latest_ios: string;
}

/** 밖에 보이는 모양 (시각은 ISO 글자) */
export type GateView = Pick<Gate, "maintenance" | "min_android" | "min_ios" | "latest_android" | "latest_ios"> & { from: string | null; until: string | null };

/** 막혀 있어도 지나가는 길: 상태 확인 · 운영자 · 로그인 회사가 부르는 주소 (브라우저 · Apple 서버라 앱 버전이 없다) */
const OPEN = [/^\/v1\/(health|ready|live)$/, /^\/v1\/live\/data\//, /^\/admin(\/|$)/, /^\/v1\/admin\//, /^\/v1\/account\/google\/callback$/, /^\/v1\/(account|shop)\/apple\/notify$/];
const APP = /^([a-z]{2,12})\/(\d{1,5}(?:\.\d{1,5}){0,3})$/;
export const VERSION = /^\d{1,5}(\.\d{1,5}){0,3}$/;
/** 다른 길로 고친 값(psql)도 이만큼 뒤에는 듣는다 */
const REFRESH_MS = 15_000;

/** a 가 b 보다 옛 버전인가 (1.10 > 1.9, 빠진 자리는 0) */
export function older(a: string, b: string): boolean {
	const x = a.split(".").map(Number);
	const y = b.split(".").map(Number);
	for (let i = 0; i < Math.max(x.length, y.length); i++) {
		const d = (x[i] ?? 0) - (y[i] ?? 0);
		if (d !== 0) return d < 0;
	}
	return false;
}

/** x-app 머리글 "android/1.2.0" → 기기 · 버전 (모양이 틀리면 null) */
export function appOf(header: unknown): { os: string; version: string } | null {
	const found = typeof header === "string" ? APP.exec(header) : null;
	return found === null ? null : { os: found[1], version: found[2] };
}

/** 이 앱을 막아야 하나. 머리글이 없으면 이 기능이 생기기 전의 앱이다 → 최소 버전을 하나라도 정했으면 막는다 */
export function outdated(app: unknown, gate: Pick<Gate, "min_android" | "min_ios">): boolean {
	const who = appOf(app);
	if (who === null) return gate.min_android !== "" || gate.min_ios !== "";
	const min = who.os === "android" ? gate.min_android : who.os === "ios" ? gate.min_ios : "";
	return min !== "" && older(who.version, min);
}

export async function registerGate(app: FastifyInstance, ctx: GateContext): Promise<() => GateView> {
	const { db, now } = ctx;
	const read = async () => (await db.query<Gate>("SELECT maintenance, maintenance_from, maintenance_until, min_android, min_ios, latest_android, latest_ios FROM gate WHERE id = 1")).rows[0];
	let gate = await read();
	let readAt = Date.now();
	const iso = (at: Date | null) => (at === null ? null : new Date(at).toISOString());
	const shut = () => gate.maintenance || (gate.maintenance_from !== null && new Date(gate.maintenance_from) <= now());
	const shown = (): GateView => ({
		maintenance: shut(), from: shut() ? null : iso(gate.maintenance_from), until: iso(gate.maintenance_until),
		min_android: gate.min_android, min_ios: gate.min_ios, latest_android: gate.latest_android, latest_ios: gate.latest_ios,
	});

	app.addHook("onRequest", async (req, reply) => {
		if (Date.now() - readAt > REFRESH_MS) {
			readAt = Date.now();
			// DB 가 잠깐 안 되면 마지막으로 읽은 값을 그대로 쓴다
			gate = await read().catch(() => gate);
		}
		const path = req.url.split("?")[0];
		if (OPEN.some((p) => p.test(path))) return;
		if (shut()) return reply.status(503).send({ error: "maintenance", until: shown().until });
		if (outdated(req.headers["x-app"], gate)) return reply.status(426).send({ error: "update_required" });
	});

	const guard = (req: FastifyRequest) => {
		if (ctx.adminKey === "" || !ctx.sameSecret(req.headers["x-admin-key"], ctx.adminKey)) throw new ApiError(401, "unauthorized");
	};
	app.get("/v1/admin/gate", async (req) => {
		guard(req);
		gate = await read();
		return shown();
	});
	app.post("/v1/admin/gate", async (req) => {
		guard(req);
		const b = body(req);
		const next = { ...(await read()) };
		if (b.maintenance !== undefined) {
			if (typeof b.maintenance !== "boolean") throw new ApiError(400, "bad_request", "maintenance");
			next.maintenance = b.maintenance;
			next.maintenance_from = null;
			if (!b.maintenance) next.maintenance_until = null;
		}
		if (b.from !== undefined) {
			const at = b.from === null || b.from === "" ? null : new Date(String(b.from));
			if (at !== null && (Number.isNaN(at.getTime()) || at.getTime() <= now().getTime() || next.maintenance)) throw new ApiError(400, "bad_request", "from");
			next.maintenance_from = at;
			if (at === null && !next.maintenance) next.maintenance_until = null;
		}
		if (b.until !== undefined) {
			const at = b.until === null || b.until === "" ? null : new Date(String(b.until));
			if (at !== null && (Number.isNaN(at.getTime()) || at.getTime() <= now().getTime())) throw new ApiError(400, "bad_request", "until");
			next.maintenance_until = at;
		}
		if (next.maintenance_from !== null && next.maintenance_until !== null && new Date(next.maintenance_until) <= new Date(next.maintenance_from)) throw new ApiError(400, "bad_request", "until");
		for (const key of ["min_android", "min_ios", "latest_android", "latest_ios"] as const) {
			if (b[key] === undefined) continue;
			if (typeof b[key] !== "string" || (b[key] !== "" && !VERSION.test(b[key]))) throw new ApiError(400, "bad_request", key);
			next[key] = b[key];
		}
		await db.query("UPDATE gate SET maintenance = $1, maintenance_until = $2, min_android = $3, min_ios = $4, updated_at = $5, maintenance_from = $6, latest_android = $7, latest_ios = $8 WHERE id = 1", [
			next.maintenance, next.maintenance_until, next.min_android, next.min_ios, now(), next.maintenance_from, next.latest_android, next.latest_ios,
		]);
		gate = next;
		readAt = Date.now();
		return shown();
	});
	return shown;
}
