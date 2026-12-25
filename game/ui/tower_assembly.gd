## 로비 조립 미리보기: 부품 그림을 TowerArt.layout(전투와 같은 이음점)으로 쌓아 보여 주고, 부품을 바꿀 때 조립 연출을 한다.
## 받침·몸체는 위층을 든 채 교체하고 무기는 위에서 내려오며 룬은 홈에서 회전한다. 각 부품은 같은 접촉 시각을 따른다.
## 평소에는 무기가 8방향으로 천천히 돌아 회전을 보여 준다 (TowerArt.DIR_FRAMES).
class_name TowerAssembly
extends Control

signal landed(slot: String)

const BOTTOM_MARGIN := 18.0
const HEIGHT_FILL := 0.9
const TURN_SEC := 0.75
const SocketFx := preload("res://game/ui/tower_socket_fx.gd")
const CHANGE_SEC := 0.177
const HIT_SEC := 0.444
const FINISH_SEC := 0.816

var _equipped: Dictionary = {}
var _rects: Dictionary = {}
var _stage: Control
var _scale := 1.0
var _max_height := 0.
var _catalog_size := -1
var _dir := TowerArt.SOUTH
var _turn_t := 0.0
var _busy := 0
var _clock := 0.
var _slot := ""
var _moved: Array[String]
var _above: Array[String]
var _from: Dictionary = {}
var _to: Dictionary = {}
var _lift := 0.
var _inserted := false
var _fx: SocketFx
var _cascade := -1.
const STAGGER := {"base":0., "body":0.067, "front":0.067, "weapon":0.141, "rune":0.193}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	for layer: String in TowerArt.LAYERS:
		var r := TextureRect.new()
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_SCALE
		_stage.add_child(r)
		_rects[layer] = r
	resized.connect(func() -> void:
		if is_busy() or _cascade>=0.:
			finish_swap()
		else:
			_place_all())


## 세트 전체는 아래층부터 고정한다. 다음 조작이 들어오면 연출만 정리하고 바로 반영한다.
func show_parts(parts: Dictionary, cascade := false) -> void:
	if is_busy() or _cascade>=0.:
		finish_swap()
	var rebuild := cascade and _equipped != parts and is_visible_in_tree()
	_equipped = parts.duplicate()
	for layer: String in TowerArt.LAYERS:
		(_rects[layer] as TextureRect).texture = _texture_for(layer)
	_place_all()
	if rebuild:
		_turn_t = 0.
		_cascade = 0.
		for layer: String in TowerArt.LAYERS:
			_to[layer] = (_rects[layer] as TextureRect).get_rect()
		_assemble_set(0.)


func _assemble_set(delta: float) -> void:
	_cascade += delta
	if _cascade>=0.52:
		finish_swap()
		return
	for layer: String in TowerArt.LAYERS:
		var piece: TextureRect = _rects[layer]
		var target: Rect2 = _to[layer]
		var t := _cascade - float(STAGGER[layer])
		var k := clampf(t/0.15,0.,1.)
		var drop := 1. - k*k
		var kick := _kick(t-0.15)
		piece.pivot_offset = piece.size*Vector2(0.5,0.5 if layer=="rune" else 1.)
		piece.position = target.position+Vector2.UP*drop*(0. if layer=="rune" else 23.+94.*float(STAGGER[layer]))
		piece.scale = Vector2(1.+kick*0.055,1.-kick*0.073)
		if layer=="rune":
			piece.rotation = -drop*1.63
			piece.scale *= 1. + drop*0.9
		var heat := maxf(0.,1.-absf(t-0.15)*11.)
		piece.modulate = Color(1.+0.6*heat,1.+0.47*heat,1.+0.13*heat,0.2+smoothstep(0.,0.115,t)*0.8)


func is_busy() -> bool:
	return _busy > 0


## 부품 하나 교체 + 조립 연출
func swap(slot: String, part_id: String) -> void:
	if is_busy() or _equipped.get(slot, "") == part_id:
		return
	_cascade = -1.
	_place_all()
	_slot = slot
	_clock = 0.
	_turn_t = 0.
	_moved = _layers_of(slot)
	_above = _layers_above(slot)
	_from.clear()
	_to.clear()
	for layer: String in TowerArt.LAYERS:
		_from[layer] = (_rects[layer] as TextureRect).get_rect()
	_equipped[slot] = part_id
	for layer: String in TowerArt.LAYERS:
		_to[layer] = _rect_for(layer)
	var target: Rect2 = _to[_moved[0]]
	var contact := target.get_center()
	if slot != "rune":
		contact.y = target.end.y - minf(target.size.y * 0.14, 13.)
		contact.x = size.x*0.5
	_lift = minf(27.,maxf(9.,(_from.weapon as Rect2).position.y + 5.))
	_inserted = false
	_busy = 1
	if _fx == null:
		_fx = SocketFx.new()
		_stage.add_child(_fx)
	var accent: Color = SocketFx.tone(GameDB.tower_parts.get(part_id,{}))
	_fx.start(slot,contact,accent,minf(size.x,size.y),target.size)
	if not is_visible_in_tree():
		finish_swap()


func finish_swap() -> void:
	if _cascade>=0.:
		_cascade = -1.
		_place_all()
		return
	if not is_busy():
		return
	_busy = 0
	_stage.position = Vector2.ZERO
	_fx.hide()
	for layer: String in _moved:
		(_rects[layer] as TextureRect).texture = _texture_for(layer)
	_place_all()
	landed.emit(_slot)


func _motion(delta: float) -> void:
	_clock += delta
	if _clock >= FINISH_SEC:
		finish_swap()
		return
	if not _inserted and _clock >= CHANGE_SEC:
		_inserted = true
		for layer: String in _moved:
			(_rects[layer] as TextureRect).texture = _texture_for(layer)
	var since := _clock - HIT_SEC
	if since >= 0. and since < delta:
		Sfx.play("part_join")
	var weight := 0.33 if _slot == "rune" else 1.0
	var bounce := _kick(since)
	var closure := _kick(since-0.146) if not _above.is_empty() else 0.
	_stage.position = Vector2(1.1*sin(since*97.),4.6) * (bounce + closure*0.54) * weight
	var travel := clampf((_clock-CHANGE_SEC)/(HIT_SEC-CHANGE_SEC),0.,1.)
	var leave := smoothstep(0.018,CHANGE_SEC,_clock)
	var arrive := smoothstep(0.,0.49,travel)
	var lift := smoothstep(0.,0.145,_clock)
	var settle := smoothstep(-0.022,0.146,since)
	var fade := arrive if _inserted else 1. - leave
	for layer: String in _above:
		var upper: TextureRect = _rects[layer]
		var start: Rect2 = _from[layer]
		var end: Rect2 = _to[layer]
		upper.position = start.position.lerp(end.position,settle)
		upper.position.y += -_lift*lift*(1.-settle) + 3.*closure
		if (_slot=="body" and layer=="weapon") or (_slot=="base" and layer=="body"):
			var socket := Vector2(size.x*0.5,upper.position.y+upper.size.y-5.*_scale)
			_fx.support(socket,lift*(1.-settle))
		if layer=="rune" and _slot=="body":
			var floating := lift*(1.-settle)
			upper.pivot_offset = upper.size*0.5
			upper.scale = Vector2.ONE*(1.-floating*0.53)
			upper.rotation = -floating*0.82
			upper.modulate = Color(1.+floating*0.62,1.+floating*0.7,1.+floating*0.92,1.-floating*0.4)
	var position_delta := Vector2.ZERO
	var angle := 0.
	var scale_factor := 1.
	var remaining := 1. - travel
	if _slot == "weapon":
		if not _inserted:
			position_delta = Vector2(-38.*leave,-42.*leave)
			angle = -0.27*leave
		else:
			position_delta = Vector2(39.*remaining*remaining,-minf(83.,size.y*0.32)*(1.-travel*travel))
			angle = 0.22 * remaining*remaining
	elif _slot == "rune":
		angle = -remaining * TAU*0.78 if _inserted else leave*0.97
		scale_factor = 0.26+travel*0.74+0.34*sin(PI*travel) if _inserted else 1.-leave*0.77
	else:
		var distance := minf(size.x*0.43,121.)
		if _inserted:
			position_delta = Vector2(distance*pow(remaining,2.7),-14.*(1.-pow(travel,4.)))
		else:
			position_delta = Vector2(-distance*leave,-9.*sin(PI*leave))
	var flare := 1. + clampf(1.-absf(since)/0.118,0.,1.)*0.48
	for layer: String in _moved:
		var piece: TextureRect = _rects[layer]
		var placement: Rect2 = _to[layer] if _inserted else _from[layer]
		piece.size = placement.size
		piece.position = placement.position + position_delta
		piece.pivot_offset = piece.size*Vector2(0.5,0.5 if _slot=="rune" else 1.)
		piece.rotation = angle
		piece.scale = Vector2(1.+0.067*bounce,1.-0.08*bounce)*scale_factor
		piece.modulate = Color(flare,flare,1.+(flare-1.)*0.62,fade)
	_fx.seek(since,position_delta,travel,closure)


static func _kick(age: float) -> float:
	if age <= 0. or age >= 0.21:
		return 0.
	return sin(age*48.) * exp(-age*16.) * 1.6


func _process(delta: float) -> void:
	if _cascade>=0.:
		_assemble_set(delta)
		return
	if is_busy():
		_motion(delta)
		return
	if _equipped.is_empty():
		return
	_turn_t += delta
	if _turn_t >= TURN_SEC:
		_turn_t = fmod(_turn_t,TURN_SEC)
		_dir = (_dir + 1) % 8
		var r: TextureRect = _rects["weapon"]
		r.texture = _texture_for("weapon")
		var goal := _rect_for("weapon")
		r.position = goal.position
		r.size = goal.size
		r.pivot_offset = Vector2(goal.size.x * 0.5, goal.size.y)
		r.flip_h = TowerArt.DIR_FRAMES[_dir][1]


## 작업대에서 그림을 직접 눌렀을 때의 부위. 겹쳐 있는 룬은 먼저 잡고 넓은 몸체는 마지막에 잡는다.
func slot_at(point: Vector2) -> String:
	if is_busy() or _equipped.is_empty():
		return ""
	for slot: String in ["rune", "weapon", "base", "body"]:
		var bounds := slot_bounds(slot)
		if slot == "rune":
			var radius := maxf(16.0, minf(bounds.size.x,bounds.size.y)*0.52)
			if bounds.get_center().distance_squared_to(point) <= radius*radius:
				return slot
			continue
		elif slot == "base":
			bounds = bounds.grow_individual(5,-bounds.size.y*0.22,5,7)
		elif slot == "weapon":
			bounds = bounds.grow_individual(6,6,6,-bounds.size.y*0.08)
		if bounds.has_point(point):
			return slot
	return ""


func slot_bounds(slot: String) -> Rect2:
	var piece: TextureRect = _rects[slot]
	return piece.get_rect()


## 지금 그림이 놓일 자리 (Control 좌표). TowerArt.layout 과 같은 이음점, 바닥 가운데 기준.
func _rect_for(layer: String) -> Rect2:
	var lay := TowerArt.layout(_equipped)
	var tex := _texture_for(layer)
	if lay.is_empty() or tex == null:
		return Rect2()
	var sz := Vector2(tex.get_width(), tex.get_height()) * _scale
	var ground := Vector2(size.x * 0.5, size.y - BOTTOM_MARGIN)
	var x := ground.x - sz.x * 0.5
	if layer != "weapon":
		x += TowerArt.center_offset(str(_equipped.get("body" if layer == "front" else layer, ""))) * _scale
	if layer == "weapon":
		var frame: int = TowerArt.DIR_FRAMES[_dir][0]
		x += TowerArt.mount_offset(str(_equipped["weapon"]), frame, TowerArt.DIR_FRAMES[_dir][1]) * _scale
	var y: float
	if layer == "rune":
		y = ground.y - float(lay["rune"]) * _scale - sz.y * 0.5
	else:
		y = ground.y - float(lay["body" if layer == "front" else layer]) * _scale - sz.y
	return Rect2(Vector2(x, y), sz)


func _texture_for(layer: String) -> Texture2D:
	match layer:
		"front":
			return TowerArt.front_texture(str(_equipped.get("body", "")))
		"weapon":
			return TowerArt.texture(str(_equipped.get("weapon", "")), TowerArt.DIR_FRAMES[_dir][0])
		_:
			return TowerArt.texture(str(_equipped.get(layer, "")))


func _place_all() -> void:
	if _equipped.is_empty():
		return
	_scale = _fit_scale()
	for layer: String in TowerArt.LAYERS:
		var r: TextureRect = _rects[layer]
		var goal := _rect_for(layer)
		r.position = goal.position
		r.size = goal.size
		r.scale = Vector2.ONE
		r.rotation = 0.0
		r.modulate = Color.WHITE
		r.flip_h = layer == "weapon" and bool(TowerArt.DIR_FRAMES[_dir][1])


## 가장 큰 조합도 들어가게 한 번 정한 배율 → 부품을 바꿔도 크기가 출렁이지 않는다.
## 부위마다 "그 부위만 바꿨을 때 가장 큰 키"를 재서 더한다 (모든 조합을 다 재면 부품 수의 세제곱 — 100개씩이면 100만 번)
func _fit_scale() -> float:
	if _catalog_size != GameDB.tower_parts.size() or _max_height <= 0.:
		_catalog_size = GameDB.tower_parts.size()
		_max_height = _tallest_combination()
	return maxf(0.05, (size.y - BOTTOM_MARGIN) * HEIGHT_FILL / maxf(1.0, _max_height))


func _tallest_combination() -> float:
	var by_slot := {}
	for id: String in GameDB.tower_parts:
		var slot := str((GameDB.tower_parts[id] as Dictionary).get("slot", ""))
		if not by_slot.has(slot):
			by_slot[slot] = []
		(by_slot[slot] as Array).append(id)
	var base := {}
	for slot: String in TowerArt.SLOTS:
		base[slot] = str(_equipped.get(slot, (by_slot.get(slot, [""]) as Array)[0]))
	var plain := TowerArt.total_height(base)
	var tallest := plain
	for slot: String in ["base", "body", "weapon"]:
		var gain := 0.0
		for id: String in by_slot.get(slot, []):
			var trial := base.duplicate()
			trial[slot] = id
			gain = maxf(gain, TowerArt.total_height(trial) - plain)
		tallest += gain
	return tallest


## 이 부위를 바꾸면 같이 바뀌는 그림 층 (몸체는 앞 난간까지)
static func _layers_of(slot: String) -> Array[String]:
	if slot == "body":
		return ["body", "front"]
	return [slot]


## 이 부위를 바꿀 때 들렸다가 새 자리에 내려앉는 층
static func _layers_above(slot: String) -> Array[String]:
	match slot:
		"base":
			return ["body", "front", "weapon", "rune"]
		"body":
			return ["weapon", "rune"]
	return []
