// Google Play 결제: 산 사람의 폰이 준 구매 번호(purchase token)를 구글에 물어 확인하고, 지급한 뒤 「받았다」 를 알리고, 취소 · 환불된 구매를 읽어 온다.
//   사흘 안에 「받았다」 를 알리지 않은 구매는 구글이 돈을 돌려준다 → 지급할 때 google_unsettled 에 적고 알려질 때까지 되풀이한다 (안 하면 물건은 주고 돈은 못 받는다).
//   열쇠 = Google Cloud 서비스 계정의 JSON. 서버 .env 의 GOOGLE_PLAY_KEY 에만 둔다 (docs/SERVER.md 「Google Play 결제」). 없으면 ready = false: 501 store_unavailable
import { createPrivateKey, sign, type KeyObject } from "node:crypto";
import type { Db, Queryable } from "./db.ts";
import { ApiError } from "./errors.ts";
import type { GameData } from "./gamedata.ts";
import { ask as askOutside, type Answer, type Ask } from "./outside.ts";

const HOST = "https://androidpublisher.googleapis.com/androidpublisher/v3/applications";
const TOKEN_URL = "https://oauth2.googleapis.com/token";
const SCOPE = "https://www.googleapis.com/auth/androidpublisher";
const PASS_SEC = 3600;
/** 주소에 그대로 들어가므로 이 글자들만 */
const TOKEN_PATTERN = /^[A-Za-z0-9._-]{20,1500}$/;
/** 구글이 「그런 구매는 없다」 고 답하는 번호들: 잘못된 값 · 없는 구매 · 오래전에 끝난 구매 */
const UNKNOWN = [400, 404, 410];
/** 이만큼 지난 것은 구글이 이미 돌려줬거나 끝낸 것이다 */
const GIVE_UP_DAYS = 30;

export interface PlayPurchase {
	productId: string;
	state: "PURCHASED" | "CANCELLED" | "PENDING" | "PURCHASE_STATE_UNSPECIFIED";
	/** 라이선스 테스터의 구매: 돈이 들지 않는다 */
	test: boolean;
	quantity: number;
	purchasedAt: number;
	/** 구글이 「받았다」 를 들었나 · 다시 살 수 있게 썼다고 알렸나 */
	acknowledged: boolean;
	consumed: boolean;
}

export interface PlayStore {
	ready: boolean;
	find(token: string): Promise<PlayPurchase>;
	/** 지급했다고 알린다. keep = 한 번만 사는 것 (갖고 있는 채로), 아니면 써서 다시 살 수 있게. 이미 알린 것이면 true, 알리지 못했으면 까닭을 던진다 */
	settle(productId: string, token: string, keep: boolean): Promise<boolean>;
	/** 그때부터 취소 · 환불된 구매 번호 (30일 전까지만 된다) */
	voided(since: number): Promise<string[]>;
}

interface Account { client_email: string; private_key: string; private_key_id: string }

/** 잘못 붙여 넣은 열쇠 때문에 게임 서버 전체가 켜지지 않으면 안 된다: 결제만 닫는다. 오류 글에 열쇠 조각이 섞이므로 그대로 남기지 않는다 */
function readKey(text: string): { account: Account; key: KeyObject } | null {
	try {
		const account = JSON.parse(text.trimStart().startsWith("{") ? text : Buffer.from(text, "base64").toString("utf8")) as Account;
		return { account, key: createPrivateKey(account.private_key) };
	} catch {
		console.error("google play: GOOGLE_PLAY_KEY 를 읽을 수 없다 → 안드로이드 결제를 닫아 둔다");
		return null;
	}
}

/** key = 서비스 계정 JSON 그대로 또는 그 base64 (한 줄짜리 .env 에 넣기 좋게) */
export function makePlayStore(opts: { key: string; app: string; now: () => Date; ask?: Ask }): PlayStore {
	const read = opts.key === "" || opts.app === "" ? null : readKey(opts.key);
	if (read === null) {
		const closed = async (): Promise<never> => { throw new ApiError(501, "store_unavailable"); };
		return { ready: false, find: closed, settle: async () => false, voided: async () => [] };
	}
	const { account, key } = read;
	const ask = opts.ask ?? askOutside;
	let pass = { value: "", until: 0 };

	async function bearer(): Promise<string> {
		const at = opts.now().getTime();
		if (at < pass.until) return pass.value;
		const pack = (value: object) => Buffer.from(JSON.stringify(value)).toString("base64url");
		const iat = Math.floor(at / 1000);
		const text = `${pack({ alg: "RS256", typ: "JWT", kid: account.private_key_id })}.${pack({ iss: account.client_email, scope: SCOPE, aud: TOKEN_URL, iat, exp: iat + PASS_SEC })}`;
		const assertion = `${text}.${sign("sha256", Buffer.from(text), key).toString("base64url")}`;
		const res = await ask(TOKEN_URL, { method: "POST", form: { grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion } });
		if (res.status !== 200 || typeof res.body.access_token !== "string") throw new Error(`google play: 서비스 계정으로 들어가지 못했다 (${res.status} ${String(res.body.error ?? "")})`);
		pass = { value: res.body.access_token, until: at + (Number(res.body.expires_in ?? PASS_SEC) - 60) * 1000 };
		return pass.value;
	}

	async function call(path: string, method: "GET" | "POST" = "GET"): Promise<Answer> {
		const res = await ask(`${HOST}/${opts.app}/purchases/${path}`, { method, bearer: await bearer() });
		if (res.status === 401) pass = { value: "", until: 0 };
		return res;
	}

	const known = (res: Answer, what: string): Answer => {
		if (res.status !== 200) throw new Error(`google play: ${what} ${res.status} ${JSON.stringify(res.body.error ?? "").slice(0, 300)}`);
		return res;
	};

	async function find(token: string): Promise<PlayPurchase> {
		if (!TOKEN_PATTERN.test(token)) throw new ApiError(400, "bad_receipt", "token");
		const res = await call(`productsv2/tokens/${token}`);
		if (UNKNOWN.includes(res.status)) throw new ApiError(400, "bad_receipt", `google ${res.status}`);
		const bought = known(res, "구매 확인").body as {
			productLineItem?: { productId?: string; productOfferDetails?: { quantity?: number; consumptionState?: string } }[];
			purchaseStateContext?: { purchaseState?: PlayPurchase["state"] };
			testPurchaseContext?: object;
			purchaseCompletionTime?: string;
			acknowledgementState?: string;
		};
		const lines = bought.productLineItem ?? [];
		const offer = lines[0]?.productOfferDetails;
		if (lines.length !== 1) throw new ApiError(400, "bad_receipt", `${lines.length} lines`);
		return {
			productId: String(lines[0].productId ?? ""),
			state: bought.purchaseStateContext?.purchaseState ?? "PURCHASE_STATE_UNSPECIFIED",
			test: bought.testPurchaseContext !== undefined,
			quantity: Number(offer?.quantity ?? 1),
			purchasedAt: Date.parse(bought.purchaseCompletionTime ?? "") || 0,
			acknowledged: bought.acknowledgementState === "ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED",
			consumed: offer?.consumptionState === "CONSUMPTION_STATE_CONSUMED",
		};
	}

	return {
		ready: true,
		find,
		async settle(productId, token, keep) {
			const res = await call(`products/${encodeURIComponent(productId)}/tokens/${token}:${keep ? "acknowledge" : "consume"}`, "POST");
			if (res.status >= 200 && res.status < 300) return true;
			const now = await find(token);
			if (now.state === "CANCELLED" || (keep ? now.acknowledged : now.consumed)) return true;
			throw new Error(`google play: 「받았다」 를 알리지 못했다 ${productId} ${res.status} ${JSON.stringify(res.body.error ?? "").slice(0, 300)}`);
		},
		async voided(since) {
			const out: string[] = [];
			let page = "";
			do {
				const { body } = known(await call(`voidedpurchases?${page === "" ? `startTime=${since}` : `token=${encodeURIComponent(page)}`}`), "환불 목록");
				for (const one of (body.voidedPurchases ?? []) as { purchaseToken?: string }[]) if (one.purchaseToken) out.push(one.purchaseToken);
				page = String((body.tokenPagination as { nextPageToken?: string } | undefined)?.nextPageToken ?? "");
			} while (page !== "");
			return out;
		},
	};
}

/** 지급하는 트랜잭션 안에서: 이 구매는 구글에 「받았다」 를 알려야 한다 */
export async function oweSettle(q: Queryable, itemId: string, token: string, at: Date): Promise<void> {
	await q.query("INSERT INTO google_unsettled (token, item_id, created_at) VALUES ($1, $2, $3) ON CONFLICT DO NOTHING", [token, itemId, at]);
}

/** 적어 둔 것을 알린다. 알린 수. only = 방금 지급한 그 구매만, 비우면 밀린 것 모두 (한 시간마다). 하나라도 못 알리면 나머지를 마친 뒤 그 까닭을 던진다 */
export async function settleOwed(db: Db, play: PlayStore, data: GameData, prefix: string, at: Date, only = ""): Promise<number> {
	if (!play.ready) return 0;
	const rows = (await db.query<{ token: string; item_id: string }>("SELECT token, item_id FROM google_unsettled WHERE $1 = '' OR token = $1 ORDER BY created_at", [only])).rows;
	let done = 0;
	let failed: unknown = null;
	for (const { token, item_id } of rows) {
		const told = await play.settle(prefix + item_id, token, data.shop[item_id]?.once === true).catch((err: unknown) => { failed = err; return false; });
		if (!told) continue;
		await db.query("DELETE FROM google_unsettled WHERE token = $1", [token]);
		done += 1;
	}
	const lost = await db.query("DELETE FROM google_unsettled WHERE created_at < $1 RETURNING token", [new Date(at.getTime() - GIVE_UP_DAYS * 86400_000)]);
	if (lost.rows.length > 0) failed = new Error(`google play: ${lost.rows.length}건은 ${GIVE_UP_DAYS}일 동안 알리지 못해 그만둔다`, { cause: failed });
	if (failed !== null) throw failed;
	return done;
}
