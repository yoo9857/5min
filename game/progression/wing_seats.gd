## 날개가 나는 자리: 사람이 용사 그림 위에 그은 어깨 선 (tools/wing_marks.tscn → data/config/wing_seats.json). 선의 두 끝에서 날개가 하나씩 난다.
## 점은 서 있는 그림의 어깨 자리(HeroWings.rest)에서 벗어난 거리(프레임 px)라 키가 다른 용사에게 빌려줘도 맞고, 달리기 · 공격은 등이 움직인 만큼(move) 따라간다
class_name WingSeats
extends RefCounted

const PATH := "res://data/config/wing_seats.json"
const DRIFT := "res://data/config/wing_drift.json"
const SECTORS: Array[String] = ["right", "down_right", "down", "down_left", "left", "up_left", "up", "up_right"]
## 선을 긋지 않은 방향: 등 가운데에서 두 날개뼈가 벌어진 거리 · 옆모습에서 먼 쪽 날개가 물러난 거리
const APART := 12.0
const FAR := Vector2(5.0, -7.0)

static var _data: Dictionary = {}
static var _drift: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = { "base": "", "heroes": {} }
		var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
		if read is Dictionary and (read as Dictionary).get("heroes") is Dictionary:
			_data = read
	return _data


## "run/left" 처럼 동작/방향
static func key(motion: String, dir: Vector2) -> String:
	return motion + "/" + SECTORS[posmod(roundi(dir.angle() / (PI / 4.0)), 8)]


## 그 용사가 그 동작 · 방향에 직접 그은 선 (왼쪽 끝, 오른쪽 끝). 없으면 빈 배열
static func own(class_id: String, motion: String, dir: Vector2) -> Array[Vector2]:
	var row: Variant = ((data()["heroes"] as Dictionary).get(class_id, {}) as Dictionary).get(key(motion, dir))
	if not (row is Array) or (row as Array).size() != 4:
		return []
	var a := Vector2(float(row[0]), float(row[1]))
	var b := Vector2(float(row[2]), float(row[3]))
	if a.x <= b.x:
		return [a, b]
	return [b, a]


## 쓸 선: 직접 그은 것 → 좌우를 뒤집은 것 → 서 있는 그림의 것 → 기준 용사(★)의 것 → 가장 많이 그은 용사의 것. 아무것도 없으면 빈 배열.
## 빌려 온 선은 두 용사의 몸이 서 있는 자리의 차이만큼 옮긴다 (center)
static func line(class_id: String, motion: String, dir: Vector2) -> Array[Vector2]:
	var here := center(class_id, dir)
	for who: String in [class_id, str(data().get("base", "")), _fullest()]:
		for what: String in [motion, "idle"]:
			var out := own(who, what, dir)
			if not out.is_empty():
				var off := Vector2(here - center(who, dir), 0.0)
				return [out[0] + off, out[1] + off]
			var back := Vector2(-dir.x, dir.y)
			out = own(who, what, back)
			if not out.is_empty():
				var off := here + center(who, back)
				return [Vector2(off - out[1].x, out[1].y), Vector2(off - out[0].x, out[0].y)]
	return []


## 서 있는 그림에서 몸이 프레임 가운데보다 오른쪽에 있는 거리 (px, balance visual.wings.shift)
static func center(class_id: String, dir: Vector2) -> float:
	var tail := key("idle", dir).get_slice("/", 1)
	return HeroWings.lean(class_id, "idle" if tail == "down_right" else "idle_" + tail, false)


## 이 장에서 등이 서 있는 그림보다 움직인 거리 (오른쪽, 아래 px). tools/art/wing_drift.py 가 그림에서 잰 값이라 달리기 · 공격에서도 날개가 등에 붙어 있다
static func move(class_id: String, motion: String, dir: Vector2, frame: int) -> Vector2:
	var row: Array = _measured(class_id).get(key(motion, dir), [])
	if row.size() < 2:
		return Vector2.ZERO
	var at := clampi(frame, 0, floori(row.size() / 2.0) - 1) * 2
	return Vector2(float(row[at]), float(row[at + 1]))


## 서 있는 앞모습의 머리 꼭대기 (프레임 px, 재지 않았으면 -1)
static func top(class_id: String) -> float:
	return float(_measured(class_id).get("top", -1.0))


static func _measured(class_id: String) -> Dictionary:
	if _drift.is_empty():
		var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(DRIFT)) if FileAccess.file_exists(DRIFT) else null
		_drift = read if read is Dictionary else { "": {} }
	return _drift.get(class_id, {})


## 선이 가장 많은 용사: 기준 용사에게도 없는 방향을 채운다
static func _fullest() -> String:
	var out := ""
	var most := 0
	var heroes: Dictionary = data()["heroes"]
	for id: String in heroes:
		if (heroes[id] as Dictionary).size() > most:
			most = (heroes[id] as Dictionary).size()
			out = id
	return out


## 두 날개의 자리 (HeroWings.Motion.SIDES 순서, 서 있는 어깨 자리에서 벗어난 거리): 앞 · 뒤 · 사선은 화면에서 뻗는 쪽 끝, 옆모습은 가까운 날개가 아래쪽 끝
static func pair(class_id: String, anim: String, flip: bool, dir: Vector2, frame := 0) -> Array[Vector2]:
	var motion := anim.get_slice("_", 0)
	var ends := line(class_id, motion, dir)
	var moved := move(class_id, motion, dir, frame)
	var out: Array[Vector2] = []
	for side: float in HeroWings.Motion.SIDES:
		var near := side * dir.x > 0.0
		if ends.is_empty():
			var apart := Vector2(-dir.y * side * APART, 0.0) if absf(dir.y) > 0.3 else Vector2.ZERO if near else Vector2(dir.x * FAR.x, FAR.y)
			out.append(HeroWings.seat_shift(class_id, anim, flip, dir) + apart + moved)
		elif absf(dir.y) > 0.3:
			out.append((ends[1] if -dir.y * side > 0.0 else ends[0]) + moved)
		else:
			var low := 0 if ends[0].y > ends[1].y else 1
			out.append((ends[low] if near else ends[1 - low]) + moved)
	return out
