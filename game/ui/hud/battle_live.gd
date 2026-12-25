## 전투의 반응 (Hud 가 끼운다. 가로 · 세로 공통):
##   적을 쓰러뜨리면 그 자리에서 금화가 골드 칸으로 날아들고, 닿을 때 금화가 튀며 빛난다 (한꺼번에 많이 쓰러져도 MOST 개까지만).
##   마지막 10초(HudHeader.LOW_TIME_SEC)는 초마다 시계가 두근거리며 붉게 달아오른다.
##   수호석이 위험하면(HudHeader.CIRCLE_DANGER_RATIO) 화면 가장자리가 붉게 숨 쉰다 (edge — HUD 아래, 전장 위).
##   보스가 나오면 보스 체력 줄이 뻗어 나오며 번쩍인다.
extends Control

const Frame := preload("res://game/ui/hud/hud_frame.gd")
const Trim := preload("res://game/ui/side_trim.gd")
const COIN := preload("res://art/ui/icons/coin.png")
const MOST := 10
const GAP_SEC := 0.07
const FLY_SEC := 0.62
const RISE := 120.0
## 금화 크기: 가로(HUD 를 키워 그린다) · 세로
const PX := Vector2(30, 36)
const SPIN := 15.0
## 금화 하나가 뜻하는 골드 (보스처럼 많이 주면 여러 개)
const WORTH := 8
const BURST := 7
const EDGE_SHARE := 0.14
const EDGE_COLOR := Color(0.95, 0.08, 0.06, 0.42)
const BREATH := 3.4
const EARN_SEC := 0.34
const SHINE := Color(1.0, 0.82, 0.4, 0.75)
const BEAT_SEC := 0.4
const HEAT_SEC := 0.9
const ANNOUNCE_SEC := 0.38

var edge := Control.new()
var _header: HudHeader
var _wide := false
## { from, bend, t, wait }
var _coins: Array[Dictionary] = []
var _gap := 0.0
var _breath := 0.0
## 금화를 받은 순간의 빛 · 마지막 10초의 열기 (1 → 0)
var _shine := 0.0
var _heat := 0.0
var _earning: Tween
var _beating: Tween


func _init(header: HudHeader) -> void:
	_header = header
	for layer: Control in [self, edge]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	edge.draw.connect(_draw_edge)
	edge.hide()


func _ready() -> void:
	Events.monster_killed.connect(_on_killed)
	Events.boss_spawned.connect(func(_id: String) -> void: _announce.call_deferred())
	_header.last_second.connect(_beat)
	_header.time_plate.draw.connect(_draw_heat)


## 화면 모양이 바뀌면 날던 금화는 거둔다
func fit(wide: bool) -> void:
	_wide = wide
	_coins.clear()
	queue_redraw()
	edge.queue_redraw()


func flying() -> int:
	return _coins.size()


## 금화가 날아들 곳: 골드 칸의 금화 (가로는 금고 아치 안)
func _purse() -> Control:
	return _header.gold_row.get_child(0) as Control


func _on_killed(_id: String, at: Vector3, gold: int) -> void:
	if not is_visible_in_tree() or gold <= 0 or _gap > 0.0:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.is_position_behind(at):
		return
	_gap = GAP_SEC
	var from := Frame.local(self, camera.unproject_position(at + Vector3.UP * 0.6))
	for i: int in clampi(gold / WORTH, 1, BURST):
		if _coins.size() >= MOST:
			return
		_coins.append({ "from": from, "bend": randf_range(-90.0, 90.0), "t": 0.0, "wait": i * 0.05 })


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_gap = maxf(0.0, _gap - delta)
	var danger := _header.is_stone_low()
	if danger != edge.visible:
		edge.visible = danger
	if danger:
		_breath += delta * BREATH
		edge.modulate.a = 0.55 + 0.45 * sin(_breath)
	if _coins.is_empty():
		return
	for i: int in range(_coins.size() - 1, -1, -1):
		var coin := _coins[i]
		if float(coin["wait"]) > 0.0:
			coin["wait"] = float(coin["wait"]) - delta
			continue
		coin["t"] = float(coin["t"]) + delta / FLY_SEC
		if float(coin["t"]) >= 1.0:
			_coins.remove_at(i)
			_earn()
	queue_redraw()


## 금화가 닿았다: 골드 칸의 금화가 한 번 튀고 빛난다
func _earn() -> void:
	var coin := _purse()
	coin.pivot_offset = coin.size * 0.5
	if _earning != null:
		_earning.kill()
	_earning = coin.create_tween().set_parallel()
	_earning.tween_property(coin, "scale", Vector2.ONE, EARN_SEC).from(Vector2.ONE * 1.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_earning.tween_method(_glow, 1.0, 0.0, EARN_SEC)


func _glow(v: float) -> void:
	_shine = v
	queue_redraw()


func _beat(_sec: int) -> void:
	var clock := _header.time_label
	clock.pivot_offset = clock.size * 0.5
	if _beating != null:
		_beating.kill()
	_beating = clock.create_tween().set_parallel()
	_beating.tween_property(clock, "scale", Vector2.ONE, BEAT_SEC).from(Vector2.ONE * 1.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_beating.tween_method(func(v: float) -> void:
		_heat = v
		_header.time_plate.queue_redraw(), 1.0, 0.0, HEAT_SEC)


func _draw_heat() -> void:
	if _heat > 0.0:
		var plate := _header.time_plate
		Trim._halo(plate, plate.size.x * 0.5, plate.size.y * 0.52, plate.size.x * 0.94, plate.size.y * 1.05, Color(HudHeader.CIRCLE_DANGER_COLOR, 0.75 * _heat))


## 보스 체력 줄이 뻗어 나온다: 가로는 시계에서 오른쪽으로, 세로는 가운데에서 양옆으로. 레이드는 처음부터 떠 있다
func _announce() -> void:
	var row := _header.boss_row
	if _header.is_raid() or not row.visible:
		return
	row.pivot_offset = Vector2(0.0 if _wide else row.size.x * 0.5, row.size.y * 0.5)
	var tween := row.create_tween().set_parallel()
	tween.tween_property(row, "scale", Vector2.ONE, ANNOUNCE_SEC).from(Vector2(0.25, 1.0)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(row, "modulate", Color.WHITE, ANNOUNCE_SEC * 1.8).from(Color(1.9, 1.6, 1.7))


func _draw() -> void:
	if _coins.is_empty() and _shine <= 0.0:
		return
	var goal := Frame.local(self, _purse().get_global_rect().get_center())
	var size_px := PX.x if _wide else PX.y
	if _shine > 0.0:
		var wide := size_px * (2.6 + 1.2 * (1.0 - _shine))
		Trim._halo(self, goal.x, goal.y, wide, wide, Color(SHINE, SHINE.a * _shine))
	for coin: Dictionary in _coins:
		if float(coin["wait"]) > 0.0:
			continue
		var t := float(coin["t"])
		var ease_t := t * t * (3.0 - 2.0 * t)
		var from: Vector2 = coin["from"]
		var top := from.lerp(goal, 0.32) + Vector2(float(coin["bend"]), -RISE)
		var at := from.bezier_interpolate(from.lerp(top, 0.7), top, goal, ease_t)
		var px := size_px * (0.7 + 0.5 * sin(PI * minf(1.0, t * 1.15)))
		draw_set_transform(at, 0.0, Vector2(maxf(0.18, absf(cos(t * SPIN))), 1.0))
		draw_texture_rect(COIN, Rect2(-px * 0.5, -px * 0.5, px, px), false, Color(1.0, 1.0, 1.0, minf(1.0, (1.0 - t) * 6.0)))
	draw_set_transform(Vector2.ZERO)


## 네 가장자리에서 안쪽으로 사라지는 붉은 띠
func _draw_edge() -> void:
	var b := edge.size
	var deep := minf(b.x, b.y) * EDGE_SHARE
	var clear := Color(EDGE_COLOR, 0.0)
	var outer: Array[Vector2] = [Vector2.ZERO, Vector2(b.x, 0.0), b, Vector2(0.0, b.y)]
	var inner: Array[Vector2] = [Vector2.ONE * deep, Vector2(b.x - deep, deep), b - Vector2.ONE * deep, Vector2(deep, b.y - deep)]
	for i: int in 4:
		var next := (i + 1) % 4
		edge.draw_polygon(PackedVector2Array([outer[i], outer[next], inner[next], inner[i]]), PackedColorArray([EDGE_COLOR, EDGE_COLOR, clear, clear]))
