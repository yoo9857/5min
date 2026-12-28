## 스토어가 알려 준 나이대 (텍사스 · 캘리포니아처럼 법이 있는 곳의 새 계정만: Apple = addons/five_sign_in/ios/store.swift, Google = native/android/sign_in 의 FiveStore). 다른 곳에서는 묻지 않고 늘 모름이다.
## 이 값은 켜 둔 동안 폰 안에만 둔다: 저장하지도, 서버로 보내지도, 기록에 남기지도 않는다. 설치와 결제의 보호자 승인은 스토어의 창이 맡는다.
## 모르거나 거절해도 게임은 그대로 한다
extends RefCounted

const ADULT := 18

static var _said := ""
static var _high := 0


static func hear(answer: Dictionary) -> void:
	_said = str(answer.get("said", ""))
	_high = int(answer.get("high", 0))
	if _said == "failed":
		GameLog.warn("Store", "나이대를 묻지 못함: %s" % str(answer.get("why", "")))


## 미성년자라고 들었나 (위 끝이 18 이하인 나이대). 모름 · 거절 · 성인이면 false
static func minor() -> bool:
	return _said == "shared" and _high > 0 and _high <= ADULT
