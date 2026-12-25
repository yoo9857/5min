## 용사 픽업은 도감 원화를 크게, 단조와 발굴은 전용 배너에 실제 픽업을 메달로 겹친다.
extends Control

const SummonSkin := preload("res://game/app/pages/summon_skin.gd")
const GLOW := preload("res://art/gacha/spark_dot.png")
const STAR := preload("res://art/gacha/spark_star.png")
const GOLD := Color("ffcd70")
const LIGHT := Color("fff5c7")
const INK := Color("090f20")
const Action := preload("res://game/app/pages/summon_action.gd")
const Trim := preload("res://game/app/pages/summon_trim.gd")

## 낮은 화면에서 둘이 나란히 선 칸의 폭: 이보다 좁으면 글이 그림 위까지 쓴다
const NARROW := 420.0
var pool := ""
var _hero := false
var _featured := ""
var _tone := Color.WHITE
var _painting: Texture2D
var _pickup: Texture2D
var _portraits: Array[Texture2D] = []
var _eyes: Array[Vector2] = []
var _action: Action
var _button: Button
var _up: Label
var _pity: Label
var _track: ProgressBar
var _title: Label
var _info := VBoxContainer.new()
## 가로로 긴 칸(가로 화면): 단조 · 발굴도 용사 칸처럼 왼쪽 글, 오른쪽 그림
var _broad := false
var roomy := false:
	set(value):
		roomy = value
		_lay()


func setup(button: Button, id: String) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pool = id
	_hero = pool == "character"
	_tone = GachaStage.POOL_COLORS[id]
	_button = button
	button.draw.connect(queue_redraw)
	var title_px := 39 if _hero else 28
	var title := ShopSkin.text(T.t("gacha.title." + pool), title_px, ShopSkin.IVORY)
	title.add_theme_constant_override("outline_size", 5)
	title.add_theme_color_override("font_outline_color", Color("0a0d1fde"))
	ShopSkin.fit(title, title_px)
	_title = title
	add_child(title)
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info.alignment = BoxContainer.ALIGNMENT_CENTER
	_info.add_theme_constant_override("separation", 1)
	add_child(_info)
	_up = ShopSkin.text("", 20)
	_up.resized.connect(_fit_pickup)
	_info.add_child(_up)
	_pity = ShopSkin.text("", 19, ShopSkin.MUTED)
	ShopSkin.fit(_pity, 19)
	_info.add_child(_pity)
	_track = ProgressBar.new()
	_track.show_percentage = false
	_track.custom_minimum_size.y = 5
	_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track.add_theme_stylebox_override("background", UiTheme.box(Color("090f1d"), Color.TRANSPARENT, 0, 0, 3))
	_track.add_theme_stylebox_override("fill", UiTheme.box(_tone, Color.TRANSPARENT, 0, 0, 3))
	_info.add_child(_track)
	_action = Action.new(button, Action.Role.CARD if _hero else Action.Role.PAIR)
	add_child(_action)
	resized.connect(_lay)
	_lay()


func _lay() -> void:
	_broad = not _hero and size.x > size.y * 1.8
	var x := 21 if _hero or _broad else 18
	if _hero or _broad:
		var reach := minf(314.0, size.x * (0.56 if size.x > NARROW else 0.75)) if size.x > 0 else 314.0
		var head := 8 if roomy else 2
		ShopSkin.pin(_title, 28, head, reach, head + 50, Rect2())
		ShopSkin.pin(_info, 30, head + 44, reach - 5, -Trim.LINK_HEIGHT - 15, Rect2(0, 0, 0, 1))
	else:
		ShopSkin.pin(_title, 17, 10, -84, 54, Rect2(0, 0, 1, 0))
		ShopSkin.pin(_info, 19, -Trim.LINK_HEIGHT - 78, -19, -Trim.LINK_HEIGHT - 15, Rect2(0, 1, 1, 0))
	ShopSkin.pin(_action, x, -Trim.LINK_HEIGHT - 12, x + Trim.LINK_WIDTH, -12, Rect2(0, 1, 0, 0))
	queue_redraw()


func _fit_pickup() -> void:
	if _up.size.x > 0 and not _up.text.is_empty():
		var font := _up.get_theme_font("font")
		var px := 23 if _hero and size.y >= 195 else 20
		while px > 14 and font.get_string_size(_up.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > _up.size.x:
			px -= 1
		if _up.get_theme_font_size("font_size") != px:
			_up.add_theme_font_size_override("font_size", px)


func display(banner: Texture2D, item: String, boosted: bool, highlight: Color) -> void:
	if _featured != item or _painting == null:
		_featured = item
		_set_art(banner, item)
	_up.visible = boosted
	_up.text = T.t("gacha.pickup.line", [Gacha.item_name(pool, item)]) if boosted else ""
	_up.add_theme_color_override("font_color", highlight)
	_fit_pickup()
	var limit := Gacha.pity_limit(pool)
	var left := Gacha.pity_left(pool)
	_pity.visible = limit > 0
	_pity.text = T.t("gacha.pity", [TowerPage.rarity_name(Gacha.top_rarity(pool)), left]) if limit > 0 else ""
	ShopSkin.fit_now(_pity, 19)
	_track.max_value = maxi(1, limit)
	_track.value = limit - left
	_track.visible = limit > 0 and _track.value > 0 and not _hero
	_action.display(pool, 1)
	queue_redraw()


func _set_art(banner: Texture2D, item: String) -> void:
	_eyes.clear()
	_portraits.clear()
	if _hero:
		for row: Dictionary in Gacha.rates(pool):
			var id := str(row["item"])
			if id == item:
				continue
			var picture := SummonSkin.portrait(id)
			if picture != null:
				_portraits.append(picture)
				_eyes.append(SummonSkin.eyes(id))
			if _portraits.size() == 3:
				break
	_painting = banner
	_pickup = Gacha.item_texture(pool, item) if item != "" else null


func _draw() -> void:
	if size.x < 150 or size.y < 120:
		return
	var hover := _button.get_draw_mode() == BaseButton.DRAW_HOVER
	var pressed := _button.get_draw_mode() == BaseButton.DRAW_PRESSED
	var rim := LIGHT if hover or pressed else GOLD.lerp(_tone, 0.35)
	SummonSkin.border(self)
	var fill := Rect2(Vector2.ZERO, size).grow(-6)
	var dusk := Color("121532").lerp(_tone, 0.06)
	_plate(fill, 10, dusk, INK)
	_draw_art(fill, dusk)
	if hover:
		_plate(fill, 10, Color("fff8bc20"), Color.TRANSPARENT)
	var spot := Vector2(size.x - 44, size.y - 45) if _hero or _broad else Vector2(size.x - 41, 40)
	_medallion(spot, rim)
	if pressed:
		_plate(fill, 10, Color("000d2740"), Color("000d2760"))


func _corners(r: Rect2, cut: float) -> PackedVector2Array:
	var a := r.position
	var b := r.end
	return PackedVector2Array([a + Vector2(cut, 0), Vector2(b.x - cut, a.y),
			Vector2(b.x, a.y + cut), b - Vector2(0, cut), b - Vector2(cut, 0),
			Vector2(a.x + cut, b.y), Vector2(a.x, b.y - cut), a + Vector2(0, cut)])


func _plate(r: Rect2, cut: float, top: Color, low: Color) -> void:
	draw_polygon(_corners(r, cut), PackedColorArray([top, top, top, low, low, low, low, top]))


## 시즌 주인공 외에도 실제 소환 가능한 세 명을 눈높이에 맞춰 진열한다.
func _lineup(r: Rect2) -> void:
	var w := r.size.x
	var h := r.size.y
	for i: int in 3:
		var a := r.position + Vector2(w * (0.47 + 0.176 * i), 0)
		var b := a + Vector2(w * 0.176, 0)
		var d := a + Vector2(-w * 0.078, h)
		var c := b + Vector2(-w * 0.078, h)
		if i == 2:
			b.x = r.end.x - 1
			c.x = b.x
		var points := PackedVector2Array([a, b, c, d])
		if i == 2:
			points = PackedVector2Array([a, b - Vector2(10, 0), b + Vector2(0, 10), c - Vector2(0, 10), c - Vector2(10, 0), d])
		var tex := _portraits[i]
		var unit := maxf(w / 1060.0, h / 410.0)
		var target := a.lerp(d, 0.41) + Vector2(w * 0.093, 0)
		var uv := PackedVector2Array()
		for point: Vector2 in points:
			uv.append((_eyes[i] + (point - target) / (Vector2(408, 612) * unit)).clamp(Vector2.ZERO, Vector2.ONE))
		draw_polygon(points, PackedColorArray([Color.WHITE]), uv, tex)
		draw_line(a, d, INK, 5, true)
		draw_line(a, d, GOLD, 1.8, true)
		draw_texture_rect(STAR, Rect2(a.lerp(d, 0.17 + i * 0.24) - Vector2(18, 12), Vector2(36, 24)), false, LIGHT)
	if roomy:
		SummonSkin.vignette(self, Rect2(r.position + Vector2(w * 0.16, 0), Vector2(w * 0.23 + 1, h)), Color(INK, 0), INK, true)
	SummonSkin.vignette(self, Rect2(r.position + Vector2(w * 0.39, 0), Vector2(w * 0.14, h)), INK, Color(INK, 0), true)
	_plate(Rect2(r.position + Vector2(0, h * 0.57), Vector2(w, h * 0.43)), 10, Color(INK, 0), Color(INK, 0.69))
	draw_texture_rect(GLOW, Rect2(3, 0, 363, 170), false, Color(_tone, 0.13))


func _draw_art(r: Rect2, dusk: Color) -> void:
	if _hero and _portraits.size() == 3:
		_lineup(r)
		return
	if _painting == null:
		return
	var full := _painting.get_size()
	var target := r
	var center := Vector2(0.70, 0.5)
	var span := target.size * minf(full.x / target.size.x, full.y / target.size.y)
	var start := (center * full - span * Vector2(0.50, 0.45)).clamp(Vector2.ZERO, full - span)
	var points := _corners(target, 10)
	var uv := PackedVector2Array()
	for v: Vector2 in points:
		uv.append((start + (v - target.position) / target.size * span) / full)
	draw_polygon(points, PackedColorArray([Color.WHITE]), uv, _painting)
	if _hero or _broad:
		var a := Vector2(target.position.x - 2, r.position.y)
		var b := Vector2(r.position.x + r.size.x * 0.61, r.end.y)
		draw_polygon(PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]),
				PackedColorArray([dusk, Color(dusk, 0), Color(INK, 0), INK]))
		draw_texture_rect(GLOW, Rect2(3, 0, 363, 170), false, Color(_tone, 0.13))
	else:
		var cap := Rect2(r.position, Vector2(r.size.x, 84))
		_plate(cap, 10, Color(INK, 0.85), Color(INK, 0))
		var foot := Rect2(Vector2(r.position.x, r.end.y - 151), Vector2(r.size.x, 151))
		_plate(foot, 10, Color(INK, 0), Color(INK, 1))
		_plate(foot, 10, Color(INK, 0), Color(INK, 0.96))


func _medallion(at: Vector2, rim: Color) -> void:
	if _pickup == null:
		return
	var radius := 31.0 if _hero else 24.0
	draw_circle(at, radius + 3, INK, true, -1, true)
	draw_circle(at, radius + 1, rim, true, -1, true)
	draw_circle(at, radius - 2, Color("14223f"), true, -1, true)
	draw_arc(at, radius, 1.1 * PI, 1.8 * PI, 22, LIGHT, 2.2, true)
	draw_texture_rect(GLOW, Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2), false, Color(_tone, 0.86))
	var full := _pickup.get_size()
	var extent := full * radius * (1.83 if _hero else 1.66) / maxf(full.x, full.y)
	draw_texture_rect(_pickup, Rect2(at - extent * 0.5, extent), false)
	draw_texture_rect(STAR, Rect2(at + Vector2(0.68, -0.71) * radius - Vector2.ONE * 16, Vector2.ONE * 32), false, LIGHT)
