## 로비 조립 미리보기: 부품 그림을 TowerArt.layout(전투와 같은 이음점)으로 쌓아 보여 주고, 부품을 바꿀 때 조립 연출을 한다.
## 교체 연출: 옛 부품이 튕겨 나감 → (받침·몸체면) 위 부품들이 들림 → 새 부품이 떨어져 쿵 하고 끼워짐(찌그러짐 → 탄성 복원)
##           → 먼지 · 금빛 불꽃 · 번쩍임 · 흔들림 → 들렸던 부품이 새 자리에 내려앉음. 룬은 돌며 튀어나와 박힌다.
## 평소에는 무기가 8방향으로 천천히 돌아 회전을 보여 준다 (TowerArt.DIR_FRAMES).
class_name TowerAssembly
extends Control

signal landed(slot: String)

const BOTTOM_MARGIN := 18.0
const HEIGHT_FILL := 0.9
const TURN_SEC := 0.75
const POP_SEC := 0.22
const DROP_SEC := 0.24
const DROP_PX := 260.0
const LIFT_PX := 70.0
const SQUASH := Vector2(1.18, 0.82)
const SETTLE_SEC := 0.38
const SHAKE_SEC := 0.2
const SHAKE_PX := 8.0
const FLASH := Color(2.2, 2.2, 2.0)
const DUST_COLOR := Color(0.62, 0.52, 0.4)
const SPARK_COLOR := Color(1.0, 0.82, 0.32)

var _equipped: Dictionary = {}
var _rects: Dictionary = {}
var _stage: Control
var _scale := 1.0
var _dir := TowerArt.SOUTH
var _turn_t := 0.0
var _busy := 0
var _shake_t := 0.0
var _dust: CPUParticles2D
var _spark: CPUParticles2D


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
	_dust = _particles(DUST_COLOR, 22, Vector2(90, 220), 380.0, 9.0)
	_spark = _particles(SPARK_COLOR, 16, Vector2(180, 340), 260.0, 5.0)
	resized.connect(func() -> void: _place_all())


## 연출 없이 바로 (처음 열 때)
func show_parts(parts: Dictionary) -> void:
	_equipped = parts.duplicate()
	_scale = _fit_scale()
	for layer: String in TowerArt.LAYERS:
		(_rects[layer] as TextureRect).texture = _texture_for(layer)
	_place_all()


func is_busy() -> bool:
	return _busy > 0


## 부품 하나 교체 + 조립 연출
func swap(slot: String, part_id: String) -> void:
	if _equipped.get(slot, "") == part_id:
		return
	_finish_running()
	var moved := _layers_of(slot)
	for layer: String in moved:
		_pop_ghost(_rects[layer])
	var above := _layers_above(slot)
	for layer: String in above:
		_tween(_rects[layer]).tween_property(_rects[layer], "position:y", (_rects[layer] as TextureRect).position.y - LIFT_PX, POP_SEC) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_equipped[slot] = part_id
	for layer: String in moved:
		(_rects[layer] as TextureRect).texture = _texture_for(layer)
	_busy += 1
	var tw := create_tween()
	tw.tween_interval(POP_SEC * 0.6)
	tw.tween_callback(_drop_in.bind(slot, moved, above))


func _drop_in(slot: String, moved: Array[String], above: Array[String]) -> void:
	for layer: String in moved:
		var r: TextureRect = _rects[layer]
		var goal := _rect_for(layer)
		r.size = goal.size
		r.pivot_offset = Vector2(goal.size.x * 0.5, goal.size.y)
		r.scale = Vector2.ONE
		r.rotation = 0.0
		r.modulate = Color(1, 1, 1, 0)
		if slot == "rune":
			r.position = goal.position
			r.pivot_offset = goal.size * 0.5
			r.scale = Vector2.ZERO
			r.rotation = TAU * 2.0
			var spin := _tween(r).set_parallel()
			spin.tween_property(r, "modulate", FLASH, POP_SEC)
			spin.tween_property(r, "scale", Vector2.ONE, SETTLE_SEC).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			spin.tween_property(r, "rotation", 0.0, SETTLE_SEC).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			spin.chain().tween_property(r, "modulate", Color.WHITE, 0.25)
			continue
		r.position = goal.position - Vector2(0, DROP_PX)
		var fall := _tween(r)
		fall.tween_property(r, "modulate", Color.WHITE, DROP_SEC * 0.4)
		fall.parallel().tween_property(r, "position", goal.position, DROP_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var impact := create_tween()
	impact.tween_interval(DROP_SEC if slot != "rune" else SETTLE_SEC * 0.5)
	impact.tween_callback(_impact.bind(slot, moved, above))


func _impact(slot: String, moved: Array[String], above: Array[String]) -> void:
	var main: TextureRect = _rects[moved[0]]
	if slot != "rune":
		for layer: String in moved:
			var r: TextureRect = _rects[layer]
			var squash := _tween(r)
			squash.tween_property(r, "scale", SQUASH, 0.06)
			squash.tween_property(r, "scale", Vector2.ONE, SETTLE_SEC).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		main.modulate = FLASH
		_tween(main).tween_property(main, "modulate", Color.WHITE, 0.3)
		_burst(_dust, main.position + Vector2(main.size.x * 0.5, main.size.y))
		_shake_t = SHAKE_SEC
	_burst(_spark, main.position + main.size * 0.5)
	for layer: String in above:
		var r: TextureRect = _rects[layer]
		var goal := _rect_for(layer)
		r.size = goal.size
		var settle := _tween(r)
		settle.tween_interval(0.08)
		settle.tween_property(r, "position", goal.position, 0.2).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	var done := create_tween()
	done.tween_interval(SETTLE_SEC)
	done.tween_callback(func() -> void:
		_busy = maxi(0, _busy - 1)
		landed.emit(slot))


func _process(delta: float) -> void:
	if _shake_t > 0.0:
		_shake_t = maxf(0.0, _shake_t - delta)
		var k := _shake_t / SHAKE_SEC
		_stage.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * SHAKE_PX * k
	else:
		_stage.position = Vector2.ZERO
	if _busy > 0 or _equipped.is_empty():
		return
	_turn_t += delta
	if _turn_t >= TURN_SEC:
		_turn_t = 0.0
		_dir = (_dir + 1) % 8
		var r: TextureRect = _rects["weapon"]
		r.texture = _texture_for("weapon")
		var goal := _rect_for("weapon")
		r.position = goal.position
		r.size = goal.size
		r.pivot_offset = Vector2(goal.size.x * 0.5, goal.size.y)
		r.flip_h = TowerArt.DIR_FRAMES[_dir][1]
		r.scale = Vector2(1.06, 0.95)
		_tween(r).tween_property(r, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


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
	return maxf(0.05, (size.y - BOTTOM_MARGIN) * HEIGHT_FILL / maxf(1.0, tallest))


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


func _pop_ghost(r: TextureRect) -> void:
	if r.texture == null:
		return
	var ghost := TextureRect.new()
	ghost.texture = r.texture
	ghost.flip_h = r.flip_h
	ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ghost.stretch_mode = TextureRect.STRETCH_SCALE
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.position = r.position
	ghost.size = r.size
	ghost.pivot_offset = r.size * 0.5
	_stage.add_child(ghost)
	var side := -1.0 if randf() < 0.5 else 1.0
	var tw := ghost.create_tween().set_parallel()
	tw.tween_property(ghost, "position", ghost.position + Vector2(side * 70, -90), POP_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ghost, "rotation", side * 0.5, POP_SEC)
	tw.tween_property(ghost, "scale", Vector2(0.55, 0.55), POP_SEC)
	tw.tween_property(ghost, "modulate:a", 0.0, POP_SEC)
	tw.chain().tween_callback(ghost.queue_free)


func _tween(node: Node) -> Tween:
	return node.create_tween()


func _finish_running() -> void:
	_place_all()


func _particles(color: Color, amount: int, speed: Vector2, gravity: float, size_px: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	p.lifetime = 0.6
	p.direction = Vector2(0, -1)
	p.spread = 75.0
	p.initial_velocity_min = speed.x
	p.initial_velocity_max = speed.y
	p.gravity = Vector2(0, gravity)
	p.scale_amount_min = size_px * 0.6
	p.scale_amount_max = size_px * 1.4
	var ramp := Gradient.new()
	ramp.set_color(0, color)
	ramp.set_color(1, Color(color, 0.0))
	p.color_ramp = ramp
	add_child(p)
	return p


func _burst(p: CPUParticles2D, at: Vector2) -> void:
	p.position = at
	p.restart()
	p.emitting = true
