## Apple 로그인 창 (아이폰, addons/five_sign_in/ios/native.cpp.txt). 이름과 메일은 묻지 않는다: 서버는 Apple 이 준 계정 번호만 쓴다
extends RefCounted

const STATE := "FIVE_APPLE"
const NONCE := "FIVE_APPLE_NONCE"
const TOKEN := "FIVE_APPLE_TOKEN"
## 서버가 나중에 (계정 삭제) Apple 쪽 연결을 끊는 데 쓰는 일회용 코드
const CODE := "FIVE_APPLE_CODE"


static func ready() -> bool:
	return OS.get_environment("FIVE_NATIVE") != ""


## 창을 띄우고 답을 기다린다 → done({ error, token, code }). Apple 은 청에 넣은 글을 토큰에 그대로 담으므로 서버가 준 값은 sha256 으로 넣는다
static func ask(nonce: String, done: Callable) -> void:
	OS.set_environment(NONCE, nonce.sha256_text())
	OS.set_environment(STATE, "ask")
	var tree := Engine.get_main_loop() as SceneTree
	var look: Array[Callable] = []
	look.append(func() -> void:
		var state := OS.get_environment(STATE)
		if state in ["ask", "shown"]:
			return
		tree.process_frame.disconnect(look[0])
		var token := OS.get_environment(TOKEN)
		var code := OS.get_environment(CODE)
		OS.unset_environment(TOKEN)
		OS.unset_environment(CODE)
		OS.unset_environment(STATE)
		look.clear()
		done.call({ "error": { "done": "", "cancelled": SignIn.ERR_CANCELLED }.get(state, SignIn.ERR_UNAVAILABLE), "token": token, "code": code }))
	tree.process_frame.connect(look[0])
