## 「가이드북에 새 장이 열렸어요」: 톱니바퀴에서 내려온 종이 쪽지. 누르면 그 장이 펴지고, 그냥 두면 톱니바퀴 속으로 돌아가 붉은 점만 남는다 (책이 어디 있는지 움직임으로 알려 준다).
extends Button

signal picked(chapter: String)

const Kit := preload("res://game/app/guide/book/guide_kit.gd")
const SPAN := Vector2(392, 92)
const WIDE_SCALE := 1.4
const IN_SEC := 0.42
const OUT_SEC := 0.34
## 톱니바퀴 아래로 띄우는 틈
const GAP := 14.0

var gear: Control
## 쪽지가 놓이는 화면
var _ground: Control
var _chapters: Array[String] = []
## 첫 장의 그림 (그리는 동안 붙들어 둔다)
var _face: Texture2D
var _skin: StyleBox
var _move: Tween
var _dot := Control.new()


func _init(to: Control, ground: Control) -> void:
	gear = to
	_ground = ground
	size = SPAN
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_meta(ClickFx.KEEP_SCALE, true)
	ClickFx.sounds(self, "page_pick")
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_skin = UiTheme.skin_or("panel", UiTheme.box(Color("f4e2bd"), Color("a5713a"), 3, 20))
	pressed.connect(func() -> void:
		var to_open := _chapters[0]
		put_away()
		picked.emit(to_open))
	hide()
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dot.draw.connect(func() -> void: Kit.dot(_dot, Vector2.ZERO))
	gear.add_child(_dot)
	gear.resized.connect(_seat_dot)
	_seat_dot()
	mark()


func _seat_dot() -> void:
	_dot.position = Vector2(gear.size.x - 9.0, 11.0)


## 아직 안 펴 본 장이 있으면 톱니바퀴에 붉은 점
func mark() -> void:
	_dot.visible = not Guide.new_chapters().is_empty()


## 새로 열린 장들을 알린다. sec 뒤에 저절로 접힌다
func tell(chapters: Array[String], sec: float) -> void:
	_chapters = chapters
	_face = GuideBook.picture_of(chapters[0])
	accessibility_name = _title()
	mark()
	show()
	queue_redraw()
	Sfx.play("paper_open")
	if _move != null:
		_move.kill()
	var home := _home()
	_grow(0.0, home)
	_move = create_tween()
	_move.tween_method(_grow.bind(home), 0.0, 1.0, IN_SEC).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_move.tween_interval(sec)
	_move.tween_method(_grow.bind(home), 1.0, 0.0, OUT_SEC).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_move.tween_callback(hide)


func put_away() -> void:
	if _move != null:
		_move.kill()
	hide()


func _title() -> String:
	return " · ".join(_chapters.map(GuideBook.title_of))


func _zoom() -> float:
	return WIDE_SCALE if ScreenMode.landscape(self) else 1.0


## 톱니바퀴 바로 아래, 화면 오른쪽 끝을 넘지 않는 자리
func _home() -> Vector2:
	var under := _ground.get_global_transform().affine_inverse() * gear.get_global_rect()
	return Vector2(minf(under.end.x, _ground.size.x - 12.0) - SPAN.x * _zoom(), under.end.y + GAP)


## 톱니바퀴에서 자라 나온다 (0 = 톱니바퀴 속, 1 = 제자리)
func _grow(t: float, home: Vector2) -> void:
	var k := lerpf(0.12, 1.0, t) * _zoom()
	var from: Vector2 = _ground.get_global_transform().affine_inverse() * gear.get_global_rect().get_center()
	scale = Vector2.ONE * k
	position = from.lerp(home + Vector2(SPAN.x * _zoom(), 0) * 0.5, clampf(t, 0.0, 1.2)) - Vector2(SPAN.x * k * 0.5, 0)
	modulate.a = clampf(t * 3.0, 0.0, 1.0)


func _draw() -> void:
	if _chapters.is_empty():
		return
	var box := Rect2(Vector2.ZERO, SPAN)
	draw_style_box(_skin, box)
	var side := 60.0
	draw_texture_rect(_face, Rect2(22, (SPAN.y - side) * 0.5, side, side), false)
	Kit.Print.say(self, T.t("guidebook.opened_note"), Rect2(96, 15, SPAN.x - 140, 24), 18, Kit.FAINT, HORIZONTAL_ALIGNMENT_LEFT)
	Kit.Print.say(self, _title(), Rect2(96, 40, SPAN.x - 144, 34), 26, Kit.RED, HORIZONTAL_ALIGNMENT_LEFT, 15)
	var at := Vector2(SPAN.x - 32.0, SPAN.y * 0.5)
	draw_polyline(PackedVector2Array([at + Vector2(-5, -10), at + Vector2(5, 0), at + Vector2(-5, 10)]), Kit.NAVY, 3.5, true)
