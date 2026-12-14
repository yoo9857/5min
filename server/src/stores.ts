// 결제 확인: 원(krw) 상품은 스토어가 돈을 받았다는 증거(영수증)를 서버가 직접 확인한 뒤에만 지급한다.
// test = 개발용 (ALLOW_TEST_PURCHASE=1 일 때만). google · apple 은 스토어 계정 · 키를 받은 뒤 붙인다 (docs/SERVER.md "결제 검증").
import { ApiError } from "./errors.ts";

export interface StoreReceipt {
	store: string;
	/** 스토어의 거래 번호 — purchases(store, store_tx) 가 유일해서 같은 영수증으로 두 번 지급되지 않는다 */
	storeTx: string;
}

export interface StoreVerifier {
	verify(store: string, itemId: string, receipt: string, requestId: string): Promise<StoreReceipt>;
}

export function makeStoreVerifier(allowTest: boolean): StoreVerifier {
	return {
		async verify(store, _itemId, _receipt, requestId) {
			if (store === "test") {
				if (!allowTest) throw new ApiError(403, "test_purchase_off");
				return { store, storeTx: `test:${requestId}` };
			}
			if (store === "google" || store === "apple") throw new ApiError(501, "store_unavailable");
			throw new ApiError(400, "bad_request", "store");
		},
	};
}
