// 요청 읽기 · 작은 도구 (app.ts 와 account.ts 가 같이 쓴다)
import { createHash, randomBytes } from "node:crypto";
import type { FastifyRequest } from "fastify";
import { ApiError } from "./errors.ts";
import type { Row } from "./gamedata.ts";

/** 기기 id (게임이 처음 켤 때 만든 임의의 긴 값) */
export const DEVICE_PATTERN = /^[A-Za-z0-9_-]{16,128}$/;

/** 사람이 읽고 옮겨 적는 코드의 글자 (헷갈리는 0 O 1 I 를 뺀 32글자) — 초대 코드 · 인계 코드 */
export const CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";

export function sha256(text: string): string {
	return createHash("sha256").update(text).digest("hex");
}

/** CODE_ALPHABET 으로 length 글자 (글자 하나 = 5비트, 치우침 없이: 256 은 32 의 배수) */
export function randomCode(length: number): string {
	return Array.from(randomBytes(length), (b) => CODE_ALPHABET[b % CODE_ALPHABET.length]).join("");
}

export function body(req: FastifyRequest): Row {
	const b = req.body;
	if (b === null || typeof b !== "object" || Array.isArray(b)) throw new ApiError(400, "bad_request", "body");
	return b as Row;
}

export function text(b: Row, key: string, pattern?: RegExp): string {
	const v = b[key];
	if (typeof v !== "string" || (pattern !== undefined && !pattern.test(v))) throw new ApiError(400, "bad_request", key);
	return v;
}

export function num(b: Row, key: string, min: number, max: number): number {
	const v = b[key];
	if (typeof v !== "number" || !Number.isFinite(v) || v < min || v > max) throw new ApiError(400, "bad_request", key);
	return v;
}

/** 열쇠마다 토큰 통: 초당 perSec 개씩 차고 최대 burst 개. 비면 거절 (서버 한 대 기준 — 여러 대면 프록시에서 막는다) */
export function makeLimiter(perSec: number, burst: number, now: () => Date): (key: string) => boolean {
	const buckets = new Map<string, { tokens: number; at: number }>();
	return (key) => {
		const t = now().getTime() / 1000;
		const b = buckets.get(key) ?? { tokens: burst, at: t };
		b.tokens = Math.min(burst, b.tokens + (t - b.at) * perSec);
		b.at = t;
		if (buckets.size > 50_000) buckets.clear();
		buckets.set(key, b);
		if (b.tokens < 1) return false;
		b.tokens -= 1;
		return true;
	};
}
