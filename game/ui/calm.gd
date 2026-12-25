## 설정 「흔들림 · 번쩍임 줄이기」(calm_fx): 화면이 흔들리면 어지럽거나 번쩍임에 예민한 사람을 위해. 규칙과 수치는 그대로고 보이는 것만 잔잔해진다.
## 화면을 흔들거나 크게 번쩍이는 연출을 새로 만들면 세기에 Calm.shake() · Calm.light() 를 곱한다.
class_name Calm
extends RefCounted


static func on() -> bool:
	return bool(Profile.setting("calm_fx"))


## 화면 흔들림의 세기에 곱한다
static func shake() -> float:
	return 0.0 if on() else 1.0


## 번쩍임의 밝기에 곱한다
static func light() -> float:
	return float(GameDB.bal("visual.calm_light", 0.3)) if on() else 1.0
