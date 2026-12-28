// Apple 이 서명한 글(JWS) 읽기: StoreKit 2 의 거래 증명서와 App Store 서버 알림이 같은 모양이다.
// 비밀 키가 필요 없다: 글에 든 인증서 줄(잎 → 중간 → 뿌리)의 뿌리가 우리가 아는 Apple 의 것이고, 줄이 차례로 서명되어 있고, 잎의 열쇠로 글의 서명이 맞으면 Apple 이 쓴 것이다.
// 뿌리의 지문은 https://www.apple.com/certificateauthority/AppleRootCA-G3.cer 의 sha256 (2039 년까지).
import { X509Certificate, verify } from "node:crypto";
import { ApiError } from "./errors.ts";

export const APPLE_ROOT = "63:34:3A:BF:B8:9A:6A:03:EB:B5:7E:9B:3F:5F:A7:BE:7C:4F:5C:75:6F:30:17:B3:A8:C4:88:C3:65:3E:91:79";
/** 인증서에 박힌 표시 (DER 로 적은 OID): 잎 = App Store 영수증 서명용 1.2.840.113635.100.6.11.1, 중간 = Apple 개발자 관계 1.2.840.113635.100.6.2.1 */
const LEAF_MARK = Buffer.from("060a2a864886f76364060b01", "hex");
const MIDDLE_MARK = Buffer.from("060a2a864886f76364060201", "hex");
const MAX_LENGTH = 20_000;

export interface AppleTransaction {
	transactionId: string;
	originalTransactionId: string;
	productId: string;
	sandbox: boolean;
	revoked: boolean;
	/** Apple 이 이 글에 서명한 때 · 산 때 (ms). 산 때가 없으면 0 */
	signedAt: number;
	purchasedAt: number;
	paidMilli: number | null;
	currency: string | null;
}

const bad = (why: string) => new ApiError(400, "bad_receipt", why);

/** 서명이 맞으면 속에 든 것을, 아니면 bad_receipt */
export function readSigned(jws: string, root: string = APPLE_ROOT): Record<string, unknown> {
	const parts = jws.split(".");
	if (jws.length > MAX_LENGTH || parts.length !== 3) throw bad("shape");
	const [head, body, sign] = parts as [string, string, string];
	let header: { alg?: unknown; x5c?: unknown };
	let claims: Record<string, unknown>;
	let chain: X509Certificate[];
	try {
		header = JSON.parse(Buffer.from(head, "base64url").toString("utf8"));
		claims = JSON.parse(Buffer.from(body, "base64url").toString("utf8"));
		if (header.alg !== "ES256" || !Array.isArray(header.x5c) || header.x5c.length !== 3) throw new Error("header");
		chain = header.x5c.map((one) => new X509Certificate(Buffer.from(String(one), "base64")));
	} catch {
		throw bad("shape");
	}
	const [leaf, middle, top] = chain as [X509Certificate, X509Certificate, X509Certificate];
	if (top.fingerprint256 !== root) throw bad("root");
	if (!leaf.checkIssued(middle) || !leaf.verify(middle.publicKey) || !middle.checkIssued(top) || !middle.verify(top.publicKey)) throw bad("chain");
	if (!leaf.raw.includes(LEAF_MARK) || !middle.raw.includes(MIDDLE_MARK)) throw bad("purpose");
	// 인증서는 서명한 때에 살아 있었으면 된다: 산 것 복원은 몇 해 전의 증명서를 다시 내기도 한다
	const at = Number(claims.signedDate);
	if (!Number.isFinite(at) || chain.some((c) => at < Date.parse(c.validFrom) || at > Date.parse(c.validTo))) throw bad("date");
	if (!verify("sha256", Buffer.from(`${head}.${body}`), { key: leaf.publicKey, dsaEncoding: "ieee-p1363" }, Buffer.from(sign, "base64url"))) throw bad("signature");
	return claims;
}

/** 우리 앱의 거래인지까지 본다 */
export function readTransaction(jws: string, bundle: string, root?: string): AppleTransaction {
	const c = readSigned(jws, root);
	if (c.bundleId !== bundle) throw bad("bundle");
	const text = (key: string) => {
		const value = c[key];
		if (typeof value !== "string" || value === "") throw bad(key);
		return value;
	};
	const place = text("environment");
	if (place !== "Production" && place !== "Sandbox") throw bad("environment");
	return {
		transactionId: text("transactionId"),
		originalTransactionId: text("originalTransactionId"),
		productId: text("productId"),
		sandbox: place === "Sandbox",
		revoked: c.revocationDate !== undefined && c.revocationDate !== null,
		signedAt: Number(c.signedDate),
		purchasedAt: Number.isFinite(c.purchaseDate) ? (c.purchaseDate as number) : 0,
		paidMilli: Number.isSafeInteger(c.price) ? (c.price as number) : null,
		currency: typeof c.currency === "string" && /^[A-Z]{3}$/.test(c.currency) ? c.currency : null,
	};
}
