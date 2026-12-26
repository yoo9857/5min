## 건설 터의 한 칸: 돌 받침 위의 타워와, 그 아래 명판의 이름 · 값 두 줄 (자리는 build_yard.gd). 그림만 움직이고 누르는 자리는 늘 그대로다.
##   살 수 없음 = 그늘에 잠긴 타워. 모은 골드만큼 받침 앞 모서리의 금선이 채워지고, 다 차면 발치부터 불이 켜지며 폴짝 선다.
##   골랐음 = 타워가 커지고 받침에서 빛이 오르며 명판이 진홍으로. 누르면 받침이 꾹 내려앉고 먼지가 인다.
extends Button

const COPY := preload("res://game/ui/hud/build_copy.gd")
const PAINT := preload("res://game/ui/hud/build_tower.gdshader")
const Yard := preload("res://game/ui/hud/build_yard.gd")
const GLOW := preload("res://art/gacha/spark_dot.png")
const COIN := preload("res://art/ui/icons/coin.png")
const PRICE_LOW := Color("ffa89c")
const PRICE_OK := Color("ffe7a8")
const TEXT := Color("fff5de")
const READY := Color("b6ffd2")
const MEDAL_PX := 27.0
## 다음 적에게 잘 통하는가의 화살표: 배수가 이보다 벌어질 때만
const EDGE_STEP := 0.12
const EDGE_GOOD := Color("7dff8e")
const EDGE_BAD := Color("ff7c70")
## 타워 원화(284 × 448)를 터의 그림 크기에 맞추는 배율 · 발이 닿는 줄 · 원화에서 투명한 윗부분
const TOWER := 0.585
const SOLE := 441.0
const TOP := { "arrow": 15, "cannon": 112, "laser": 7, "ice": 38, "heal": 91 }
## 고른 타워가 커지는 배수 · 금선이 채워지는 빠르기 (초당) · 불이 켜지는 시간
const GROW := 1.15
const FILL_SPEED := 1.6
const WAKE_SEC := 0.6
const HOP_SEC := 0.46
## 받침 윗면의 반지름 (원화 px)
const RIM := Vector2(91, 36)
const DUST_SEC := 0.5

var title: Label
var price: Label
var _light := Control.new()
## 고른 빛 (더해지는 빛이라 따로 그린다)
var _shine := Control.new()
var _front := Control.new()
var _art: Control
var _paints: Array[ShaderMaterial] = []
var _medal: ElementMedal
var _caption := ""
var _k := 0.5
var _seat := 0
var _edge := 1.0
var _selected := false
var _lit := false
var _affordable := false
var _initialized := false
## 모은 골드 / 값 · 지금 채워진 금선 · 불이 켜진 만큼
var _share := 0.0
var _filled := 0.0
var _awake := 0.0
var _waking: Tween
## 고른 빛 · 커진 만큼 · 폴짝 · 눌림 · 먼지 (0 ~ 1)
var _glow := 0.0
var _grow := 0.0
var _hop := 1.0
var _sink := 0.0
var _dust := 1.0
var _drop := 0.0
var _t := 0.0
var _rise: Tween
var _press: Tween
var _flash: Tween
var _jump: Tween
var _reveal: Tween


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	set_meta(ClickFx.KEEP_SCALE, true)
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button_down.connect(_press_down)
	button_up.connect(_release)
	_layer(_light, _draw_light)
	_layer(_shine, _draw_shine)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_shine.material = add
	_layer(_front, _draw_front)


func _ready() -> void:
	set_process(false)


func _layer(layer: Control, how: Callable) -> void:
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	layer.draw.connect(how)
	add_child(layer)


## seat = 몇 번째 받침인가, k = 원화 1px 의 크기
func fit(seat: int, k: float) -> void:
	_seat = seat
	_k = k
	position = Vector2((Yard.SEATS[seat] - Yard.SPAN * 0.5) * k, 0.0)
	size = Vector2(Yard.SPAN, Yard.HEAD + Yard.REACH) * k
	_layout()


func tower(def: Dictionary) -> void:
	var id := str(def["id"])
	_caption = COPY.title(def)
	var path := HudKit.TOWER_ICON % id
	if ResourceLoader.exists(path):
		var pic := TextureRect.new()
		pic.texture = load(path) as Texture2D
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_SCALE
		var tall := float(pic.texture.get_height())
		var solid := SOLE - float(TOP.get(id, 0))
		pic.material = _paint(Vector2(SOLE / solid, (SOLE - tall) / solid))
		_put_art(pic)
	elif def.has("parts"):
		var assembly := TowerAssembly.new()
		var parts: Dictionary = def["parts"]
		assembly.ready.connect(func() -> void: assembly.show_parts(parts))
		_put_art(assembly)
	title = HudKit.plain(_caption, 16, TEXT)
	price = HudKit.plain(str(int(def["cost"])), 21, PRICE_OK)
	add_child(title)
	add_child(price)
	_medal = ElementMedal.new(str(def.get("element", "")))
	add_child(_medal)


## 만들지 않은 특별 타워 칸: 빈 받침과 흐린 명판
func empty_slot() -> void:
	disabled = true
	_caption = COPY.empty()
	title = HudKit.plain(_caption, 16, Color(TEXT, 0.55))
	add_child(title)


func _put_art(art: Control) -> void:
	_art = art
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	move_child(art, _shine.get_index() + 1)


func _paint(span: Vector2) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = PAINT
	mat.set_shader_parameter("span", span)
	mat.set_shader_parameter("awake", _awake)
	_paints.append(mat)
	return mat


## 다음 적에게 잘 통하면 초록 위 화살표, 안 통하면 빨강 아래 화살표 (HudBuildBar.versus)
func versus(edge: float) -> void:
	if price != null and not is_equal_approx(edge, _edge):
		_edge = edge
		_letter()


func has_arrow() -> bool:
	return absf(_edge - 1.0) >= EDGE_STEP


## 초록 위 · 빨강 아래 화살표 (안내 그림 LessonScene 도 같은 것을 그린다)
static func draw_edge(canvas: CanvasItem, mid: Vector2, good: bool, zoom := 1.0) -> void:
	var points := PackedVector2Array()
	for p: Vector2 in [Vector2(0, -9), Vector2(10, 1), Vector2(4, 1), Vector2(4, 9), Vector2(-4, 9), Vector2(-4, 1), Vector2(-10, 1)]:
		points.append(mid + (p if good else -p) * zoom)
	var rim := points.duplicate()
	rim.append(points[0])
	canvas.draw_colored_polygon(points, EDGE_GOOD if good else EDGE_BAD)
	canvas.draw_polyline(rim, Color("1a1020"), 2.4 * zoom, true)


## 원화의 자리 → 이 칸 안의 자리
func _at(x: float, y: float) -> Vector2:
	return Vector2(x - Yard.SEATS[_seat] + Yard.SPAN * 0.5, y + Yard.HEAD) * _k


func _foot() -> Vector2:
	return _at(Yard.SEATS[_seat], Yard.FOOT)


func _plaque() -> Rect2:
	var half := Yard.PLAQUE * _k * 0.5
	return Rect2(_at(Yard.SEATS[_seat], Yard.PLAQUE_Y) - half, half * 2.0)


func _layout() -> void:
	if size.x < 1.0:
		return
	_light.size = size
	_shine.size = size
	_front.size = size
	if _art is TextureRect:
		_art.size = (_art as TextureRect).texture.get_size() * TOWER * _k
		_art.pivot_offset = Vector2(_art.size.x * 0.5, SOLE * TOWER * _k)
	elif _art != null:
		_art.size = Vector2(Yard.SPAN * _k, 280.0 * _k + TowerAssembly.BOTTOM_MARGIN)
		_art.pivot_offset = Vector2(_art.size.x * 0.5, _art.size.y - TowerAssembly.BOTTOM_MARGIN)
		_measure.call_deferred()
	_pose()
	_letter()
	_light.queue_redraw()
	_shine.queue_redraw()


## 특별 타워는 부품 여러 장이다: 장마다 전체 키의 어디쯤인지 재어 빛이 한 몸처럼 오르게 한다
func _measure() -> void:
	var layers := _art.find_children("*", "TextureRect", true, false)
	var top := INF
	var sole := _art.size.y - TowerAssembly.BOTTOM_MARGIN
	for layer: TextureRect in layers:
		if layer.texture != null:
			top = minf(top, layer.position.y)
	var tall := maxf(1.0, sole - top)
	for layer: TextureRect in layers:
		var span := Vector2(sole - layer.position.y, sole - layer.position.y - layer.size.y) / tall
		if layer.material == null:
			layer.material = _paint(span)
		else:
			(layer.material as ShaderMaterial).set_shader_parameter("span", span)


## 명판의 두 줄: 메달 · 이름 / 금화 · 값. 두 줄 모두 한 묶음으로 가운데에 선다
func _letter() -> void:
	if title == null or size.x < 12.0:
		return
	var plaque := _plaque()
	var room := plaque.size.x - 36.0 * _k
	if price == null:
		_size(title, Yard.TEXT * _k)
		title.position = plaque.position
		title.size = plaque.size
		return
	var medal := (MEDAL_PX + 8.0) * _k if _medal.visible else 0.0
	var px := Yard.TEXT * _k
	_size(title, px)
	while px > HudKit.MIN_FONT and _wide(title) > room - medal:
		px -= 1.0
		_size(title, px)
	var word := minf(_wide(title), room - medal)
	var x := plaque.get_center().x - (medal + word) * 0.5
	var y := plaque.position.y + plaque.size.y * Yard.LINES.x
	_medal.size = Vector2.ONE * MEDAL_PX * _k
	_medal.position = Vector2(x, y - _medal.size.y * 0.5)
	title.position = Vector2(x + medal, y - 15.0)
	title.size = Vector2(word, 30.0)
	_size(price, Yard.VALUE * _k)
	price.size = Vector2(_wide(price), 34.0)
	price.position = Vector2(plaque.get_center().x - (price.size.x + _coin_px() + 7.0 * _k) * 0.5 + _coin_px() + 7.0 * _k, plaque.position.y + plaque.size.y * Yard.LINES.y - 17.0)
	_front.queue_redraw()


func _coin_px() -> float:
	return 28.0 * _k


static func _size(line: Label, px: float) -> void:
	line.add_theme_font_size_override("font_size", maxi(HudKit.MIN_FONT, roundi(px)))


static func _wide(line: Label) -> float:
	return ceilf(HudKit.text_width(line))


## 타워의 자세: 커짐 · 폴짝 · 눌림 · 내려옴
func _pose() -> void:
	if _art == null:
		return
	var up := sin(PI * clampf((_hop - 0.18) / 0.64, 0.0, 1.0))
	var squash := 0.10 * sin(PI * clampf(_hop / 0.18, 0.0, 1.0)) + 0.12 * sin(PI * clampf((_hop - 0.82) / 0.18, 0.0, 1.0)) + 0.09 * _sink
	_art.scale = Vector2(1.0 + squash * 0.7, 1.0 - squash) * lerpf(1.0, GROW, _grow)
	_art.position = _foot() - _art.pivot_offset + Vector2(0.0, (3.0 * _grow + 9.0 * _sink - 34.0 * up - 90.0 * _drop) * _k)


## 모은 골드의 몫 (1 이상 = 살 수 있다)
func save(share: float) -> void:
	_share = clampf(share, 0.0, 1.0)
	if not is_visible_in_tree():
		_filled = _share
		_light.queue_redraw()
	elif not is_equal_approx(_share, _filled):
		set_process(true)


## 불이 켜지고 꺼진다 (sec 0 = 바로)
func _wake(on: bool, sec: float) -> void:
	if _waking != null:
		_waking.kill()
	var to := 1.0 if on else 0.0
	if sec <= 0.0:
		_dawn(to)
		return
	_waking = create_tween()
	_waking.tween_method(_dawn, _awake, to, sec)


func _dawn(v: float) -> void:
	_awake = v
	for mat: ShaderMaterial in _paints:
		mat.set_shader_parameter("awake", v)


func _process(delta: float) -> void:
	if not is_equal_approx(_filled, _share):
		_filled = move_toward(_filled, _share, delta * FILL_SPEED)
		_light.queue_redraw()
	if _glow > 0.0:
		_t += delta
		_shine.queue_redraw()
	elif is_equal_approx(_filled, _share):
		set_process(false)


func refresh(short: bool, blocked: bool, chosen: bool) -> void:
	disabled = short or blocked
	var active := not disabled
	var selected := chosen and active
	if _initialized and selected == _selected and _lit == active and _affordable == (not short):
		return
	var news := _initialized and not short and not _affordable and is_visible_in_tree()
	if not _initialized or _affordable == short:
		_wake(not short, (WAKE_SEC if not short else 0.25) if _initialized and is_visible_in_tree() else 0.0)
	_initialized = true
	price.add_theme_color_override("font_color", PRICE_LOW if short else PRICE_OK)
	title.add_theme_color_override("font_color", READY if selected else (TEXT if not short else Color(TEXT, 0.62)))
	if _art != null:
		_art.modulate = Color.WHITE if active or short else Color(0.86, 0.87, 0.93)
	var changed := selected != _selected
	if disabled and _lit:
		_release()
	_selected = selected
	_lit = active
	_affordable = not short
	if changed:
		title.text = COPY.install() if selected else _caption
		_raise(selected)
	_letter()
	if news:
		hop()
	if news or (changed and selected):
		glint()


## 빛이 발치에서 꼭대기로 한 번 훑는다
func glint() -> void:
	if _flash != null:
		_flash.kill()
	_flash = create_tween()
	_flash.tween_method(func(v: float) -> void:
		for mat: ShaderMaterial in _paints:
			mat.set_shader_parameter("shine", v * Calm.light()), 1.0, 0.0, 0.55)


## 살 수 있게 된 순간: 폴짝 뛰었다가 먼지를 내며 선다
func hop() -> void:
	if _jump != null:
		_jump.kill()
	_jump = create_tween()
	_jump.tween_method(func(v: float) -> void:
		_hop = v
		_pose(), 0.0, 1.0, HOP_SEC)
	_puff(HOP_SEC * 0.82)


func _puff(delay: float) -> void:
	var cloud := create_tween()
	cloud.tween_method(func(v: float) -> void:
		_dust = v
		_front.queue_redraw(), 0.0, 1.0, DUST_SEC).set_delay(delay)


func _raise(picked: bool) -> void:
	if _rise != null:
		_rise.kill()
	set_process(true)
	_rise = create_tween().set_parallel(true)
	_rise.tween_method(func(v: float) -> void:
		_grow = v
		_pose(), _grow, 1.0 if picked else 0.0, 0.24).set_trans(Tween.TRANS_BACK if picked else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_rise.tween_method(func(v: float) -> void:
		_glow = v
		_light.queue_redraw()
		_shine.queue_redraw(), _glow, 1.0 if picked else 0.0, 0.18)


func _press_down() -> void:
	_sinking(1.0, 0.06)
	_puff(0.02)


func _release() -> void:
	_sinking(0.0, 0.16)


func _sinking(to: float, sec: float) -> void:
	if _press != null:
		_press.kill()
	_press = create_tween()
	_press.tween_method(func(v: float) -> void:
		_sink = v
		_pose()
		_light.queue_redraw(), _sink, to, sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## 묶음을 바꿨다: 위에서 차례로 내려앉는다
func enter(delay: float) -> void:
	if _reveal != null:
		_reveal.kill()
	_drop = 1.0
	modulate.a = 0.0
	_pose()
	_reveal = create_tween().set_parallel(true)
	_reveal.tween_method(func(v: float) -> void:
		_drop = v
		_pose(), 1.0, 0.0, 0.26).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_reveal.tween_property(self, "modulate:a", 1.0, 0.14).set_delay(delay)
	if _art != null:
		_puff(delay + 0.22)


## 받침 위: 눌린 받침 → 고른 받침의 금빛 테 → 타워의 그늘
func _draw_light() -> void:
	var mid := _at(Yard.SEATS[_seat], Yard.DISC)
	if _sink > 0.02:
		_draw_sunk(mid)
	if price == null:
		return
	_draw_rail(mid)
	if _glow > 0.0:
		_light.draw_colored_polygon(_oval(mid, RIM * _k).slice(1), Color(1.0, 0.84, 0.36, 0.55 * _glow))
		_light.draw_polyline(_oval(mid, RIM * _k), Color(1.0, 0.96, 0.78, _glow), 2.6, true)
	var shade := Vector2(84, 22) * _k
	_light.draw_texture_rect(GLOW, Rect2(_foot() - shade - Vector2(0.0, 9.0 * _k), shade * 2.0), false, Color(0.13, 0.07, 0.03, 0.78))


## 받침 앞 모서리에 박은 금선: 왼쪽에서 오른쪽으로, 모은 골드만큼
func _draw_rail(mid: Vector2) -> void:
	var rail := PackedVector2Array()
	for i: int in 33:
		rail.append(mid + Vector2.from_angle(PI * (1.0 - i / 32.0)) * (RIM + Vector2(2.0, 2.5)) * _k)
	_light.draw_polyline(rail, Color(0.18, 0.11, 0.06, 0.85), 8.0 * _k + 0.6, true)
	var upto := _filled * 32.0
	if upto < 0.3:
		return
	var gold := rail.slice(0, floori(upto) + 1)
	if upto > floorf(upto):
		gold.append(rail[floori(upto)].lerp(rail[mini(floori(upto) + 1, 32)], upto - floorf(upto)))
	if gold.size() < 2:
		return
	_light.draw_polyline(gold, Color("ffc83e"), 5.2 * _k, true)
	if _filled < 1.0:
		var tip := gold[gold.size() - 1]
		_light.draw_texture_rect(GLOW, Rect2(tip - Vector2.ONE * 17.0 * _k, Vector2.ONE * 34.0 * _k), false, Color(1.0, 0.86, 0.45, 0.85))
		_light.draw_circle(tip, 5.0 * _k, Color("fff3cf"), true, -1.0, true)


## 고른 타워 뒤로 오르는 빛기둥과 받침 둘레로 번지는 빛
func _draw_shine() -> void:
	if _glow <= 0.0 or price == null:
		return
	var mid := _at(Yard.SEATS[_seat], Yard.DISC)
	var beat := (0.88 + 0.12 * sin(_t * 4.2)) * _glow
	var pool := Vector2(168, 92) * _k
	_shine.draw_texture_rect(GLOW, Rect2(mid - pool, pool * 2.0), false, Color(1.0, 0.74, 0.26, 0.75 * beat))
	var low := mid.y + 4.0 * _k
	var top := mid.y - 345.0 * _k
	for side: float in [-1.0, 1.0]:
		var near := [Vector2(mid.x, low), Vector2(mid.x + side * 74.0 * _k, low), Vector2(mid.x + side * 98.0 * _k, top), Vector2(mid.x, top)]
		var far := [near[1], Vector2(mid.x + side * 98.0 * _k, low - 12.0 * _k), Vector2(mid.x + side * 134.0 * _k, top), near[2]]
		var lit := Color(1.0, 0.86, 0.46, 0.62 * beat)
		_shine.draw_polygon(PackedVector2Array(near), PackedColorArray([lit, lit, Color(lit, 0.0), Color(lit, 0.0)]))
		_shine.draw_polygon(PackedVector2Array(far), PackedColorArray([lit, Color(lit, 0.0), Color(lit, 0.0), Color(lit, 0.0)]))


## 받침의 윗면을 조금 아래에 다시 그려 꾹 내려앉아 보이게 한다
func _draw_sunk(mid: Vector2) -> void:
	_light.draw_colored_polygon(_oval(mid, RIM * _k).slice(1), Color(0.16, 0.11, 0.07, 0.85 * _sink))
	var shape := _oval(mid, (RIM - Vector2(2, 1)) * _k).slice(1)
	var uvs := PackedVector2Array()
	var heart := Vector2(Yard.SEATS[_seat], Yard.DISC)
	for i: int in shape.size():
		uvs.append((heart + (shape[i] - mid) / _k) / Yard.SIZE)
		shape[i].y += 7.0 * _sink * _k
	_light.draw_colored_polygon(shape, Color(0.92, 0.90, 0.88), uvs, Yard.ART)


static func _oval(mid: Vector2, r: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in 41:
		out.append(mid + Vector2.from_angle(TAU * i / 40.0) * r)
	return out


## 타워 앞: 명판 · 금화 · 화살표 · 먼지
func _draw_front() -> void:
	var plaque := _plaque()
	Yard.plate(_front, plaque.get_center(), _k, "wine" if _selected else "navy", Color.WHITE if price != null else Color(0.74, 0.74, 0.82))
	if price == null:
		return
	var coin := _coin_px()
	var mid := Vector2(price.position.x - coin * 0.5 - 7.0 * _k, plaque.position.y + plaque.size.y * Yard.LINES.y)
	_front.draw_texture_rect(COIN, Rect2(mid - Vector2.ONE * coin * 0.5, Vector2.ONE * coin), false, Color.WHITE if _affordable else Color(1, 1, 1, 0.55))
	if has_arrow():
		draw_edge(_front, _at(Yard.SEATS[_seat], Yard.DISC) + Yard.ARROW * _k, _edge > 1.0, 2.1 * _k)
	if _dust < 1.0:
		var foot := _foot()
		for i: int in 8:
			var side := (i - 3.5) / 3.5
			var spread := lerpf(46.0, 104.0, 1.0 - pow(1.0 - _dust, 2.0))
			var at := foot + Vector2(side * spread, 10.0 * (1.0 - side * side) - 16.0 * _dust) * _k
			var r := lerpf(12.0, 27.0, _dust) * (0.8 + 0.4 * absf(sin(i * 2.4))) * _k
			_front.draw_texture_rect(GLOW, Rect2(at - Vector2(r, r * 0.8) * 1.6, Vector2(r, r * 0.8) * 3.2), false, Color(0.96, 0.89, 0.74, 0.62 * (1.0 - _dust)))
