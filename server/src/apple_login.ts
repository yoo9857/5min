// Sign in with Apple 의 뒷일: 로그인 때 받은 코드를 연결 값(refresh token)으로 바꿔 두고, 계정을 지우거나 연결을 풀 때 그 값으로 Apple 쪽 연결을 끊는다.
//   App Store 지침 5.1.1(v): 계정을 만들 수 있는 앱은 계정을 지울 때 Apple 로그인도 끊어야 한다.
//   열쇠(.p8)는 Apple 개발자 사이트에서 만들어 서버 .env 에만 둔다 (docs/SERVER.md 「Apple 로그인 끊기」). 없으면 ready = false: 로그인은 되고 끊기만 하지 않는다.
import { createPrivateKey, sign } from "node:crypto";
import type { Db, Queryable } from "./db.ts";

const HOST = "https://appleid.apple.com";
const SECRET_SEC = 300;
const TIMEOUT_MS = 5000;
/** 이만큼 해도 안 되면 그만둔다 (한 시간마다 한 번 → 한 달). Apple 이 이미 끊은 값이면 바로 200 을 준다 */
const MAX_TRIES = 720;

export type FormPost = (url: string, form: Record<string, string>) => Promise<{ status: number; body: Record<string, unknown> }>;

export interface AppleLogin {
	ready: boolean;
	/** 로그인 코드 → 연결 값. 실패하면 "" (로그인을 막지 않는다) */
	exchange(code: string): Promise<string>;
	revoke(token: string): Promise<boolean>;
}

const post: FormPost = async (url, form) => {
	const res = await fetch(url, { method: "POST", headers: { "content-type": "application/x-www-form-urlencoded" }, body: new URLSearchParams(form).toString(), signal: AbortSignal.timeout(TIMEOUT_MS) });
	const raw = await res.text();
	let parsed: unknown = {};
	try {
		parsed = raw === "" ? {} : JSON.parse(raw);
	} catch {
		parsed = {};
	}
	return { status: res.status, body: parsed !== null && typeof parsed === "object" ? (parsed as Record<string, unknown>) : {} };
};

/** key = .p8 의 글 그대로 또는 그 base64 (한 줄짜리 .env 에 넣기 좋게) */
export function makeAppleLogin(opts: { teamId: string; keyId: string; key: string; clientId: string; now: () => Date; send?: FormPost }): AppleLogin {
	const ready = opts.teamId !== "" && opts.keyId !== "" && opts.key !== "" && opts.clientId !== "";
	if (!ready) return { ready, exchange: async () => "", revoke: async () => false };
	const pem = opts.key.includes("BEGIN") ? opts.key : Buffer.from(opts.key, "base64").toString("utf8");
	const key = createPrivateKey(pem);
	const send = opts.send ?? post;
	const secret = (): string => {
		const pack = (value: object) => Buffer.from(JSON.stringify(value)).toString("base64url");
		const iat = Math.floor(opts.now().getTime() / 1000);
		const text = `${pack({ alg: "ES256", kid: opts.keyId })}.${pack({ iss: opts.teamId, iat, exp: iat + SECRET_SEC, aud: HOST, sub: opts.clientId })}`;
		return `${text}.${sign("sha256", Buffer.from(text), { key, dsaEncoding: "ieee-p1363" }).toString("base64url")}`;
	};
	return {
		ready,
		async exchange(code) {
			const res = await send(`${HOST}/auth/token`, { client_id: opts.clientId, client_secret: secret(), code, grant_type: "authorization_code" }).catch(() => null);
			return res !== null && res.status === 200 && typeof res.body.refresh_token === "string" ? res.body.refresh_token : "";
		},
		async revoke(token) {
			const res = await send(`${HOST}/auth/revoke`, { client_id: opts.clientId, client_secret: secret(), token, token_type_hint: "refresh_token" }).catch(() => null);
			return res !== null && res.status === 200;
		},
	};
}

/** 지우기 직전에 (같은 트랜잭션): 이 사람의 Apple 연결 값을 끊을 것에 적는다 */
export async function queueRevocation(q: Queryable, playerId: string, at: Date): Promise<void> {
	await q.query(
		"INSERT INTO apple_revocations (token, created_at) SELECT apple_refresh, $2 FROM identities WHERE player_id = $1 AND provider = 'apple' AND apple_refresh IS NOT NULL ON CONFLICT DO NOTHING",
		[playerId, at],
	);
}

/** 적어 둔 것을 끊는다. 끊은 수 (지운 직후와 한 시간마다 부른다) */
export async function flushRevocations(db: Db, apple: AppleLogin): Promise<number> {
	if (!apple.ready) return 0;
	const rows = (await db.query<{ token: string }>("SELECT token FROM apple_revocations ORDER BY created_at LIMIT 50")).rows;
	let done = 0;
	for (const { token } of rows) {
		if (await apple.revoke(token)) {
			await db.query("DELETE FROM apple_revocations WHERE token = $1", [token]);
			done += 1;
		} else {
			await db.query("UPDATE apple_revocations SET tries = tries + 1 WHERE token = $1", [token]);
		}
	}
	await db.query("DELETE FROM apple_revocations WHERE tries >= $1", [MAX_TRIES]);
	return done;
}
