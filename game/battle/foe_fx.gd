## 마물의 타격 효과. 마물마다 어떤 조각(칼날 · 불혀 · 흙먼지 · 파편 · 방울 · 번개 · 무기가 지나온 길)을 겹칠지는 data/config/foe_fx.json 이 정하고,
## 조각은 StrikeParts 가 그린다. 용사 기술(HeroFx)과 같은 판을 쓰되 묶음을 따로 두어, 마물이 몰려도 용사의 기술 효과를 밀어내지 않는다.
## 타격 시각과 피해는 Monster 가 정한다. 길이는 월드 단위다.
extends "res://game/battle/strike_parts.gd"

const SCARS := preload("res://game/battle/foe_scars.gd")
const SPEC_PATH := "res://data/config/foe_fx.json"
const QUADS := 260
const RUNS := 14
enum { RISE = 101 }

## 정예 · 보스가 내리쳐 갈라진 땅
var scars := SCARS.new()
var _strikes: Dictionary = {}
var _over_hero := 0.0
var _crowd_gap := 0.0
var _crowd_near := 0.0
var _light_at := -1.0


func _init() -> void:
	_cap = QUADS
	_run_cap = RUNS
	var read := JsonIO.read(SPEC_PATH)
	if not (read["data"] is Dictionary):
		GameLog.error("FoeFx", "마물 타격 효과 읽기 실패: %s" % read.get("error", ""))
		return
	var spec: Dictionary = read["data"]
	var crowd: Dictionary = spec.get("crowd", {})
	_crowd_gap = float(crowd.get("gap_sec", 0.0))
	_over_hero = float(spec.get("over_hero", 0.0))
	_crowd_near = float(crowd.get("near", 0.0))
	_strikes = spec.get("strikes", {})
	for key: String in _strikes:
		var def: Dictionary = _strikes[key]
		for part: Dictionary in def.get("parts", []):
			part["tone"] = Color.html(str(part.get("tone", def["hue"])))
		var rise: Dictionary = def.get("rise", {})
		if not rise.is_empty():
			rise["tone"] = Color.html(str(rise.get("tone", def["hue"])))
		def["hue"] = Color.html(str(def["hue"]))


func setup(root: Node3D) -> void:
	super(root)
	_mat.set_shader_parameter("show_over_hero", _over_hero)
	scars.setup(root)


func clear() -> void:
	super()
	scars.clear()


func spec_of(key: String) -> Dictionary:
	return _strikes.get(key, {})


func tick(delta: float, cam: Camera3D, hero: Player) -> void:
	super(delta, cam, hero)
	scars.tick(delta)


## 등을 보이고 위쪽을 때리면 (화면 안쪽으로) over 만큼 더 앞에 그린다 — 그러지 않으면 효과가 제 등 위에 찍힌다.
## 타격 순간. 그렸으면 닿은 자리를, 무리가 겹쳐 건너뛰었으면 Vector3.INF 를 돌려준다. 정예 · 보스는 건너뛰지 않는다
func strike(key: String, from: Vector3, target: Vector3) -> Vector3:
	var def := spec_of(key)
	if def.is_empty():
		return Vector3.INF
	var way := target - from
	way.y = 0.0
	var ahead := minf(float(def.get("reach", 0.8)), way.length())
	way = way.normalized()
	var away := maxf(0.0, way.dot(Vector3(_fwd.x, 0.0, _fwd.z).normalized()) * -1.0)
	var at := from + way * (ahead + float(def.get("over", 0.8)) * away)
	if not bool(def.get("grand", false)):
		if _now - _light_at < _crowd_gap or _runs.size() >= _run_cap:
			return Vector3.INF
		for run: Dictionary in _runs:
			if float(run["age"]) < 0.14 and (run["at"] as Vector3).distance_squared_to(at) < _crowd_near * _crowd_near:
				return Vector3.INF
		_light_at = _now
	_start(STRIKE, at, float(def.get("life", 0.4)), def["hue"], 0.0, { "def": def, "way": way })
	var scar: Dictionary = def.get("scar", {})
	if not scar.is_empty():
		scars.add(at, def["hue"], float(scar.get("size", 1.0)), float(scar.get("sec", 1.0)))
	return at + _up * float(def.get("lift", 0.6))


## 리허설 (BattleFx.rehearse): 땅까지 갈라지는 타격을 한 번 그려 셰이더를 미리 준비한다
func rehearse(at: Vector3) -> void:
	for key: String in _strikes:
		if (_strikes[key] as Dictionary).has("scar"):
			strike(key, at - Vector3.RIGHT, at)
			return


## 정예 · 보스가 팔을 치켜드는 동안: 둘레의 빛이 치켜든 손으로 모여든다. unit 을 따라간다
func gather(key: String, unit: Node3D, way: Vector3, sec: float) -> void:
	var rise: Dictionary = spec_of(key).get("rise", {})
	if rise.is_empty() or sec <= 0.0:
		return
	_start(RISE, unit.global_position, sec, rise["tone"], 0.0, { "def": rise, "way": way.normalized(), "follow": unit })


func _draw(run: Dictionary, t: float) -> void:
	match int(run["recipe"]):
		RISE:
			_draw_rise(run, t)
		_:
			super(run, t)


func _draw_rise(run: Dictionary, t: float) -> void:
	_ink = false
	if not is_instance_valid(run["follow"]) or not (run["follow"] as Node3D).is_visible_in_tree():
		return
	var def: Dictionary = run["def"]
	var way: Vector3 = run["way"]
	var tone: Color = def["tone"]
	var seed0 := float(run["seed"])
	var across := way.dot(_right)
	var side := -signf(across) if absf(across) > 0.65 else (-1.0 if way.dot(_up) < 0.0 else 1.0)
	if bool(def.get("chest", false)) and absf(across) <= 0.65:
		side = 0.0
	var hand := (run["follow"] as Node3D).global_position + _right * side * float(def.get("back", 0.6)) + _up * float(def.get("tall", 2.0))
	var size := float(def.get("size", 1.0))
	var charge := smoothstep(0.0, 0.85, t) * (1.0 - smoothstep(0.93, 1.0, t))
	for i: int in int(def.get("n", 8)):
		var seed := fposmod(i * 0.618034 + seed0, 1.0)
		var k := clampf((t - 0.45 * seed) / 0.5, 0.0, 1.0)
		if k <= 0.0 or k >= 1.0:
			continue
		var a := i * 2.39996 + seed0 * TAU
		var out := _right * cos(a) + _up * sin(a)
		var far := size * (1.5 + 1.1 * seed) * (1.0 - k * k)
		_spark(hand + out * far, -out * (5.0 + 5.0 * k) * size, smoothstep(0.0, 0.2, k), seed, tone, 0.0)
	for i: int in 3:
		_tongue(hand - _up * 0.45 * size, Vector2(1.0, 1.7) * size * (0.35 + 0.75 * charge), (i - 1) * 0.8, 0.25 + 0.2 * t, fposmod(seed0 + i * 0.37, 1.0), 0.75 * charge, tone, 0.0)
