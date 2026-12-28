## 상점의 계산원 (HttpBackend 아래): 장터의 결제 창 → 증명서를 서버에 → 서버가 준 것을 확인하면 장터에 「받았다」.
## 돈을 낸 뒤 끊기거나 꺼져도 잃지 않는다: 「받았다」 고 하기 전에는 장터가 켤 때마다 같은 거래를 다시 내밀고, 서버는 같은 거래를 두 번 주지 않는다
extends Node

const StoreDoor := preload("res://game/net/store_door.gd")
const AgeBand := preload("res://game/net/age_band.gd")
## 서버가 이미 끝낸 거래라는 답: 더 줄 것이 없으니 장터에서도 닫는다
const CLOSED: Array[String] = ["", "receipt_used", "sold_out", "refunded"]
## 그 가운데 아무것도 주지 않은 것. Google Play 는 닫지 않고 두면 사흘 뒤 돈을 돌려주므로 닫지 않는다 (App Store 는 닫지 않으면 켤 때마다 되풀이될 뿐이다)
const UNGIVEN: Array[String] = ["sold_out", "refunded"]
const AGAIN_SEC := 30.0

var door := StoreDoor.new()
var _http: HttpBackend
var _served := ""
## 지금 결제 창을 띄운 상품 · 그 답을 기다리는 곳
var _buying := ""
var _buyer := Callable()
var _restorer := Callable()
## 서버에 보내는 중이거나 끊겨서 남은 거래: 거래 번호 → { product, tx, jws }
var _sending := {}
## 거래 번호 → 그 결과를 기다리는 곳. 같은 거래가 두 길(구매 창 · 밀린 거래)로 들어와도 누른 사람은 답을 받는다
var _asked: Dictionary[String, Callable] = {}
var _left := {}
var _wait := 0.0
## 값을 아직 못 받았으면 다시 물을 때까지
var _price_wait := AGAIN_SEC


func _init(http: HttpBackend) -> void:
	_http = http
	process_mode = Node.PROCESS_MODE_ALWAYS


## 서버에 들어가기 전(처음 켰는데 끊김)에는 장터를 부르지 않고 먼저 로그인한다. 누구의 것인지 모르는 결제는 답을 받을 수 없어 단추가 잠긴 채 남는다
func buy(item_id: String, done: Callable) -> void:
	var cash := str((GameDB.shop.get(item_id, {}) as Dictionary).get("pay", "krw")) == "krw"
	if not cash or not StoreDoor.on():
		_http._mutate("/v1/shop/buy", { "item_id": item_id, "store": "test" }, func(r: Dictionary) -> void:
			var error := str(r.get("error", ""))
			done.call({ "error": Backend.ERR_STORE if error in ["store_unavailable", "test_purchase_off"] else error }))
		return
	if _http._player_id == "":
		_http._login_then(buy.bind(item_id, done), done)
		return
	if _buying != "":
		done.call({ "error": Backend.ERR_BUSY })
		return
	_buying = StoreDoor.product_of(item_id)
	_buyer = done
	door.ask({ "op": "buy", "product": _buying, "account": _http._player_id })


## 산 것 복원 → done({ error, count })
func restore(done: Callable) -> void:
	if not StoreDoor.on():
		done.call({ "error": Backend.ERR_STORE, "count": 0 })
		return
	if _http._player_id == "":
		_http._login_then(restore.bind(done), func(r: Dictionary) -> void: done.call({ "error": str(r["error"]), "count": 0 }))
		return
	if _restorer.is_valid():
		done.call({ "error": Backend.ERR_BUSY, "count": 0 })
		return
	_restorer = done
	door.ask({ "op": "restore" })


func _process(delta: float) -> void:
	if not StoreDoor.on() or _http._player_id == "":
		return
	if _served != _http._player_id:
		_served = _http._player_id
		_ask_prices()
		door.ask({ "op": "watch", "kept": GameDB.shop.keys().filter(_once).map(StoreDoor.product_of) })
		door.ask({ "op": "age" })
	take(door.hear())
	if StoreDoor.prices.is_empty():
		_price_wait -= delta
		if _price_wait <= 0.0:
			_ask_prices()
	_wait -= delta
	if not _left.is_empty() and _wait <= 0.0:
		_wait = AGAIN_SEC
		for deal: Dictionary in _left.values():
			_deliver(deal, Callable())


## 켤 때 끊겨 있었으면 값을 못 받는다 → 받을 때까지 가끔 다시 묻는다
func _ask_prices() -> void:
	_price_wait = AGAIN_SEC
	var ids: Array[String] = []
	for id: String in GameDB.shop:
		if str(GameDB.shop[id].get("pay", "krw")) == "krw":
			ids.append(StoreDoor.product_of(id))
	door.ask({ "op": "products", "ids": ids })


func take(answer: Dictionary) -> void:
	match str(answer.get("op", "")):
		"products":
			StoreDoor.answered = true
			for one: Dictionary in answer.get("list", []):
				StoreDoor.prices[StoreDoor.item_of(str(one["product"]))] = str(one["price"])
			GameLog.info("Store", "products %d" % StoreDoor.prices.size())
			Backend.store_changed.emit()
		"paid":
			_deliver(answer, Callable())
		"bought":
			var done := _buyer
			_buying = ""
			_buyer = Callable()
			var error := str(answer.get("error", ""))
			if error == "":
				_deliver(answer, done)
			elif done.is_valid():
				done.call({ "error": Backend.ERR_STORE if error == "unavailable" else "pay_" + error })
		"restored":
			_restored(answer)
		"age":
			AgeBand.hear(answer)


## 증명서를 서버에. 결과를 모르는 채 끊기면 들고 있다가 다시 보낸다
func _deliver(deal: Dictionary, done: Callable) -> void:
	var tx := str(deal["tx"])
	if done.is_valid():
		_asked[tx] = done
	if _sending.has(tx):
		return
	_sending[tx] = true
	_http._mutate("/v1/shop/buy", { "item_id": StoreDoor.item_of(str(deal["product"])), "store": StoreDoor.store(), "receipt": str(deal["jws"]) }, func(r: Dictionary) -> void:
		_sending.erase(tx)
		var error := str(r.get("error", ""))
		if error in CLOSED:
			_left.erase(tx)
			if StoreDoor.store() == StoreDoor.APPLE or not error in UNGIVEN:
				door.ask({ "op": "finish", "tx": tx, "keep": _once(StoreDoor.item_of(str(deal["product"]))) })
		elif ServerReply.unsure(error):
			_left[tx] = deal
			_wait = AGAIN_SEC
			error = "pay_later"
		if not _asked.has(tx):
			return
		var answer := _asked[tx]
		_asked.erase(tx)
		if error == "receipt_used":
			_already(deal, answer)
		else:
			answer.call({ "error": error }), true)


## 한 번만 사는 상품인가 (Google Play 에서는 닫아도 「써 버림」 이 아니라 산 사람의 것으로 남긴다)
static func _once(item_id: String) -> bool:
	return bool((GameDB.shop.get(item_id, {}) as Dictionary).get("once", false))


## 방금 결제 창을 마쳤는데 서버는 이미 끝난 거래라고 한다. 여러 번 사는 것 = 밀린 거래로 먼저 도착해 지급됐다.
## 한 번만 사는 것 = 이 스토어 계정이 예전에 (지운 계정 · 다른 계정에서) 산 것이라 장터가 돈을 받지 않고 그때의 거래를 준다 → 복원해 준다
func _already(deal: Dictionary, answer: Callable) -> void:
	var item := StoreDoor.item_of(str(deal["product"]))
	if not _once(item):
		answer.call({ "error": "" })
		return
	_http._mutate("/v1/shop/restore", { "store": StoreDoor.store(), "receipts": [str(deal["jws"])] }, func(r: Dictionary) -> void:
		var error := str(r.get("error", ""))
		answer.call({ "error": error if error != "" or item in r.get("restored", []) else "receipt_used" }), true)


func _restored(answer: Dictionary) -> void:
	var done := _restorer
	_restorer = Callable()
	var deals: Array = answer.get("list", [])
	if str(answer.get("error", "")) != "" or deals.is_empty():
		done.call({ "error": "pay_" + str(answer["error"]) if str(answer.get("error", "")) != "" else "", "count": 0 })
		return
	_http._mutate("/v1/shop/restore", { "store": StoreDoor.store(), "receipts": deals.map(func(d: Dictionary) -> String: return str(d["jws"])) }, func(r: Dictionary) -> void:
		var missed: Array = r.get("unclaimed", [])
		for deal: Dictionary in deals:
			if StoreDoor.item_of(str(deal["product"])) in missed:
				_deliver(deal, Callable())
		done.call({ "error": str(r.get("error", "")), "count": (r.get("restored", []) as Array).size() + missed.size() }))
