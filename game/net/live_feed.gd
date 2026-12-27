## 소식을 묻는 곳 (server/src/live.ts GET /v1/live, http 모드에서만 Backend 아래에 붙는다): 새 버전 · 점검 예고 · 공지, 그리고 서버의 표가 내 것과 다르면 새 묶음을 받아 둔다.
## 로비에 있을 때만 묻고 전투 중에는 묻지 않는다. 로그인하지 않으며 기기 id 를 보내지 않는다. 보여 주고 갈아 끼우는 것은 NewsSheet.
class_name LiveFeed
extends Node

const TAG := "LiveFeed"

## 소식이나 받아 둔 묶음이 바뀌었다
signal changed

var base_url := ""
## { latest, maintenance: { from, until } (유닉스 초, 없으면 {}), notices: [{ id, kind, title, body, popup, at }] }
var news := { "latest": "", "maintenance": {}, "notices": [] }
## 확인까지 마치고 갈아 끼울 차례를 기다리는 묶음 { files, hash } (없으면 {})
var patch := {}
## 서버가 "보여 준 값이 다르다" 고 했다 → 되도록 빨리 갈아 끼운다
var urgent := false
## 서버의 표를 이 앱이 읽을 수 없다 (새 앱이 필요하다)
var needs_app := false
## 표를 갈아 끼우는 실행인가 (테스트가 켠다)
var patching := LivePatch.enabled()
var _wait := 0.0
var _busy := false


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0 and not _busy and Router.current_path != Routes.BATTLE and not Legal.pending():
		ask()


## 로비에 닿기 전에 사람이 앱을 닫은 것은 튕긴 것이 아니다 (세 번 이어지면 멀쩡한 묶음을 버렸다)
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and patching:
		LivePatch.settled()


func now() -> int:
	return ServerClock.now()


## 돈이 드는 요청이 "값이 다르다" 로 거절됐다
func hurry() -> void:
	urgent = true
	LivePatch.forgive()
	if not _busy:
		ask()


func ask() -> void:
	_wait = float(GameDB.bal("live.poll_sec", 300.0))
	_fetch("/v1/live", func(code: int, text: String) -> void:
		if code != 200:
			_wait = float(GameDB.bal("live.retry_sec", 60.0))
			return
		take(text))


## /v1/live 의 답
func take(text: String) -> void:
	var got: Variant = JsonIO.parse(text, "/v1/live")["data"]
	if not (got is Dictionary):
		return
	var reply: Dictionary = got
	ServerClock.learn(str(reply.get("now", "")))
	var shut: Variant = reply.get("maintenance")
	var plan := {}
	if shut is Dictionary:
		plan = { "from": ServerReply.unix_of(str(shut["from"])), "until": ServerReply.unix_of(str(shut["until"])) if shut.get("until") is String else 0 }
	news = { "latest": str(reply.get("latest", "")), "maintenance": plan, "notices": reply["notices"] if reply.get("notices") is Array else [] }
	changed.emit()
	var data: Variant = reply.get("data")
	if data is Dictionary:
		_look(str((data as Dictionary).get("hash", "")))


func _look(hash: String) -> void:
	if hash == "" or hash == GameDB.data_hash or hash == str(patch.get("hash", "")):
		urgent = urgent and not patch.is_empty()
		return
	if not patching:
		GameLog.warn_once("live:" + hash, TAG, "서버의 표(%s)가 이 실행의 표(%s)와 다르다" % [hash.left(8), GameDB.data_hash.left(8)])
		return
	var why := LivePatch.refused(hash)
	if why != "":
		needs_app = why == LivePatch.WHY_NEWER
		return
	_fetch("/v1/live/data/" + hash, func(code: int, text: String) -> void:
		if code != 200:
			_wait = float(GameDB.bal("live.retry_sec", 60.0))
			return
		receive(text, hash))


## 묶음이 왔다: 쓸 만하면 기기에 두고 차례를 기다린다
func receive(text: String, hash: String) -> void:
	var opened := LivePatch.open(text, hash)
	if opened["error"] != "":
		needs_app = opened["error"] == LivePatch.WHY_NEWER
		LivePatch.refuse(hash, opened["error"])
		changed.emit()
		return
	needs_app = false
	if not LivePatch.keep(text, hash):
		GameLog.warn(TAG, "묶음을 기기에 두지 못함 — 이번 실행에만 쓴다")
	patch = { "files": opened["files"], "hash": hash }
	changed.emit()


## 표를 갈아 끼운다. 읽다가 문제가 있으면 원래 것으로 돌아가고 false
func apply() -> bool:
	var next := patch
	patch = {}
	urgent = false
	if next.is_empty():
		return false
	if GameDB.use_live(next["files"], next["hash"]):
		return true
	LivePatch.refuse(next["hash"], "load")
	return false


func _fetch(path: String, done: Callable) -> void:
	_busy = true
	var req := HTTPRequest.new()
	req.timeout = float(GameDB.bal("live.timeout_sec", 20.0))
	add_child(req)
	req.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, raw: PackedByteArray) -> void:
		req.queue_free()
		_busy = false
		done.call(code if result == HTTPRequest.RESULT_SUCCESS else 0, raw.get_string_from_utf8()))
	if req.request(base_url + path, PackedStringArray(["Accept: application/json", "X-App: " + ServerReply.app_tag()])) != OK:
		req.queue_free()
		_busy = false
		_wait = float(GameDB.bal("live.retry_sec", 60.0))
