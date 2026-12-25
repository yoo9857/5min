## 도감의 상세와 목록은 같은 축소본을 공유한다. 원본은 확대할 때만 불러온다.
extends Control

const ROOT := "res://art/collection/"
const GOLD := Color("ffda68")
const PAPER := Color("fedf92")
const EDGE_OVERLAP := 3.0
const LIGHT := preload("res://art/gacha/spark_dot.png")
## 물감이 번져 새 그림이 다 드러나는 시간
const MELT_SEC := 0.75
## 살아 움직이는 카드: 프레임 시트의 칸 수 · 프레임 수 · 초당 장수 (tools/art/live_card.py)
const LIVE := "res://data/config/live_cards.json"
const Album := preload("res://game/app/pages/collection_album.gd")
const LateArt := preload("res://game/ui/late_art.gd")
const Background := preload("res://core/background.gd")
## 카드용 408×612 원화에서 양 눈의 중심. 카드 높이가 바뀌어도 이름표 위에 얼굴을 둔다.
const EYES := {
	"swordsman": Vector2(215, 100), "mage": Vector2(216, 176),
	"knight": Vector2(200, 174), "berserker": Vector2(197, 122),
	"lancer": Vector2(230, 175), "paladin": Vector2(239, 173),
	"assassin": Vector2(240, 192), "priest": Vector2(206, 168),
	"warlock": Vector2(222, 217), "frost_witch": Vector2(198, 166),
	"druid": Vector2(201, 160), "pyromancer": Vector2(245, 253),
	"bellkeeper": Vector2(256, 155),
	"archivist": Vector2(183, 256),
}

static var _live_cards: Dictionary = {}

var thumbnail := false
## 가로 화면의 도감 칸: 책에 인쇄한 작은 삽화 (이름은 그림 아래 종이에)
var pasted := false:
	set(value):
		pasted = value
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if value else CanvasItem.TEXTURE_FILTER_LINEAR
		queue_redraw()
## 가로 화면처럼 크게 걸 때: 축소본을 먼저 보이고 원본을 뒤에서 읽어 바꿔 끼운다
var sharp := false
var _waits := false
var texture: Texture2D
var tint := Color.WHITE
var hero := ""
var focused := false
var dim := false
var _original := false
var _frame: StyleBoxTexture
var _pending := ""
var _live: Dictionary = {}
var _live_t := 0.0
var _live_frame := 0
var _melt := 1.0


## 잘림 경계와 그림 끝이 서로 다른 픽셀에 반올림돼도 마지막 열이 비치지 않게, 바깥 패널에서 경계 양쪽을 덮는다.
static func blend_into_paper(detail: Control, holder: Control, width: float) -> TextureRect:
	var fade := GradientTexture1D.new()
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([Color(PAPER, 0.0), PAPER, PAPER])
	fade.gradient.offsets = PackedFloat32Array([0.0, (width - EDGE_OVERLAP) / (width + EDGE_OVERLAP), 1.0])
	var seam := TextureRect.new()
	seam.texture = fade
	seam.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	seam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.add_child(seam)
	follow_edge(seam, holder, width)
	return seam


static func follow_edge(seam: Control, holder: Control, width: float) -> void:
	ShopSkin.pin(seam, holder.offset_right - width, holder.offset_top,
			holder.offset_right + EDGE_OVERLAP, holder.offset_bottom, Rect2(holder.anchor_right, 0, 0, 1))


static func full(id: String) -> Texture2D:
	var path := ROOT + id + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## 상단 출전 초상도 도감 카드의 눈 위치와 같은 축소본을 쓴다.
static func avatar(id: String) -> Texture2D:
	var path := ROOT + "cards/" + id + ".jpg"
	if not ResourceLoader.exists(path):
		return HeroLook.face(id, 150.0, 0.52)
	var crop := AtlasTexture.new()
	crop.atlas = load(path) as Texture2D
	var eyes: Vector2 = EYES.get(id, Vector2(204, 160))
	var scale_px := crop.atlas.get_width() / 408.0
	crop.region = Rect2((eyes - Vector2(81, 81)) * scale_px, Vector2.ONE * 162 * scale_px)
	return crop


func _ready() -> void:
	_awake()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if thumbnail and StoryArt.tex("frame_map") != null:
		_frame = StyleBoxTexture.new()
		_frame.texture = StoryArt.tex("frame_map")
		_frame.set_texture_margin_all(float(StoryArt.meta("frame_map").get("corner", 198)))
		_frame.draw_center = false


func prepare(id: String) -> void:
	var path := ROOT + "cards/" + id + ".jpg"
	if ResourceLoader.exists(path) and Background.read(path, "Texture2D") == OK:
		_pending = path


func _exit_tree() -> void:
	if _pending != "":
		ResourceLoader.load_threaded_get(_pending)
		_pending = ""


func display(id: String, prepared: Texture2D = null) -> void:
	if id == hero:
		return
	if _waits:
		LateArt.drop(ROOT + hero + ".png")
	hero = id
	var path := ROOT + "cards/" + id + ".jpg"
	if prepared != null:
		texture = prepared
	elif _pending == path:
		texture = ResourceLoader.load_threaded_get(path) as Texture2D
		_pending = ""
	else:
		texture = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_original = texture != null
	if not _original:
		texture = HeroLook.portrait(id)
	tint = TowerPage.RARITY_COLORS.get(Enhance.rarity("character", id), GOLD)
	_load_live(id)
	queue_redraw()


## 큰 그림(상세)에서만, 시트가 있는 용사만 움직인다. 목록의 작은 카드는 멈춘 그림 그대로 — 시트는 다른 용사를 보면 풀린다.
func _load_live(id: String) -> void:
	_live = {}
	_live_t = 0.0
	_live_frame = 0
	var path := ROOT + "live/" + id + ".jpg"
	if not thumbnail:
		if _live_cards.is_empty():
			_live_cards = JsonIO.read(LIVE).get("data", {})
		var card: Dictionary = _live_cards.get(id, {})
		if not card.is_empty() and ResourceLoader.exists(path):
			_live = card.duplicate()
			_live["sheet"] = load(path) as Texture2D
	_waits = sharp and _original and not thumbnail and _live.is_empty()
	_awake()


## 책에 인쇄한 그림을 바꾸기 직전: 지금 보이는 것을 물감에 맡겨 둔다 (번지던 중이면 그 앞의 것까지)
func keep() -> void:
	var paint := material as ShaderMaterial
	if paint == null or texture == null or not _original:
		return
	paint.set_shader_parameter("has_older", 0.0)
	if _melt < 1.0 and float(paint.get_shader_parameter("has_before")) > 0.5:
		for key: String in ["", "_uv"]:
			paint.set_shader_parameter("older" + key, paint.get_shader_parameter("before" + key))
		paint.set_shader_parameter("older_bloom", smoothstep(0.0, 1.0, _melt))
		paint.set_shader_parameter("has_older", 1.0)
	var picture := _picture()
	var sheet := (picture[0] as Texture2D).get_size()
	var cut := _cut(picture[1], size)
	paint.set_shader_parameter("before", picture[0])
	paint.set_shader_parameter("before_uv", Vector4(cut.position.x / sheet.x, cut.position.y / sheet.y, cut.size.x / sheet.x, cut.size.y / sheet.y))
	paint.set_shader_parameter("has_before", 1.0)


## 새 그림이 얼굴부터 번지며 앞 그림을 덮는다. 한 프레임이 길어져도 물감은 건너뛰지 않는다
func melt() -> void:
	_melt = 0.0
	_soak(0.0)
	_awake()


func _soak(delta: float) -> void:
	var paint := material as ShaderMaterial
	_melt = minf(1.0, _melt + minf(delta, 1.0 / 30.0) / MELT_SEC)
	if paint == null:
		_melt = 1.0
		return
	paint.set_shader_parameter("bloom", smoothstep(0.0, 1.0, _melt))
	if _melt >= 1.0:
		for key: String in ["before", "older"]:
			paint.set_shader_parameter(key, null)
			paint.set_shader_parameter("has_" + key, 0.0)


func _awake() -> void:
	set_process(_waits or not _live.is_empty() or _melt < 1.0)


## 칸에 맞춰 보이는 부분 (비를 지키고 넘치는 쪽을 자른다, 위쪽을 더 남긴다)
func _cut(area: Rect2, room: Vector2) -> Rect2:
	var span := room * minf(area.size.x / room.x, area.size.y / room.y)
	return Rect2(area.position + (area.size - span) * Vector2(0.5, 0.1), span)


## 화면을 돌렸을 때: 지금 용사부터 원본(가로) · 축소본(세로)으로 다시 건다
func sharpen(on: bool) -> void:
	if sharp == on:
		return
	sharp = on
	var id := hero
	if id != "":
		if _waits:
			LateArt.drop(ROOT + id + ".png")
			_waits = false
		hero = ""
		display(id)


func _take_original() -> void:
	var path := ROOT + hero + ".png"
	var full_size := LateArt.take(path)
	if full_size != null:
		texture = full_size
		queue_redraw()
	if not LateArt.waiting(path):
		_waits = false
		_awake()


func is_live() -> bool:
	return not _live.is_empty()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _melt < 1.0:
		_soak(delta)
	if _waits:
		_take_original()
		return
	if _live.is_empty():
		return
	_live_t += delta
	var now := int(_live_t * float(_live["fps"])) % int(_live["frames"])
	if now != _live_frame:
		_live_frame = now
		queue_redraw()


## 지금 그릴 그림과 그 안의 영역 (움직이는 카드면 시트의 한 칸)
func _picture() -> Array:
	if _live.is_empty():
		return [texture, Rect2(Vector2.ZERO, texture.get_size())]
	var sheet: Texture2D = _live["sheet"]
	var columns := int(_live["columns"])
	var rows := ceilf(float(_live["frames"]) / columns)
	var cell := sheet.get_size() / Vector2(columns, rows)
	return [sheet, Rect2(Vector2(_live_frame % columns, floorf(float(_live_frame) / columns)) * cell, cell)]


func mark(active: bool, locked: bool) -> void:
	if focused == active and dim == locked:
		return
	focused = active
	dim = locked
	queue_redraw()


func _draw() -> void:
	if size.x < 8 or size.y < 8:
		return
	var rect := Rect2(Vector2.ZERO, size)
	var inner := rect.grow(-3.0) if thumbnail else rect
	var tone := Color("858599") if dim else Color.WHITE
	if pasted:
		inner = rect
		tone = Color("a79a8c") if dim else Color.WHITE if focused else Color("f3ebe0")
	elif not sharp:
		draw_rect(rect, Color("111931"))
	if texture != null:
		var picture := _picture()
		var area: Rect2 = picture[1]
		var src := area.size
		if _original:
			var cut := _cut(area, inner.size)
			if thumbnail:
				var span := cut.size * 0.68
				var eyes: Vector2 = EYES.get(hero, Vector2(204, 160))
				cut = Rect2(area.position + (eyes * src / Vector2(408, 612) - span * Vector2(0.5, 0.44)).clamp(Vector2.ZERO, src - span), span)
			draw_texture_rect_region(picture[0] as Texture2D, inner, cut, tone)
		else:
			var extent := src * minf(inner.size.x / src.x, inner.size.y / src.y)
			draw_texture_rect(texture, Rect2(inner.get_center() - extent * 0.5, extent), false, tone)
	if pasted:
		if dim:
			_lock()
		return
	if sharp and not thumbnail:
		return
	var top := inner.end.y - (48.0 if thumbnail else 112.0)
	var dark := Color("060b1bfa")
	draw_polygon(PackedVector2Array([Vector2(inner.position.x, top), Vector2(inner.end.x, top), inner.end, Vector2(inner.position.x, inner.end.y)]),
			PackedColorArray([Color(dark, 0), Color(dark, 0), dark, dark]))
	if not thumbnail:
		return
	var rim := GOLD if focused else tint.lerp(Color("29364d"), 0.58 if dim else 0.23)
	draw_rect(rect.grow(-1.5), rim, false, 3.0)
	if focused:
		draw_rect(rect.grow(-4), GOLD, false, 5.5)
		var bar := Rect2(4, size.y - 34, size.x - 8, 30)
		draw_polygon(PackedVector2Array([bar.position, Vector2(bar.end.x, bar.position.y), bar.end, Vector2(bar.position.x, bar.end.y)]),
				PackedColorArray([Color("fff2b0"), Color("fff2b0"), Color("f9af42"), Color("f9af42")]))
		draw_line(bar.position, Vector2(bar.end.x, bar.position.y), Color("ffffde"), 1.5)
		if _frame != null:
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * 0.095)
			draw_style_box(_frame, Rect2(Vector2.ZERO, size / 0.095))
			draw_set_transform(Vector2.ZERO)
		draw_texture_rect(LIGHT, Rect2(size.x * 0.15, -3, size.x * 0.7, 16), false, GOLD)
	else:
		for x: float in [-1.0, 1.0]:
			for y: float in [-1.0, 1.0]:
				draw_set_transform(Vector2(0.0 if x > 0 else size.x, 0.0 if y > 0 else size.y), 0, Vector2(x, y))
				draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(15, 0), Vector2(5, 5), Vector2(0, 15)]),
						PackedColorArray([Color("fff4ce"), rim, rim.darkened(0.45), rim]))
				draw_set_transform(Vector2.ZERO)
	if dim:
		_lock()


func _lock() -> void:
	var at := Vector2(21, 21)
	draw_circle(at, 15, Color("101728ed"))
	draw_arc(at, 5, PI, TAU, 12, Color("fff1ce"), 2.8, true)
	draw_rect(Rect2(at - Vector2(8, 1), Vector2(16, 11)), Color("ffda88"))
	draw_circle(at + Vector2(0, 4), 2, Color("593815"))
