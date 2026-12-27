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

export interface Buckets {
	/** 이 열쇠의 통에 남은 것 (시간만큼 채운 뒤) */
	left(key: string): number;
	/** 하나 꺼낸다. 비었으면 꺼내지 않고 false */
	take(key: string): boolean;
	readonly size: number;
}

/** 열쇠마다 토큰 통: 초당 perSec 개씩 차고 최대 burst 개 (서버 한 대 기준 — 여러 대면 프록시에서 막는다).
 *  통이 most 개를 넘으면 다시 가득 찬 것(= 없는 것과 같다)부터 버리고, 그래도 많으면 오래 조용한 것부터 버린다.
 *  한꺼번에 비우면 주소를 많이 바꿔 가며 두드리는 것만으로 모두의 제한이 풀린다 */
export function makeBuckets(perSec: number, burst: number, now: () => Date, most = 50_000): Buckets {
	const buckets = new Map<string, { tokens: number; at: number }>();
	const seconds = () => now().getTime() / 1000;
	const tokens = (b: { tokens: number; at: number }, t: number) => Math.min(burst, b.tokens + Math.max(0, t - b.at) * perSec);
	const tidy = (t: number) => {
		for (const [key, b] of buckets) if (tokens(b, t) >= burst) buckets.delete(key);
		// Map 은 넣은 순서를 지킨다. 쓸 때마다 다시 넣으므로 앞에 있는 것이 가장 오래 조용한 것이다
		for (const key of buckets.keys()) {
			if (buckets.size <= most * 0.8) break;
			buckets.delete(key);
		}
	};
	const left = (key: string) => {
		const b = buckets.get(key);
		return b === undefined ? burst : tokens(b, seconds());
	};
	return {
		left,
		take(key) {
			const had = left(key);
			const ok = had >= 1;
			// 막혔을 때도 다시 넣는다: 계속 두드리는 사람이 '오래 조용한 것' 이 되어 풀려나지 않게
			buckets.delete(key);
			buckets.set(key, { tokens: ok ? had - 1 : had, at: seconds() });
			if (buckets.size > most) tidy(seconds());
			return ok;
		},
		get size() { return buckets.size; },
	};
}

export const makeLimiter = (perSec: number, burst: number, now: () => Date): ((key: string) => boolean) => makeBuckets(perSec, burst, now).take;
