## 전쟁터의 흔적을 심는다 (지형 세트에 전쟁 소품이 있는 전장, 무한 모드 「긴 밤」): 관문 길목의 전선(참호 · 성벽 · 말뚝), 안쪽을 두른 마지막 참호,
## 들판에 남은 싸움 자리(손으로 짠 장면들), 길에 팬 바퀴 자국, 다리의 횃불, 그리고 수호 나무 둘레에만 살아남은 풀.
## 자리는 맵 좌표와 고정 시드로만 정한다 — 같은 맵은 늘 같은 모양이고, 길 · 설치 판정 · 마물의 행로는 건드리지 않는다.
## 큰 소품은 숲의 소품과 같은 묶음이라, 타워를 지으면 앞을 가리는 것부터 치워진다 (TowerClearing).
extends RefCounted

const LINES := preload("res://game/battle/war_lines.gd")
## 전쟁 소품 세트의 칸 (art/sprites/props_war · props_relic, art/terrain/battlefield/prompts.json 의 순서)
enum Wood { SPLIT_TREE = 1, STAKES = 4, WALL_HEAP = 5, STONES = 6, STUMP = 7, CART = 8, GABION = 9, BANNER = 10, PALISADE = 11,
	TENT = 12, RACK = 13, LADDER = 14, MANTLET = 15, BARRELS = 16, DRUM = 17, EMBERS = 18, SANDBAGS = 19, POT = 20, GRAVE = 21, LAMP = 22, WHEEL = 23,
	LOGS = 24, LOGS_BROKEN = 25, STONE = 26, STONE_BROKEN = 27, BREAST = 28, PLATFORM = 29 }
enum Relic { SPEARS = 2, SWORD = 3, ARROWS = 4, SHIELD = 5, PENNANT = 7, PLANKS = 9, HELMET = 11 }
## 싸움 자리: 큰 소품 [칸, 옆, 앞, 크기] · 둘레의 유품 · 불 [옆, 앞, 크기, 연기]. 옆은 장면마다 뒤집힐 수 있다. 앞 = 카메라 쪽
const SCENES: Array = [
	{ "id": "camp", "big": [[Wood.TENT, -2.4, -0.6, 1.0], [Wood.POT, 0.9, 0.5, 0.82], [Wood.BARRELS, 3.2, -0.9, 0.72], [Wood.LAMP, 0.7, -2.0, 0.90]],
		"small": [Relic.HELMET, Relic.SHIELD, Relic.SWORD], "fires": [[0.88, 0.45, 0.60, true]] },
	{ "id": "arrows", "big": [[Wood.MANTLET, -1.8, -0.2, 0.82], [Wood.SANDBAGS, 1.5, 0.5, 0.85], [Wood.BANNER, 0.1, -1.8, 1.05]],
		"small": [Relic.ARROWS, Relic.ARROWS, Relic.ARROWS, Relic.SPEARS], "fires": [] },
	{ "id": "graves", "big": [[Wood.GRAVE, -2.4, -0.6, 0.74], [Wood.GRAVE, 0.1, -1.4, 0.74], [Wood.GRAVE, 2.5, -0.5, 0.74], [Wood.GRAVE, 0.4, 0.9, 0.78], [Wood.LAMP, -2.2, 1.3, 0.86]],
		"small": [Relic.SWORD, Relic.HELMET, Relic.PENNANT], "fires": [] },
	{ "id": "wreck", "big": [[Wood.CART, -2.0, -0.6, 0.92], [Wood.EMBERS, 1.5, 0.4, 0.84], [Wood.WHEEL, 3.9, -1.3, 0.56]],
		"small": [Relic.PLANKS, Relic.PLANKS, Relic.ARROWS], "fires": [[1.5, 0.32, 1.18, true]] },
	{ "id": "armoury", "big": [[Wood.RACK, -1.8, -0.2, 0.88], [Wood.DRUM, 1.5, 0.15, 0.90], [Wood.BARRELS, 3.9, -1.0, 0.66]],
		"small": [Relic.SPEARS, Relic.SHIELD, Relic.SHIELD, Relic.HELMET], "fires": [] },
	{ "id": "breach", "big": [[Wood.WALL_HEAP, -2.1, -0.4, 0.95], [Wood.LADDER, 0.7, -0.6, 0.84], [Wood.STAKES, -0.8, 1.6, 0.78], [Wood.EMBERS, 3.6, 0.5, 0.70]],
		"small": [Relic.SPEARS, Relic.ARROWS, Relic.SWORD], "fires": [[3.6, 0.44, 0.92, false]] },
	{ "id": "post", "big": [[Wood.SANDBAGS, -0.1, 0.8, 0.90], [Wood.LAMP, -2.4, -0.3, 0.94], [Wood.GABION, 2.4, -0.8, 0.86]],
		"small": [Relic.SPEARS, Relic.SHIELD, Relic.PENNANT], "fires": [] },
	{ "id": "pyre", "big": [[Wood.EMBERS, 0.0, 0.0, 1.0], [Wood.STUMP, -3.2, -0.8, 0.78], [Wood.STONES, 3.1, -0.6, 0.86]],
		"small": [Relic.PLANKS, Relic.HELMET, Relic.SWORD], "fires": [[0.0, -0.08, 1.36, true]] },
]
## 언덕 마루에 세우는 것 (형식은 SCENES 와 같다): 멀리서도 보이는 군기 · 망보던 자리 · 무덤
const CROWNS: Array = [
	{ "big": [[Wood.BANNER, 0.0, -0.4, 1.25], [Wood.STONES, 1.7, 0.4, 0.72]], "small": [Relic.SPEARS, Relic.SHIELD], "fires": [] },
	{ "big": [[Wood.MANTLET, 0.0, 0.0, 0.84]], "small": [Relic.ARROWS, Relic.ARROWS, Relic.HELMET], "fires": [] },
	{ "big": [[Wood.GRAVE, 0.0, 0.0, 0.86]], "small": [Relic.SWORD, Relic.HELMET], "fires": [] },
]
## 불이 붙은 명소: [오른쪽으로, 크기, 땅에서 높이] (field_art.gd 의 번호)
const LIT := { 22: [0.0, 1.32, 2.62], 18: [0.05, 1.2, 1.85], 17: [-0.5, 1.0, 0.3], 23: [0.22, 1.05, 3.0], 28: [-1.2, 0.8, 0.12] }
const APART := 8.4
const TRIES := 2600
## 장면은 시계판 밖에만 둔다: 안쪽은 바늘이 도는 자리이고 타워를 가장 많이 짓는 곳이라 낮은 유품만 흩는다
const FROM_CORE := 15.6
const INNER := Vector2(6.8, 10.0)
const INNER_SPOTS := 9
## 관문에서 이만큼 들어온 곳마다 길 양옆에 방어선을 친다 (길을 따라 잰 거리). 가운데 줄이 참호를 판 주 전선이다
const FRONTS: Array[float] = [7.5, 13.5, 19.0]
const MAIN_FRONT := 1
## 주 전선의 참호: 길에서 이만큼 떨어져 시작해 이만큼까지 · 지그재그의 폭과 한 마디
const TRENCH := Vector2(3.5, 13.5)
const ZIGZAG := Vector2(0.75, 2.6)
## 이어 세우는 벽 한 칸의 크기와 간격 (성벽 그림은 낮고 넓어 다른 소품보다 크게 세워야 사람 키와 맞는다)
const WALL_SIZE := 1.5
const WALL_PACE := 4.9
## 마지막 참호가 도는 자리 (수호석에서의 거리) · 살아남은 풀의 고리 · 그 세트
const LAST_STAND := 15.15
## 이 안쪽(돌시계)에는 돌이 떨어지지 않는다
const NO_FALL := 13.8
const MEADOW := Vector2(4.15, 6.6)
const ALIVE_SET := 2

## 불이 붙은 자리 [{ at: Vector2, size, smoke, lift, flame, level, broad, sink }] (WarField.build): flame = false 면 등불처럼 빛만, level = 빛 웅덩이를 눕힐 높이
var fires: Array[Dictionary] = []
var lines := LINES.new()
## 참호가 지나는 자리: 싸움 자리를 그 위에 놓지 않는다
var _dug := PackedVector2Array()
## 하늘에서 돌이 떨어지는 자리 (war_shots.gd): 숲의 앞자락 · 언덕, 그리고 돌시계 바로 바깥의 빈 들판. 가운데서 싸우는 동안 보이는 곳은 들판뿐이다
var falls := PackedVector2Array()
## 장면 번호 → 놓은 자리들
var _played := {}
## 손으로 짠 배치의 묶음 번호 (war_spacing.gd: 같은 묶음끼리는 간격을 재지 않는다)
var _groups := 0
var _field: MapView
var _layout: MapLayout
var _rng := RandomNumberGenerator.new()


func plant(field: MapView, layout: MapLayout) -> void:
	_field = field
	_layout = layout
	_rng.seed = layout.map_id.hash()
	for id: String in layout.common_gate_ids():
		_next_group()
		_hold_gate(id)
	_light_marks()
	_light_bridges()
	_next_group()
	_last_stand()
	var held := PackedVector2Array(MapLayout.points(layout.terrain.get("landmarks", [])))
	held.append_array(MapLayout.points(layout.terrain.get("craters", [])))
	var woods := layout.circles("forests")
	var bounds := layout.move_bounds().grow(-1.5)
	for i: int in TRIES:
		var at := bounds.position + Vector2(_rng.randf(), _rng.randf()) * bounds.size
		if at.length() < FROM_CORE or not _roomy(at) or layout.ground_height_at(at) < MapView.WATER_Y + 0.3:
			continue
		if Array(held).any(func(other: Vector2) -> bool: return other.distance_to(at) < APART) or Array(_dug).any(func(other: Vector2) -> bool: return other.distance_to(at) < 3.7):
			continue
		if woods.any(func(c: Vector4) -> bool: return Vector2(c.x, c.y).distance_to(at) < c.z + 2.6):
			continue
		var pick := _freshest(at)
		var way := 1.0 if _rng.randf() < 0.5 else -1.0
		if _open(at, way, SCENES[pick]):
			held.append(at)
			_played.get_or_add(pick, []).append(at)
			_fight(at, way, SCENES[pick])
	_crown_hills()
	_field._spacing.scene = 0
	for i: int in INNER_SPOTS:
		var at := Vector2.from_angle(TAU * (i + 0.4) / INNER_SPOTS) * _rng.randf_range(INNER.x, INNER.y)
		if not _on_road(at):
			for k: int in _rng.randi_range(2, 3):
				_relic(at + Vector2.from_angle(TAU * k / 3.0 + i) * 0.7, [[Relic.SWORD, Relic.HELMET], [Relic.ARROWS, Relic.SHIELD], [Relic.SPEARS, Relic.SWORD]][i % 3])
	_scar_roads()
	_crack_earth()
	_keep_meadow()


## 숲을 심은 뒤: 불탄 나무의 불과, 하늘에서 떨어지는 돌의 자리
func settle() -> void:
	_smoulder()
	for c: Vector4 in _layout.circles("forests") + _layout.circles("hills"):
		for k: int in 5:
			var at := Vector2(c.x, c.y) + Vector2.from_angle(PI * (k + 0.5) / 5.0) * (c.z + 0.8)
			if at.length() > NO_FALL:
				_open_sky(at)
	for i: int in 48:
		_open_sky(Vector2.from_angle(TAU * i / 48.0) * (NO_FALL + 0.3 + 1.9 * (i % 3)))


func _open_sky(at: Vector2) -> void:
	if _field.inside_view(at) and not _field._is_blocked(at) and _field._spacing.fits(at, Wood.STONES, 0.8):
		falls.append(at)


## 언덕: 마루에는 하나만 세우고, 비탈에는 굴러 내린 돌과 그루터기만 둔다
func _crown_hills() -> void:
	var hills := _layout.circles("hills")
	for i: int in hills.size():
		var top := Vector2(hills[i].x, hills[i].y)
		_next_group()
		if _open(top, 1.0, CROWNS[i % CROWNS.size()]):
			_fight(top, 1.0, CROWNS[i % CROWNS.size()])
		_field._spacing.scene = 0
		for k: int in 4:
			var at := top + Vector2.from_angle(TAU * (k + _rng.randf() * 0.7) / 4.0) * hills[i].z * _rng.randf_range(0.6, 0.95)
			_field._plant(at, Wood.STONES if k % 2 == 0 else Wood.STUMP, _rng.randf_range(0.62, 0.86))


## 장면의 물건이 모두 제자리에 설 수 있나 (하나라도 빠지면 장작 없는 불처럼 이야기가 깨진다)
func _open(at: Vector2, way: float, scene: Dictionary) -> bool:
	_next_group()
	return (scene["big"] as Array).all(func(item: Array) -> bool:
		var spot := at + Vector2(way * float(item[1]), float(item[2]))
		return not _field._is_blocked(spot) and _field._spacing.fits(spot, int(item[0]), float(item[3]) * 1.05))


func _next_group() -> void:
	_groups += 1
	_field._spacing.scene = _groups


## 이 자리에 놓을 장면: 같은 장면이 가장 멀리 있는 것 (나란히 두 번 보이지 않게). 불 곁에는 불 없는 장면을 먼저 (빛 웅덩이가 뭉치면 밤이 옅어진다)
func _freshest(at: Vector2) -> int:
	var pick := 0
	var best := -1.0
	var warm := fires.any(func(f: Dictionary) -> bool: return float(f["size"]) > 0.8 and at.distance_to(f["at"]) < 12.0)
	for i: int in SCENES.size():
		var nearest := 1000.0 + _rng.randf()
		for spot: Vector2 in _played.get(i, []):
			nearest = minf(nearest, spot.distance_to(at))
		if warm and not (SCENES[i]["fires"] as Array).is_empty():
			nearest *= 0.3
		if nearest > best:
			best = nearest
			pick = i
	return pick


## 장면 하나가 들어갈 만큼 비었나 (가운데와 네 귀)
func _roomy(at: Vector2) -> bool:
	for step: Vector2 in [Vector2.ZERO, Vector2(1.5, 0.0), Vector2(-1.5, 0.0), Vector2(0.0, 1.1), Vector2(0.0, -1.1)]:
		if _field._is_blocked(at + step):
			return false
	return true


## 큰 물건에 붙은 불: 봉화대는 불그릇에, 투석기 · 망루 · 공성탑은 무너진 틈에
func _light_marks() -> void:
	var spots := MapLayout.points(_layout.terrain.get("landmarks", []))
	var kinds: Array = _layout.terrain.get("landmark_art", [])
	for i: int in mini(spots.size(), kinds.size()):
		if LIT.has(int(kinds[i])):
			var fire: Array = LIT[int(kinds[i])]
			var way := -1.0 if i % 2 == 1 else 1.0
			fires.append({ "at": spots[i] + Vector2(way * float(fire[0]), 0.05), "size": fire[1], "smoke": true, "lift": fire[2], "sink": fire[2], "broad": 0.55 })


## 다리 네 귀의 기둥에 꽂은 횃불
func _light_bridges() -> void:
	for bridge: Dictionary in _layout.bridges():
		var dir: Vector2 = bridge["dir"]
		var side := Vector2(-dir.y, dir.x) * ((_layout.road_width * _layout.main_scale + 0.52) * 0.5 - 0.15)
		for end: float in [0.24 - float(bridge["back"]), float(bridge["front"]) - 0.24]:
			for way: float in [-1.0, 1.0]:
				var at: Vector2 = bridge["center"] + dir * end + side * way
				var deck := float(bridge["deck"])
				fires.append({ "at": at, "size": 0.50, "smoke": false, "lift": deck + 0.98 - _layout.ground_height_at(at), "level": deck + 0.05 })


## 불탄 나무 몇 그루에는 아직 불이 남아 있다: 갈라진 속에서 타오른다. 강가와 다른 불 곁의 나무는 뺀다 (빛 웅덩이가 물 위에 뜨거나 뭉친다)
func _smoulder() -> void:
	var trees: Array = _field._instances.get(Vector2i(MapView.FOREST_SET, Wood.SPLIT_TREE), [])
	for i: int in trees.size():
		var at: Vector3 = (trees[i] as Transform3D).origin
		var spot := Vector2(at.x, at.z)
		if i % 3 == 0 and _field.inside_view(spot) and _field._river_span(spot) > 2.4 and not fires.any(func(f: Dictionary) -> bool: return float(f["size"]) > 0.8 and spot.distance_to(f["at"]) < 7.5):
			fires.append({ "at": Vector2(at.x, at.z + 0.06), "size": 0.95, "smoke": i % 6 == 0, "lift": 0.95, "sink": 0.45, "broad": 0.35 })


func _hold_gate(id: String) -> void:
	var path := _road_from(_layout.gate_position(id))
	var gone := 0.0
	var next := 0
	for i: int in path.size() - 1:
		var step := path[i + 1] - path[i]
		while next < FRONTS.size() and gone + step.length() >= FRONTS[next]:
			_hold_line(path[i] + step.normalized() * (FRONTS[next] - gone), step.normalized(), next)
			next += 1
		gone += step.length()


func _road_from(gate: Vector2) -> PackedVector2Array:
	for road: PackedVector2Array in _layout.road_polylines():
		if road[0].distance_to(gate) < 0.1:
			return road
	return PackedVector2Array()


## 길을 가로막는 한 줄. way = 안쪽(수호석 쪽)으로 난 길의 방향
func _hold_line(at: Vector2, way: Vector2, row: int) -> void:
	var side := Vector2(-way.y, way.x)
	for sign_x: float in [-1.0, 1.0]:
		var out := side * sign_x
		_field._plant(at + out * (3.2 if row != MAIN_FRONT else 4.4) - way * (0.0 if row != MAIN_FRONT else 2.7), Wood.STAKES, _rng.randf_range(0.80, 0.92))
		_relic(at + out * 3.9 + Vector2(0.0, 0.9), [Relic.SPEARS, Relic.ARROWS])
		if row != MAIN_FRONT:
			_field._plant(at + out * 6.2 + way * 0.3, Wood.PALISADE if row == 0 else Wood.GABION, _rng.randf_range(0.88, 0.98))
			_field._plant(at + out * 9.2 - way * 0.4, Wood.MANTLET if row == 0 else Wood.SANDBAGS, _rng.randf_range(0.8, 0.88))
			continue
		_dig(at + out * TRENCH.x - way * 0.4, out, way, TRENCH.y - TRENCH.x)
		if sign_x < 0.0:
			_hang_lamp(at + out * 2.9 + way * 4.2, 1.0)
		else:
			_field._plant(at + out * 2.9 + way * 4.2, Wood.BANNER, 1.12)


## 지그재그 참호를 파고, 그 안쪽에 벽을 세운다. 막힌 곳(다른 길 · 연못)을 만나면 거기서 멈춘다
func _dig(from: Vector2, out: Vector2, inward: Vector2, length: float) -> void:
	var path := PackedVector2Array()
	var run := 0.0
	while run <= length:
		var saw := absf(fposmod(run / ZIGZAG.y, 2.0) - 1.0) - 0.5
		var spot := from + out * run + inward * saw * 2.0 * ZIGZAG.x
		if _field._is_blocked(spot + inward * 1.3) or _field._is_blocked(spot - inward * 1.3) or not _field.inside_view(spot) or _marked(spot):
			break
		path.append(spot)
		run += 0.5
	if run < 4.0:
		return
	lines.lay(LINES.Kind.TRENCH, _soften(path), 1.5)
	_dug.append_array(path)
	_field._paint_line(path, 1.25)
	var flat := absf(out.x) > 0.75
	var pieces: Array = [Wood.LOGS, Wood.BREAST, Wood.LOGS_BROKEN, Wood.STONE_BROKEN] if flat else [Wood.GABION, Wood.SANDBAGS, Wood.STAKES, Wood.MANTLET]
	var pace := WALL_PACE if flat else 2.5
	for i: int in floori(run / pace):
		var spot := from + out * (pace * (i + 0.55)) + inward * 2.25
		_field._plant(spot, int(pieces[(i + int(from.x > 0.0)) % pieces.size()]), WALL_SIZE if flat else _rng.randf_range(0.82, 0.92))
		if i % 2 == 1:
			_relic(spot + inward * 0.9 + out * 0.6, [Relic.HELMET, Relic.SHIELD, Relic.SPEARS])
	if flat and run > 8.0:
		_field._plant(from + out * (run + 2.7) + inward * 1.8, Wood.PLATFORM, WALL_SIZE)


## 톱니를 둥글린다
func _soften(path: PackedVector2Array) -> PackedVector2Array:
	var out := path.duplicate()
	for i: int in range(1, path.size() - 1):
		out[i] = (path[i - 1] + path[i] * 2.0 + path[i + 1]) * 0.25
	return out


## 명소 · 구덩이가 이미 차지한 곳인가
func _marked(at: Vector2, only := "") -> bool:
	for key: String in ["landmarks", "craters"] if only == "" else [only]:
		for spot: Vector2 in MapLayout.points(_layout.terrain.get(key, [])):
			if spot.distance_to(at) < 3.1:
				return true
	return false


## 돌시계를 빙 두른 마지막 참호: 바퀴살 길이 지나는 곳만 끊긴다. 바깥 둑에는 흙바구니와 등불, 한 도막 걸러 밖으로 널빤지 길
func _last_stand() -> void:
	const TURNS := 180
	var arc := PackedVector2Array()
	var made := 0
	for i: int in TURNS + 1:
		var out := Vector2.from_angle(TAU * i / TURNS - 1.1)
		var saw := absf(fposmod(i / 5.0, 2.0) - 1.0) - 0.5
		var spot := out * (LAST_STAND + 0.55 * saw)
		var open := not _field._is_blocked(spot + out * 0.5) and not _field._is_blocked(spot - out * 0.4) and not _marked(spot, "craters")
		if open:
			arc.append(spot)
		if not open or i == TURNS:
			if arc.size() >= 9:
				lines.lay(LINES.Kind.TRENCH, _soften(arc), 1.2)
				_dug.append_array(arc)
				_field._paint_line(arc, 1.25)
				_guard(arc, made)
				made += 1
			arc = PackedVector2Array()


## 참호 바깥 둑의 흙바구니 · 모래주머니 · 말뚝 · 등불, 그리고 들판으로 나가는 널빤지 길
func _guard(arc: PackedVector2Array, turn: int) -> void:
	for i: int in range(2, arc.size() - 1, 5):
		var out := arc[i].normalized()
		var piece := (floori(i / 5.0) + turn) % 4
		if piece == 3:
			_hang_lamp(arc[i] + out * 1.75, 0.92)
		else:
			_field._plant(arc[i] + out * 1.75, [Wood.SANDBAGS, Wood.GABION, Wood.STAKES][piece] as int, _rng.randf_range(0.80, 0.90))
	var way := arc[floori(arc.size() * 0.34)].normalized()
	var walk := PackedVector2Array()
	var r := LAST_STAND + 1.1
	while r < 21.6:
		var at := way.rotated(0.05 * sin(r * 0.9)) * r
		if _field._is_blocked(at) or _marked(at):
			break
		walk.append(at)
		r += 0.5
	if walk.size() >= 7:
		lines.lay(LINES.Kind.BOARDS, walk, 0.8)


## 길마다 수레바퀴에 팬 자국: 물이 고였고 군데군데 밟혀 사라졌다. 시계판과 다리 위는 비운다
func _scar_roads() -> void:
	var spans := _layout.bridges()
	for road: PackedVector2Array in _layout.road_polylines():
		var gaps := func(at: Vector2) -> float:
			var open := clampf((absf(at.length() - 12.0) - 1.3) / 1.8, 0.0, 1.0) * clampf((at.length() - 4.2) / 2.0, 0.0, 1.0)
			for bridge: Dictionary in spans:
				open *= clampf((at.distance_to(bridge["center"]) - maxf(bridge["back"], bridge["front"]) - 0.4) / 2.0, 0.0, 1.0)
			return open
		var path := PackedVector2Array()
		for i: int in road.size():
			var way := (road[mini(i + 1, road.size() - 1)] - road[maxi(i - 1, 0)]).normalized()
			path.append(road[i] + Vector2(-way.y, way.x) * 0.22 * sin(road[i].x * 0.5 + road[i].y * 0.7))
		lines.lay(LINES.Kind.RUTS, path, 1.6, gaps)


## 구덩이와 그을음에서 뻗어 나간 금: 속에 아직 불씨가 있다
func _crack_earth() -> void:
	for c: Vector4 in _layout.circles("craters") + _layout.circles("scorches"):
		var from := Vector2(c.x, c.y)
		var turn := _rng.randf() * TAU
		var made := 0
		for k: int in 16:
			var way := turn + TAU * k * 0.382
			var path := PackedVector2Array()
			var at := from + Vector2.from_angle(way) * c.z * 0.70
			for i: int in 14:
				path.append(at)
				way += _rng.randf_range(-0.34, 0.34)
				at += Vector2.from_angle(way) * 0.5
				if i > 2 and _on_road(at) or at.length() < 4.6 or not _dry(at) or _marked(at + Vector2.from_angle(way) * 0.4, "landmarks"):
					break
			if path.size() >= 5 and made < 3:
				lines.lay(LINES.Kind.BURN, path, 3.6, Callable(), true)
				made += 1


## 연못가의 젖은 흙이 아닌가
func _dry(at: Vector2) -> bool:
	for pond: Vector4 in _layout.circles("ponds"):
		if at.distance_to(Vector2(pond.x, pond.y)) < pond.z + 1.6:
			return false
	return true


func _on_road(at: Vector2) -> bool:
	for road: PackedVector2Array in _layout.road_polylines():
		for i: int in road.size() - 1:
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at, road[i], road[i + 1])) < _layout.road_width * 0.5 + 0.7:
				return true
	return false


## 수호 나무 둘레에만 풀과 꽃이 살아 있다. 나무에서 멀어질수록 성기고 작아진다
func _keep_meadow() -> void:
	if not _field._props.has(ALIVE_SET):
		return
	for i: int in 210:
		var share := pow(_rng.randf(), 1.5)
		var at := Vector2.from_angle(_rng.randf() * TAU) * lerpf(MEADOW.x, MEADOW.y, share)
		if _on_road(at) or _field._is_blocked(at):
			continue
		var bloom := _rng.randf() < 0.34 * (1.0 - share)
		var frame := [2, 4][_rng.randi_range(0, 1)] as int if bloom else _rng.randi_range(0, 1)
		var size := lerpf(1.05, 0.55, share) * _rng.randf_range(0.8, 1.15)
		_field._add_instance(ALIVE_SET, frame, Vector3(at.x, _layout.ground_height_at(at) - 0.03, at.y), size)


func _fight(at: Vector2, way: float, scene: Dictionary) -> void:
	for item: Array in scene["big"]:
		var spot := at + Vector2(way * float(item[1]), float(item[2]))
		if int(item[0]) == Wood.LAMP:
			_hang_lamp(spot, float(item[3]))
		else:
			_field._plant(spot, int(item[0]), float(item[3]) * _rng.randf_range(0.95, 1.05))
	for fire: Array in scene["fires"]:
		_burn(at + Vector2(way * float(fire[0]), float(fire[1])), float(fire[2]), bool(fire[3]))
	var kinds: Array = scene["small"]
	var turn := _rng.randf() * TAU
	for i: int in kinds.size():
		_relic(at + Vector2.from_angle(turn + TAU * (i + 0.5 * _rng.randf()) / kinds.size()) * _rng.randf_range(1.7, 3.2), [kinds[i]])


## 등불 기둥: 등이 걸린 쪽 땅에 작은 빛이 고인다 (그림이 뒤집혔으면 반대쪽). 물가에는 등 대신 군기를 세운다 (빛이 물 위에 붉게 뜬다)
func _hang_lamp(at: Vector2, size: float) -> void:
	if _layout.circles("ponds").any(func(c: Vector4) -> bool: return Vector2(c.x, c.y).distance_to(at) < c.z + 2.0):
		_field._plant(at, Wood.BANNER, size)
		return
	if not _field._plant(at, Wood.LAMP, size):
		return
	var post: Transform3D = (_field._instances[Vector2i(MapView.FOREST_SET, Wood.LAMP)] as Array).back()
	fires.append({ "at": at + Vector2(-0.95 * post.basis.x.x, 0.15), "size": 0.62, "smoke": false, "flame": false })


func _relic(at: Vector2, kinds: Array) -> void:
	if not _field._is_blocked(at) and not _in_fire(at):
		_field._add_detail(at, int(kinds[_rng.randi_range(0, kinds.size() - 1)]), _rng.randf_range(0.95, 1.3))


## 불 앞에 선 유품은 불꽃 위에 하얗게 떠 보인다
func _in_fire(at: Vector2) -> bool:
	return fires.any(func(f: Dictionary) -> bool: return bool(f.get("flame", true)) and (f["at"] as Vector2).distance_to(at) < 1.3 * float(f["size"]))


func _burn(at: Vector2, size: float, smoke: bool) -> void:
	if not _field._is_blocked(at):
		var lift := 0.62 * size if size > 0.8 else 0.12
		fires.append({ "at": at, "size": size, "smoke": smoke, "lift": lift, "sink": lift, "broad": 1.0 })
