// 로그인 토큰 확인 (docs/SERVER.md "계정"): Apple · Google 이 기기에 준 ID 토큰(OpenID Connect JWT)을 그 회사의 공개 키(JWKS)로 서버가 직접 확인한다.
// 확인하는 것: 서명(RS256 만 — alg 바꿔치기 막기) · 발급자(iss) · 받는 쪽(aud = balance account.*_audiences) · 만료(exp) · subject · nonce.
// nonce 는 여기서는 꺼내기만 하고, 서버가 준 일회용 값인지는 account.ts 가 DB 로 확인한다.
// test = 개발 · 테스트용 (ALLOW_TEST_LOGIN=1 일 때만): 토큰 "test.<subject>.<nonce>".
import { createPublicKey, verify } from "node:crypto";
import { ApiError } from "./errors.ts";
import { bal, type GameData } from "./gamedata.ts";

export interface VerifiedLogin {
	provider: string;
	/** 그 서비스의 계정 번호 (sub) — 이메일이 아니다 */
	subject: string;
	/** 토큰에 든 nonce (Apple 은 보통 서버 값의 sha256, Google 은 서버 값 그대로) */
	nonce: string;
}

/** Apple 이 보내는 계정 알림 (server-to-server): consent-revoked · account-delete · email-disabled · email-enabled */
export interface AppleNotice {
	type: string;
	subject: string;
	/** 그 일이 일어난 때 (알림이 늦게 올 수 있다). 모르면 null */
	at: Date | null;
}

export interface IdentityVerifier {
	/** 지금 받는 로그인 (aud 를 정한 것 + 켜져 있으면 test) */
	providers(): string[];
	verify(provider: string, token: string): Promise<VerifiedLogin>;
	appleNotice(payload: string): Promise<AppleNotice>;
}

/** 공개 키 하나 (JWK, RSA 는 kty · n · e) */
export type Jwk = { kid?: string; kty?: string; [key: string]: unknown };

export type JwksFetcher = (url: string) => Promise<{ keys: Jwk[] }>;

export interface IdentityOptions {
	data: GameData;
	allowTest: boolean;
	now: () => Date;
	/** 공개 키 받기 (테스트가 가짜 키를 넣는다). 기본 = https 로 받기 */
	fetchJwks?: JwksFetcher;
}

const ISSUERS: Record<string, { jwks: string; issuers: string[]; audiences: string }> = {
	apple: { jwks: "https://appleid.apple.com/auth/keys", issuers: ["https://appleid.apple.com"], audiences: "account.apple_audiences" },
	google: { jwks: "https://www.googleapis.com/oauth2/v3/certs", issuers: ["https://accounts.google.com", "accounts.google.com"], audiences: "account.google_audiences" },
};

/** 시계가 조금 어긋난 기기 · 서버를 봐준다 (초) */
const CLOCK_SKEW_SEC = 120;
/** 공개 키를 다시 받는 간격: 평소 · 모르는 kid 가 왔을 때 (키를 바꾼 직후) */
const JWKS_TTL_MS = 3600_000;
const JWKS_RETRY_MS = 60_000;
const TEST_TOKEN = /^test\.([A-Za-z0-9_-]{1,64})\.([A-Za-z0-9_-]{8,128})$/;

async function httpsJwks(url: string): Promise<{ keys: Jwk[] }> {
	const res = await fetch(url, { signal: AbortSignal.timeout(5000) });
	if (!res.ok) throw new Error(`jwks ${url} ${res.status}`);
	return (await res.json()) as { keys: Jwk[] };
}

function decodePart(part: string): Record<string, unknown> {
	const parsed: unknown = JSON.parse(Buffer.from(part, "base64url").toString("utf-8"));
	if (parsed === null || typeof parsed !== "object" || Array.isArray(parsed)) throw new Error("jwt part");
	return parsed as Record<string, unknown>;
}

export function makeIdentityVerifier(opts: IdentityOptions): IdentityVerifier {
	const fetchJwks = opts.fetchJwks ?? httpsJwks;
	const cache = new Map<string, { keys: Jwk[]; at: number }>();

	const audiences = (provider: string): string[] => {
		const list = bal<unknown>(opts.data, ISSUERS[provider]?.audiences ?? "", []);
		return Array.isArray(list) ? list.filter((a): a is string => typeof a === "string" && a !== "") : [];
	};

	async function key(url: string, kid: string): Promise<Jwk> {
		const t = opts.now().getTime();
		let entry = cache.get(url);
		const find = () => entry?.keys.find((k) => k.kid === kid);
		if (entry === undefined || t - entry.at > JWKS_TTL_MS || (find() === undefined && t - entry.at > JWKS_RETRY_MS)) {
			try {
				entry = { keys: (await fetchJwks(url)).keys ?? [], at: t };
				cache.set(url, entry);
			} catch {
				if (entry === undefined) throw new ApiError(503, "login_unavailable");
			}
		}
		const found = find();
		if (found === undefined) throw new ApiError(401, "bad_login");
		return found;
	}

	/** 서명 · 발급자 · 받는 쪽 · 만료를 확인한 JWT 의 내용 */
	async function claims(provider: string, token: string): Promise<Record<string, unknown>> {
		const spec = ISSUERS[provider];
		const aud = audiences(provider);
		if (aud.length === 0) throw new ApiError(501, "login_unavailable");
		const parts = token.split(".");
		if (parts.length !== 3) throw new ApiError(401, "bad_login");
		let header: Record<string, unknown>;
		let body: Record<string, unknown>;
		try {
			header = decodePart(parts[0]);
			body = decodePart(parts[1]);
		} catch {
			throw new ApiError(401, "bad_login");
		}
		if (header.alg !== "RS256" || typeof header.kid !== "string") throw new ApiError(401, "bad_login");
		const jwk = await key(spec.jwks, header.kid);
		let good = false;
		try {
			good = verify("RSA-SHA256", Buffer.from(`${parts[0]}.${parts[1]}`), createPublicKey({ key: jwk as never, format: "jwk" }), Buffer.from(parts[2], "base64url"));
		} catch {
			good = false;
		}
		if (!good) throw new ApiError(401, "bad_login");
		if (typeof body.iss !== "string" || !spec.issuers.includes(body.iss)) throw new ApiError(401, "bad_login");
		const tokenAud = Array.isArray(body.aud) ? body.aud : [body.aud];
		if (!tokenAud.some((a) => typeof a === "string" && aud.includes(a))) throw new ApiError(401, "bad_login");
		const nowSec = opts.now().getTime() / 1000;
		if (typeof body.exp !== "number" || body.exp + CLOCK_SKEW_SEC < nowSec) throw new ApiError(401, "login_expired");
		if (typeof body.iat === "number" && body.iat - CLOCK_SKEW_SEC > nowSec) throw new ApiError(401, "bad_login");
		return body;
	}

	return {
		providers() {
			const out = Object.keys(ISSUERS).filter((p) => audiences(p).length > 0);
			if (opts.allowTest) out.push("test");
			return out;
		},

		async verify(provider, token) {
			if (provider === "test") {
				if (!opts.allowTest) throw new ApiError(403, "test_login_off");
				const m = TEST_TOKEN.exec(token);
				if (m === null) throw new ApiError(401, "bad_login");
				return { provider, subject: m[1], nonce: m[2] };
			}
			if (ISSUERS[provider] === undefined) throw new ApiError(400, "bad_request", "provider");
			const body = await claims(provider, token);
			if (typeof body.sub !== "string" || body.sub === "" || body.sub.length > 255) throw new ApiError(401, "bad_login");
			if (typeof body.nonce !== "string" || body.nonce === "") throw new ApiError(401, "bad_login");
			return { provider, subject: body.sub, nonce: body.nonce };
		},

		async appleNotice(payload) {
			const body = await claims("apple", payload);
			const raw = body.events;
			let events: unknown = raw;
			if (typeof raw === "string") {
				try {
					events = JSON.parse(raw);
				} catch {
					throw new ApiError(400, "bad_request", "events");
				}
			}
			const e = events as { type?: unknown; sub?: unknown; event_time?: unknown } | null;
			if (e === null || typeof e !== "object" || typeof e.type !== "string" || typeof e.sub !== "string") throw new ApiError(400, "bad_request", "events");
			// Apple 의 안내서는 초로, 실제 알림은 1/1000 초로 적는다
			const at = Number(e.event_time);
			return { type: e.type, subject: e.sub, at: Number.isFinite(at) && at > 0 ? new Date(at < 1e11 ? at * 1000 : at) : null };
		},
	};
}
