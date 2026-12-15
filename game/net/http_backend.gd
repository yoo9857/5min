## 게임 서버에 묻는 Backend (docs/SERVER.md): 게스트 로그인(기기 id → 토큰) 뒤 JSON 요청. 응답의 state 를 Profile 에 받아 적는다.
## 바꾸는 요청에는 request_id 를 붙이고, 끊기거나 서버가 5xx 면 같은 request_id 로 다시 보낸다 (서버가 두 번 실행하지 않는다).
## 토큰이 만료(401)면 한 번 다시 로그인하고 이어 간다. 끝내 안 되면 error = offline.
class_name HttpBackend
extends Node

const TAG := "HttpBackend"
const SESSION_PATH := "user://backend_session.json"
const DEVICE_BYTES := 24

var base_url := ""
var session_path := SESSION_PATH
var _device_id := ""
var _token := ""
var _logging_in := false
var _after_login: Array[Array] = []
var _battle_id := ""
## 끊겨서 못 보낸 전투 결과 (request_id 포함, 세션 파일에 남겨 다음 sync 때 다시 보낸다 — 번 코인을 잃지 않게)
var _pending_reports: Array = []
## 다시 보낼 요청: [남은 초, [method, path, body, done, attempt, authed]]
var _retries: Array[Array] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var read: Variant = JsonIO.read(session_path)["data"]
	var saved: Dictionary = read if read is Dictionary else {}
	_device_id = str(saved.get("device_id", ""))
	_token = str(saved.get("token", ""))
	_pending_reports = (saved.get("pending_reports", []) as Array).duplicate(true) if saved.get("pending_reports") is Array else []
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


func start_battle(stage_id: String, mode: String) -> void:
	_battle_id = ""
	_send(HTTPClient.METHOD_POST, "/v1/battle/start", { "stage_id": stage_id, "mode": mode }, func(r: Dictionary) -> void:
		if bool(r["ok"]):
			_battle_id = str(r.get("battle_id", "")))


func report_battle(stage_id: String, victory: bool, summary: Dictionary, done: Callable) -> void:
	if _battle_id == "":
		GameLog.warn(TAG, "전투 시작을 서버에 알리지 못해 결과를 보낼 수 없음 (stage %s)" % stage_id)
		done.call({ "error": Backend.ERR_OFFLINE })
		return
	var body := { "battle_id": _battle_id, "victory": victory, "survived_sec": float(summary.get("survived_sec", 0.0)),
			"kills": int(summary.get("kills", 0)), "gold_earned": int(summary.get("gold_earned", 0)), "circle_ratio": float(summary.get("circle_ratio", 0.0)),
			"request_id": _new_request_id() }
	_battle_id = ""
	_send(HTTPClient.METHOD_POST, "/v1/battle/report", body, func(r: Dictionary) -> void:
		if str(r.get("error", "")) == Backend.ERR_OFFLINE:
			_pending_reports.append(body)
			_save_session()
		_on_report(r)
		done.call({ "error": str(r.get("error", "")), "stars": int(r.get("stars", 0)), "first_clear": bool(r.get("first_clear", false)),
				"reward": int(r.get("reward", 0)), "next": str(r.get("next", "")) }))


func pending_reports() -> int:
	return _pending_reports.size()


func _on_report(r: Dictionary) -> void:
	if bool(r["ok"]) and bool(r.get("first_clear", false)):
		Profile.go_next(str(r.get("next", "")))


func sync(done: Callable) -> void:
	_send(HTTPClient.METHOD_GET, "/v1/state", {}, func(r: Dictionary) -> void:
		if bool(r["ok"]):
			_flush_reports()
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


func delete_account(done: Callable) -> void:
	_send(HTTPClient.METHOD_DELETE, "/v1/account", { "confirm": "DELETE" }, func(r: Dictionary) -> void:
		if bool(r["ok"]):
			_token = ""
			_battle_id = ""
			_pending_reports.clear()
			_save_session()
			Profile.wipe()
		done.call({ "error": str(r.get("error", "")) }))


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


## "2026-12-14T03:00:00.000Z" → 유닉스 초 (못 읽으면 0)
static func unix_of(iso: String) -> int:
	if iso.length() < 19:
		return 0
	return int(Time.get_unix_time_from_datetime_string(iso.substr(0, 19)))


func ranking(board: String, done: Callable) -> void:
	_send(HTTPClient.METHOD_GET, "/v1/ranking?board=%s&limit=50" % board.uri_encode(), {}, func(r: Dictionary) -> void:
		var top: Array[Dictionary] = []
		for raw: Variant in r.get("top", []):
			var row: Dictionary = raw
			top.append({ "rank": int(row.get("rank", 0)), "nickname": str(row.get("nickname", "")), "score": float(row.get("score", 0.0)), "me": bool(row.get("me", false)) })
		done.call({ "error": str(r.get("error", "")), "top": top, "me": r.get("me") if r.get("me") is Dictionary else null }))


func set_nickname(name_text: String, done: Callable) -> void:
	_send(HTTPClient.METHOD_PUT, "/v1/profile", { "nickname": name_text }, func(r: Dictionary) -> void:
		done.call({ "error": str(r.get("error", "")) }))


## 바꾸는 요청: request_id 를 한 번 만들어 다시 보낼 때도 같은 것을 쓴다
func _mutate(path: String, body: Dictionary, done: Callable) -> void:
	var with_id := body.duplicate()
	with_id["request_id"] = _new_request_id()
	_send(HTTPClient.METHOD_POST, path, with_id, done)


func _new_request_id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()


func _send(method: int, path: String, body: Dictionary, done: Callable, attempt: int = 0, authed: bool = true) -> void:
	if authed and _token == "":
		_login_then(func() -> void: _send(method, path, body, done, attempt, authed), done)
		return
	var req := HTTPRequest.new()
	req.timeout = float(GameDB.bal("backend.timeout_sec", 10.0))
	add_child(req)
	req.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, raw: PackedByteArray) -> void:
		req.queue_free()
		_on_reply(result, code, raw, [method, path, body, done, attempt, authed]))
	var headers := PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	if authed:
		headers.append("Authorization: Bearer " + _token)
	var payload := "" if method == HTTPClient.METHOD_GET else JSON.stringify(body)
	if req.request(base_url + path, headers, method, payload) != OK:
		req.queue_free()
		_retry_or_fail([method, path, body, done, attempt, authed])


func _on_reply(result: int, code: int, raw: PackedByteArray, job: Array) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code == 0 or code >= 500:
		GameLog.warn(TAG, "%s 실패 (result %d, http %d) — 시도 %d" % [str(job[1]), result, code, int(job[4]) + 1])
		_retry_or_fail(job)
		return
	var parsed: Variant = JSON.parse_string(raw.get_string_from_utf8())
	var reply: Dictionary = parsed if parsed is Dictionary else {}
	var done: Callable = job[3]
	if code == 401 and bool(job[5]) and int(job[4]) == 0:
		_token = ""
		_save_session()
		_send(int(job[0]), str(job[1]), job[2], done, 1, true)
		return
	if code >= 400:
		done.call({ "ok": false, "error": str(reply.get("error", "server")) })
		return
	if reply.get("state") is Dictionary:
		Profile.apply_server_state(reply["state"])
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
	var due: Array[Array] = []
	for wait: Array in _retries:
		wait[0] = float(wait[0]) - delta
		if float(wait[0]) <= 0.0:
			due.append(wait)
	for wait: Array in due:
		_retries.erase(wait)
		var job: Array = wait[1]
		_send(int(job[0]), str(job[1]), job[2], job[3], int(job[4]) + 1, bool(job[5]))


## 토큰이 없으면 게스트 로그인 (기기 id). 기다리던 요청들은 로그인이 끝나면 이어 간다
func _login_then(next: Callable, fail: Callable) -> void:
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
			_save_session()
		for pair: Array in waiting:
			if _token != "":
				(pair[0] as Callable).call()
			else:
				(pair[1] as Callable).call({ "ok": false, "error": str(r.get("error", Backend.ERR_OFFLINE)) }), 0, false)


func _save_session() -> void:
	JsonIO.write(session_path, { "device_id": _device_id, "token": _token, "pending_reports": _pending_reports }, false)
