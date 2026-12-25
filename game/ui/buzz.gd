## 손에 오는 울림: 폰과 게임패드를 세기(0..1)와 길이로 울린다. 설정 「진동」이 꺼져 있으면 울리지 않는다.
class_name Buzz
extends RefCounted


static func play(ms: int, power: float) -> void:
	if not bool(Profile.setting("vibration")):
		return
	Input.vibrate_handheld(ms, clampf(power, 0.1, 1.0))
	for pad: int in Input.get_connected_joypads():
		Input.start_joy_vibration(pad, power * 0.7, power, ms * 0.001)
