## 도감의 상세와 목록은 같은 축소본을 공유한다. 원본은 확대할 때만 불러온다.
extends Control

const ROOT := "res://art/collection/"
const GOLD := Color("ffda68")
const PAPER := Color("fedf92")
const EDGE_OVERLAP := 3.0
const LIGHT := preload("res://art/gacha/spark_dot.png")
## 살아 움직이는 카드: 프레임 시트의 칸 수 · 프레임 수 · 초당 장수 (tools/art/live_card.py)
const LIVE := "res://data/config/live_cards.json"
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


## 잘림 경계와 그림 끝이 서로 다른 픽셀에 반올림돼도 마지막 열이 비치지 않게, 바깥 패널에서 경계 양쪽을 덮는다.
static func blend_into_paper(detail: Control, holder: Control, width: float) -> void:
	var fade := GradientTexture1D.new()
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([Color(PAPER, 0.0), PAPER, PAPER])
	fade.gradient.offsets = PackedFloat32Array([0.0, (width - EDGE_OVERLAP) / (width + EDGE_OVERLAP), 1.0])
	var seam := TextureRect.new()
	seam.texture = fade
	seam.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	seam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShopSkin.place(detail, seam, holder.offset_right - width, holder.offset_top,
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
	set_process(not _live.is_empty())
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if thumbnail and StoryArt.tex("frame_map") != null:
		_frame = StyleBoxTexture.new()
		_frame.texture = StoryArt.tex("frame_map")
		_frame.set_texture_margin_all(float(StoryArt.meta("frame_map").get("corner", 198)))
		_frame.draw_center = false


func prepare(id: String) -> void:
	var path := ROOT + "cards/" + id + ".jpg"
	if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
		_pending = path


func _exit_tree() -> void:
	if _pending != "":
		ResourceLoader.load_threaded_get(_pending)
		_pending = ""


func display(id: String, prepared: Texture2D = null) -> void:
	if id == hero:
		return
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
	set_process(not _live.is_empty())


func is_live() -> bool:
	return not _live.is_empty()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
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
	draw_rect(rect, Color("111931"))
	if texture != null:
		var picture := _picture()
		var area: Rect2 = picture[1]
		var src := area.size
		if _original:
			var span := inner.size * minf(src.x / inner.size.x, src.y / inner.size.y)
			var start := Vector2((src.x - span.x) * 0.5, (src.y - span.y) * 0.1)
			if thumbnail:
				span *= 0.68
				var eyes: Vector2 = EYES.get(hero, Vector2(204, 160))
				start = (eyes * src / Vector2(408, 612) - span * Vector2(0.5, 0.44)).clamp(Vector2.ZERO, src - span)
			draw_texture_rect_region(picture[0] as Texture2D, inner, Rect2(area.position + start, span), tone)
		else:
			var extent := src * minf(inner.size.x / src.x, inner.size.y / src.y)
			draw_texture_rect(texture, Rect2(inner.get_center() - extent * 0.5, extent), false, tone)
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
