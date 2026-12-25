## 부품이 맞물릴 때 종이 위에 이는 먼지: 빛이 아니라 옅은 세피아 물감과 짧은 잉크 획 (빛을 더하는 그림은 밝은 종이에서 안 보인다)
extends RefCounted

const DUST := Color("8b6238")
const LINE := Color("4a2c17")


## burst = { at, age 0..1, wide 반지름, ring 둥글게 (룬) }
static func puff(on: Control, burst: Dictionary) -> void:
	var age := float(burst["age"])
	var at: Vector2 = burst["at"]
	var wide := float(burst["wide"])
	var out := 1.0 - pow(1.0 - age, 2.6)
	var fade := pow(1.0 - age, 1.4)
	for i: int in 14:
		var turn := TAU * i / 14.0 + 0.2
		var way := Vector2(cos(turn), sin(turn) * (1.0 if burst["ring"] else 0.30))
		var reach := wide * (0.9 + 0.75 * out)
		on.draw_circle(at + way * reach + Vector2(0, -6.0 * out * float(i % 3)), (4.0 + float(i * 7 % 5) * 1.6) * (0.5 + out), Color(DUST, 0.20 * fade), true, -1.0, true)
		if i % 2 == 0:
			on.draw_line(at + way * reach * 1.12, at + way * reach * (1.12 + 0.24 * fade), Color(LINE, 0.75 * fade), 2.0, true)
