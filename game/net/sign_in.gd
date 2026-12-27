## 기기의 로그인 창 (Apple · Google) 에서 ID 토큰을 받아 온다 — 그 토큰이 맞는지는 서버가 직접 확인한다 (docs/SERVER.md "계정").
## 순서: 서버가 준 일회용 값(nonce) → 로그인 창 → 토큰 → HttpBackend 가 서버에 보낸다. Apple 은 nonce 의 sha256 을, Google 은 nonce 를 그대로 청에 넣는다.
## Google: Android 는 게임 위 계정 고르기 창 (네이티브 플러그인 FiveSignIn = native/android/sign_in, Credential Manager).
## 그 플러그인이 없는 곳(PC · iOS 플러그인 전)이나 창이 안 되는 기기는 웹 로그인: 브라우저로 서버가 준 주소를 열고, 서버가 받은 토큰을 HttpBackend 가 물어 가져온다.
## Apple 은 아이폰에서만 (AppleWindow). 다른 기기에서는 supported = false 라 계정 창에 그 줄이 없다.
## test = 개발 서버 전용 가짜 로그인 (서버 ALLOW_TEST_LOGIN=1 일 때만 서버가 받는다). 디버그 실행에서만 — 출시 빌드에는 없다.
class_name SignIn
extends RefCounted

const AppleWindow := preload("res://game/net/apple_window.gd")
const APPLE := "apple"
const GOOGLE := "google"
const TEST := "test"
## 계정 창에 보이는 순서
const ORDER: Array[String] = [APPLE, GOOGLE, TEST]
const ERR_CANCELLED := "cancelled"
const ERR_UNAVAILABLE := "login_unavailable"
## 네이티브 로그인 플러그인 (native/android/sign_in) 의 이름 · 신호
const NATIVE := "FiveSignIn"
const NATIVE_GOOGLE_DONE := "google_done"

## test 로그인의 계정 번호 (비우면 이 기기마다 고정된 값). 테스트가 바꿔 다른 사람인 척한다
static var test_subject := ""


## 이 기기에서 그 로그인 창을 띄울 수 있나 (서버가 받는지는 따로 — account.available)
static func supported(provider: String) -> bool:
	return web(provider) or native(provider) or (provider == TEST and OS.is_debug_build())


## 브라우저로 하는 로그인인가 (SignIn.request 를 거치지 않고 HttpBackend 가 서버와 주고받는다)
static func web(provider: String) -> bool:
	return provider == GOOGLE and not native(provider)


## 게임 안 창으로 하는 로그인인가 (이 기기에 그 플러그인이 있다)
static func native(provider: String) -> bool:
	return (provider == GOOGLE and Engine.has_singleton(NATIVE)) or (provider == APPLE and AppleWindow.ready())


## 서버가 받고 이 기기에서도 되는 로그인 (보일 순서대로)
static func usable(server_available: Array) -> Array[String]:
	var out: Array[String] = []
	for provider: String in ORDER:
		if server_available.has(provider) and supported(provider):
			out.append(provider)
	return out


## 로그인 창을 띄워 토큰을 받는다 → done({ error, token }). 사람이 창을 닫으면 error = cancelled
static func request(provider: String, nonce: String, done: Callable) -> void:
	if provider == APPLE and AppleWindow.ready():
		AppleWindow.ask(nonce, done)
		return
	if native(provider):
		var plugin := Engine.get_singleton(NATIVE)
		var client := str(GameDB.bal("account.google_server_client_id", ""))
		if client == "":
			done.call({ "error": ERR_UNAVAILABLE, "token": "" })
			return
		plugin.connect(NATIVE_GOOGLE_DONE, func(token: String, error: String) -> void:
			done.call({ "error": error, "token": token }), CONNECT_ONE_SHOT)
		plugin.call(provider, client, nonce)
		return
	if provider == TEST and supported(TEST):
		done.call({ "error": "", "token": "%s.%s.%s" % [TEST, _test_subject(), nonce] })
		return
	done.call({ "error": ERR_UNAVAILABLE, "token": "" })


static func _test_subject() -> String:
	if test_subject != "":
		return test_subject
	var id := OS.get_unique_id()
	return "dev-" + (id.sha256_text().left(16) if id != "" else "local")
