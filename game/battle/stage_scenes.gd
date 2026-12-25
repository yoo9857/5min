## 이야기 전장에 그 스테이지의 장면을 놓는다 (data/config/terrain/stories.json, docs/DESIGN.md 「스테이지마다의 땅」): 고블린의 북과 창 걸이, 오크 야영지의 모닥불,
## 쓰러진 돌기둥, 눈에 묻힌 수레. 수호석 곁만이 아니라 길을 따라 어디를 걸어도 어느 판인지 보인다.
## 숲을 다 심은 뒤 남은 빈터에만 놓으므로 나무 · 길 · 설치 판정 · 마물의 행로는 그대로다. 타워를 지으면 앞을 가리는 것부터 치워진다 (TowerClearing).
extends RefCounted

const SPACING := preload("res://game/battle/war_spacing.gd")
const ART := preload("res://game/battle/field_art.gd")
const BOOK := "res://data/config/terrain/stories.json"
## 장면의 물건을 그린 세트 (전쟁터와 함께 쓴다) · MapView._instances 에서의 번호: 큰 물건 · 작은 유품
const PROPS_FROM := "battlefield"
const BIG := 2
const SMALL := 3
const PIECES: Dictionary[String, Vector2i] = {
	"split_tree": Vector2i(BIG, 1), "stakes": Vector2i(BIG, 4), "heap": Vector2i(BIG, 5), "stones": Vector2i(BIG, 6), "stump": Vector2i(BIG, 7),
	"cart": Vector2i(BIG, 8), "gabion": Vector2i(BIG, 9), "banner": Vector2i(BIG, 10), "palisade": Vector2i(BIG, 11), "tent": Vector2i(BIG, 12),
	"rack": Vector2i(BIG, 13), "ladder": Vector2i(BIG, 14), "mantlet": Vector2i(BIG, 15), "barrels": Vector2i(BIG, 16), "drum": Vector2i(BIG, 17),
	"embers": Vector2i(BIG, 18), "sandbags": Vector2i(BIG, 19), "pot": Vector2i(BIG, 20), "grave": Vector2i(BIG, 21), "lamp": Vector2i(BIG, 22),
	"wheel": Vector2i(BIG, 23), "wall_gap": Vector2i(BIG, 27),
	"spears": Vector2i(SMALL, 2), "sword": Vector2i(SMALL, 3), "arrows": Vector2i(SMALL, 4), "shield": Vector2i(SMALL, 5), "pennant": Vector2i(SMALL, 7),
	"reeds": Vector2i(SMALL, 8), "planks": Vector2i(SMALL, 9), "helmet": Vector2i(SMALL, 11),
}
## 장면끼리의 거리 · 자리를 찾는 횟수 · 처음 화면에 보이는 고리(수호석에서의 거리)와 거기 먼저 놓는 수
const APART := 11.0
const TRIES := 2400
const RING := Vector2(8.8, 14.0)
const RING_SPOTS := 4
## 길에서 이만큼 안에 놓는다 (마물을 따라 걷는 곳)
const ROADSIDE := 10.5
## 이미 선 것들의 폭: 나무 · 바위와 덤불 · 설원의 시설
const WIDE := Vector3(2.7, 1.7, 2.8)

static var _book: Dictionary = {}

## 불이 붙은 자리 (WarField.build)
var fires: Array[Dictionary] = []
var _field: MapView
var _layout: MapLayout
var _spacing: SPACING
var _rng := RandomNumberGenerator.new()
var _held := PackedVector2Array()


static func book() -> Dictionary:
	if _book.is_empty():
		var data: Variant = JsonIO.read(BOOK)["data"]
		_book = data if data is Dictionary else { "stages": {} }
	return _book


## 이 전장의 이야기 (없으면 빈 것)
static func story(map_id: String) -> Dictionary:
	return (book()["stages"] as Dictionary).get(map_id, {})


## 이 전장의 바람 (WarWind.build): 판마다 적힌 세기, 없으면 숲 · 설원의 기본
static func breeze(layout: MapLayout) -> Dictionary:
	var wind: Dictionary = (book().get("wind", {}) as Dictionary).duplicate()
	wind["gust_power"] = float(story(layout.map_id).get("wind", wind.get("pass" if layout.snowbound() else "forest", 0.5)))
	return wind


## 장면의 물건 세트 두 개 (PropBatches.read)
static func props() -> Array:
	return MapView.SET.props(PROPS_FROM).slice(0, 2)


func plant(field: MapView, layout: MapLayout) -> void:
	_field = field
	_layout = layout
	_rng.seed = layout.map_id.hash() + 25
	_spacing = SPACING.new(layout, PROPS_FROM)
	_know_the_ground()
	var tell: Array = story(layout.map_id).get("tell", [])
	var scenes: Dictionary = book()["scenes"]
	var want := int(story(layout.map_id).get("count", 0))
	var bounds := layout.move_bounds().grow(-2.0)
	var turn := 0
	for i: int in TRIES:
		if _held.size() >= want or tell.is_empty():
			break
		var at := bounds.position + Vector2(_rng.randf(), _rng.randf()) * bounds.size
		if _held.size() < RING_SPOTS and i < TRIES / 2:
			at = Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(RING.x, RING.y)
		if at.length() < RING.x or layout.ground_height_at(at) < MapView.WATER_Y + 0.3:
			continue
		if Array(_held).any(func(other: Vector2) -> bool: return other.distance_to(at) < APART) or layout._road_distance(at) > ROADSIDE:
			continue
		var scene: Array = scenes[tell[turn % tell.size()]]
		var way := 1.0 if _rng.randf() < 0.5 else -1.0
		if _open(at, way, scene):
			_held.append(at)
			_set_down(at, way, scene)
			turn += 1


## 숲 · 바위 · 명소 · 설원의 시설이 차지한 자리를 먼저 적는다
func _know_the_ground() -> void:
	for key: Vector2i in _field._instances:
		if key.x == MapView.FOREST_SET:
			var tree := key.y in MapView.TREES
			for spot: Transform3D in _field._instances[key]:
				_spacing._note(Vector2(spot.origin.x, spot.origin.z), spot.basis.y.length() * (WIDE.x if tree else WIDE.y), SPACING.TREE if tree else 0)
	for mark: Vector2 in MapLayout.points(_layout.terrain.get("landmarks", [])):
		_spacing._note(mark, 6.6, 0)
		_spacing._note(mark + Vector2(0.0, 2.8), 5.0, 0)
	for site: Array in (_layout.terrain.get("winter", {}) as Dictionary).get("sites", []):
		_spacing._note(Vector2(float(site[1]), float(site[2])), WIDE.z, 0)


## 하나라도 설 수 없으면 놓지 않는다 (장작 없는 불, 천막 없는 야영지가 되지 않게)
func _open(at: Vector2, way: float, scene: Array) -> bool:
	_spacing.scene += 1
	return scene.all(func(item: Array) -> bool:
		var spot := at + Vector2(way * float(item[1]), float(item[2]))
		if str(item[0]) == "fire":
			return true
		var piece := PIECES[str(item[0])]
		if _field._is_blocked(spot) or not _field.inside_view(spot):
			return false
		var reach := Vector2(_spacing.span(piece.y) * float(item[3]) * 0.36, 0.0)
		return piece.x == SMALL or (_spacing.fits(spot, piece.y, float(item[3])) and not _field._is_blocked(spot + reach) and not _field._is_blocked(spot - reach)))


func _set_down(at: Vector2, way: float, scene: Array) -> void:
	for item: Array in scene:
		var spot := at + Vector2(way * float(item[1]), float(item[2]))
		var size := float(item[3])
		if str(item[0]) == "fire":
			var lift := 0.62 * size if size > 0.8 else 0.12
			fires.append({ "at": spot, "size": size, "smoke": int(item[4]) == 1, "lift": lift, "sink": lift, "broad": 1.0 })
			continue
		var piece := PIECES[str(item[0])]
		var rise := _layout.ground_height_at(spot)
		if piece.x == BIG:
			_spacing.claim(spot, piece.y, size)
			_field._shadows.add(_layout, spot, rise, size * _shade(piece.y), 0.0)
		if str(item[0]) == "lamp":
			fires.append({ "at": spot + Vector2(-way * 0.9 * size, 0.1), "size": 0.62 * size, "smoke": false, "flame": false, "lift": 1.7 * size, "level": rise + 0.06 })
		if not _field._instances.has(piece):
			_field._instances[piece] = []
		(_field._instances[piece] as Array).append(Transform3D(Basis.from_scale(Vector3(size * way, size, size)), Vector3(spot.x, rise - 0.05 * size, spot.y)))


func _shade(frame: int) -> float:
	var widths: Array = MapView.SET.scenery(PROPS_FROM).get("shadows", [2.4])
	return float(widths[mini(frame, widths.size() - 1)])
