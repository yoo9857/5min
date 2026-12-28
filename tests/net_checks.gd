## 끊김 · 되풀이 · 기기 시계 (HttpBackend, 2026-12-27 출시 전 점검): 이긴 판을 잃지 않고, 「무료」 라고 보인 단추가 보석을 쓰지 않고, 값이 두 번 나가지 않는다.
## 서버 쪽 규칙은 server/test/fair_play.test.ts
extends RefCounted

const StoreDoor := preload("res://game/net/store_door.gd")
const ShopLock := preload("res://game/app/pages/shop_lock.gd")
const SESSION := "user://test_net_session.json"


## 답을 하나로 정해 둔 HttpBackend: 되풀이 · 로그인까지 진짜 길을 지나간다
class FixedHttp extends HttpBackend:
	var code := 200
	var raw := ""

	func _send(method: int, path: String, body: Dictionary, done: Callable, attempt: int = 0, authed: bool = true, request_owner := "") -> void:
		_on_reply(HTTPRequest.RESULT_SUCCESS, code, raw.to_utf8_buffer(), [method, path, body, done, attempt, authed, request_owner])


## 답을 손에 쥔 HttpBackend: 보낸 [길, 본문, 답할 곳] 을 모아 두고 시험이 답한다
class HeldHttp extends HttpBackend:
	var sent: Array[Array] = []
	## 길 → 그 요청에 적은 주인
	var owners := {}

	func _send(_method: int, path: String, body: Dictionary, done: Callable, _attempt: int = 0, _authed: bool = true, request_owner := "") -> void:
		owners[path] = request_owner
		sent.append([path, body, done])

	func answer(reply: Dictionary) -> void:
		var last: Array = sent.pop_front()
		(last[2] as Callable).call({ "ok": str(reply.get("error", "")) == "", "error": "" }.merged(reply, true))


func run(check: Callable) -> void:
	var saved := Profile.data.duplicate(true)
	var day := Gacha.server_day
	_report(check)
	_draft(check)
	_store(check)
	_play_store(check)
	_first_buy(check)
	_start(check)
	_owner(check)
	_web_login(check)
	_pay(check)
	_loadout(check)
	_clock(check)
	_strangers(check)
	_session(check)
	Profile.data = saved
	Gacha.server_day = day
	ServerClock.skew = 0
	_clear()


func _clear() -> void:
	for suffix: String in ["", SaveStore.BACKUP_SUFFIX, SaveStore.TEMP_SUFFIX, SaveStore.KEPT_SUFFIX]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SESSION + suffix))


func _http() -> HeldHttp:
	_clear()
	var http := HeldHttp.new()
	http.session_path = SESSION
	http._player_id = "p1"
	http._token = "t"
	return http


func _filed() -> Array:
	return SaveStore.new(SESSION, 1, {}).load_data().get("pending_reports", [])


## 우리 서버가 아닌 것의 답 (앞에 선 장비의 안내 페이지 · 잘린 글 · 빈 답): 성공도 거절도 아니다
func _strangers(check: Callable) -> void:
	for odd: Array in [[200, "<html>login</html>"], [200, ""], [403, "Forbidden"], [200, "[1,2]"], [404, "{\"error\""]]:
		var http := FixedHttp.new()
		_clear()
		http.session_path = SESSION
		http._player_id = "p1"
		http._token = "t"
		http._battle_id = "b9"
		http.code = int(odd[0])
		http.raw = str(odd[1])
		var got: Array[Dictionary] = []
		http.report_battle("forest_1", true, { "survived_sec": 300.0 }, func(r: Dictionary) -> void: got.append(r))
		for i: int in 6:
			http._process(10.0)
		check.call(got.size() == 1 and bool(got[0]["pending"]) and _filed().size() == 1, "낯선 답 %s: 이긴 판을 지우지 않고 다음에 다시 보낸다" % str(odd))
		http.free()
	var guest := FixedHttp.new()
	guest.session_path = SESSION
	guest._player_id = "p1"
	guest.raw = "{}"
	var before := JSON.stringify(Profile.data)
	var said: Array[Dictionary] = []
	guest._login_then(func() -> void: pass, func(r: Dictionary) -> void: said.append(r))
	check.call(said.size() == 1 and guest._player_id == "p1" and JSON.stringify(Profile.data) == before, "로그인: 계정이 빠진 답에 이 기기의 진행을 비우지 않는다")
	guest.free()


## 게스트 계정의 열쇠는 이 파일의 기기 번호뿐이다
func _session(check: Callable) -> void:
	_clear()
	var http := HeldHttp.new()
	http.session_path = SESSION
	http._ready()
	var id := http.device_id()
	http._save_session()
	http.free()
	FileAccess.open(SESSION, FileAccess.WRITE).close()
	var again := HeldHttp.new()
	again.session_path = SESSION
	again._ready()
	check.call(id.length() > 16 and again.device_id() == id, "세션: 쓰다가 꺼져 빈 파일이 돼도 같은 계정으로 이어진다")
	again.free()
	_clear()
	JsonIO.write(SESSION, { "device_id": "old-device", "token": "t1", "player_id": "p7" }, false)
	var moved := HeldHttp.new()
	moved.session_path = SESSION
	moved._ready()
	check.call(moved.device_id() == "old-device" and moved._player_id == "p7", "세션: 예전 모양의 파일도 읽는다")
	moved._save_session()
	moved.free()
	var kept := HeldHttp.new()
	kept.session_path = SESSION
	kept._ready()
	check.call(kept.device_id() == "old-device" and kept._token == "t1", "세션: 새 모양으로 옮겨 적어도 그대로")
	kept.free()


func _report(check: Callable) -> void:
	var http := _http()
	var got: Array[Dictionary] = []
	var keep := func(r: Dictionary) -> void: got.append(r)
	http._battle_id = "b1"
	http.report_battle("forest_1", true, { "survived_sec": 300.0, "kills": 9 }, keep)
	check.call(_filed().size() == 1 and str(_filed()[0]["battle_id"]) == "b1", "결과: 답을 기다리는 동안 이미 파일에 있다 (결과 화면에서 앱을 꺼도 남는다)")
	http._flush_reports()
	check.call(http.sent.size() == 1, "결과: 보내는 중인 것을 sync 가 겹쳐 보내지 않는다")
	http.answer({ "error": Backend.ERR_OFFLINE })
	check.call(bool(got[0]["pending"]) and _filed().size() == 1, "결과: 끊기면 「나중에 저장」 으로 남는다")
	http._flush_reports()
	check.call(http.sent.size() == 1 and str(http.sent[0][1]["request_id"]) == str(_filed()[0]["request_id"]), "결과: 다음 sync 때 같은 request_id 로")
	http.answer({ "stars": 3 })
	check.call(_filed().is_empty() and http.pending_reports() == 0, "결과: 받아지면 파일에서 지운다")
	http._battle_id = "b2"
	http.report_battle("forest_1", true, {}, keep)
	http.answer({ "error": "implausible" })
	check.call(_filed().is_empty() and not bool(got[1]["pending"]), "결과: 서버가 거절한 것은 되풀이하지 않는다")
	for passing: String in ["rate_limited", "unauthorized"]:
		http._battle_id = "b3"
		http.report_battle("forest_1", true, {}, keep)
		http.answer({ "error": passing })
		check.call(_filed().size() == 1 and bool(got[-1]["pending"]), "결과: 잠깐 막힌 것(%s)은 거절이 아니다 — 이긴 판을 지우지 않는다" % passing)
		http._flush_reports()
		http.answer({ "stars": 3 })
	http.free()


## 장터 결제: 서버가 준 것을 확인하기 전에는 거래를 닫지 않는다 (닫으면 돈만 나간다). 서버 쪽은 server/test/apple_receipt.test.ts
func _store(check: Callable) -> void:
	var rules: Dictionary = GameDB.balance["backend"]
	var was: String = rules["store"]
	rules["store"] = "store"
	OS.set_environment("FIVE_NATIVE", "1")
	var http := _http()
	var clerk: Node = http._clerk
	clerk._served = "p1"
	var said: Array[String] = []
	var keep := func(r: Dictionary) -> void: said.append("%s/%s" % [r["error"], r.get("count", "")])
	var deal := { "product": StoreDoor.product_of("gems_300"), "tx": "77", "jws": "a.b.c" }
	http.buy("gems_300", keep)
	check.call(http.sent.is_empty() and clerk.door._asks[-1]["op"] == "buy" and clerk.door._asks[-1]["account"] == "p1", "결제: 먼저 장터의 창을 띄우고, 서버에는 아직 아무 말도 하지 않는다")
	clerk.take({ "op": "bought", "product": deal["product"], "error": "cancelled" })
	check.call(said == ["pay_cancelled/"] and http.sent.is_empty(), "결제: 창을 닫으면 아무 일도 없다")
	http.buy("gems_300", keep)
	clerk.take({ "op": "bought", "error": "" }.merged(deal))
	var body: Dictionary = http.sent[0][1]
	check.call(body["store"] == "apple" and body["item_id"] == "gems_300" and body["receipt"] == "a.b.c", "결제: 낸 뒤에 증명서를 서버로 보낸다")
	http.answer({ "error": Backend.ERR_OFFLINE })
	check.call(said[-1] == "pay_later/" and clerk._left.has("77") and clerk.door._asks[-1]["op"] != "finish", "결제: 낸 뒤 끊기면 거래를 닫지 않고 「연결되면 지급」 이라고 한다")
	clerk.take({ "op": "paid" }.merged(deal))
	check.call(str(http.sent[0][1]["request_id"]) == str(body["request_id"]), "결제: 다시 보낼 때도 같은 request_id")
	http.answer({})
	check.call(clerk._left.is_empty() and clerk.door._asks[-1] == { "op": "finish", "tx": "77", "keep": false }, "결제: 서버가 주면 그때 닫는다")
	clerk.take({ "op": "paid" }.merged(deal))
	http.answer({ "error": "receipt_used" })
	check.call(clerk.door._asks[-1]["op"] == "finish" and clerk._left.is_empty(), "결제: 이미 준 거래가 또 오면 닫기만 한다")
	http.buy("gems_300", keep)
	clerk.take({ "op": "paid", "product": deal["product"], "tx": "78", "jws": "d.e.f" })
	clerk.take({ "op": "bought", "error": "", "product": deal["product"], "tx": "78", "jws": "d.e.f" })
	var asked_before := said.size()
	http.answer({})
	check.call(said.size() == asked_before + 1 and said[-1] == "/", "결제: 같은 거래가 밀린 거래로 먼저 와도 산 사람은 답을 받는다 (단추가 잠긴 채 남지 않는다)")
	http.buy("vip", keep)
	clerk.take({ "op": "bought", "error": "", "product": StoreDoor.product_of("vip"), "tx": "79", "jws": "v.v.v" })
	http.answer({ "error": "receipt_used" })
	check.call(str(http.sent[0][0]).ends_with("/shop/restore"), "결제: 예전에 산 평생 상품이면 오류 대신 복원한다")
	http.answer({ "restored": ["vip"], "unclaimed": [] })
	check.call(said[-1] == "/", "결제: 복원되면 산 것과 같은 답")
	StoreDoor.prices.clear()
	check.call(ShopPage.price_of(GameDB.shop["vip"], "vip") == "…", "결제: 장터의 값을 모르면 다른 나라 사람에게 원화를 보이지 않는다")
	var asks: int = clerk.door._asks.size()
	clerk._price_wait = 0.0
	clerk._process(0.1)
	check.call(clerk.door._asks.any(func(a: Dictionary) -> bool: return a["op"] == "products"), "결제: 값을 못 받았으면 다시 묻는다 (%d)" % asks)
	const AgeBand := preload("res://game/net/age_band.gd")
	var minors: Array[bool] = []
	for told: Dictionary in [{ "said": "shared", "low": 13, "high": 16 }, { "said": "shared", "low": 16, "high": 18 }, { "said": "shared", "low": 18, "high": 0 }, { "said": "declined" }, { "said": "none" }]:
		clerk.take({ "op": "age" }.merged(told))
		minors.append(AgeBand.minor())
	check.call(minors == [true, true, false, false, false], "나이대: Apple 이 미성년자라고 한 때만 미성년자다 (성인 · 거절 · 묻지 않는 곳은 아니다) %s" % [minors])
	const Review := preload("res://game/app/pages/shop_review.gd")
	AgeBand.hear({ "said": "shared", "low": 13, "high": 16 })
	var warned: String = Review.refund_text()
	AgeBand.hear({ "said": "none" })
	check.call(warned.begins_with(T.t("shop.minor_note")) and not Review.refund_text().contains(T.t("shop.minor_note")), "나이대: 보호자 승인 안내는 미성년자에게만")
	check.call(not JSON.stringify(http.sent).contains("age") and not JSON.stringify(Profile.data).contains("\"said\""), "나이대: 서버로 보내지도 저장하지도 않는다")
	http.restore_purchases(keep)
	clerk.take({ "op": "restored", "error": "", "list": [{ "product": StoreDoor.product_of("vip"), "tx": "5", "jws": "v" }, { "product": StoreDoor.product_of("starter"), "tx": "6", "jws": "s" }] })
	http.answer({ "restored": ["vip"], "unclaimed": ["starter"] })
	check.call(said[-1] == "/2" and str(http.sent[0][1]["item_id"]) == "starter", "복원: 돈만 내고 못 받은 것이 섞여 있으면 그것은 구매로 보낸다")
	http.answer({})
	StoreDoor.answered = false
	check.call(ShopLock.why("gems_300") == "", "결제: 장터의 답을 기다리는 동안에는 상품을 닫지 않는다")
	clerk.take({ "op": "products", "list": [{ "product": StoreDoor.product_of("vip"), "price": "$9.99" }] })
	check.call(ShopLock.why("gems_300") == T.t("story.preparing") and ShopLock.why("vip") == "", "결제: 장터에 아직 없는 상품은 「…」 로 두지 않고 준비 중으로 닫는다")
	check.call(ShopPage.price_of(GameDB.shop["vip"], "vip") == "$9.99" and not ShopPage._test_store(), "결제: 값은 장터가 알려 준 그 나라 돈으로 보인다")
	StoreDoor.prices.clear()
	StoreDoor.answered = false
	OS.unset_environment("FIVE_NATIVE")
	OS.unset_environment(StoreDoor.ASK)
	rules["store"] = was
	http.free()
	check.call(not StoreDoor.on(), "결제: 출시 설정이 아니면 장터 문은 닫혀 있다")


## Google Play (native/android/sign_in 의 FiveStore 를 흉내 낸다): 같은 계산원이 신호로 주고받는다. 서버 쪽은 server/test/google_play.test.ts
class FakePlay extends Object:
	signal said(line: String)
	var asks: Array[Dictionary] = []

	func ask(line: String) -> void:
		asks.append(JSON.parse_string(line))

	func tell(answer: Dictionary) -> void:
		said.emit(JSON.stringify(answer))


func _play_store(check: Callable) -> void:
	var play := FakePlay.new()
	Engine.register_singleton(StoreDoor.NATIVE, play)
	var rules: Dictionary = GameDB.balance["backend"]
	var was: String = rules["store"]
	rules["store"] = "store"
	var http := _http()
	var clerk: Node = http._clerk
	var said: Array[String] = []
	var keep := func(r: Dictionary) -> void: said.append("%s/%s" % [r["error"], r.get("count", "")])
	clerk._process(0.1)
	var ops := play.asks.map(func(a: Dictionary) -> String: return a["op"])
	check.call(ops == ["products", "watch", "age"], "Play: 들어오면 값 · 못 닫은 구매 · 나이대를 묻는다 %s" % [ops])
	var kept: Array = play.asks[1]["kept"]
	check.call(StoreDoor.product_of("vip") in kept and not StoreDoor.product_of("gems_300") in kept, "Play: 한 번만 사는 상품이 무엇인지 알려 준다 (그것은 써 버리지 않는다)")
	var hand := func(op: String, item: String, tx: String) -> void:
		play.tell({ "op": op, "error": "", "product": StoreDoor.product_of(item), "tx": tx, "jws": tx })
		clerk._process(0.1)
	http.buy("gems_300", keep)
	check.call(play.asks[-1]["op"] == "buy" and play.asks[-1]["product"] == "kr.signpost.fivemin.gems_300", "Play: 결제 창을 띄운다")
	hand.call("bought", "gems_300", "token-1")
	var body: Dictionary = http.sent[0][1]
	check.call(body["store"] == "google" and body["receipt"] == "token-1" and play.asks[-1]["op"] == "buy", "Play: 구매 번호를 서버로 보내고, 아직 닫지 않는다")
	http.answer({})
	check.call(play.asks[-1] == { "op": "finish", "tx": "token-1", "keep": false } and said == ["/"], "Play: 서버가 주면 써서 다시 살 수 있게 닫는다")
	hand.call("paid", "vip", "token-2")
	http.answer({})
	check.call(play.asks[-1] == { "op": "finish", "tx": "token-2", "keep": true }, "Play: 한 번만 사는 것은 가진 채로 닫는다")
	for ungiven: String in ["sold_out", "refunded", "bad_receipt"]:
		hand.call("paid", "vip", "token-3")
		http.answer({ "error": ungiven })
		check.call(play.asks[-1]["tx"] == "token-2" and clerk._left.is_empty(), "Play: 아무것도 주지 않은 결제(%s)는 닫지 않는다 → 구글이 돈을 돌려준다" % ungiven)
	http.restore_purchases(keep)
	play.tell({ "op": "restored", "error": "failed", "list": [] })
	http.restore_purchases(keep)
	clerk._process(0.1)
	check.call(said[-1] == "pay_failed/0", "Play: 복원하지 못하면 까닭을 알려 준다 (%s)" % said[-1])
	http.restore_purchases(keep)
	play.tell({ "op": "restored", "error": "", "list": [{ "product": StoreDoor.product_of("vip"), "tx": "token-2", "jws": "token-2" }] })
	clerk._process(0.1)
	check.call(http.sent[0][1]["store"] == "google" and http.sent[0][1]["receipts"] == ["token-2"], "Play: 가진 것을 서버로 보내 복원한다")
	http.answer({ "restored": ["vip"], "unclaimed": [] })
	check.call(said[-1] == "/1", "Play: 복원한 수를 알려 준다")
	rules["store"] = was
	StoreDoor.prices.clear()
	http.free()
	Engine.unregister_singleton(StoreDoor.NATIVE)
	play.free()


## 무한 모드를 하다 앱이 뒤로 가고, 아이폰이 그대로 끝냈다
func _draft(check: Callable) -> void:
	var http := _http()
	http._battle_id = "night1"
	http.keep_draft({ "survived_sec": 900.0, "kills": 400 })
	http.free()
	var again := HeldHttp.new()
	again.session_path = SESSION
	again._ready()
	again._flush_reports()
	check.call(again.sent.size() == 1 and str(again.sent[0][1]["battle_id"]) == "night1" and float(again.sent[0][1]["survived_sec"]) == 900.0, "긴 밤: 뒤에서 꺼진 판은 다시 켰을 때 그때까지의 결과를 보낸다")
	again.answer({ "stars": 0 })
	again._battle_id = "night2"
	again.keep_draft({ "survived_sec": 60.0 })
	again.drop_draft()
	again.free()
	var third := HeldHttp.new()
	third.session_path = SESSION
	third._ready()
	check.call(third.pending_reports() == 0, "긴 밤: 돌아와 이어 하면 적어 둔 것을 버린다")
	third.free()
	check.call(ServerReply.country_of("zh_Hans_CN") == "CN" and ServerReply.country_of("ko_KR") == "KR" and ServerReply.country_of("en") == "", "나라: 글자가 끼어 있어도 나라를 읽는다")


func _start(check: Callable) -> void:
	var http := _http()
	var warned: Array[bool] = []
	var warn := func() -> void: warned.append(true)
	Events.battle_unrecorded.connect(warn)
	http.start_battle("forest_1", "story")
	http.answer({ "error": Backend.ERR_OFFLINE })
	http._process(10.0)
	check.call(http.sent.size() == 1 and warned.is_empty(), "시작: 끊기면 조금 뒤 다시 알린다")
	var stale: Callable = http.sent[0][2]
	http.start_battle("forest_2", "story")
	http.sent.remove_at(0)
	http.answer({ "battle_id": "new" })
	stale.call({ "ok": true, "error": "", "battle_id": "old" })
	check.call(http._battle_id == "new", "시작: 늦게 온 옛 판의 답이 지금 판을 덮지 않는다")
	http.start_battle("forest_1", "story")
	http.sent.clear()
	http._ask_battle({}, http._battle_turn, Time.get_ticks_msec() - 1)
	http.answer({ "error": Backend.ERR_OFFLINE })
	http._process(10.0)
	check.call(warned.size() == 1 and http.sent.is_empty(), "시작: 봐주는 시간이 지나면 그만두고 바로 알려 준다")
	check.call(is_equal_approx(HttpBackend._start_grace(), 20.0), "시작: 봐주는 시간은 서버의 셈과 같다 (2배속 300초 → %.1f초)" % HttpBackend._start_grace())
	http.start_battle("forest_1", "story")
	http.sent.clear()
	http._ask_battle({ "mode": "story" }, http._battle_turn, Time.get_ticks_msec() - 1)
	http.answer({ "battle_id": "late" })
	check.call(warned.size() == 2 and http._battle_id == "late", "시작: 봐주는 시간이 지나 받아져도 기록되지 않을 수 있다고 알려 준다")
	http.start_battle("", "endless")
	http.answer({ "error": Backend.ERR_OFFLINE })
	http.report_battle("", false, {}, func(_r: Dictionary) -> void: pass)
	http._process(60.0)
	http._process(60.0)
	check.call(http.sent.is_empty(), "시작: 판이 끝나면 못 알린 시작을 더 알리지 않는다")
	Events.battle_unrecorded.disconnect(warn)
	http.free()


## 처음 켰는데 끊겨 아직 서버에 들어가지 못했다: 결제 창을 부르지 않고 바로 답한다 (답을 못 받아 상점 단추가 모두 잠겼다)
func _first_buy(check: Callable) -> void:
	var rules: Dictionary = GameDB.balance["backend"]
	var was: String = rules["store"]
	rules["store"] = "store"
	OS.set_environment("FIVE_NATIVE", "1")
	var http := _http()
	http._player_id = ""
	http._token = ""
	var said: Array[Dictionary] = []
	var keep := func(r: Dictionary) -> void: said.append(r)
	http.buy("gems_300", keep)
	http.restore_purchases(keep)
	check.call(http._clerk.door._asks.is_empty() and http.sent.size() == 1 and http.sent[0][0] == "/v1/auth/device", "결제: 서버에 들어가기 전이면 먼저 로그인한다")
	http.answer({ "error": Backend.ERR_OFFLINE })
	check.call(said.size() == 2 and said.all(func(r: Dictionary) -> bool: return r["error"] == Backend.ERR_OFFLINE), "결제: 끝내 못 들어가면 사기 · 복원 모두 답을 받는다")
	http.buy("gems_300", keep)
	http.answer({ "token": "t", "player_id": "p1" })
	check.call(http._clerk.door._asks[-1]["op"] == "buy" and http._clerk.door._asks[-1]["account"] == "p1", "결제: 들어가면 이어서 결제 창")
	OS.unset_environment("FIVE_NATIVE")
	OS.unset_environment(StoreDoor.ASK)
	rules["store"] = was
	http.free()


## 보내는 사이에 이 기기의 계정이 바뀌면 옛 사람의 요청을 새 계정에서 하지 않는다. 장터의 증명서만은 지급한다
func _owner(check: Callable) -> void:
	var http := _http()
	var owners := {}
	http.owners = owners
	http.pull("part", 1, func(_r: Dictionary) -> void: pass)
	http.claim_attendance(func(_r: Dictionary) -> void: pass)
	http._clerk._deliver({ "product": "x.gems_300", "tx": "9", "jws": "a.b.c" }, Callable())
	check.call(owners["/v1/gacha/pull"] == "p1" and owners["/v1/attendance/claim"] == "p1" and owners["/v1/shop/buy"] == "", "계정: 요청마다 누구의 것인지 함께 두고, 결제한 것만 누구든 받는다 %s" % [owners])
	var first := str(http.sent[1][1]["request_id"])
	http.sent[1][2].call({ "ok": false, "error": Backend.ERR_OFFLINE })
	var was := Gacha.date_override
	http.sent.clear()
	http.claim_attendance(func(_r: Dictionary) -> void: pass)
	Gacha.date_override = "2031-01-02"
	http.claim_attendance(func(_r: Dictionary) -> void: pass)
	Gacha.date_override = was
	check.call(str(http.sent[0][1]["request_id"]) == first and str(http.sent[1][1]["request_id"]) != first, "출석: 끊긴 뒤 다시 누르면 같은 요청, 날이 바뀌면 새 요청")
	http.free()


## 브라우저 로그인: 로그인을 마친 브라우저가 이 기기의 문으로 들고 온 값이 있어야 토큰을 받는다 (서버 쪽은 server/test/web_login.test.ts)
func _web_login(check: Callable) -> void:
	const LoginReturn := preload("res://game/net/login_return.gd")
	var door := LoginReturn.new()
	check.call(door.open(true) == "fivemin://login" and door.claim() == "", "로그인: 아이폰은 로그인 창이 값을 준다")
	OS.set_environment(LoginReturn.CLAIM, "from-window")
	check.call(door.claim() == "from-window", "로그인: 창이 준 값을 받는다")
	var where := door.open(false)
	check.call(RegEx.create_from_string("^http://127\\.0\\.0\\.1:[1-9]\\d{3,4}/login$").search(where) != null and door.claim() == "", "로그인: 다른 기기는 이 기기 안의 문 (서버가 받는 모양) %s" % where)
	var port := where.get_slice(":", 2).to_int()
	check.call(_visit(door, port, "GET /favicon.ico HTTP/1.1\r\nHost: x\r\n\r\n")[0] == "", "로그인: 다른 것을 묻는 손님은 돌려보낸다")
	var came := _visit(door, port, "GET /login?claim=abc_123-x HTTP/1.1\r\nHost: x\r\n\r\n")
	check.call(came[0] == "abc_123-x" and str(came[1]).begins_with("HTTP/1.1 200") and str(came[1]).contains(T.t("account.web_done")), "로그인: 브라우저가 들고 온 값을 받고 게임으로 돌아가라고 답한다")
	door.close()
	OS.set_environment("FIVE_NATIVE", "1")
	var http := _http()
	var said: Array[Dictionary] = []
	http.link_account(SignIn.GOOGLE, func(r: Dictionary) -> void: said.append(r))
	check.call(http.sent[0][1] == { "return_to": "fivemin://login" }, "로그인: 돌아올 곳을 서버에 알린다")
	http.answer({ "url": "https://example.com", "state": "s" })
	http._process(2.5)
	check.call(http.sent[0][1] == { "state": "s" }, "로그인: 값이 오기 전에는 끝났는지만 묻는다")
	OS.set_environment("FIVE_LOGIN", "closed")
	OS.set_environment(LoginReturn.CLAIM, "c1")
	http.answer({ "status": "pending" })
	check.call(said.is_empty() and http.sent[0][1] == { "state": "s", "claim": "c1" }, "로그인: 값을 들고 닫힌 창은 취소가 아니다 → 바로 그 값으로 묻는다")
	http.answer({ "status": "done", "token": "tok" })
	check.call(str(http.sent[0][0]).ends_with("/account/link") and str(http.sent[0][1]["token"]) == "tok" and OS.get_environment(LoginReturn.CLAIM) == "", "로그인: 받은 토큰을 잇는다")
	http.sent.clear()
	http.link_account(SignIn.GOOGLE, func(r: Dictionary) -> void: said.append(r))
	http.answer({ "url": "https://example.com", "state": "s2" })
	OS.set_environment("FIVE_LOGIN", "closed")
	http._process(2.5)
	http.answer({ "status": "pending" })
	check.call(said.size() == 1 and said[0]["error"] == SignIn.ERR_CANCELLED, "로그인: 값 없이 닫으면 취소")
	for name: String in ["FIVE_NATIVE", "FIVE_LOGIN", "FIVE_LOGIN_URL"]:
		OS.unset_environment(name)
	http.free()


## 문에 찾아가 한마디 하고 → [문이 받은 값, 돌아온 답]
func _visit(door: RefCounted, port: int, said: String) -> Array:
	var guest := StreamPeerTCP.new()
	guest.connect_to_host("127.0.0.1", port)
	var spoke := false
	var got := ""
	var answer := ""
	for i: int in 200:
		guest.poll()
		if guest.get_status() == StreamPeerTCP.STATUS_CONNECTED and not spoke:
			guest.put_data(said.to_ascii_buffer())
			spoke = true
		var claim := str(door.call("claim"))
		got = claim if claim != "" else got
		if guest.get_available_bytes() > 0:
			answer += (guest.get_data(guest.get_available_bytes())[1] as PackedByteArray).get_string_from_utf8()
			break
		OS.delay_msec(5)
	guest.disconnect_from_host()
	return [got, answer]


func _pay(check: Callable) -> void:
	var http := _http()
	var got: Array[Dictionary] = []
	var keep := func(r: Dictionary) -> void: got.append(r)
	Profile.data["gacha"] = { "owned": {}, "pity": {}, "free": {}, "tickets": {} }
	check.call(Gacha.payment("part", 1) == "free" and Gacha.payment("part", 10) == "pay", "값: 오늘 무료 → free, 열 번 → pay")
	Profile.add_tickets("part", 10)
	check.call(Gacha.payment("part", 10) == "ticket", "값: 뽑기권이 되면 ticket")
	http.pull("part", 1, keep)
	check.call(http.sent[0][1]["expect"] == "free", "값: 화면에 보인 길을 함께 보낸다")
	var first := str(http.sent[0][1]["request_id"])
	http.answer({ "error": Backend.ERR_OFFLINE })
	http.pull("part", 1, keep)
	check.call(str(http.sent[0][1]["request_id"]) == first, "값: 끊긴 뒤 똑같이 다시 누르면 같은 요청이다 (두 번 치르지 않는다)")
	http.answer({ "error": Backend.ERR_CHANGED })
	check.call(got.size() == 1 and http.sent[0][0] == "/v1/state", "값: 이미 쓴 무료면 최신 상태부터 받아 온다")
	http.answer({})
	check.call(got.size() == 2 and str(got[1]["error"]) == Backend.ERR_CHANGED and NetText.error(Backend.ERR_CHANGED) == T.t("net.changed"), "값: 그 다음에 까닭을 알려 준다")
	http.sent.clear()
	http.pull("part", 1, keep)
	check.call(str(http.sent[0][1]["request_id"]) != first, "값: 답을 받은 뒤의 요청은 새 요청이다")
	http.free()


func _loadout(check: Callable) -> void:
	var http := _http()
	var mine := LoadoutSync.pack(Profile.data)
	http._apply_state({ "loadout": mine })
	http.free()
	var other := "mage" if Profile.selected_class() != "mage" else "swordsman"
	Profile.data["selected_class"] = other
	var again := HeldHttp.new()
	again.session_path = SESSION
	again._ready()
	again._apply_state({ "loadout": mine })
	check.call(str(Profile.data["selected_class"]) == other, "장착: 바꾸자마자 앱을 껐다 켜도 서버의 옛 장착으로 되돌아가지 않는다")
	again._push_loadout(10.0)
	check.call(again.sent.size() == 1 and str(again.sent[0][1]["loadout"]["selected_class"]) == other, "장착: 켜자마자 못 보낸 장착을 보낸다")
	again.free()


func _clock(check: Callable) -> void:
	var real := int(Time.get_unix_time_from_system())
	var server := real - 86400
	Gacha.server_day = Time.get_date_string_from_unix_time(server + int(GameDB.bal("backend.day_offset_hours", 9)) * 3600)
	ServerClock.skew = 0
	var fooled := Gacha.today()
	ServerClock.learn(Time.get_datetime_string_from_unix_time(server) + ".000Z")
	check.call(fooled != Gacha.server_day and Gacha.today() == Gacha.server_day, "시계: 기기가 하루 빨라도 오늘은 서버의 오늘 (일일 미션이 비워지지 않게)")
	ServerClock.learn("")
	check.call(absi(ServerClock.now() - server) <= 2, "시계: 못 읽은 답은 알던 값을 그대로 둔다")
