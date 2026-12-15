## 도감의 상세와 목록은 같은 축소본을 공유한다. 원본은 확대할 때만 불러온다.
extends Control

const ROOT := "res://art/collection/"
const GOLD := Color("ffda68")
const LIGHT := preload("res://art/gacha/spark_dot.png")
## 카드용 408×612 원화에서 양 눈의 중심. 카드 높이가 바뀌어도 이름표 위에 얼굴을 둔다.
const EYES := {
	"swordsman": Vector2(214, 154), "mage": Vector2(201, 164),
	"knight": Vector2(208, 134), "berserker": Vector2(214, 154),
	"lancer": Vector2(230, 175), "paladin": Vector2(202, 168),
	"assassin": Vector2(228, 155), "priest": Vector2(205, 167),
	"warlock": Vector2(215, 155), "frost_witch": Vector2(198, 166),
	"druid": Vector2(201, 160), "pyromancer": Vector2(195, 157),
}

var thumbnail := false
var texture: Texture2D
var tint := Color.WHITE
var hero := ""
var focused := false
var dim := false
var _original := false
var _frame: StyleBoxTexture
var _pending := ""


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


func display(id: String) -> void:
	if id == hero:
		return
	hero = id
	var path := ROOT + "cards/" + id + ".jpg"
	if _pending == path:
		texture = ResourceLoader.load_threaded_get(path) as Texture2D
		_pending = ""
	else:
		texture = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_original = texture != null
	if not _original:
		texture = HeroLook.portrait(id)
	tint = TowerPage.RARITY_COLORS.get(Enhance.rarity("character", id), GOLD)
	queue_redraw()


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
		var src := texture.get_size()
		if _original:
			var span := inner.size * minf(src.x / inner.size.x, src.y / inner.size.y)
			var start := Vector2((src.x - span.x) * 0.5, (src.y - span.y) * 0.1)
			if thumbnail:
				span *= 0.68
				var eyes: Vector2 = EYES.get(hero, Vector2(204, 160))
				start = (eyes * src / Vector2(408, 612) - span * Vector2(0.5, 0.44)).clamp(Vector2.ZERO, src - span)
			draw_texture_rect_region(texture, inner, Rect2(start, span), tone)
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
