## 도면 위의 시험 전투 (타워 책, tower_draft). 조립을 마치면 잉크로 그려진 몬스터가 종이 위를 걸어와 탑으로 몰려들고, 탑이 전투와 같은 규칙으로 쏜다.
## 정한 시간 동안 무리가 양쪽에서 끊이지 않고 온다. 한 바퀴를 돌 때마다 단단해지므로, 센 탑일수록 더 많이 쓰러뜨린다 (수는 tower_tally 가 센다).
## 피해가 곧 물감이다: 맞은 만큼 발끝부터 채색되고, 다 칠해지면 물감으로 터져 종이에 얼룩이 남는다. 걷기 · 공격 그림은 전투의 것 (SpriteVisual).
## 간격 · 연쇄 · 폭발 반경 · 둔화 · 광선 누적은 game/entities/tower.gd 와 같은 값, 몰려드는 무리와 한 칸의 크기는 data/config/tower_fx.json 의 trial.
extends Control

## 한 마리를 쓰러뜨렸다
signal felled
## 시간이 다 되었다 (쓰러뜨린 수)
signal finished(count: int)

const INK := preload("res://game/ui/draft_ink.gdshader")
const BLOT := preload("res://game/ui/draft_blot.gdshader")
const FIBRE := preload("res://art/collection/album/fibre.png")
const STROKE := preload("res://art/collection/album/stroke.png")
const Hoist := preload("res://game/ui/tower_hoist.gd")
const LateArt := preload("res://game/ui/late_art.gd")
const FX_PATH := "res://data/config/tower_fx.json"
const SHEET := "res://art/sprites/%s/moves.png"
## 무기가 겨누는 두 방향 (TowerArt.DIR_FRAMES): 왼쪽 앞 · 오른쪽 앞
const LEFT := 3
const RIGHT := 1
const FLIGHT_SEC := 0.17
const TALLY_SEC := 0.3
const SKETCH_SEC := 0.32
const BURST_SEC := 0.24
## 탑 앞에서 앞사람 뒤에 서는 간격 (제 키의 몫) · 기초 돌 위로 올라서는 깊이 (기초 반지름의 몫)
const QUEUE := 0.46
const CLOSE := 0.70
const NOTE_SEC := 0.8
## 숫자끼리 비켜서는 폭 (px). 몰려 있으면 탑의 바깥쪽으로 늘어놓는다
const NOTE_ROOM := 40.0
const BLOTS := 9
## 길가의 풀 포기 (한쪽)
const TUFTS := 5
const WET_SEC := 1.5
const DRY_SEC := 1.9
const LINE := Color("4a2c17")
const PAPER := Color("fdf3dc")

## 지금 조립의 물감 (몸체의 속성 색)
var tone := Color("ff7a3c")
## 도면(0)이 무대(1)로 바뀐 정도: 몬스터가 걷는 땅의 잉크 (tower_draft 가 정한다)
var stage := 0.0
var fallen := 0
var _lap := 0
var _hoist: Hoist
var _spec := {}
var _forms := {}
var _looks := {}
var _sheets := {}
var _moves := {}
## 걷는 길 (이 칸의 좌표): x = 왼쪽 끝, y = 오른쪽 끝, 탑의 가운데 · 발이 닿는 높이 · 탑 앞에서 멈추는 거리 · 한 칸의 px
var _path := Vector2.ZERO
var _axis := 0.0
var _foot := 0.0
var _stop := 90.0
var _cell := 46.0
var _foes: Array[Dictionary] = []
var _blots: Array[Dictionary] = []
var _ground := Control.new()
var _crowd := Control.new()
var _air := Control.new()
var _stats := {}
var _look := ""
var _form := {}
var _zap := false
var _running := false
var _clock := 0.0
var _next := 0.0
var _time := 0.0
var _beam_on: Dictionary = {}
var _beam_hits := 0
var _beam_heat := 0.0
var _rays: Array[Dictionary] = []
var _tally := 0.0
var _flying: Array[Dictionary] = []
var _drops: Array[Dictionary] = []
var _notes: Array[Dictionary] = []
var _bolts: Array[Dictionary] = []
var _flash := 0.0
var _rng := RandomNumberGenerator.new()


func setup(hoist: Hoist) -> void:
	_hoist = hoist
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var read: Variant = JsonIO.read(FX_PATH)["data"]
	if read is Dictionary:
		_forms = (read as Dictionary).get("weapons", {})
		_looks = (read as Dictionary).get("looks", {})
		_spec = (read as Dictionary).get("trial", {})
	for layer: Control in [_ground, _crowd, _air]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ground.draw.connect(_draw_ground)
	_air.draw.connect(_draw_air)
	for i: int in BLOTS:
		var stain := ColorRect.new()
		var paint := ShaderMaterial.new()
		paint.shader = BLOT
		paint.set_shader_parameter("fibre", FIBRE)
		stain.material = paint
		stain.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stain.hide()
		_ground.add_child(stain)
		_blots.append({ "node": stain, "paint": paint, "age": 99.0, "power": 0.0 })


## 길을 정한다: 종이의 왼쪽 끝 ~ 오른쪽 끝, 탑의 가운데, 발 높이, 기초의 반지름, 도면의 배율
func lay(path: Vector2, axis: float, foot: float, stop: float, square: float) -> void:
	_path = path
	_axis = axis
	_foot = foot
	_stop = stop
	_cell = square


## 도면에서 전투 한 칸의 px (도면 폭 640 일 때)
func cell() -> float:
	return float(_spec.get("cell", 46.0))


func running() -> bool:
	return _running


## 몬스터 그림을 뒤에서 읽어 둔다 (한 번에 읽으면 멈칫한다). 다 읽었으면 참
func ready_to_march() -> bool:
	for one: Dictionary in _wave():
		var id := str(one["foe"])
		if _moves.has(id):
			continue
		if not _sheets.has(id):
			var path := SHEET % id
			var sheet := LateArt.take(path)
			if sheet == null:
				if not LateArt.waiting(path):
					_moves[id] = {}
				return false
			_sheets[id] = sheet
		_moves[id] = SpriteVisual.frames_of(id)
		return false
	return true


func _wave() -> Array:
	return _spec.get("wave", [])


## 이 조립으로 싸운다. stats = 전투와 같은 계산 (TowerPage._stats 의 traits), element = 몸체의 속성, look = 타격 소리의 모습
func begin(weapon: String, stats: Dictionary, element: String, look: String) -> void:
	halt()
	_clear_foes()
	_stats = stats
	_look = look
	_form = _forms.get(TowerArt.art_id(weapon), {})
	_zap = str((_looks.get(look, {}) as Dictionary).get("way", "")) == "zap"
	tone = element_tone(element)
	fallen = 0
	_lap = 0
	_call_lap()
	_beam_on = {}
	_beam_hits = 0
	_tally = 0.0
	_next = 0.0
	_clock = 0.0
	_running = not _foes.is_empty()


## 그만둔다 (새 부품을 매달거나 책을 덮을 때). 몬스터는 지워지고 얼룩은 스스로 마른다
func halt() -> void:
	_running = false
	_flying.clear()
	_bolts.clear()
	_rays.clear()
	for foe: Dictionary in _foes:
		foe["leaving"] = true
	if _hoist != null:
		_hoist.aim = -1


## 종이가 바뀌었다 (화면을 돌렸다): 길이 달라졌으므로 걸어 나가기를 기다리지 않고 바로 지운다
func clear() -> void:
	halt()
	_clear_foes()


static func element_tone(element: String) -> Color:
	return Color.html(str((GameDB.elements.get(element, {}) as Dictionary).get("color", "#d9a05b")))


## 남은 시간의 몫 (1 → 0)
func time_left() -> float:
	return clampf(1.0 - _clock / maxf(0.1, float(_spec.get("sec", 8.0))), 0.0, 1.0) if _running else 0.0


## 무리 한 바퀴를 더 부른다. 바퀴마다 단단해지고 걸음이 빨라진다
func _call_lap() -> void:
	var groups := 1
	for one: Dictionary in _wave():
		groups = maxi(groups, int(one.get("group", 0)) + 1)
	for one: Dictionary in _wave():
		_add_foe(one, _lap * groups, pow(float(_spec.get("harder", 1.5)), _lap))
	_lap += 1
	_sort_crowd()


func _add_foe(one: Dictionary, group: int, tough: float) -> void:
	var id := str(one["foe"])
	var moves: Dictionary = _moves.get(id, {})
	if moves.is_empty():
		return
	var piece := TextureRect.new()
	piece.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ink := ShaderMaterial.new()
	ink.shader = INK
	ink.set_shader_parameter("fibre", FIBRE)
	ink.set_shader_parameter("cover", 0.97)
	piece.material = ink
	piece.hide()
	_crowd.add_child(piece)
	var tall := float(one["tall"]) * _cell
	var side := side_of(one)
	var fit_scale := tall / float(moves["content_h"])
	piece.size = Vector2(float(moves["frame_w"]), float(moves["frame_h"])) * fit_scale
	piece.pivot_offset = Vector2(piece.size.x * 0.5, piece.size.y)
	var row: Dictionary = GameDB.monsters.get(id, {})
	var hurry := 1.0 + float(_spec.get("hurry", 0.0)) * _lap
	var edge := (_path.x if side < 0.0 else _path.y) - side * tall * 0.35
	_foes.append({ "id": id, "piece": piece, "ink": ink, "frames": moves["frames"], "side": side, "tall": tall, "at": edge,
			"wait": float(one["at"]) / hurry, "group": group + int(one.get("group", 0)), "hp": float(one["hp"]) * tough, "full": float(one["hp"]) * tough, "speed": float(row.get("move_speed", 2.0)) * _cell * float(_spec.get("pace", 0.55)) * hurry,
			"lane": float(one.get("lane", 0.0)), "out": false, "seen": 0.0, "dye": 0.0, "step": _rng.randf() * 12.0, "since": 9.0, "gone": -1.0, "leaving": false })


## 어느 쪽에서 오나. 오른쪽에 걸어올 길이 없는 도면(세로 화면)에서는 모두 왼쪽에서
func side_of(one: Dictionary) -> float:
	return float(one["side"]) if _path.y - _axis > _stop * 2.0 else -1.0


func _clear_foes() -> void:
	for foe: Dictionary in _foes:
		(foe["piece"] as TextureRect).queue_free()
	_foes.clear()


func _interval() -> float:
	return maxf(0.04, float(_stats.get("interval", 1.0)))


func _is_beam() -> bool:
	return str(_form.get("form", "")) == "ray"


## 종이에 다 그려진 적만 맞는다
static func _alive(foe: Dictionary) -> bool:
	return float(foe["hp"]) > 0.0 and float(foe["seen"]) > 0.6 and not foe["leaving"]


## 탑 앞에서 멈추는 자리: 같은 쪽에서 먼저 온 몸 뒤에 선다
func _halt_of(foe: Dictionary) -> float:
	var near := absf(float(foe["at"]) - _axis)
	var ahead := _foes.filter(func(other: Dictionary) -> bool: return other["piece"] != foe["piece"] and other["side"] == foe["side"] and other["out"] and float(other["hp"]) > 0.0 and absf(float(other["at"]) - _axis) < near).size()
	return minf(_stop * CLOSE + float(foe["tall"]) * (0.40 + ahead * QUEUE), near)


## 앞 무리를 다 쓰러뜨렸거나 오래 걸리면 다음 무리가 반대쪽에서 나온다
func _called(foe: Dictionary) -> bool:
	var group := int(foe["group"])
	return _clock >= group * float(_spec.get("next", 3.2)) or not _foes.any(func(other: Dictionary) -> bool: return int(other["group"]) < group and float(other["hp"]) > 0.0)


## 사거리 안의 적을 탑에 가까운 차례로 (전투와 같다)
func _order() -> Array[Dictionary]:
	var sight := maxf(_stop + _cell, float(_stats.get("range", 5.5)) * _cell * float(_spec.get("sight", 0.8)))
	var out: Array[Dictionary] = _foes.filter(func(foe: Dictionary) -> bool: return _alive(foe) and absf(float(foe["at"]) - _axis) <= sight)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return absf(float(a["at"]) - _axis) < absf(float(b["at"]) - _axis))
	return out


func _tip() -> Vector2:
	var spot: Array = _form.get("tip", [0.15, 0.55])
	return get_global_transform().affine_inverse() * (_hoist.get_global_transform() * _hoist.muzzle(Vector2(float(spot[0]), float(spot[1]))))


func _heart(foe: Dictionary) -> Vector2:
	return Vector2(float(foe["at"]), _foot + float(foe["lane"]) - float(foe["tall"]) * 0.46)


func _process(delta: float) -> void:
	if _hoist == null or not is_visible_in_tree():
		return
	_time += delta
	if _running:
		_fight(delta)
	_fly(delta)
	for foe: Dictionary in _foes.duplicate():
		_walk(foe, delta)
	_dry(delta)
	_air.queue_redraw()
	_ground.queue_redraw()


## 쏠 때가 되면 가장 가까운 적을 겨누고 쏜다. 부른 무리가 다 나왔으면 다음 바퀴를 부르고, 시간이 다 되면 끝
func _fight(delta: float) -> void:
	_clock += delta
	_next = maxf(_next - delta, -0.001)
	_rays.clear()
	if _clock > float(_spec.get("sec", 8.0)):
		halt()
		finished.emit(fallen)
		return
	if _foes.all(func(foe: Dictionary) -> bool: return foe["out"] or float(foe["hp"]) <= 0.0):
		_call_lap()
	var order := _order()
	if order.is_empty():
		return
	_hoist.aim = LEFT if float(order[0]["at"]) < _axis else RIGHT
	if not _hoist.aimed():
		return
	if _is_beam():
		_rays.assign(order.slice(0, _targets()))
		_beam_heat = move_toward(_beam_heat, 1.0, delta * 8.0)
	var guard := 0
	while _next <= 0.0 and guard < 6:
		guard += 1
		_next += _interval()
		_shoot()


func _targets() -> int:
	return 1 + int(_stats.get("extra_targets", 0))


func _shoot() -> void:
	var order := _order().slice(0, _targets())
	if order.is_empty():
		return
	var volley := {}
	if _is_beam():
		if _beam_on != order[0]:
			_beam_on = order[0]
			_beam_hits = 0
			Sfx.play("tower_" + _look)
		else:
			_beam_hits += 1
			var hum := str(_form.get("hum", "laser_beam"))
			Sfx.play(hum)
		var grown := minf(1.0 + float(_stats.get("ramp", 0.0)) * _beam_hits, float(_stats.get("beam_max_mult", 3.0)))
		_tally -= _interval()
		var write := _tally <= 0.0
		if write:
			_tally = TALLY_SEC
		for i: int in order.size():
			_strike(order[i], float(_stats["damage"]), write, volley, grown if i == 0 else 1.0)
		return
	Sfx.play("tower_" + _look)
	_flash = 1.0
	_hoist.recoil()
	for foe: Dictionary in order:
		if _zap:
			_bolts.append({ "from": _tip(), "to": _heart(foe), "age": 0.0, "life": 0.17, "seed": _rng.randi() })
			_strike(foe, float(_stats["damage"]), true, volley)
		else:
			_flying.append({ "from": _tip(), "foe": foe, "age": 0.0, "volley": volley })


func _fly(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta * 7.0)
	if _rays.is_empty():
		_beam_heat = maxf(0.0, _beam_heat - delta * 9.0)
	for shot: Dictionary in _flying.duplicate():
		shot["age"] = float(shot["age"]) + delta / FLIGHT_SEC
		if float(shot["age"]) >= 1.0:
			_flying.erase(shot)
			_strike(shot["foe"], float(_stats["damage"]), true, shot["volley"])
	for list: Array[Dictionary] in [_bolts, _notes, _drops]:
		for one: Dictionary in list.duplicate():
			one["age"] = float(one["age"]) + delta
			if float(one["age"]) >= float(one["life"]):
				list.erase(one)
			elif one.has("way"):
				var way: Vector2 = one["way"]
				var at: Vector2 = one["at"]
				if at.y < float(one["floor"]):
					one["way"] = way + Vector2(0, 760.0 * delta)
					one["at"] = at + way * delta


## 직격. 폭발하는 무기면 그 반경 안의 다른 적도 (한 번의 발사에 한 적은 폭발을 한 번만, tower.gd 와 같다). 광선이 달아오른 몫(grown)은 직격에만 붙는다
func _strike(foe: Dictionary, damage: float, write: bool, volley: Dictionary, grown := 1.0) -> void:
	var crit := _rng.randf() < float(_stats.get("crit_chance", 0.0))
	if crit:
		damage *= float(_stats.get("crit_mult", 1.0))
	_hurt(foe, damage * grown, crit, write)
	var splash := float(_stats.get("splash", 0.0)) * _cell
	if splash <= 0.0:
		return
	if write:
		Sfx.play("burst_" + _look)
		_stain(Vector2(float(foe["at"]), _foot + float(foe["lane"])), Vector2(splash * 2.3, splash * 0.72), 0.46)
	for other: Dictionary in _foes:
		if other == foe or not _alive(other) or absf(float(other["at"]) - float(foe["at"])) > splash or volley.has(other["piece"]):
			continue
		volley[other["piece"]] = true
		_hurt(other, damage * float(_stats.get("splash_ratio", 0.5)), false, write)


func _hurt(foe: Dictionary, damage: float, crit: bool, write: bool) -> void:
	if float(foe["hp"]) <= 0.0 or foe["leaving"]:
		return
	foe["hp"] = float(foe["hp"]) - damage
	foe["since"] = 0.0
	var at := _heart(foe)
	if write:
		for old: Dictionary in _notes.duplicate():
			if old["of"] == foe["piece"]:
				_notes.erase(old)
		var spot := at - Vector2(0, float(foe["tall"]) * 0.62)
		for near: Dictionary in _notes:
			if absf((near["at"] as Vector2).x - spot.x) < NOTE_ROOM and float(near["age"]) < NOTE_SEC * 0.6:
				spot.x = (near["at"] as Vector2).x + float(foe["side"]) * NOTE_ROOM
		_notes.append({ "of": foe["piece"], "at": spot, "age": 0.0, "life": NOTE_SEC, "text": String.num(damage, 1).pad_decimals(1), "crit": crit })
	_splatter(at, 2 if _is_beam() else 7, 1.0)
	if float(foe["hp"]) <= 0.0:
		foe["gone"] = 0.0
		fallen += 1
		felled.emit()
		var cry := "kill_" + str(foe["id"])
		Sfx.play(cry)
		_splatter(at, 16, 1.5)
		var wide := float(foe["tall"]) * 2.5
		_stain(Vector2(at.x, _foot + float(foe["lane"]) - 8.0), Vector2(wide, wide * 0.42), 0.72)


func _splatter(at: Vector2, count: int, force: float) -> void:
	for k: int in count:
		var turn := _rng.randf_range(-PI, 0.0)
		_drops.append({ "at": at, "way": Vector2(cos(turn) * 150.0, sin(turn) * 210.0) * _rng.randf_range(0.4, 1.0) * force, "age": 0.0,
				"life": _rng.randf_range(0.45, 0.95), "size": _rng.randf_range(1.5, 4.4) * force, "floor": _foot + _rng.randf_range(-7.0, 9.0) })


## 종이에 얼룩을 남긴다 (가장 오래된 것부터 다시 쓴다)
func _stain(at: Vector2, extent: Vector2, power: float) -> void:
	var oldest := _blots[0]
	for blot: Dictionary in _blots:
		if float(blot["age"]) > float(oldest["age"]):
			oldest = blot
	oldest["age"] = 0.0
	oldest["power"] = power
	var node: ColorRect = oldest["node"]
	node.size = extent
	node.position = at - extent * 0.5
	node.show()
	var paint: ShaderMaterial = oldest["paint"]
	paint.set_shader_parameter("tone", tone)
	paint.set_shader_parameter("seed", _rng.randf_range(0.0, 40.0))


func _dry(delta: float) -> void:
	for blot: Dictionary in _blots:
		var node: ColorRect = blot["node"]
		if not node.visible:
			continue
		blot["age"] = float(blot["age"]) + delta
		var age := float(blot["age"])
		var left := 1.0 - clampf((age - WET_SEC) / DRY_SEC, 0.0, 1.0)
		node.visible = left > 0.0
		var paint: ShaderMaterial = blot["paint"]
		paint.set_shader_parameter("grow", 0.35 + 0.65 * (1.0 - pow(1.0 - minf(1.0, age / 0.4), 2.8)))
		paint.set_shader_parameter("power", float(blot["power"]) * left)


## 걸어온다: 그려지며 나타나 탑 앞까지 걷고, 닿으면 탑을 친다. 맞은 만큼 채색되고 다 칠해지면 터진다
func _walk(foe: Dictionary, delta: float) -> void:
	var piece: TextureRect = foe["piece"]
	if not foe["out"] and not foe["leaving"]:
		if _called(foe):
			foe["wait"] = float(foe["wait"]) - delta
			foe["out"] = float(foe["wait"]) <= 0.0
		return
	foe["seen"] = move_toward(float(foe["seen"]), 0.0 if foe["leaving"] else 1.0, delta / SKETCH_SEC)
	foe["since"] = float(foe["since"]) + delta
	if (foe["leaving"] and float(foe["seen"]) <= 0.0) or float(foe["gone"]) >= 1.0:
		_foes.erase(foe)
		piece.queue_free()
		return
	var dead := float(foe["gone"]) >= 0.0
	var side := float(foe["side"])
	var goal := _axis + side * _halt_of(foe)
	var near := absf(float(foe["at"]) - goal) < 1.0 and absf(goal - _axis) < absf((_path.x if side < 0.0 else _path.y) - _axis) * 0.9
	var frames: SpriteFrames = foe["frames"]
	var anim := &"attack_side" if near else &"stride_side" if frames.has_animation(&"stride_side") else &"walk_side"
	var poses := frames.get_frame_count(anim)
	if not dead:
		var held := 1.0 - 0.75 * exp(-float(foe["since"]) * 9.0)
		var stride := float(foe["speed"]) * (1.0 - clampf(float(_stats.get("slow_ratio", 0.0)), 0.0, 0.8)) * held
		foe["at"] = move_toward(float(foe["at"]), goal, stride * delta)
		foe["step"] = float(foe["step"]) + (delta * 9.0 if near else stride * delta * poses / (float(foe["tall"]) * 1.05))
	else:
		foe["gone"] = float(foe["gone"]) + delta / BURST_SEC
	var beat := fmod(float(foe["step"]), poses + 6.0) if near else fmod(float(foe["step"]), poses)
	var picture := frames.get_frame_texture(anim, mini(int(beat), poses - 1))
	piece.texture = picture
	var ink: ShaderMaterial = foe["ink"]
	ink.set_shader_parameter("cell", SpriteVisual.cut_of(picture)["cell"])
	var paint := 1.0 if dead else clampf(1.0 - float(foe["hp"]) / float(foe["full"]), 0.0, 0.94)
	foe["dye"] = lerpf(float(foe["dye"]), paint, 1.0 - exp(-delta * 16.0))
	ink.set_shader_parameter("dye", float(foe["dye"]) * 0.92 if not dead else 1.0)
	var gone := maxf(0.0, float(foe["gone"]))
	var jolt := exp(-float(foe["since"]) * 12.0)
	var puff := 1.0 + 0.5 * gone * (2.0 - gone)
	piece.scale = Vector2(-side * (1.0 + 0.12 * jolt) * puff, (1.0 - 0.13 * jolt) * puff)
	piece.position = Vector2(float(foe["at"]) + side * 5.0 * jolt * Calm.shake(), _foot + float(foe["lane"])) - Vector2(piece.size.x * 0.5, piece.size.y)
	piece.modulate = Color(1, 1, 1, float(foe["seen"]) * (1.0 - gone * gone))
	piece.show()


## 앞줄(아래)에 선 몸이 뒷줄을 가린다
func _sort_crowd() -> void:
	var line := _foes.duplicate()
	line.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["lane"]) < float(b["lane"]))
	for i: int in line.size():
		_crowd.move_child(line[i]["piece"] as TextureRect, i)


## 몬스터가 걷는 땅: 기초에서 종이의 양 끝으로 붓이 지나가고 풀 포기가 돋는다
func _draw_field() -> void:
	var run := 1.0 - pow(1.0 - stage, 2.0)
	for side: float in [-1.0, 1.0]:
		var from := _axis + side * _stop * 1.12
		var far := ((_path.x if side < 0.0 else _path.y) - from) * run
		_ground.draw_set_transform(Vector2(from, _foot + 5.0), 0.0 if far > 0.0 else PI, Vector2.ONE)
		_ground.draw_texture_rect(STROKE, Rect2(0, -4.0, absf(far), 8.0), false, Color(LINE, 0.42 * stage))
		_ground.draw_set_transform(Vector2.ZERO)
		for k: int in TUFTS:
			var share := (k + 0.35 + 0.5 * float(hash(k * 31 + int(side) * 7) % 100) / 100.0) / TUFTS
			var grown := clampf((run - share) * 5.0, 0.0, 1.0)
			if grown <= 0.0:
				continue
			var root := Vector2(lerpf(from, _path.x if side < 0.0 else _path.y, share), _foot + 5.0)
			for blade: int in 3:
				var lean := (blade - 1) * 4.5 + sin(_time * 1.7 + k * 2.0 + blade) * 0.8
				_ground.draw_line(root + Vector2((blade - 1) * 2.4, 0), root + Vector2(lean + (blade - 1) * 2.4, -(6.0 + (k * 5 + blade * 3) % 5) * grown), Color(LINE, 0.46 * stage), 1.5, true)


func _draw_ground() -> void:
	if stage > 0.0:
		_draw_field()
	for foe: Dictionary in _foes:
		if not foe["out"] or float(foe["gone"]) >= 0.0:
			continue
		var wide := float(foe["tall"]) * 0.42
		_ground.draw_set_transform(Vector2(float(foe["at"]), _foot + float(foe["lane"]) - 1.0), 0.0, Vector2(1.0, 0.24))
		_ground.draw_circle(Vector2.ZERO, wide, Color(LINE, 0.20 * float(foe["seen"])), true, -1.0, true)
	_ground.draw_set_transform(Vector2.ZERO)


func _draw_air() -> void:
	var dark := tone.darkened(0.45).lerp(LINE, 0.35)
	if _beam_heat > 0.0 and _is_beam():
		_draw_rays(dark)
	for shot: Dictionary in _flying:
		_draw_shot(shot, dark)
	for bolt: Dictionary in _bolts:
		_draw_bolt(bolt, dark)
	if _flash > 0.0:
		var tip := _tip()
		for k: int in 3:
			_air.draw_circle(tip + Vector2((k - 1) * 5.0, 3.0 + 6.0 * k * (1.2 - _flash)), (9.0 - k * 2.0) * (1.3 - 0.6 * _flash), Color(tone, 0.55 * _flash), true, -1.0, true)
	for drop: Dictionary in _drops:
		var left := 1.0 - float(drop["age"]) / float(drop["life"])
		_air.draw_circle(drop["at"], float(drop["size"]) * (0.5 + 0.5 * left), Color(tone.darkened(0.12), minf(1.0, left * 2.2)), true, -1.0, true)
	var font := get_theme_default_font()
	for note: Dictionary in _notes:
		var age := float(note["age"]) / NOTE_SEC
		var px := int((25 if note["crit"] else 19) * (1.0 + 0.45 * exp(-age * 16.0)))
		var fade := clampf((1.0 - age) * 3.0, 0.0, 1.0)
		var wide := font.get_string_size(note["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var at := (note["at"] as Vector2) - Vector2(wide * 0.5, 13.0 * (1.0 - pow(1.0 - age, 2.2)))
		_air.draw_string_outline(font, at, note["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(PAPER, fade * 0.95))
		_air.draw_string(font, at, note["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("9a2020" if note["crit"] else "4a2c17", fade))


## 날아가는 것: 곧은 촉(lance) 이거나 둥근 물감 덩이(ball)
func _draw_shot(shot: Dictionary, dark: Color) -> void:
	var from: Vector2 = shot["from"]
	var to := _heart(shot["foe"])
	var age := float(shot["age"])
	var weight := float(_form.get("weight", 0.3))
	if str(_form.get("form", "")) == "ball":
		var rise := from.distance_to(to) * float(_form.get("arc", 0.0))
		for k: int in range(9, -1, -1):
			var back := maxf(0.0, age - k * 0.055)
			var at := from.lerp(to, back) - Vector2(0, sin(PI * back) * rise)
			var girth := (5.5 + weight * 16.0) * (1.0 - k * 0.085)
			_air.draw_circle(at, girth, Color(tone if k > 0 else dark, 0.15 if k > 0 else 1.0), true, -1.0, true)
			if k == 0:
				_air.draw_circle(at, girth - 1.9, tone, true, -1.0, true)
				_air.draw_circle(at - Vector2(girth, girth) * 0.28, girth * 0.26, Color(PAPER, 0.8), true, -1.0, true)
		return
	var way := (to - from).normalized()
	var head := from.lerp(to, age)
	var long := minf(from.distance_to(head), 60.0 + 110.0 * float(_form.get("long", 0.6)))
	var side := way.orthogonal() * (3.0 + weight * 10.0)
	_air.draw_polygon(PackedVector2Array([head + side, head - way * long, head - side]), PackedColorArray([Color(tone, 0.85), Color(tone, 0.0), Color(tone, 0.85)]))
	_air.draw_line(head - way * long * 0.45, head, dark, 2.6, true)
	_air.draw_colored_polygon(PackedVector2Array([head + way * 14.0, head + side - way * 3.0, head - way * 0.5, head - side - way * 3.0]), dark)


## 번개: 날아가지 않고 바로 꽂힌다
func _draw_bolt(bolt: Dictionary, dark: Color) -> void:
	var from: Vector2 = bolt["from"]
	var to: Vector2 = bolt["to"]
	var side := (to - from).normalized().orthogonal()
	var left := 1.0 - float(bolt["age"]) / float(bolt["life"])
	var points := PackedVector2Array()
	for k: int in 12:
		var jag := 0.0 if k == 0 or k == 11 else (float(hash(int(bolt["seed"]) + k * 7919) % 100) / 50.0 - 1.0) * 17.0
		points.append(from.lerp(to, k / 11.0) + side * jag)
	_air.draw_polyline(points, Color(tone, 0.45 * left), 13.0, true)
	_air.draw_polyline(points, Color(dark, left), 4.2, true)
	_air.draw_polyline(points, Color(PAPER, 0.95 * left), 1.6, true)


## 광선: 한 적을 비출수록 붓이 굵어진다. 옆의 적은 가는 광선
func _draw_rays(dark: Color) -> void:
	var from := _tip()
	var heat := minf(1.0, _beam_hits / TowerCraft.HEAT_HITS)
	for i: int in _rays.size():
		var way := _heart(_rays[i]) - from
		var wide := (8.0 + 15.0 * heat if i == 0 else 6.0) * (0.94 + 0.10 * sin(_time * 47.0 + i)) * _beam_heat
		var long := way.length()
		_air.draw_set_transform(from, way.angle(), Vector2.ONE)
		_air.draw_texture_rect(STROKE, Rect2(0, -wide * 0.5, long, wide), false, Color(dark, 0.9))
		_air.draw_texture_rect(STROKE, Rect2(2, -wide * 0.34, long - 4.0, wide * 0.68), false, tone)
		_air.draw_texture_rect(STROKE, Rect2(4, -wide * 0.12, long - 10.0, wide * 0.24), false, Color(PAPER, 0.92))
		_air.draw_set_transform(Vector2.ZERO)
		_air.draw_circle(from, wide * 0.62, Color(tone, 0.9), true, -1.0, true)
		_air.draw_circle(from + way, wide * (0.6 + 0.10 * sin(_time * 61.0)), Color(tone, 0.85), true, -1.0, true)
		_air.draw_circle(from + way, wide * 0.28, Color(PAPER, 0.85), true, -1.0, true)
