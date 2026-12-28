// 결제 확인: 원(krw) 상품은 스토어가 돈을 받았다는 증거(영수증)를 서버가 직접 확인한 뒤에만 지급한다.
// test = 개발용 (ALLOW_TEST_PURCHASE=1 일 때만). apple = 거래 증명서를 여기서 바로 확인한다 (apple_receipt.ts, 비밀 키 없음). google 은 아직 (docs/SERVER.md "결제 검증").
import { APPLE_ROOT, readTransaction, type AppleTransaction } from "./apple_receipt.ts";
import { ApiError } from "./errors.ts";
import { bal, type GameData } from "./gamedata.ts";

export interface StoreReceipt {
	store: string;
	/** 스토어의 거래 번호 — purchases(store, store_tx) 가 유일해서 같은 영수증으로 두 번 지급되지 않는다 */
	storeTx: string;
	itemId: string;
	/** 실제로 낸 돈 (그 나라 통화의 1/1000). 모르면 null */
	paidMilli: number | null;
	currency: string | null;
}

/** Apple 의 거래: tx = 이번 거래의 번호 (한 번만 사는 것의 storeTx 는 처음 산 번호라 둘이 다를 수 있다), signedAt · purchasedAt = ms */
export interface AppleReceipt extends StoreReceipt {
	tx: string;
	revoked: boolean;
	signedAt: number;
	purchasedAt: number;
}

export interface StoreVerifier {
	verify(store: string, itemId: string, receipt: string, requestId: string): Promise<StoreReceipt | AppleReceipt>;
	/** Apple 의 거래 증명서 하나 (산 것 복원 · 환불 알림) */
	apple(jws: string): AppleReceipt;
	/** 서명을 확인하는 뿌리 인증서의 지문 (알림을 읽을 때 같은 것을 쓴다) */
	appleRoot: string;
}

export function makeStoreVerifier(allowTest: boolean, data: GameData, appleRoot = APPLE_ROOT): StoreVerifier {
	const bundle = String(bal(data, "shop.apple.bundle", ""));
	const prefix = String(bal(data, "shop.apple.prefix", ""));

	/** 심사관과 시험하는 사람은 샌드박스에서 산다. 심사는 운영 서버로 하므로 받아 주되 매출에 섞이지 않게 이름을 달리한다.
	 *  한 번만 사는 것은 복원할 때 거래 번호가 달라져도 처음 번호가 같다 */
	function apple(jws: string): AppleReceipt {
		const t: AppleTransaction = readTransaction(jws, bundle, appleRoot);
		if (prefix === "" || !t.productId.startsWith(prefix)) throw new ApiError(400, "bad_receipt", "product");
		const itemId = t.productId.slice(prefix.length);
		const row = data.shop[itemId];
		if (row === undefined || String(row.pay ?? "krw") !== "krw") throw new ApiError(400, "bad_receipt", "item");
		return {
			store: t.sandbox ? "apple_sandbox" : "apple",
			storeTx: row.once === true ? t.originalTransactionId : t.transactionId,
			itemId, paidMilli: t.paidMilli, currency: t.currency, revoked: t.revoked,
			tx: t.transactionId, signedAt: t.signedAt, purchasedAt: t.purchasedAt,
		};
	}

	return {
		appleRoot,
		apple,
		async verify(store, itemId, receipt, requestId) {
			if (store === "test") {
				if (!allowTest) throw new ApiError(403, "test_purchase_off");
				return { store, storeTx: `test:${requestId}`, itemId, paidMilli: null, currency: null };
			}
			if (store === "apple") {
				const paid = apple(receipt);
				if (paid.itemId !== itemId) throw new ApiError(400, "bad_receipt", "item");
				if (paid.revoked) throw new ApiError(409, "refunded");
				return paid;
			}
			if (store === "google") throw new ApiError(501, "store_unavailable");
			throw new ApiError(400, "bad_request", "store");
		},
	};
}
