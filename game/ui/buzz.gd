## 손에 오는 울림: 폰과 게임패드를 세기(0..1)와 길이로 울린다. 설정 「진동」이 꺼져 있으면 울리지 않는다.
class_name Buzz
extends RefCounted


## 이름으로 울린다: 길이 · 세기는 balance.json buzz
static func mark(what: String) -> void:
	var feels: Dictionary = GameDB.bal("buzz", {})
	var feel: Array = feels.get(what, [])
	if feel.size() == 2:
		play(int(feel[0]), float(feel[1]))


## 아이폰은 울림 장치가 잠들어 있다가 첫 울림에서 깨느라 늦는다 → 전투를 열 때 미리 깨운다 (쉬면 스스로 다시 잔다)
static func wake() -> void:
	if bool(Profile.setting("vibration")) and Engine.has_singleton("AppleEmbedded"):
		Engine.get_singleton("AppleEmbedded").call("start_haptic_engine")


static func play(ms: int, power: float) -> void:
	if not bool(Profile.setting("vibration")):
		return
	Input.vibrate_handheld(ms, clampf(power, 0.1, 1.0))
	for pad: int in Input.get_connected_joypads():
		Input.start_joy_vibration(pad, power * 0.7, power, ms * 0.001)
