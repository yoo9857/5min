## 앱 장터의 결제 창으로 가는 문: 부탁도 답도 한 번에 한 줄씩 JSON 으로 주고받는다.
## App Store = addons/five_sign_in/ios/store.swift (환경 변수로) · Google Play = native/android/sign_in 의 FiveStore (신호로). 두 쪽이 같은 말을 쓴다
## 켜지는 때: balance backend.store = "store" (출시), 또는 태그 pay 를 단 시험판. 그 밖에는 테스트 결제 그대로다
extends RefCounted

const APPLE := "apple"
const GOOGLE := "google"
const ASK := "FIVE_STORE_ASK"
const SAY := "FIVE_STORE_SAY"
const NATIVE := "FiveStore"
const NATIVE_SAID := "said"

## 상품 id → 그 나라 돈으로 적은 값 ("₩5,900" · "$4.99"). 심사 지침: 결제할 돈을 그대로 보여 준다
static var prices: Dictionary[String, String] = {}
## 장터가 값을 묻는 말에 답한 적이 있나 (답에 없는 상품은 아직 장터에 없는 것이다)
static var answered := false
var _asks: Array[Dictionary] = []
var _heard: Array[String] = []


## 이 기기의 장터 (PC 는 없음 = "")
static func store() -> String:
	if Engine.has_singleton(NATIVE):
		return GOOGLE
	return APPLE if OS.get_environment("FIVE_NATIVE") != "" else ""


static func on() -> bool:
	return store() != "" and (str(GameDB.bal("backend.store", "test")) == "store" or OS.has_feature("pay"))


static func product_of(item_id: String) -> String:
	return _prefix() + item_id


static func item_of(product: String) -> String:
	return product.trim_prefix(_prefix())


static func _prefix() -> String:
	return str(GameDB.bal("shop.google.prefix" if store() == GOOGLE else "shop.apple.prefix", ""))


func ask(what: Dictionary) -> void:
	if store() != GOOGLE:
		_asks.append(what)
		return
	var play := Engine.get_singleton(NATIVE)
	if not play.is_connected(NATIVE_SAID, _hear_play):
		play.connect(NATIVE_SAID, _hear_play)
	play.call("ask", JSON.stringify(what))


func _hear_play(line: String) -> void:
	_heard.append(line)


## 온 답 하나 (없으면 {}). 부를 때마다 밀린 부탁도 하나 내보낸다
func hear() -> Dictionary:
	if not _asks.is_empty() and OS.get_environment(ASK) == "":
		OS.set_environment(ASK, JSON.stringify(_asks.pop_front()))
	var said: String = _heard.pop_front() if not _heard.is_empty() else OS.get_environment(SAY)
	if said == "":
		return {}
	OS.unset_environment(SAY)
	var answer: Variant = JSON.parse_string(said)
	return answer if answer is Dictionary else {}
