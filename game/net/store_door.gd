## 앱 장터의 결제 창으로 가는 문. 지금은 App Store 만 (addons/five_sign_in/ios/store.swift): 부탁도 답도 한 번에 한 줄씩 JSON 으로 주고받는다.
## 켜지는 때: balance backend.store = "store" (출시), 또는 태그 pay 를 단 시험판. 그 밖에는 테스트 결제 그대로다
extends RefCounted

const ASK := "FIVE_STORE_ASK"
const SAY := "FIVE_STORE_SAY"

## 상품 id → 그 나라 돈으로 적은 값 ("₩5,900" · "$4.99"). 심사 지침: 결제할 돈을 그대로 보여 준다
static var prices: Dictionary[String, String] = {}
var _asks: Array[Dictionary] = []


static func on() -> bool:
	return OS.get_environment("FIVE_NATIVE") != "" and (str(GameDB.bal("backend.store", "test")) == "store" or OS.has_feature("pay"))


static func product_of(item_id: String) -> String:
	return str(GameDB.bal("shop.apple.prefix", "")) + item_id


static func item_of(product: String) -> String:
	return product.trim_prefix(str(GameDB.bal("shop.apple.prefix", "")))


func ask(what: Dictionary) -> void:
	_asks.append(what)


## 온 답 하나 (없으면 {}). 부를 때마다 밀린 부탁도 하나 내보낸다
func hear() -> Dictionary:
	if not _asks.is_empty() and OS.get_environment(ASK) == "":
		OS.set_environment(ASK, JSON.stringify(_asks.pop_front()))
	var said := OS.get_environment(SAY)
	if said == "":
		return {}
	OS.unset_environment(SAY)
	var answer: Variant = JSON.parse_string(said)
	return answer if answer is Dictionary else {}
