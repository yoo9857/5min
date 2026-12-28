## 브라우저 로그인을 마친 바로 그 브라우저가 이 기기의 게임으로 돌아오는 문. 서버는 그 브라우저에만 한 번짜리 값(claim)을 건네고, 그 값을 내야 로그인 결과를 준다
## (server/src/web_login.ts) → 로그인 주소를 남에게 보내 그 사람의 계정을 가져가지 못한다.
## 아이폰은 게임 위에 뜬 로그인 창이 값을 넘겨 준다 (addons/five_sign_in/ios/native.cpp.txt). 그 밖의 기기는 이 기기 안에서만 열리는 문(127.0.0.1)을 로그인하는 동안만 연다.
extends RefCounted

const IN_APP := "fivemin://login"
const CLAIM := "FIVE_LOGIN_CLAIM"
const HERE := "127.0.0.1"
const MARK := "claim="
## 이보다 길게 말하거나 많이 찾아오는 손님은 로그인하고 온 브라우저가 아니다
const LONGEST := 8192
const MOST := 8

var _door: TCPServer
## [연결, 지금까지 한 말]
var _guests: Array[Array] = []


## 문을 열고 서버에 알릴 주소를 돌려준다 ("" = 열지 못했다)
func open(in_app: bool) -> String:
	close()
	if in_app:
		return IN_APP
	_door = TCPServer.new()
	if _door.listen(0, HERE) != OK:
		close()
		return ""
	return "http://%s:%d/login" % [HERE, _door.get_local_port()]


func close() -> void:
	OS.unset_environment(CLAIM)
	_guests.clear()
	if _door != null:
		_door.stop()
	_door = null


## 건네받은 값 ("" = 아직). 로그인을 기다리는 동안 프레임마다 묻는다
func claim() -> String:
	if _door == null:
		return OS.get_environment(CLAIM)
	while _door.is_connection_available() and _guests.size() < MOST:
		_guests.append([_door.take_connection(), ""])
	var found := ""
	for guest: Array in _guests.duplicate():
		var said := _listen(guest)
		if said == "":
			continue
		_guests.erase(guest)
		found = said if said != "-" else found
	return found


## 손님 하나의 말을 듣는다 → "" = 아직 말하는 중, "-" = 우리 손님이 아니다
func _listen(guest: Array) -> String:
	var line: StreamPeerTCP = guest[0]
	line.poll()
	if line.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return "-" if line.get_status() != StreamPeerTCP.STATUS_CONNECTING else ""
	var waiting := line.get_available_bytes()
	if waiting > 0:
		guest[1] = str(guest[1]) + (line.get_data(mini(waiting, LONGEST))[1] as PackedByteArray).get_string_from_ascii()
	var said := str(guest[1])
	if said.length() > LONGEST:
		return "-"
	if not said.contains("\r\n\r\n"):
		return ""
	var path := said.get_slice(" ", 1)
	var ours := said.begins_with("GET /login?") and path.contains(MARK)
	var page := ("<!DOCTYPE html><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\"><title>5min</title>"
			+ "<body style=\"font-family:sans-serif;text-align:center;padding:64px 24px;background:rgb(27,33,64);color:rgb(243,231,201)\"><p style=\"font-size:20px\">%s</p>" % T.t("account.web_done")).to_utf8_buffer()
	line.put_data(("HTTP/1.1 %s\r\nContent-Type: text/html; charset=utf-8\r\nCache-Control: no-store\r\nConnection: close\r\nContent-Length: %d\r\n\r\n"
			% ["200 OK" if ours else "404 Not Found", page.size()]).to_ascii_buffer() + page)
	line.disconnect_from_host()
	return path.get_slice(MARK, 1).get_slice("&", 0) if ours else "-"
