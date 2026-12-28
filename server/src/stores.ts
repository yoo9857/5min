// 결제 확인: 원(krw) 상품은 스토어가 돈을 받았다는 증거(영수증)를 서버가 직접 확인한 뒤에만 지급한다.
// test = 개발용 (ALLOW_TEST_PURCHASE=1 일 때만). apple = 거래 증명서를 여기서 바로 확인 (apple_receipt.ts, 비밀 키 없음). google = 구매 번호를 구글에 묻는다 (google_play.ts, 서비스 계정). docs/SERVER.md "결제 검증"
import { APPLE_ROOT, readTransaction, type AppleTransaction } from "./apple_receipt.ts";
import { ApiError } from "./errors.ts";
import { bal, type GameData, type Row } from "./gamedata.ts";
import { makePlayStore, type PlayStore } from "./google_play.ts";

export interface StoreReceipt {
	store: string;
	/** 스토어의 거래 번호 — purchases(store, store_tx) 가 유일해서 같은 영수증으로 두 번 지급되지 않는다 */
	storeTx: string;
	itemId: string;
	/** 실제로 낸 돈 (그 나라 통화의 1/1000). 모르면 null */
	paidMilli: number | null;
	currency: string | null;
}

/** 스토어의 거래: tx = 이번 거래의 번호 (Apple 에서 한 번만 사는 것의 storeTx 는 처음 산 번호라 둘이 다를 수 있다), signedAt = 스토어가 그렇다고 말한 때 · purchasedAt = 산 때 (ms) */
export interface StoreDeal extends StoreReceipt {
	tx: string;
	revoked: boolean;
	signedAt: number;
	purchasedAt: number;
}

export interface StoreVerifier {
	verify(store: string, itemId: string, receipt: string, requestId: string): Promise<StoreReceipt | StoreDeal>;
	/** 받은 영수증이 무엇인가 (산 것 복원) */
	read(store: string, receipt: string): Promise<StoreDeal>;
	/** Apple 의 거래 증명서 하나 (환불 알림) */
	apple(jws: string): StoreDeal;
	/** 서명을 확인하는 뿌리 인증서의 지문 (알림을 읽을 때 같은 것을 쓴다) */
	appleRoot: string;
	play: PlayStore;
}

export function makeStoreVerifier(allowTest: boolean, data: GameData, opts: { appleRoot?: string; play?: PlayStore; now?: () => Date } = {}): StoreVerifier {
	const appleRoot = opts.appleRoot ?? APPLE_ROOT;
	const now = opts.now ?? (() => new Date());
	const play = opts.play ?? makePlayStore({ key: "", app: "", now });

	/** 스토어의 상품 이름 → 우리 상품 */
	function itemOf(store: string, product: string): { itemId: string; row: Row } {
		const prefix = productPrefix(data, store);
		if (prefix === "" || !product.startsWith(prefix)) throw new ApiError(400, "bad_receipt", "product");
		const itemId = product.slice(prefix.length);
		const row = data.shop[itemId];
		if (row === undefined || String(row.pay ?? "krw") !== "krw") throw new ApiError(400, "bad_receipt", "item");
		return { itemId, row };
	}

	/** 심사관과 시험하는 사람은 샌드박스에서 산다. 심사는 운영 서버로 하므로 받아 주되 매출에 섞이지 않게 이름을 달리한다.
	 *  한 번만 사는 것은 복원할 때 거래 번호가 달라져도 처음 번호가 같다 */
	function apple(jws: string): StoreDeal {
		const t: AppleTransaction = readTransaction(jws, String(bal(data, "shop.apple.bundle", "")), appleRoot);
		const { itemId, row } = itemOf("apple", t.productId);
		return {
			store: t.sandbox ? "apple_sandbox" : "apple",
			storeTx: row.once === true ? t.originalTransactionId : t.transactionId,
			itemId, paidMilli: t.paidMilli, currency: t.currency, revoked: t.revoked,
			tx: t.transactionId, signedAt: t.signedAt, purchasedAt: t.purchasedAt,
		};
	}

	/** 낸 돈은 구매 확인에 들어 있지 않다 (Play Console 의 매출 보고서에 있다). 여러 개를 한꺼번에 사는 것은 켜지 않는다 */
	async function google(token: string): Promise<StoreDeal> {
		const bought = await play.find(token);
		const { itemId } = itemOf("google", bought.productId);
		if (bought.state === "PENDING") throw new ApiError(409, "pay_pending");
		if (bought.quantity !== 1 || !["PURCHASED", "CANCELLED"].includes(bought.state)) throw new ApiError(400, "bad_receipt", `${bought.state} x${bought.quantity}`);
		return {
			store: bought.test ? "google_sandbox" : "google",
			storeTx: token, tx: token, itemId, paidMilli: null, currency: null,
			revoked: bought.state === "CANCELLED", signedAt: now().getTime(), purchasedAt: bought.purchasedAt,
		};
	}

	async function read(store: string, receipt: string): Promise<StoreDeal> {
		if (store === "apple") return apple(receipt);
		if (store === "google") return google(receipt);
		throw new ApiError(400, "bad_request", "store");
	}

	return {
		appleRoot,
		apple,
		play,
		read,
		async verify(store, itemId, receipt, requestId) {
			if (store === "test") {
				if (!allowTest) throw new ApiError(403, "test_purchase_off");
				return { store, storeTx: `test:${requestId}`, itemId, paidMilli: null, currency: null };
			}
			const paid = await read(store, receipt);
			if (paid.itemId !== itemId) throw new ApiError(400, "bad_receipt", "item");
			if (paid.revoked) throw new ApiError(409, "refunded");
			return paid;
		},
	};
}

/** 스토어의 상품 이름 = 이 앞말 + shop.csv 의 id */
export function productPrefix(data: GameData, store: string): string {
	return String(bal(data, `shop.${store}.prefix`, ""));
}
