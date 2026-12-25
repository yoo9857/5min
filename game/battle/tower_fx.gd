## 타워 공격의 장면. 모습(look)마다 포구(fired) · 맞은 자리(struck) · 폭발(splash) · 숨결(breath) · 닿은 유닛(touched)에 겹칠 조각을
## data/config/tower_fx.json 이 정한다. 기본 타워는 제 이름이 모습이고, 조립 타워는 몸체의 속성이 모습, 무기가 날아가는 꼴이다.
## 조각은 용사 기술과 같은 것(StrikeScene)을 쓰되 묶음을 따로 두어, 타워가 많아도 용사의 기술을 밀어내지 않는다.
## 쏘는 시각과 피해는 Tower 가 정한다. 길이는 월드 단위다.
extends "res://game/battle/strike_scene.gd"

const SPEC_PATH := "res://data/config/tower_fx.json"
const QUADS := 460
const RUNS := 40
## 느린 기기에서 한꺼번에 도는 효과의 상한
const RUNS_LIGHT := 18
enum { RAY = 112, FLIGHT = 113, STREAM = 114 }
## 광선이 마지막으로 때린 뒤 그대로 있는 초 · 꺼지는 초 · 켜지는 초
const RAY_HOLD := 0.2
const RAY_FADE := 0.12
const RAY_OPEN := 0.07
## 켜져 있는 광선이 쓸 수 있는 몫. 밀려나지 않는 것이라 다 차지하면 다른 공격이 하나도 안 보인다
const RAY_SHARE := 0.6
## 이만큼 붐비면 잔조각은 빼고 큰 조각만 겹친다 (어차피 묻혀 보이지 않는다)
const BUSY := 0.45
const TRIMMINGS: Array[String] = ["haze", "chips", "sparks", "rise"]
## 마물의 키에 맞춰 키우는 조각의 길이들
const BY_SIZE: Array[String] = ["wide", "tall", "size", "unit", "reach", "span", "weight"]
## 쏜 자리와 맞은 자리가 화면 밖으로 이만큼 벗어나면 그리지 않는다
const EDGE := 60.0

var _looks: Dictionary = {}
var _weapons: Dictionary = {}
var _rays: Dictionary[int, Dictionary] = {}
var _fields: Dictionary[int, Dictionary] = {}
## 발이 언 마물: 얼음이 발에 붙어 따라다닌다
var _frozen: Dictionary[int, Dictionary] = {}
var _cam: Camera3D


func _init() -> void:
	_cap = QUADS
	_run_cap = RUNS_LIGHT if RenderScale.light else RUNS
	var read := JsonIO.read(SPEC_PATH)
	if not (read["data"] is Dictionary):
		GameLog.error("TowerFx", "타워 효과 읽기 실패: %s" % read.get("error", ""))
		return
	var spec: Dictionary = read["data"]
	_looks = spec.get("looks", {})
	_weapons = spec.get("weapons", {})
	for id: String in _looks:
		var def: Dictionary = _looks[id]
		def["hue"] = Color.html(str(def["hue"]))
		for moment: String in ["fired", "struck", "splash", "breath", "touched"]:
			read_tones(def.get(moment, []))
		for spot: String in ["field", "feet", "flight"]:
			_read_tone(def.get(spot, {}), "smoke_tone" if spot == "flight" else "tone")


static func _read_tone(def: Dictionary, key: String) -> void:
	if def.has(key):
		def[key] = Color.html(str(def[key]))


func look_of(id: String) -> Dictionary:
	return _looks.get(id, {})


func form_of(weapon: String) -> Dictionary:
	return _weapons.get(weapon, {})


func clear() -> void:
	super()
	_rays.clear()
	_fields.clear()
	_frozen.clear()


func tick(delta: float, cam: Camera3D, hero: Player) -> void:
	_cam = cam
	for id: int in _frozen.keys():
		var one := _frozen[id]
		var piece: Dictionary = one["piece"]
		if not is_instance_valid(one["node"]) or not (one["node"] as Monster).is_alive() or float(piece["age"]) >= float(piece["hold"]) + float(piece["fade"]):
			_frozen.erase(id)
		else:
			piece["at"] = (one["node"] as Node3D).global_position + (one["off"] as Vector3)
	super(delta, cam, hero)
	for key: int in _rays.keys():
		if float(_rays[key]["age"]) >= float(_rays[key]["life"]):
			_rays.erase(key)


## 리허설 (BattleFx.rehearse): 광선 · 서리밭 · 물웅덩이를 한 번씩 그려 셰이더를 미리 준비한다
func rehearse(at: Vector3) -> void:
	shine(-1, "laser", "", at + Vector3.UP * 2.0, at, null, 0.5, 0.5)
	struck("tide", "", at + Vector3.UP * 2.0, at, 0.5, 1.0, true)
	breathe(-1, "ice", at + Vector3.UP * 2.0, at, 2.0)
	_rays.clear()
	_fields.clear()
	beds.hush()


## 포구에서 떠났다: 포구의 불꽃과 날아가는 꼬리. sec = 닿기까지, target = 따라갈 마물 (없으면 goal 로)
func fired(look: String, weapon: String, tip: Vector3, goal: Vector3, target: Node3D, lift: float, sec: float) -> void:
	var def := look_of(look)
	if weapon != "":
		Sfx.play("tower_" + look, tip)
	if def.is_empty() or not (_seen(tip) or _seen(goal)):
		return
	var way := goal + _up * lift - tip
	stage(def.get("fired", []), { "lift": 0.0, "fire": def.get("fire", 0.0) }, tip, 1.0, def["hue"], tip, sec, way.normalized(), null)
	var form: Dictionary = form_of(weapon) if weapon != "" else def.get("flight", {})
	if str(def.get("way", "")) == "zap" or form.is_empty():
		return
	var trail := float(form.get("trail", 0.16))
	_start(FLIGHT, goal, maxf(0.03, sec) + trail, def["hue"], float(def.get("fire", 0.0)),
			{ "from": tip, "follow": target, "lift": lift, "sec": maxf(0.03, sec), "trail": trail, "form": form })


## 맞았다. splash > 0 이면 그 반경의 폭발까지
func struck(look: String, weapon: String, tip: Vector3, at: Vector3, lift: float, splash: float, crit: bool) -> void:
	var def := look_of(look)
	if def.is_empty() or not _seen(at):
		return
	var way := at + _up * lift - tip
	var size := clampf(lift / 0.75, 0.8, 1.45) * (1.25 if crit else 1.0)
	stage(_sized(_trim(def.get("struck", [])), size), { "lift": lift, "fire": def.get("fire", 0.0) }, at, 1.0, def["hue"], tip, 0.0, way.normalized(), null)
	if splash <= 0.0 or def.get("splash", []).is_empty() or _crowded(at):
		return
	if weapon != "":
		Sfx.play("burst_" + look, at)
	stage(_trim(def["splash"]), { "lift": 0.35, "fire": def.get("fire", 0.0), "grand": true }, at, splash, def["hue"], tip, 0.0, way.normalized(), null)
	_runs[-1]["grand"] = true


## 한 표적을 계속 비추는 광선. 때릴 때마다 다시 불리고, 끊기면 저절로 꺼진다. key = 광선 하나의 이름, heat = 달아오른 정도 0~1
func shine(key: int, look: String, weapon: String, tip: Vector3, at: Vector3, target: Node3D, lift: float, heat: float) -> void:
	var def := look_of(look)
	var ray: Dictionary = _rays.get(key, {})
	if weapon != "":
		_hum(look, weapon, tip, ray.is_empty())
	if def.is_empty() or not (_seen(tip) or _seen(at)):
		return
	if ray.is_empty():
		if _rays.size() >= roundi(_run_cap * RAY_SHARE):
			return
		_start(RAY, at, RAY_HOLD + RAY_FADE, def["hue"], float(def.get("fire", 0.0)), { "since": _now, "heat": heat })
		ray = _runs[-1]
		_rays[key] = ray
	ray["age"] = 0.0
	ray["at"] = at
	ray["tip"] = tip
	ray["goal"] = target
	ray["lift"] = lift
	ray["warm"] = heat
	ray["wide"] = float(form_of(weapon).get("weight", 1.0))
	ray["bolt"] = str(def.get("way", "")) == "zap"


## 둘레로 번지는 숨결 (얼음 · 회복). 땅은 숨결이 이어지는 동안 바뀐 채로 있다
func breathe(key: int, look: String, tip: Vector3, at: Vector3, radius: float) -> void:
	var def := look_of(look)
	if def.is_empty() or not _seen(at):
		return
	var field: Dictionary = def.get("field", {})
	if not field.is_empty():
		var size := float(field.get("size", 1.0)) * (radius if bool(field.get("whole", false)) else 1.0)
		var old: Dictionary = _fields.get(key, {})
		if old.is_empty() or not is_equal_approx(float(old["size"]), size) or not beds.hold(old, float(field["stay"])):
			_fields[key] = beds.lay(at, str(field["set"]), size, float(field["stay"]), field.get("tone", def["hue"]), 0.0,
					float(field.get("power", 1.0)), true)
	stage(def.get("breath", []), { "lift": 0.0, "fire": def.get("fire", 0.0) }, at, radius, def["hue"], tip, 0.0, Vector3.UP, null)
	stage(def.get("fired", []), { "lift": 0.0, "fire": def.get("fire", 0.0) }, tip, 1.0, def["hue"], tip, 0.0, Vector3.UP, null)


## 숨결이 닿은 유닛: 마물은 발이 얼고(이미 얼었으면 더 오래), 용사 · 마법진에는 물빛이 흘러가 스민다
func touch(look: String, tip: Vector3, target: Node3D) -> void:
	var def := look_of(look)
	if def.is_empty() or not _seen(target.global_position):
		return
	var ice: Dictionary = def.get("feet", {})
	if not ice.is_empty() and target is Monster:
		_freeze(target as Monster, ice, def["hue"])
	var stream: Dictionary = def.get("stream", {})
	if not stream.is_empty():
		var sec := float(stream.get("sec", 0.8))
		_start(STREAM, target.global_position, sec, def["hue"], 0.0, { "from": tip, "follow": target, "def": stream })
		var late: Array[Dictionary] = []
		for part: Dictionary in def.get("touched", []):
			var piece := part.duplicate()
			piece["lag"] = float(piece.get("lag", 0.0)) + sec * 0.45
			late.append(piece)
		stage(late, { "lift": 0.6 }, target.global_position, 1.0, def["hue"], tip, 0.0, Vector3.UP, target)


func _freeze(foe: Monster, ice: Dictionary, hue: Color) -> void:
	var old: Dictionary = _frozen.get(foe.get_instance_id(), {})
	if not old.is_empty() and float(old["piece"]["age"]) < float(old["piece"]["hold"]):
		old["piece"]["hold"] = float(old["piece"]["age"]) + float(ice.get("hold", 0.7))
		return
	var side := -1.0 if _rng.randf() < 0.5 else 1.0
	var off := Vector3(side * 0.12 * foe.visual_height, 0.0, 0.22)
	var piece := matter.add(foe.global_position + off, ice, ice.get("tone", hue), clampf(foe.visual_height * float(ice.get("tall", 0.4)), 0.45, 1.5), side, 0.0)
	_frozen[foe.get_instance_id()] = { "piece": piece, "node": foe, "off": off }


## 광선을 켜는 순간에는 몸체의 속성이 울리고, 비추는 동안에는 낮게 이어진다. 번개는 이어지는 광선이 아니라 거듭 튀므로 튈 때마다 제 소리
func _hum(look: String, weapon: String, tip: Vector3, opening: bool) -> void:
	if opening or str(look_of(look).get("way", "")) == "zap":
		Sfx.play("tower_" + look, tip)
	else:
		var hum := str(form_of(weapon).get("hum", "laser_beam"))
		Sfx.play(hum, tip)


func _trim(parts: Array) -> Array:
	if _runs.size() < roundi(_run_cap * BUSY):
		return parts
	return parts.filter(func(part: Dictionary) -> bool: return not TRIMMINGS.has(str(part["kind"])))


func _sized(parts: Array, size: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for part: Dictionary in parts:
		var piece := part.duplicate()
		for key: String in BY_SIZE:
			if piece.has(key):
				piece[key] = float(piece[key]) * size
		out.append(piece)
	return out


## 연쇄로 같은 자리에서 폭발이 겹치면 하나만 그린다
func _crowded(at: Vector3) -> bool:
	for run: Dictionary in _runs:
		if run.has("grand") and float(run["age"]) < 0.09 and (run["at"] as Vector3).distance_squared_to(at) < 1.4:
			return true
	return false


func _seen(at: Vector3) -> bool:
	if _cam == null or not is_instance_valid(_cam) or not _cam.is_inside_tree():
		return true
	return not _cam.is_position_behind(at) and _cam.get_viewport().get_visible_rect().grow(EDGE).has_point(_cam.unproject_position(at))


## 광선은 계속 켜져 있으니 자리가 모자라도 밀어내지 않는다
func _start(recipe: int, at: Vector3, life: float, hue: Color, fire: float, more: Dictionary) -> void:
	if _runs.size() >= _run_cap:
		for i: int in _runs.size():
			if int(_runs[i]["recipe"]) != RAY:
				_runs.remove_at(i)
				break
	super(recipe, at, life, hue, fire, more)


func _draw(run: Dictionary, t: float) -> void:
	match int(run["recipe"]):
		RAY:
			_draw_ray(run)
		FLIGHT:
			_draw_flight(run)
		STREAM:
			_draw_stream(run, t)
		_:
			super(run, t)


func _goal(run: Dictionary, key: String) -> Vector3:
	var unit: Variant = run.get(key)
	if is_instance_valid(unit) and (not unit is Monster or (unit as Monster).is_alive()):
		run["at"] = (unit as Node3D).global_position
	return (run["at"] as Vector3) + _up * float(run.get("lift", 0.6))


func _draw_ray(run: Dictionary) -> void:
	_ink = false
	var tip: Vector3 = run["tip"]
	var mark := _goal(run, "goal")
	var hue: Color = run["hue"]
	var fire := float(run["fire"])
	var seed0 := float(run["seed"])
	run["heat"] = lerpf(float(run["heat"]), float(run["warm"]), 0.12)
	var heat := float(run["heat"])
	var on := smoothstep(0.0, RAY_OPEN, _now - float(run["since"])) * (1.0 - smoothstep(RAY_HOLD, RAY_HOLD + RAY_FADE, float(run["age"])))
	var span := tip - mark
	var flat := Vector2(span.dot(_right), span.dot(_up))
	var tall := flat.length()
	if tall < 0.05 or on <= 0.0:
		return
	flat /= tall
	var top := _right * flat.x + _up * flat.y
	var side := _right * flat.y - _up * flat.x
	var wide := float(run["wide"]) * (0.95 + 0.75 * heat)
	if bool(run["bolt"]):
		for i: int in 2:
			_quad(LIGHTNING, (tip + mark) * 0.5 + top * tall * 0.05, side * (1.0 if i == 0 else -1.0), top, Vector2(maxf(1.5, tall * 0.4), tall * 1.1), 0.12, fposmod(seed0 + i * 0.41, 1.0),
					on * (1.0 if i == 0 else 0.55 + 0.4 * heat), hue, (0.26 if i == 0 else 0.1) + 0.22 * heat)
	else:
		_quad(RAY_LIGHT, (tip + mark) * 0.5, side, top, Vector2(wide, tall), heat, seed0, on, hue, fire)
	var beat := 0.9 + 0.1 * sin(_now * 37.0)
	_quad(MOTE, tip, _right, _up, Vector2.ONE * wide * 1.15 * beat, 0.0, seed0, on * 0.8, hue, fire)
	_quad(MOTE, mark, _right, _up, Vector2.ONE * wide * (1.35 + 0.5 * heat) * beat, 0.0, seed0, on, hue, fire)
	for i: int in 4:
		var seed := fposmod(i * 0.618034 + seed0, 1.0)
		var k := fposmod(_now * (2.6 + seed) + seed, 1.0)
		var lean := (i - 1.5) * 0.85 + 0.3 * sin(_now * 9.0 + i)
		_tongue(mark - _up * 0.1, Vector2(0.75, 1.15) * (0.75 + 0.6 * heat) * float(run["wide"]) * (0.5 + 0.6 * sin(PI * k)), lean, 0.2 + 0.5 * k, seed, on * 0.85 * sin(PI * k), hue, fire)
	for i: int in 7:
		var seed := fposmod(i * 0.754877 + seed0, 1.0)
		var k := fposmod(_now * (2.1 + 1.4 * seed) + seed, 1.0)
		var a := (floorf(_now * (2.1 + 1.4 * seed) + seed) + i) * 2.39996
		var fly := (_right * cos(a) + _up * (0.7 * sin(a) + 0.7)) * (1.5 + 1.4 * heat)
		_spark(mark + fly * k - _up * 1.5 * k * k, fly * 2.6 - _up * 6.0 * k, on * (1.0 - smoothstep(0.5, 1.0, k)), seed, hue, fire)


## 날아가는 것: lance 곧은 빛줄기 · ball 끓는 덩어리 · arrow 바람 자국 · shell 포탄 뒤의 연기. 닿은 뒤에는 꼬리만 남아 흩어진다
func _draw_flight(run: Dictionary) -> void:
	_ink = false
	var form: Dictionary = run["form"]
	var from: Vector3 = run["from"]
	var mark := _goal(run, "follow")
	var hue: Color = run["hue"]
	var fire := float(run["fire"])
	var seed := float(run["seed"])
	var weight := float(form.get("weight", 0.3))
	var arc := float(form.get("arc", 0.0)) * from.distance_to(mark)
	var k := float(run["age"]) / float(run["sec"])
	var left := 1.0 - clampf((float(run["age"]) - float(run["sec"])) / float(run["trail"]), 0.0, 1.0)
	match str(form.get("form", "lance")):
		"lance":
			var head := minf(1.0, k)
			var tail := maxf(0.0, k - float(form.get("long", 0.6))) if k < 1.0 else lerpf(1.0 - float(form.get("long", 0.6)), 1.0, 1.0 - left)
			_streak(from.lerp(mark, tail), from.lerp(mark, head), weight * 2.6, 0.2 + 0.5 * (1.0 - left), seed, left, hue, fire)
			_streak(from.lerp(mark, lerpf(tail, head, 0.35)), from.lerp(mark, head), weight * 1.5, 0.05, fposmod(seed + 0.4, 1.0), left, hue, fire)
			if k < 1.0:
				_quad(MOTE, from.lerp(mark, head), _right, _up, Vector2.ONE * weight * 3.4, 0.0, seed, 1.0, hue, fire)
		"ball":
			if k < 1.0:
				_comet(from, mark, k, weight, arc, hue, fire, seed)
		"arrow":
			var head := minf(0.97, k)
			_streak(_flight(from, mark, maxf(0.0, k - 0.5), arc), _flight(from, mark, head, arc), weight, 0.45 + 0.3 * (1.0 - left), seed, 0.75 * left, hue, 0.0)
	var puffs := int(form.get("puffs", 0))
	for i: int in puffs:
		var along := (i + 0.6) / puffs
		var age := (float(run["age"]) - float(run["sec"]) * along) / float(run["trail"])
		if age <= 0.0 or age >= 1.0:
			continue
		var other := fposmod(i * 0.618034 + seed, 1.0)
		var at := _flight(from, mark, along, arc) + _up * (0.35 * age * other) + _right * 0.12 * (other - 0.5)
		var girth := weight * (0.8 + 0.6 * other) * (0.6 + 0.9 * sqrt(age))
		_quad(DUST, at, _right, _up, Vector2(girth * 1.25, girth), age, other, float(form.get("thick", 0.6)) * (1.0 - age), form.get("smoke_tone", hue), 0.0)


## 샘에서 유닛으로 흘러가는 물빛: 알갱이들이 저마다 다른 높이의 포물선으로 이어 간다
func _draw_stream(run: Dictionary, t: float) -> void:
	_ink = false
	var def: Dictionary = run["def"]
	var from: Vector3 = run["from"]
	var mark := _goal(run, "follow")
	var hue: Color = run["hue"]
	var seed0 := float(run["seed"])
	var count := int(def.get("n", 14))
	for i: int in count:
		var seed := fposmod(i * 0.618034 + seed0, 1.0)
		var k := (t - 0.5 * float(i) / count) / 0.5
		if k <= 0.0 or k >= 1.0:
			continue
		var arc := float(def.get("arc", 1.2)) * (0.7 + 0.6 * seed)
		var at := _flight(from, mark, k, arc) + (_right * sin(5.0 * k + i) + _up * cos(4.0 * k + i)) * 0.12
		var next := _flight(from, mark, minf(1.0, k + 0.06), arc)
		var light := smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(0.86, 1.0, k))
		_spark(at, (next - at) * 26.0, light, seed, hue, 0.0)
		_quad(MOTE, at, _right, _up, Vector2.ONE * (0.22 + 0.24 * seed) * float(def.get("size", 1.0)), k, seed, light * 0.9, hue, 0.0)
