## 결과 창 왼쪽의 큰 그림 (가로 화면, HudModal.staged 가 끼운다): 출전한 용사의 카드 원화, 레이드에서 지면 잿불룡.
## 이기면 그림이 살짝 다가오며 빛이 한 번 지나가고, 지면 용사의 빛을 낮춘다. 전투가 멈춘 동안에도 움직인다.
extends Control

const Artwork := preload("res://game/app/pages/collection_art.gd")
const LateArt := preload("res://game/ui/late_art.gd")
const Trim := preload("res://game/ui/side_trim.gd")
const DRAGON := "res://art/raid/victor.jpg"
const RIM := 9.0
const FRAME_SCALE := 0.17
const APPROACH := 1.07
const APPROACH_SEC := 0.7
const SHEEN_SEC := 0.9
const SHEEN_WAIT := 0.35
const SHEEN_WIDTH := 0.34
const SHEEN := Color(1.0, 0.97, 0.84, 0.42)

var _art: Artwork
var _window := Control.new()
var _over := Control.new()
var _frame: StyleBoxTexture
var _tone := Color.WHITE
var _sheen := -1.0
var _hero := ""


## hero = 용사 id (빈 글자 = 잿불룡). won = 이겼다
func _init(hero: String, won: bool, tone: Color) -> void:
	_hero = hero
	_tone = tone
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_window.clip_contents = true
	_over.draw.connect(_draw_over)
	for layer: Control in [_window, _over]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(RIM) if layer == _window else 0)
	var picture := _dragon() if hero == "" else _portrait(hero, won)
	_window.add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture.resized.connect(func() -> void: picture.pivot_offset = picture.size * Vector2(0.5, 0.3))
	if StoryArt.tex("frame_map") != null:
		_frame = StyleBoxTexture.new()
		_frame.texture = StoryArt.tex("frame_map")
		_frame.set_texture_margin_all(float(StoryArt.meta("frame_map").get("corner", 198)))
		_frame.draw_center = false
	ready.connect(_enter.bind(picture, won or hero == ""))


func _exit_tree() -> void:
	if _hero != "":
		LateArt.drop(Artwork.ROOT + _hero + ".png")


func _portrait(hero: String, won: bool) -> Control:
	_art = Artwork.new()
	_art.sharp = true
	_art.display(hero)
	_art.mark(false, not won)
	return _art


static func _dragon() -> Control:
	var picture := TextureRect.new()
	picture.texture = load(DRAGON) as Texture2D
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture


func _enter(picture: Control, bright: bool) -> void:
	var tween := create_tween().set_parallel().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale()
	tween.tween_property(picture, "scale", Vector2.ONE, APPROACH_SEC).from(Vector2.ONE * APPROACH).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if bright:
		tween.tween_method(_move_sheen, 0.0, 1.0, SHEEN_SEC).set_delay(SHEEN_WAIT).set_trans(Tween.TRANS_SINE)


func _move_sheen(t: float) -> void:
	_sheen = t if t < 1.0 else -1.0
	_over.queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	Trim._shadow(self, r.grow(-3.0), 8, 16, 0.6)
	draw_rect(r, Color("0a1122"))


func _draw_over() -> void:
	var r := Rect2(Vector2.ZERO, _over.size)
	if _sheen >= 0.0:
		_draw_sheen(r.grow(-RIM))
	_over.draw_rect(r.grow(-RIM + 1.0), Color(_tone, 0.5), false, 2.0)
	if _frame == null:
		_over.draw_rect(r.grow(-2.0), HudKit.GOLD_COLOR, false, 4.0)
		return
	_over.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * FRAME_SCALE)
	_over.draw_style_box(_frame, Rect2(Vector2.ZERO, _over.size / FRAME_SCALE))
	_over.draw_set_transform(Vector2.ZERO)


## 비스듬한 빛 띠: 그림 밖으로 나간 부분은 잘라 그린다
func _draw_sheen(area: Rect2) -> void:
	var wide := area.size.x * SHEEN_WIDTH
	var x := area.position.x + lerpf(-area.size.x * 0.9, area.size.x * 1.1, _sheen)
	var lean := area.size.x * 0.45
	var screen := PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])
	for step: int in 4:
		var half := wide * (1.0 - step * 0.24) * 0.5
		var strip := PackedVector2Array([Vector2(x + lean - half, area.position.y), Vector2(x + lean + half, area.position.y),
				Vector2(x + half, area.end.y), Vector2(x - half, area.end.y)])
		for piece: PackedVector2Array in Geometry2D.intersect_polygons(strip, screen):
			if Geometry2D.triangulate_polygon(piece).is_empty():
				continue
			_over.draw_colored_polygon(piece, Color(SHEEN, SHEEN.a * 0.25 * sin(_sheen * PI)))
