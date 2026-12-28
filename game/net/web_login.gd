## 브라우저로 하는 로그인 (HttpBackend 아래): 서버가 준 주소를 창 · 브라우저로 열고 → 로그인을 마친 브라우저가 한 번짜리 값을 들고 돌아오면(LoginReturn)
## → 그 값으로 서버에서 로그인 토큰을 받아 → 다른 로그인과 똑같이 /link. 값이 오기 전에도 가끔 물어 취소 · 실패 · 시간 초과를 안다.
extends RefCounted

const WebWindow := preload("res://game/net/web_window.gd")
const LoginReturn := preload("res://game/net/login_return.gd")

var _http: HttpBackend
var _door := LoginReturn.new()
## 기다리는 로그인 { provider, state, done, claim, wait } — 비면 없음. wait <= 0 = 서버에 묻는 중
var _now := {}


func _init(http: HttpBackend) -> void:
	_http = http


func start(provider: String, done: Callable) -> void:
	var where := _door.open(WebWindow.inside())
	if where == "":
		done.call({ "error": SignIn.ERR_UNAVAILABLE })
		return
	_http._send(HTTPClient.METHOD_POST, "/v1/account/%s/start" % provider, { "return_to": where }, func(r: Dictionary) -> void:
		var error := str(r.get("error", ""))
		if bool(r["ok"]) and not WebWindow.open(str(r.get("url", ""))):
			error = SignIn.ERR_UNAVAILABLE
		if error != "":
			_door.close()
			done.call({ "error": error })
			return
		_now = { "provider": provider, "state": str(r.get("state", "")), "done": done, "claim": "", "wait": WebWindow.poll_seconds() })


## 그만 기다린다 (계정 창을 닫음) → 기다리던 done 에 cancelled
func cancel() -> void:
	if not _now.is_empty():
		_finish().call({ "error": SignIn.ERR_CANCELLED })


func tick(delta: float) -> void:
	if _now.is_empty() or float(_now["wait"]) <= 0.0:
		return
	_now["wait"] = 0.0 if _heard() else float(_now["wait"]) - delta
	if float(_now["wait"]) <= 0.0:
		_ask()


## 브라우저가 새 값을 들고 돌아왔나
func _heard() -> bool:
	var claim := _door.claim()
	if claim == "" or claim == str(_now["claim"]):
		return false
	_now["claim"] = claim
	return true


func _ask() -> void:
	var login := _now
	var body := { "state": login["state"] }
	if str(login["claim"]) != "":
		body["claim"] = login["claim"]
	_http._send(HTTPClient.METHOD_POST, "/v1/account/%s/poll" % str(login["provider"]), body, func(r: Dictionary) -> void:
		if not is_same(_now, login):
			return
		var status := str(r.get("status", ""))
		if bool(r["ok"]) and status == "pending":
			if _heard() or str(login["claim"]) != str(body.get("claim", "")):
				_ask()
				return
			if str(login["claim"]) != "" or not WebWindow.shut():
				login["wait"] = WebWindow.poll_seconds()
				return
		var done := _finish()
		if not bool(r["ok"]):
			done.call({ "error": str(r.get("error", "")) })
		elif status == "done":
			_http.send_login(str(login["provider"]), { "token": str(r.get("token", "")) }, done)
		else:
			done.call({ "error": SignIn.ERR_CANCELLED if status in ["expired", "pending"] else str(r.get("error", "bad_login")) }))


func _finish() -> Callable:
	var done: Callable = _now["done"]
	_now = {}
	_door.close()
	WebWindow.close()
	return done
