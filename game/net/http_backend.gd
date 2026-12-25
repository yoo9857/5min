## 게임 서버에 묻는 Backend (docs/SERVER.md): 게스트 로그인(기기 id → 토큰) 뒤 JSON 요청. 응답의 state 를 Profile 에 받아 적는다.
## 바꾸는 요청에는 request_id 를 붙이고, 끊기거나 서버가 5xx 면 같은 request_id 로 다시 보낸다 (서버가 두 번 실행하지 않는다).
## 토큰이 만료(401)면 한 번 다시 로그인하고 이어 간다. 끝내 안 되면 error = offline.
## 다시 로그인했더니 다른 플레이어가 됐다 (다른 기기가 인계 코드로 이 계정을 가져감 · 지워짐) → 기기 세이브를 비우고 Backend.account_lost.
class_name HttpBackend
extends Node

const TAG := "HttpBackend"
const SESSION_PATH := "user://backend_session.json"
const DEVICE_BYTES := 24
const RaidRules := preload("res://game/net/raid_rules.gd")
const AdRewardRules := preload("res://game/net/ad_reward_rules.gd")

var base_url := ""
var session_path := SESSION_PATH
var _device_id := ""
var _token := ""
## 이 기기가 마지막으로 로그인한 플레이어 (다시 로그인했을 때 계정이 바뀌었는지 보려고)
var _player_id := ""
var _logging_in := false
var _after_login: Array[Array] = []
var _battle_id := ""
## 끊겨서 못 보낸 전투 결과 (request_id 포함, 세션 파일에 남겨 다음 sync 때 다시 보낸다 — 번 코인을 잃지 않게)
var _pending_reports: Array = []
## 광고를 끝까지 봤는데 서버가 받았는지 모르는 광고 보상 요청 (request_id 포함, 세션 파일에 남겨 다음 sync 때 같은 id 로 — 본 광고의 보상을 잃지 않고 두 번 받지도 않게)
var _pending_ads: Array = []
## 레이드는 승인·보고 본문을 계정과 함께 먼저 저장한다. 진행 중 강제 종료는 새 판, 끝난 판은 먼저 복구.
var _raid_start := {}
var _raid_report := {}
var _raid_id := ""
var _raid_waiters: Array[Callable] = []
## 다시 보낼 요청: [남은 초, [method, path, body, done, attempt, authed, request_owner]]
var _retries: Array[Array] = []
## 브라우저 로그인 기다리기 (SignIn.WEB): { provider, state, done, wait } — 비면 기다리는 것 없음
var _web_login := {}
## 서버에 있다고 아는 장착 묶음 (LoadoutSync.digest). 지금 묶음과 다르면 보낼 것이 있다 — "" = 아직 서버 값을 못 받음
var _loadout_known := ""
var _loadout_sending := false
var _loadout_wait := 0.0
## 이번 실행에서 서버에 남긴 약관 동의 "플레이어|버전" (서버가 거절해도 되풀이하지 않게)
var _consent_sent := ""
## 결과를 모르고 끝난 쿠폰 등록 (끊김): "플레이어|코드" → request_id. 다시 누르면 같은 id 로 보내 서버가 처음 결과를 그대로 준다 (already 대신 성공)
var _coupon_requests := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var read: Variant = JsonIO.read(session_path)["data"]
	var saved: Dictionary = read if read is Dictionary else {}
	_device_id = str(saved.get("device_id", ""))
	_token = str(saved.get("token", ""))
	_player_id = str(saved.get("player_id", ""))
	_pending_reports = (saved.get("pending_reports", []) as Array).duplicate(true) if saved.get("pending_reports") is Array else []
	_pending_ads = (saved.get("pending_ads", []) as Array).duplicate(true) if saved.get("pending_ads") is Array else []
	if _player_id != "" and saved.get("raid_owner") == _player_id:
		if saved.get("raid_start") is Dictionary:
			_raid_start = saved["raid_start"]
		if saved.get("raid_report") is Dictionary:
			_raid_report = saved["raid_report"]
	if _device_id == "":
		_device_id = Crypto.new().generate_random_bytes(DEVICE_BYTES).hex_encode()
		_save_session()


func device_id() -> String:
	return _device_id


func logged_in() -> bool:
	return _token != ""


func pull(pool: String, count: int, done: Callable) -> void:
	_mutate("/v1/gacha/pull", { "pool": pool, "count": count }, func(r: Dictionary) -> void:
		if not bool(r["ok"]):
			done.call(r)
			return
		var items: Array[Dictionary] = []
		for raw: Variant in r.get("items", []):
			var it: Dictionary = raw
			items.append({ "item": str(it["item"]), "rarity": str(it["rarity"]), "pickup": bool(it.get("pickup", false)),
					"new": bool(it.get("new", false)), "count": int(it.get("count", 1)) })
		done.call({ "error": "", "items": items, "free": bool(r.get("free", false)), "ticket": bool(r.get("ticket", false)) }))


func buy(item_id: String, done: Callable) -> void:
	_mutate("/v1/shop/buy", { "item_id": item_id, "store": str(GameDB.bal("backend.store", "test")) }, func(r: Dictionary) -> void:
		var error := str(r.get("error", ""))
		done.call({ "error": Backend.ERR_STORE if error in ["store_unavailable", "test_purchase_off"] else error }))


func enhance(pool: String, item: String, done: Callable) -> void:
	_mutate("/v1/enhance", { "pool": pool, "item": item }, func(r: Dictionary) -> void:
		var error := str(r.get("error", ""))
		done.call({ "error": Enhance.ERR_COINS if error == Backend.ERR_SHORT else error, "level": int(r.get("level", Enhance.level(pool, item))) }))


func raise_aura(pool: String, item: String, done: Callable) -> void:
	_mutate("/v1/aura", { "pool": pool, "item": item }, func(r: Dictionary) -> void:
		var error := str(r.get("error", ""))
		done.call({ "error": Aura.ERR_COINS if error == Backend.ERR_SHORT else error, "step": int(r.get("step", Aura.step(pool, item))) }))


func start_battle(stage_id: String, mode: String, class_id: String = "") -> void:
	_battle_id = ""
	var body := { "stage_id": stage_id, "mode": mode }
	if mode == "endless" and class_id != "":
		body["class_id"] = class_id
	_send(HTTPClient.METHOD_POST, "/v1/battle/start", body, func(r: Dictionary) -> void:
		if bool(r["ok"]):
			_battle_id = str(r.get("battle_id", "")))


func raid_pending() -> bool:
	return not _raid_report.is_empty()


func _clear_raid() -> void:
	_raid_start = {}
	_raid_report = {}
	_raid_id = ""
	_raid_waiters = []


func start_raid(class_id: String, first_side: String, done: Callable) -> void:
	if _player_id == "":
		_login_then(start_raid.bind(class_id, first_side, done), done)
		return
	if raid_pending():
		_flush_raid(func(result: Dictionary) -> void:
			if result.get("ok", false):
				start_raid(class_id, first_side, done)
			else:
				done.call(result))
		return
	var request := { "mode": "boss", "stage_id": "", "raid_id": RaidRules.RAID, "difficulty": RaidRules.DIFFICULTY,
			"rules_version": int(GameDB.bal("boss.rules_version", 1)), "class_id": class_id, "first_side": first_side, "deck": Profile.hero_deck() }
	var now := int(Time.get_unix_time_from_system())
	var body: Dictionary = _raid_start.get("body", {})
	if not body.has_all(request.keys()) or not request.keys().all(func(k: String) -> bool: return request[k] == body[k]) \
			or now - int(_raid_start.get("time", 0)) > int(GameDB.bal("battle_duration_sec", 300)):
		body = request
		body["request_id"] = _new_request_id()
		_raid_start = { "body": body, "time": now }
	if not _save_session():
		done.call({ "error": "save_failed" })
		return
	_raid_id = ""
	_send(HTTPClient.METHOD_POST, "/v1/battle/start", body, func(r: Dictionary) -> void:
		if not is_same(body, _raid_start.get("body")):
			done.call({ "error": "account_changed" })
			return
		if r.get("ok", false) and (r.get("first_side") not in ["left", "right"] or str(r.get("battle_id", "")) == ""
				or r.get("rules_version") != body["rules_version"]):
			r = { "error": "unavailable" }
		if r.get("error") not in [Backend.ERR_OFFLINE, "rate_limited"]:
			_raid_start = {}
			if not _save_session():
				done.call({ "error": "save_failed" })
				return
		if r.get("ok", false):
			_raid_id = str(r["battle_id"])
		r.erase("state")
		done.call(r), 0, true, _player_id)


func _report_raid(victory: bool, summary: Dictionary, done: Callable) -> void:
	if _raid_id == "" or summary.get("raid_battle_id") != _raid_id:
		done.call({ "error": "not_found" })
		return
	if not raid_pending():
		_raid_report = RaidRules.report(victory, summary)
		_raid_report["request_id"] = _new_request_id()
	_flush_raid(done)


## 같은 판의 재전송·앱 복귀·즉시 재도전이 겹치면 모두 한 응답을 기다린다.
func _flush_raid(done: Callable) -> void:
	if not _raid_waiters.is_empty():
		_raid_waiters.append(done)
		return
	if not _save_session():
		done.call({ "error": "save_failed" })
		return
	_raid_waiters.append(done)
	var waiting := _raid_waiters
	var body := _raid_report
	_send(HTTPClient.METHOD_POST, "/v1/battle/report", body, func(r: Dictionary) -> void:
		if is_same(body, _raid_report):
			_raid_waiters = []
			if r.get("ok", false) and (r.get("battle_id") != body["battle_id"] or not r.has("reward")):
				r = { "error": Backend.ERR_OFFLINE }
			if r.get("ok", false) or r.get("error") in ["not_found", "expired", "bad_request", "request_reused", "implausible"]:
				_raid_report = {}
				_save_session()
		else:
			r = { "error": "account_changed" }
		r.erase("state")
		for callback: Callable in waiting:
			if callback.is_valid():
				callback.call(r.duplicate()), 0, true, _player_id)


func report_battle(stage_id: String, victory: bool, summary: Dictionary, done: Callable) -> void:
	if summary.get("mode") == "boss" or summary.has("raid_battle_id"):
		if stage_id != "" or summary.get("mode") != "boss":
			done.call({ "error": "bad_request" })
		else:
			_report_raid(victory, summary, done)
		return
	if _battle_id == "":
		GameLog.warn(TAG, "전투 시작을 서버에 알리지 못해 결과를 보낼 수 없음 (stage %s)" % stage_id)
		done.call({ "error": Backend.ERR_OFFLINE, "pending": false })
		return
	var body := { "battle_id": _battle_id, "victory": victory, "survived_sec": float(summary.get("survived_sec", 0.0)),
			"kills": int(summary.get("kills", 0)), "gold_earned": int(summary.get("gold_earned", 0)), "circle_ratio": float(summary.get("circle_ratio", 0.0)),
			"request_id": _new_request_id() }
	_battle_id = ""
	_send(HTTPClient.METHOD_POST, "/v1/battle/report", body, func(r: Dictionary) -> void:
		var queued := str(r.get("error", "")) == Backend.ERR_OFFLINE
		if queued:
			_pending_reports.append(body)
			_save_session()
		_on_report(r)
		done.call({ "error": str(r.get("error", "")), "pending": queued, "stars": int(r.get("stars", 0)), "first_clear": bool(r.get("first_clear", false)),
				"reward": int(r.get("reward", 0)), "next": str(r.get("next", "")), "ad_offer": AdRewardRules.clean_offer(r.get("ad_offer")) }))


## 광고 보상 받기 (POST /v1/battle/ad_bonus). 보내기 전에 세션에 적어 두고, 답이 오면(받음 · 거절) 지운다. 끊기면 남겨 sync 때 같은 request_id 로
func claim_ad_bonus(offer_id: String, done: Callable) -> void:
	var body := { "battle_id": offer_id, "request_id": _new_request_id() }
	_pending_ads.append(body)
	_save_session()
	_send_ad_claim(body, done)


func _send_ad_claim(body: Dictionary, done: Callable) -> void:
	_send(HTTPClient.METHOD_POST, "/v1/battle/ad_bonus", body, func(r: Dictionary) -> void:
		var error := str(r.get("error", ""))
		if error != Backend.ERR_OFFLINE and error != "account_changed":
			_pending_ads.erase(body)
			_save_session()
		done.call({ "error": error, "bonus": int(r.get("bonus", 0)), "mult": int(r.get("mult", 0)) }), 0, true, _player_id)


func pending_ad_claims() -> int:
	return _pending_ads.size()


func pending_reports() -> int:
	return _pending_reports.size() + int(raid_pending())


func _on_report(r: Dictionary) -> void:
	if bool(r["ok"]) and bool(r.get("first_clear", false)):
		Profile.go_next(str(r.get("next", "")))


func sync(done: Callable) -> void:
	_send(HTTPClient.METHOD_GET, "/v1/state", {}, func(r: Dictionary) -> void:
		if bool(r["ok"]):
			_flush_reports()
			_flush_ad_claims()
			if raid_pending():
				_flush_raid(func(result: Dictionary) -> void: done.call({ "error": str(result.get("error", "")) }))
				return
		done.call({ "error": str(r.get("error", "")) }))


## 밀린 전투 결과를 같은 request_id 로 다시 보낸다. 받아졌거나 서버가 거절했으면(이미 받음 · 말이 안 됨 · 사라진 판) 목록에서 뺀다
func _flush_reports() -> void:
	for body: Variant in _pending_reports.duplicate():
		_send(HTTPClient.METHOD_POST, "/v1/battle/report", body, func(r: Dictionary) -> void:
			if str(r.get("error", "")) == Backend.ERR_OFFLINE:
				return
			_pending_reports.erase(body)
			_save_session()
			_on_report(r))


## 밀린 광고 보상 요청을 같은 request_id 로 (서버가 두 번 주지 않는다). 전투 결과보다 늦게 도착하면 서버가 not_reported 로 거절 → 다음 sync 때 다시
func _flush_ad_claims() -> void:
	for body: Variant in _pending_ads.duplicate():
		_send(HTTPClient.METHOD_POST, "/v1/battle/ad_bonus", body, func(r: Dictionary) -> void:
			var error := str(r.get("error", ""))
			if error == Backend.ERR_OFFLINE or error == "account_changed" or error == "not_reported":
				return
			_pending_ads.erase(body)
			_save_session(), 0, true, _player_id)


func delete_account(done: Callable) -> void:
	_send(HTTPClient.METHOD_DELETE, "/v1/account", { "confirm": "DELETE" }, func(r: Dictionary) -> void:
		if bool(r["ok"]):
			_token = ""
			_player_id = ""
			_battle_id = ""
			_pending_reports.clear()
			_pending_ads.clear()
			_clear_raid()
			_save_session()
			Profile.wipe()
		done.call({ "error": str(r.get("error", "")) }), 0, true, _player_id)


## 묻는 사이에 이 기기의 계정이 바뀌었으면(다른 기기가 가져감) 새 계정으로 한 번 더 묻는다 — 지금 누구인지를 묻는 요청이라 답은 늘 지금 계정이다
func account_info(done: Callable) -> void:
	var asked_as := _player_id
	_send(HTTPClient.METHOD_GET, "/v1/account", {}, func(r: Dictionary) -> void:
		if str(r.get("error", "")) == "account_changed" and _player_id != asked_as:
			account_info(done)
			return
		done.call({ "error": str(r.get("error", "")), "account": account_of(r.get("account")) }), 0, true, _player_id)


## 서버가 준 일회용 값 → 기기의 로그인 창 → 서버에 토큰.
## 웹 로그인(SignIn.web)은 서버가 로그인 주소를 주고 → 브라우저 → 서버가 토큰을 받아 두면 → 물어 가져와 → 똑같이 /link
func link_account(provider: String, done: Callable) -> void:
	if SignIn.web(provider):
		_start_web_login(provider, done)
		return
	_send(HTTPClient.METHOD_POST, "/v1/account/nonce", {}, func(r: Dictionary) -> void:
		if not bool(r["ok"]):
			done.call({ "error": str(r.get("error", "")) })
			return
		SignIn.request(provider, str(r.get("nonce", "")), func(login: Dictionary) -> void:
			if str(login.get("error", "")) == SignIn.ERR_UNAVAILABLE and SignIn.native(provider):
				_start_web_login(provider, done)
				return
			if str(login.get("error", "")) != "":
				done.call({ "error": str(login["error"]) })
				return
			_send(HTTPClient.METHOD_POST, "/v1/account/link", { "provider": provider, "token": str(login["token"]), "device_id": _device_id },
					func(l: Dictionary) -> void: done.call(_outcome(l)))))


func _start_web_login(provider: String, done: Callable) -> void:
	_send(HTTPClient.METHOD_POST, "/v1/account/%s/start" % provider, {}, func(r: Dictionary) -> void:
		if not bool(r["ok"]):
			done.call({ "error": str(r.get("error", "")) })
			return
		if OS.shell_open(str(r.get("url", ""))) != OK:
			done.call({ "error": SignIn.ERR_UNAVAILABLE })
			return
		_web_login = { "provider": provider, "state": str(r.get("state", "")), "done": done, "wait": _poll_seconds() })


## 브라우저 로그인을 그만 기다린다 (계정 창을 닫음) → 기다리던 done 에 cancelled
func cancel_login() -> void:
	if _web_login.is_empty():
		return
	var done: Callable = _web_login["done"]
	_web_login = {}
	done.call({ "error": SignIn.ERR_CANCELLED })


static func _poll_seconds() -> float:
	return float(GameDB.bal("account.web_login_poll_seconds", 2.0))


func _poll_web_login() -> void:
	var login := _web_login
	_send(HTTPClient.METHOD_POST, "/v1/account/%s/poll" % str(login["provider"]), { "state": login["state"] }, func(r: Dictionary) -> void:
		if _web_login != login:
			return
		var status := str(r.get("status", ""))
		if bool(r["ok"]) and status == "pending":
			login["wait"] = _poll_seconds()
			return
		_web_login = {}
		var done: Callable = login["done"]
		if not bool(r["ok"]):
			done.call({ "error": str(r.get("error", "")) })
		elif status == "done":
			_send(HTTPClient.METHOD_POST, "/v1/account/link", { "provider": login["provider"], "token": str(r.get("token", "")), "device_id": _device_id },
					func(l: Dictionary) -> void: done.call(_outcome(l)))
		else:
			done.call({ "error": SignIn.ERR_CANCELLED if status == "expired" else str(r.get("error", "bad_login")) }))


func resolve_account(ticket: String, choice: String, done: Callable) -> void:
	_send(HTTPClient.METHOD_POST, "/v1/account/resolve", { "ticket": ticket, "choice": choice }, func(r: Dictionary) -> void: done.call(_outcome(r)))


func unlink_account(provider: String, force: bool, done: Callable) -> void:
	_send(HTTPClient.METHOD_POST, "/v1/account/unlink", { "provider": provider, "force": force }, func(r: Dictionary) -> void:
		done.call({ "error": str(r.get("error", "")), "account": account_of(r.get("account")) }))


func make_transfer_code(done: Callable) -> void:
	_send(HTTPClient.METHOD_POST, "/v1/account/transfer_code", {}, func(r: Dictionary) -> void:
		done.call({ "error": str(r.get("error", "")), "code": str(r.get("code", "")), "account": account_of(r.get("account")) }))


func use_transfer_code(code: String, done: Callable) -> void:
	_send(HTTPClient.METHOD_POST, "/v1/account/transfer", { "code": code, "device_id": _device_id }, func(r: Dictionary) -> void: done.call(_outcome(r)))


## 연결 · 불러오기 응답 → { error, result, account, conflict }. 이 기기가 다른 계정이 됐으면 새 토큰을 쓰고 기기 세이브를 그 계정 것으로
func _outcome(r: Dictionary) -> Dictionary:
	var out := { "error": str(r.get("error", "")), "result": str(r.get("result", "")), "account": account_of(r.get("account")), "conflict": {} }
	if str(out["error"]) != "":
		return out
	match str(out["result"]):
		"switched", "merged":
			_adopt(r)
		"conflict":
			out["conflict"] = { "ticket": str(r.get("ticket", "")), "via": str(r.get("via", "")), "guest": bool(r.get("guest", false)),
					"can_merge": bool(r.get("can_merge", false)), "must_merge": bool(r.get("must_merge", false)),
					"merge_ready_at": str(r.get("merge_ready_at")) if r.get("merge_ready_at") is String else "",
					"mine": summary_of(r.get("mine")), "other": summary_of(r.get("other")) }
	return out


## 이 기기가 다른 계정이 됐다: 새 토큰 · 그 계정의 서버 값 (이전 계정의 밀린 전투 결과는 그 판과 함께 사라졌다)
func _adopt(r: Dictionary) -> void:
	_token = str(r.get("token", ""))
	_player_id = str(r.get("player_id", ""))
	_battle_id = ""
	_pending_reports.clear()
	_pending_ads.clear()
	_clear_raid()
	_save_session()
	Profile.wipe()
	_loadout_known = ""
	if r.get("state") is Dictionary:
		_apply_state(r["state"])


## 서버의 account → 게임이 쓰는 모양 (빠진 칸은 기본값)
static func account_of(raw: Variant) -> Dictionary:
	var a: Dictionary = raw if raw is Dictionary else {}
	return { "guest": bool(a.get("guest", true)), "providers": _strings(a.get("providers", [])), "transfer_code": bool(a.get("transfer_code", false)),
			"available": _strings(a.get("available", [])), "merge_ready_at": str(a.get("merge_ready_at")) if a.get("merge_ready_at") is String else "" }


## '합칠까요?' 창의 계정 요약 (JSON 숫자 → 정수, 마지막 접속은 날짜만)
static func summary_of(raw: Variant) -> Dictionary:
	var a: Dictionary = raw if raw is Dictionary else {}
	return { "nickname": str(a.get("nickname", "")), "stars": int(a.get("stars", 0)), "heroes": int(a.get("heroes", 0)), "coins": int(a.get("coins", 0)),
			"gems": int(a.get("gems", 0)), "plays": int(a.get("plays", 0)), "paid": bool(a.get("paid", false)), "last_seen": str(a.get("last_seen", "")).left(10) }


static func _strings(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if raw is Array:
		for v: Variant in raw:
			out.append(str(v))
	return out


func claim_chest(chapter_id: String, index: int, done: Callable) -> void:
	_mutate("/v1/story/chest", { "chapter_id": chapter_id, "index": index }, func(r: Dictionary) -> void:
		done.call({ "error": str(r.get("error", "")), "coins": int(r.get("coins", 0)) }))


func claim_daily(mission_id: String, done: Callable) -> void:
	_mutate("/v1/daily/claim", { "mission_id": mission_id }, func(r: Dictionary) -> void: done.call(_reward(r)))


func claim_daily_chest(index: int, done: Callable) -> void:
	_mutate("/v1/daily/chest", { "index": index }, func(r: Dictionary) -> void: done.call(_reward(r)))


func claim_event_mission(event_id: String, mission_id: String, done: Callable) -> void:
	_mutate("/v1/event/claim", { "event_id": event_id, "mission_id": mission_id }, func(r: Dictionary) -> void: done.call(_reward(r)))


func claim_event_login(event_id: String, done: Callable) -> void:
	_mutate("/v1/event/login", { "event_id": event_id }, func(r: Dictionary) -> void: done.call(_reward(r)))


## 보상 응답 → { error, coins, gems, tickets } (JSON 숫자 → 정수)
static func _reward(r: Dictionary) -> Dictionary:
	var tickets := {}
	var raw: Variant = r.get("tickets", {})
	if raw is Dictionary:
		for pool: Variant in raw:
			tickets[str(pool)] = int((raw as Dictionary)[pool])
	return { "error": str(r.get("error", "")), "coins": int(r.get("coins", 0)), "gems": int(r.get("gems", 0)), "tickets": tickets, "day": int(r.get("day", 0)) }


func claim_attendance(done: Callable) -> void:
	_mutate("/v1/attendance/claim", {}, func(r: Dictionary) -> void: done.call(_reward(r)))


func mail_list(done: Callable) -> void:
	_send(HTTPClient.METHOD_GET, "/v1/mail", {}, func(r: Dictionary) -> void:
		var mails: Array = []
		for raw: Variant in r.get("mails", []):
			var m: Dictionary = raw
			mails.append({ "id": int(m.get("id", 0)), "kind": str(m.get("kind", "")), "title": m.get("title", {}), "body": m.get("body", {}),
					"coins": int(m.get("coins", 0)), "gems": int(m.get("gems", 0)), "tickets": str(m.get("tickets", "")), "items": str(m.get("items", "")),
					"created": unix_of(str(m.get("created_at", ""))), "expires": unix_of(str(m.get("expires_at", ""))), "claimed": bool(m.get("claimed", false)) })
		done.call({ "error": str(r.get("error", "")), "mails": mails }))


func claim_mail(mail_id: int, done: Callable) -> void:
	_mutate("/v1/mail/claim", { "mail_id": mail_id }, func(r: Dictionary) -> void: done.call(_reward(r)))


func claim_all_mail(done: Callable) -> void:
	_mutate("/v1/mail/claim_all", {}, func(r: Dictionary) -> void:
		var out := _reward(r)
		out["count"] = int(r.get("count", 0))
		done.call(out))


func invite_info(done: Callable) -> void:
	_send(HTTPClient.METHOD_GET, "/v1/invite", {}, func(r: Dictionary) -> void:
		if not bool(r["ok"]):
			done.call(r)
			return
		var milestones: Array = []
		for raw: Variant in r.get("milestones", []):
			var m: Dictionary = raw
			milestones.append({ "friends": int(m.get("friends", 0)), "coins": int(m.get("coins", 0)), "gems": int(m.get("gems", 0)),
					"tickets": str(m.get("tickets", "")), "items": str(m.get("items", "")), "sent": bool(m.get("sent", false)) })
		var friends: Array = []
		for raw: Variant in r.get("list", []):
			friends.append({ "nickname": str((raw as Dictionary).get("nickname", "")) })
		done.call({ "error": "", "code": str(r.get("code", "")), "friends": int(r.get("friends", 0)), "list": friends, "redeemed": bool(r.get("redeemed", false)),
				"can_redeem": bool(r.get("can_redeem", false)), "max_friends": int(r.get("max_friends", 0)), "milestones": milestones,
				"invitee": r.get("invitee", {}), "inviter": r.get("inviter", {}) }))


func redeem_invite(code: String, done: Callable) -> void:
	_mutate("/v1/invite/redeem", { "code": code }, func(r: Dictionary) -> void:
		done.call({ "error": str(r.get("error", "")), "inviter": str(r.get("inviter", "")) }))


func redeem_coupon(code: String, done: Callable) -> void:
	var slot := _player_id + "|" + code
	var request_id: String = _coupon_requests.get(slot, _new_request_id())
	_coupon_requests[slot] = request_id
	_send(HTTPClient.METHOD_POST, "/v1/coupon/redeem", { "code": code, "request_id": request_id }, func(r: Dictionary) -> void:
		var error := str(r.get("error", ""))
		if error != Backend.ERR_OFFLINE:
			_coupon_requests.erase(slot)
		var reward: Dictionary = r.get("reward") if r.get("reward") is Dictionary else {}
		done.call({ "error": error, "code": str(r.get("code", code)), "mail_id": int(r.get("mail_id", 0)),
				"reward": { "coins": int(reward.get("coins", 0)), "gems": int(reward.get("gems", 0)),
					"tickets": str(reward.get("tickets", "")), "items": str(reward.get("items", "")) } }))


## "2026-12-14T03:00:00.000Z" → 유닉스 초 (못 읽으면 0)
static func unix_of(iso: String) -> int:
	if iso.length() < 19:
		return 0
	return int(Time.get_unix_time_from_datetime_string(iso.substr(0, 19)))


func ranking(board: String, period: String, done: Callable) -> void:
	var path := "/v1/ranking?board=%s&period=%s&limit=%d" % [board.uri_encode(), period.uri_encode(), int(GameDB.bal("ranking.rows", 50))]
	_send(HTTPClient.METHOD_GET, path, {}, func(r: Dictionary) -> void:
		var me: Variant = null
		if r.get("me") is Dictionary:
			me = _rank_line(r["me"])
		if me is Dictionary and bool((r["me"] as Dictionary).get("hidden", false)):
			(me as Dictionary)["hidden"] = true
		done.call({ "error": str(r.get("error", "")), "board": str(r.get("board", "")), "total": int(r.get("total", 0)), "ends_in": int(r.get("ends_in", 0)),
				"top": _rank_lines(r.get("top", [])), "me": me, "around": _rank_lines(r.get("around", [])) }))


## 서버 줄을 정해진 모양으로 (모르는 용사 id 는 빈칸 → 화면이 기본 얼굴)
static func _rank_line(row: Dictionary) -> Dictionary:
	var hero := str(row.get("class_id", ""))
	return { "rank": int(row.get("rank", 0)), "nickname": str(row.get("nickname", "")), "score": float(row.get("score", 0.0)),
			"tiebreak": float(row.get("tiebreak", 0.0)), "class_id": hero if GameDB.classes.has(hero) else "", "me": bool(row.get("me", false)) }


static func _rank_lines(raw: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if raw is Array:
		for row: Variant in raw:
			if row is Dictionary:
				out.append(_rank_line(row))
	return out


func set_nickname(name_text: String, done: Callable) -> void:
	_send(HTTPClient.METHOD_PUT, "/v1/profile", { "nickname": name_text }, func(r: Dictionary) -> void:
		done.call({ "error": str(r.get("error", "")) }), 0, true, _player_id)


## 바꾸는 요청: request_id 를 한 번 만들어 다시 보낼 때도 같은 것을 쓴다
func _mutate(path: String, body: Dictionary, done: Callable) -> void:
	var with_id := body.duplicate()
	with_id["request_id"] = _new_request_id()
	_send(HTTPClient.METHOD_POST, path, with_id, done)


func _new_request_id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()


func _send(method: int, path: String, body: Dictionary, done: Callable, attempt: int = 0, authed: bool = true, request_owner := "") -> void:
	if request_owner != "" and _player_id != request_owner:
		done.call({ "ok": false, "error": "account_changed" })
		return
	if authed and _token == "":
		_login_then(func() -> void: _send(method, path, body, done, attempt, authed, request_owner), done)
		return
	var req := HTTPRequest.new()
	req.timeout = float(GameDB.bal("backend.timeout_sec", 10.0))
	add_child(req)
	req.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, raw: PackedByteArray) -> void:
		req.queue_free()
		_on_reply(result, code, raw, [method, path, body, done, attempt, authed, request_owner]))
	var headers := PackedStringArray(["Content-Type: application/json", "Accept: application/json", "X-App: " + app_tag(), "X-Data: " + GameDB.data_hash])
	if authed:
		headers.append("Authorization: Bearer " + _token)
	var payload := "" if method == HTTPClient.METHOD_GET else JSON.stringify(body)
	if req.request(base_url + path, headers, method, payload) != OK:
		req.queue_free()
		_retry_or_fail([method, path, body, done, attempt, authed, request_owner])


## 서버가 옛 버전을 가려낼 수 있게 늘 보내는 이름표: "android/1.2.0" (버전 뒤에 붙인 말은 빼고)
static func app_tag() -> String:
	return OS.get_name().to_lower() + "/" + str(ProjectSettings.get_setting("application/config/version", "0")).get_slice(" ", 0)


## 서버가 문을 닫았다는 답인가 → Backend.gate 의 모양 (아니면 {}). 배포 중 Caddy 가 주는 503 은 본문이 없어 여느 끊김이다
static func gate_of(code: int, raw: PackedByteArray) -> Dictionary:
	if code not in [426, 503] or raw.is_empty() or raw[0] != "{".unicode_at(0):
		return {}
	var parsed: Variant = JSON.parse_string(raw.get_string_from_utf8())
	var reply: Dictionary = parsed if parsed is Dictionary else {}
	match str(reply.get("error", "")):
		"maintenance":
			return { "kind": Backend.GATE_MAINTENANCE, "until": unix_of(str(reply["until"])) if reply.get("until") is String else 0 }
		"update_required":
			return { "kind": Backend.GATE_UPDATE, "until": 0 }
	return {}


## 다시 보내 볼 실패인가: 끊김 · 서버 5xx. 501 = 서버에 아직 없는 기능 (스토어 결제 · 로그인 설정 전) 은 다시 보내도 같으니 아니다
static func transient(result: int, code: int) -> bool:
	return result != HTTPRequest.RESULT_SUCCESS or code == 0 or (code >= 500 and code != 501)


func _on_reply(result: int, code: int, raw: PackedByteArray, job: Array) -> void:
	var done: Callable = job[3]
	var request_owner := str(job[6])
	if request_owner != "" and _player_id != request_owner:
		done.call({ "ok": false, "error": "account_changed" })
		return
	var shut := gate_of(code, raw) if result == HTTPRequest.RESULT_SUCCESS else {}
	if not shut.is_empty():
		Backend.set_gate(shut)
		done.call({ "ok": false, "error": Backend.ERR_OFFLINE })
		return
	if transient(result, code):
		GameLog.warn(TAG, "%s 실패 (result %d, http %d) — 시도 %d" % [str(job[1]), result, code, int(job[4]) + 1])
		_retry_or_fail(job)
		return
	Backend.set_gate({})
	var parsed: Variant = JSON.parse_string(raw.get_string_from_utf8())
	var reply: Dictionary = parsed if parsed is Dictionary else {}
	if code == 401 and bool(job[5]) and int(job[4]) == 0:
		_token = ""
		_save_session()
		_send(int(job[0]), str(job[1]), job[2], done, 1, true, request_owner)
		return
	if code >= 400:
		if str(reply.get("error", "")) == Backend.ERR_DATA and Backend.live != null:
			Backend.live.hurry()
		done.call({ "ok": false, "error": str(reply.get("error", "server")) })
		return
	if reply.get("state") is Dictionary:
		_apply_state(reply["state"])
	reply["ok"] = true
	reply["error"] = ""
	done.call(reply)


func _retry_or_fail(job: Array) -> void:
	var attempt := int(job[4])
	var done: Callable = job[3]
	if attempt >= int(GameDB.bal("backend.retries", 2)):
		done.call({ "ok": false, "error": Backend.ERR_OFFLINE })
		return
	_retries.append([float(GameDB.bal("backend.retry_sec", 1.5)), job])


## 다시 보낼 때가 된 요청 (임시 타이머 대신 남은 시간을 깎는다)
func _process(delta: float) -> void:
	_push_loadout(delta)
	if not _web_login.is_empty() and float(_web_login["wait"]) > 0.0:
		_web_login["wait"] = float(_web_login["wait"]) - delta
		if float(_web_login["wait"]) <= 0.0:
			_poll_web_login()
	var due: Array[Array] = []
	for wait: Array in _retries:
		wait[0] = float(wait[0]) - delta
		if float(wait[0]) <= 0.0:
			due.append(wait)
	for wait: Array in due:
		_retries.erase(wait)
		var job: Array = wait[1]
		_send(int(job[0]), str(job[1]), job[2], job[3], int(job[4]) + 1, bool(job[5]), str(job[6]))


## 토큰이 없으면 게스트 로그인 (기기 id). 기다리던 요청들은 로그인이 끝나면 이어 간다.
## 약관에 동의하기 전에는 계정을 만들지 않는다 (기기 id · 나라를 보내지 않고 offline) — 동의하면 ConsentSheet 가 다시 부른다
func _login_then(next: Callable, fail: Callable) -> void:
	if Legal.pending():
		fail.call({ "ok": false, "error": Backend.ERR_OFFLINE })
		return
	_after_login.append([next, fail])
	if _logging_in:
		return
	_logging_in = true
	var country := OS.get_locale().get_slice("_", 1).to_upper()
	_send(HTTPClient.METHOD_POST, "/v1/auth/device", { "device_id": _device_id, "country": country }, func(r: Dictionary) -> void:
		_logging_in = false
		var waiting := _after_login.duplicate()
		_after_login.clear()
		if bool(r["ok"]):
			_token = str(r.get("token", ""))
			var before := _player_id
			_player_id = str(r.get("player_id", ""))
			if before != "" and before != _player_id:
				_lost_account(r)
			else:
				_save_session()
		for pair: Array in waiting:
			if _token != "":
				(pair[0] as Callable).call()
			else:
				(pair[1] as Callable).call({ "ok": false, "error": str(r.get("error", Backend.ERR_OFFLINE)) }), 0, false)


## 다시 로그인했더니 이 기기가 새 게스트가 됐다: 예전 계정의 기기 세이브 · 밀린 결과를 비우고 새 계정의 서버 값으로
func _lost_account(r: Dictionary) -> void:
	GameLog.info(TAG, "이 기기의 계정이 바뀜 (다른 기기로 옮겨졌거나 지워짐) → 새 게스트")
	_battle_id = ""
	_pending_reports.clear()
	_pending_ads.clear()
	_clear_raid()
	_save_session()
	Profile.wipe()
	_loadout_known = ""
	if r.get("state") is Dictionary:
		_apply_state(r["state"])
	Backend.account_lost.emit()


## 서버 상태 → Profile. 장착 묶음은 이 기기에 아직 안 보낸 변경이 없을 때만 서버 것으로 (방금 바꾼 장착을 되돌리지 않게)
func _apply_state(state: Dictionary) -> void:
	var server: Variant = state.get("loadout")
	if server is Dictionary:
		var unsent := _loadout_known != "" and LoadoutSync.digest(LoadoutSync.pack(Profile.data)) != _loadout_known
		if not unsent and not (server as Dictionary).is_empty():
			LoadoutSync.unpack(Profile.data, server)
		if not unsent:
			_loadout_known = LoadoutSync.digest(server)
	Profile.apply_server_state(state)
	_push_consent(state)


## 이 기기에서 동의한 약관 버전을 서버가 아직 모르면 남긴다: 처음 동의 · 끊긴 채 동의 · 다른 계정으로 바뀜이 모두 여기서 맞춰진다
func _push_consent(state: Dictionary) -> void:
	var key := _player_id + "|" + Legal.version()
	if _token == "" or not state.has("terms") or str(state["terms"]) >= Legal.version() or not Legal.agreed() or _consent_sent == key:
		return
	_consent_sent = key
	_send(HTTPClient.METHOD_PUT, "/v1/consent", { "terms_version": Legal.version() }, func(r: Dictionary) -> void:
		if str(r.get("error", "")) == Backend.ERR_OFFLINE:
			_consent_sent = "", 0, true, _player_id)


## 장착이 바뀌었으면 서버로 (backend.loadout_save_sec 마다 한 번까지, 보내는 중이면 다음 번에)
func _push_loadout(delta: float) -> void:
	_loadout_wait -= delta
	if _loadout_wait > 0.0 or _loadout_sending or _token == "" or _loadout_known == "":
		return
	_loadout_wait = float(GameDB.bal("backend.loadout_save_sec", 3.0))
	var loadout := LoadoutSync.pack(Profile.data)
	var digest := LoadoutSync.digest(loadout)
	if digest == _loadout_known:
		return
	_loadout_sending = true
	_send(HTTPClient.METHOD_PUT, "/v1/profile", { "loadout": loadout }, func(r: Dictionary) -> void:
		_loadout_sending = false
		if bool(r["ok"]):
			_loadout_known = digest)


func _save_session() -> bool:
	var data := { "device_id": _device_id, "token": _token, "player_id": _player_id, "pending_reports": _pending_reports, "pending_ads": _pending_ads,
			"raid_owner": _player_id, "raid_start": _raid_start, "raid_report": _raid_report }
	var tmp := session_path + ".tmp"
	if JsonIO.write(tmp, data, false) != "" or not JsonIO.read(tmp)["data"] is Dictionary:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(session_path)) == OK
