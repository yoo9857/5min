## 기술의 속성대로 마물이 물들고 쓰러지는 모습 (불 · 얼음 · 번개 · 공허 · 먹 · 빛 · 햇볕). 그림의 색 · 크기 · 자리만 정하고 판정은 건드리지 않는다.
## 어느 기술이 어느 속성인지는 SkillStyle.FATE, 타워는 Tower.FATES. 속성이 없는 타격(기본 공격)은 예전처럼 튕겨 나가며 사라진다.
extends RefCounted

## 쓰러지는 데 걸리는 시간
const DEATH := { "burn": 0.46, "freeze": 0.34, "shock": 0.4, "void": 0.34, "ink": 0.46, "holy": 0.5, "sun": 0.46 }
## 살아남은 마물이 물들어 있는 시간과 색 (곱해지는 색이라 1 을 넘으면 밝아진다)
const STAIN := { "burn": [0.75, Color(1.5, 0.55, 0.22)], "shock": [0.36, Color(0.62, 0.86, 1.75)], "void": [0.5, Color(0.72, 0.36, 1.25)],
	"ink": [0.7, Color(0.4, 0.4, 0.48)], "holy": [0.5, Color(1.7, 1.5, 0.95)], "sun": [0.55, Color(1.75, 1.2, 0.5)] }
## 부서지기 전까지 얼어붙어 서 있는 몫
const FROZEN := 0.52
## 얼어 있는 동안 다른 타격에 쓰러져도 얼음으로 부서진다
const FROZEN_FATE := &"freeze"


## 틈으로 빨려 드는 문지기: 조각이 모두 모여 터지기(NightRift.SLAM_SEC) 바로 앞에 끝난다
const DRAWN_SEC := 0.72
## 그 가운데 하얗게 달아올라 튕겨 오르는 몫
const DRAWN_HANG := 0.30


## 틈으로 빨려 드는 모습 (death 와 같은 꼴). rest = 발에서 그림 한가운데까지의 높이, goal = 발에서 틈의 한가운데까지 (월드), hue = 틈의 빛
static func drawn(t: float, rest: float, goal: Vector2, hue: Color) -> Array:
	var hang := sin(PI * 0.5 * minf(1.0, t / DRAWN_HANG))
	var pull := pow(clampf((t - DRAWN_HANG) / (1.0 - DRAWN_HANG), 0.0, 1.0), 2.4)
	var size := Vector2(1.0 + 0.10 * hang, 1.0 - 0.07 * hang).lerp(Vector2(0.05, 0.10), pull)
	size.y += 0.34 * sin(PI * pull)
	var arc := Vector2(goal.y - rest, -goal.x).normalized() * 0.9 * sin(PI * pull)
	var middle := Vector2(0.0, rest + 0.22 * hang).lerp(goal, pull) + arc
	var tint := Color(1.9, 1.85, 1.8).lerp(Color(1.15, 1.1, 1.1), smoothstep(0.0, DRAWN_HANG, t)).lerp(hue * 2.2 + Color(0.5, 0.5, 0.5), smoothstep(0.15, 0.8, pull))
	return [size, Vector2(middle.x / size.x, middle.y / size.y - rest), tint, 1.0 - smoothstep(0.92, 1.0, t)]


static func death_sec(fate: StringName, usual: float) -> float:
	return float(DEATH.get(str(fate), usual))


static func stain_sec(fate: StringName) -> float:
	return float(STAIN[str(fate)][0]) if STAIN.has(str(fate)) else 0.0


## 물든 색 (left = 남은 시간). 불은 일렁이고 번개는 깜박인다
static func stain(fate: StringName, left: float) -> Color:
	var spec: Array = STAIN.get(str(fate), [])
	if spec.is_empty() or left <= 0.0:
		return Color.WHITE
	var k := smoothstep(0.0, float(spec[0]) * 0.7, left)
	match str(fate):
		"burn", "sun":
			k *= 0.72 + 0.28 * sin(left * 47.0)
		"shock":
			k *= 1.0 if fposmod(left * 19.0, 1.0) > 0.45 else 0.15
	return Color.WHITE.lerp(spec[1], k)


## 쓰러지는 모습: [크기 Vector2, 옮긴 거리 Vector2(월드), 색, 진하기]. t = 0~1, away = 중심에서 바깥쪽(화면), far = 중심까지 거리(월드)
static func death(fate: StringName, t: float, away: Vector2, far: float) -> Array:
	match str(fate):
		"burn":
			var char_now := smoothstep(0.0, 0.32, t)
			var tint := Color(1.9, 0.9, 0.35).lerp(Color(0.16, 0.07, 0.05), char_now)
			return [Vector2(1.0 - 0.16 * t, 1.0 - 0.34 * smoothstep(0.35, 1.0, t)), away * 0.16 * (1.0 - pow(1.0 - t, 3.0)), tint, 1.0 - smoothstep(0.42, 1.0, t)]
		"freeze":
			var stiff := 0.05 * exp(-14.0 * t)
			var ice := Color(1.75, 1.85, 1.9).lerp(Color(0.62, 1.12, 1.62), smoothstep(0.0, 0.3, t))
			return [Vector2(1.0 + stiff, 1.0 - stiff), Vector2(0.03 * sin(t * 60.0), 0.0), ice, 1.0 if t < FROZEN else 1.0 - smoothstep(FROZEN, FROZEN + 0.14, t)]
		"shock":
			var dark := fposmod(t * 6.5, 1.0) > 0.5
			var jolt := (1.0 - t) * 0.13
			return [Vector2(1.0 + 0.05 * sin(t * 90.0), 1.06), Vector2(sin(t * 141.0), cos(t * 117.0)) * jolt,
					Color(0.07, 0.07, 0.13) if dark else Color(1.6, 1.85, 2.3), 1.0 - smoothstep(0.6, 1.0, t)]
		"void":
			var pull := pow(t, 2.2)
			return [Vector2(1.0 - 0.92 * pull, 1.0 - 0.75 * pull + 0.45 * sin(PI * t)), Vector2(-away.x * far, -away.y * far * 0.74 + 0.8) * pull,
					Color(1.3, 0.8, 1.8).lerp(Color(0.12, 0.03, 0.24), smoothstep(0.0, 0.6, t)), 1.0 - smoothstep(0.78, 1.0, t)]
		"ink":
			var melt := smoothstep(0.12, 1.0, t)
			return [Vector2(1.0 + 0.5 * melt, 1.0 - 0.9 * melt), Vector2.ZERO, Color.WHITE.lerp(Color(0.05, 0.05, 0.07), smoothstep(0.0, 0.2, t)), 1.0 - smoothstep(0.7, 1.0, t)]
		"holy":
			var rise := t * t
			return [Vector2(1.0 - 0.3 * t, 1.0 + 0.24 * t), Vector2(0.0, 1.5 * rise), Color(1.5, 1.45, 1.25).lerp(Color(2.4, 2.2, 1.6), t), 1.0 - smoothstep(0.25, 1.0, t)]
		"sun":
			var bake := smoothstep(0.0, 0.4, t)
			return [Vector2(1.0 - 0.14 * t, 1.0 - 0.26 * smoothstep(0.35, 1.0, t)), away * 0.14 * (1.0 - pow(1.0 - t, 3.0)),
					Color(2.2, 1.75, 0.8).lerp(Color(0.62, 0.34, 0.1), bake), 1.0 - smoothstep(0.4, 1.0, t)]
	return []
