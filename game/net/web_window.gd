## 브라우저로 하는 로그인의 창. 아이폰은 게임 위에 뜨고, 로그인이 끝나면 게임이 스스로 닫는다 (addons/five_sign_in/ios/native.cpp.txt).
## 전에는 사파리로 나가서 사람이 게임으로 돌아와야 했고, 거기서 그만두는 사람이 있었다 (앱스토어 심사도 막는다). 그 밖의 기기는 브라우저를 연다
extends RefCounted

const STATE := "FIVE_LOGIN"
const ADDRESS := "FIVE_LOGIN_URL"


## 게임 위에 뜨는가 (아니면 브라우저로 나간다)
static func inside() -> bool:
	return OS.get_environment("FIVE_NATIVE") != ""


## 기다리는 동안의 안내 글
static func waiting_key() -> String:
	return "account.window_wait" if inside() else "account.web_wait"


static func open(url: String) -> bool:
	if not inside():
		return OS.shell_open(url) == OK
	OS.set_environment(ADDRESS, url)
	OS.set_environment(STATE, "open")
	return true


## 로그인이 끝났거나 그만뒀다 (떠 있지 않으면 아무 일도 없다)
static func close() -> void:
	if OS.get_environment(STATE) != "":
		OS.set_environment(STATE, "close")


## 사람이 창을 닫았나. 창을 못 띄운 기기는 여기서 브라우저로 넘긴다
static func shut() -> bool:
	if OS.get_environment(STATE) == "failed":
		OS.unset_environment(STATE)
		OS.shell_open(OS.get_environment(ADDRESS))
	return OS.get_environment(STATE) == "closed"


static func poll_seconds() -> float:
	return float(GameDB.bal("account.web_login_poll_seconds", 2.0))
