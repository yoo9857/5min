## 화면을 가득 채우는 책 한 권의 뼈대 (가이드북 · 설정): 용사 · 무기 · 타워 방과 같은 책 그림, 차례, 장 제목, 닫기, 스크롤.
## 가로 = 펼친 책 (왼쪽 장 = 차례, 오른쪽 장 = 내용), 세로 = 오른쪽 장 한 쪽 (위 = 차례). 장의 내용은 물려받은 쪽이 _lay_leaf 에서 놓는다
extends ColorRect

const Kit := preload("res://game/app/guide/book/guide_kit.gd")
const WidePage := preload("res://game/app/wide_page.gd")
## 가로 화면: 책이 편하게 들어가는 칸 · 가장 크게 키우는 배율 · 책의 가장 넓은 폭과 높이 (4:3 에서는 위아래가 남는다) · 접힌 자리
const ROOM := Vector2(1400, 853)
const MOST := 1.5
const BROADEST := 1700.0
const TALLEST := 866.0
const FOLD := 346.0
const EDGE := 15.0
const TURN_SEC := 0.22
## 글자판 위로 글칸을 띄우는 틈
const LIFT_GAP := 90.0
## 장 제목과 그 아래 줄이 차지하는 높이
const HEAD := 86.0

var chapter := ""
var marks: Dictionary = {}
var close_button := Button.new()
var scroll := ScrollContainer.new()
## 차례 한 칸의 가장 높은 높이 (가로) · 한 줄에 놓는 칸 수와 높이 (세로)
var step_most := 1000.0
var row := 6
var token := 84.0
var _stage := Control.new()
var _book := Kit.Album.new()
var _name: Label
var _title: Label
var _note: Label
var _head := Control.new()
var _nav := Control.new()
var _wide := false
var _turn: Tween
## 내용이 놓이는 자리. 내용이 넘쳐 스크롤 칸이 밀려도 다음 장은 늘 여기로 돌아온다
var _seat := Rect2()


func _init() -> void:
	color = Color(0.02, 0.03, 0.08, 0.78)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


## 책 이름과 장들로 뼈대를 짓는다 (물려받은 쪽의 _ready 에서 한 번)
func _bind(caption: String, ids: Array) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_stage)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.clip_contents = false
	_stage.add_child(_book)
	_name = Kit.line(caption, 32, Kit.RED)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nav.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id: String in ids:
		var mark := _mark(id)
		marks[id] = mark
		_nav.add_child(mark)
	_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = Kit.line("", 33, Kit.RED)
	_note = Kit.line("", 18, Kit.FAINT)
	_note.clip_text = true
	_head.add_child(_title)
	_head.add_child(_note)
	_head.draw.connect(_rule)
	_dress_close()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 9
	Kit.Album.dress_bar(scroll.get_v_scroll_bar())
	for part: Control in [_name, _nav, _head, scroll, close_button]:
		_stage.add_child(part)
	resized.connect(_fit)


## 장의 이름 · 제목 아래 한 줄 · 차례의 그림
func _caption(_id: String) -> String:
	return ""


func _subtitle(_id: String) -> String:
	return ""


func _picture(_id: String) -> Texture2D:
	return null


## 아직 못 펴는 장 (차례에 잉크 그림으로만 남는다) · 차례 칸 위에 덧그리는 표시
func _shut(_id: String) -> bool:
	return false


func _adorn(_b: Button, _id: String) -> void:
	pass


## 장의 내용을 _seat 에 놓는다
func _lay_leaf() -> void:
	pass


## 왼쪽 장의 차례 아래에 남는 자리 (가로에서만, 세로면 빈 칸)
func _furnish(_rest: Rect2) -> void:
	pass


func turn_to(to: String) -> void:
	if not marks.has(to):
		return
	if to != chapter:
		Sfx.play("page_turn")
	chapter = to
	_lay_leaf()
	_slide_in()


## 새 장이 오른쪽에서 살짝 밀려 들어온다
func _slide_in() -> void:
	if _turn != null:
		_turn.kill()
	scroll.modulate.a = 0.0
	var seat := _seat.position.x
	scroll.position.x = seat + 22.0
	_turn = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_turn.tween_property(scroll, "modulate:a", 1.0, TURN_SEC)
	_turn.tween_property(scroll, "position:x", seat, TURN_SEC)
	_turn.finished.connect(func() -> void: scroll.position.x = seat)


## 장 제목과 차례의 고른 자리
func _announce() -> void:
	_title.text = _caption(chapter)
	_note.text = _subtitle(chapter)
	ShopSkin.fit_now(_note, 18, 12)
	_put(scroll, _seat)
	scroll.scroll_vertical = 0
	for id: String in marks:
		(marks[id] as Button).queue_redraw()


func _fit() -> void:
	if not visible or size.x < 10.0:
		return
	_wide = ScreenMode.landscape(self)
	var safe := SafeArea.margins(get_viewport())
	var from := Vector2(float(safe.left), float(safe.top))
	var view := size - from - Vector2(float(safe.right), float(safe.bottom))
	var k := clampf(minf(view.x / ROOM.x, view.y / ROOM.y), 1.0, MOST) if _wide else 1.0
	var room := view / k
	_stage.scale = Vector2.ONE * k
	_stage.position = from
	_stage.size = room
	if _turn != null:
		_turn.kill()
		scroll.modulate.a = 1.0
	if _wide:
		_lay_wide(room)
	else:
		_lay_tall(room)
	_lay_leaf()


## 폰의 글자판(높이 raised, 화면 좌표)이 그 칸을 가리면 책을 그만큼 밀어 올린다. raised 0 = 제자리
func raise_over(over: Control, raised: float) -> void:
	var home := float(SafeArea.margins(get_viewport()).top)
	var shift := 0.0
	if raised > 0.0 and over != null:
		var low := over.get_global_rect().end.y - global_position.y - _stage.position.y + home
		shift = maxf(0.0, low + LIFT_GAP - (size.y - raised))
	_stage.position.y = home - shift


func _shown() -> Array:
	return marks.values().filter(func(mark: Button) -> bool: return mark.visible)


func _lay_wide(room: Vector2) -> void:
	var span := minf(room.x - EDGE * 2.0, BROADEST)
	var rise := minf(room.y - EDGE * 2.0, TALLEST)
	_book.position = Vector2((room.x - span) * 0.5, (room.y - rise) * 0.5)
	_book.size = Vector2(span, rise)
	_book.fold = FOLD
	var at := _book.position
	var top := at.y + Kit.Album.TOP
	var low := at.y + _book.size.y - Kit.Album.BOTTOM
	var side := Rect2(at.x + Kit.Album.OUTER - 6.0, top, FOLD - Kit.Album.OUTER - Kit.Album.INNER + 2.0, low - top)
	_put(_name, Rect2(side.position, Vector2(side.size.x, 50)))
	_name.show()
	var list := _shown()
	var step := minf((side.size.y - 60.0) / list.size(), step_most)
	_put(_nav, Rect2(side.position + Vector2(0, 60), Vector2(side.size.x, step * list.size())))
	for i: int in list.size():
		_put(list[i], Rect2(0, step * i, _nav.size.x, step - 6.0))
	_furnish(Rect2(_nav.position + Vector2(0, _nav.size.y), Vector2(side.size.x, side.end.y - _nav.position.y - _nav.size.y)))
	_put_page(Rect2(at.x + FOLD + Kit.Album.INNER, top - 4.0, span - FOLD - Kit.Album.INNER - Kit.Album.RIGHT + 24.0, low - top + 8.0))


## 세로 화면은 책의 오른쪽 장만: 왼쪽 장은 화면 밖으로 나가고 책등이 왼쪽 가장자리에 걸린다
func _lay_tall(room: Vector2) -> void:
	var spine := 420.0
	_book.position = Vector2(2.0 - spine, 14.0)
	_book.size = Vector2(room.x + spine - 12.0, room.y - 28.0)
	_book.fold = spine
	_name.hide()
	_furnish(Rect2())
	var page := Rect2(40.0, 76.0, room.x - 40.0 - 66.0, room.y - 76.0 - 104.0)
	var list := _shown()
	var across := mini(row, list.size())
	var rows := ceili(float(list.size()) / across)
	_put(_nav, Rect2(page.position + Vector2(0, HEAD), Vector2(page.size.x - 8.0, rows * token)))
	var each := _nav.size.x / across
	for i: int in list.size():
		@warning_ignore("integer_division")
		_put(list[i], Rect2(each * (i % across), token * (i / across), each - 6.0, token - 6.0))
	_put_page(page, _nav.size.y + 8.0)


func _put_page(page: Rect2, gap := 0.0) -> void:
	_put(_head, Rect2(page.position, Vector2(page.size.x, 78)))
	_put(_title, Rect2(2, -2, page.size.x - 80.0, 46))
	_put(_note, Rect2(3, 43, page.size.x - 80.0, 26))
	_put(close_button, Rect2(page.end.x - 64.0, page.position.y - 2.0, 60, 60))
	_seat = Rect2(page.position + Vector2(0, HEAD + gap), page.size - Vector2(0, HEAD + gap))


static func _put(part: Control, seat: Rect2) -> void:
	part.position = seat.position
	part.size = seat.size


func _rule() -> void:
	var y := 74.0
	_head.draw_polyline_colors(PackedVector2Array([Vector2(0, y), Vector2(_head.size.x, y)]), PackedColorArray([Color(Kit.FAINT, 0.85), Color(Kit.FAINT, 0.1)]), 1.6, true)


## 차례 한 칸: 가로 = 그림과 이름이 한 줄, 세로 = 그림 아래 이름
func _mark(id: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.accessibility_name = _caption(id)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.set_meta(ClickFx.KEEP_SCALE, true)
	ClickFx.sounds(b, "page_pick")
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var tex := _picture(id)
	b.draw.connect(func() -> void:
		var on := id == chapter
		var shut := _shut(id)
		var box := Rect2(Vector2.ZERO, b.size)
		var paint := Kit.GHOST if shut and not (on and _wide) else Color.WHITE
		if _wide:
			Kit.Album.strip(b, box, on, b.is_hovered())
			var side := minf(b.size.y - 14.0, 50.0)
			b.draw_texture_rect(tex, Rect2(16, (b.size.y - side) * 0.5, side, side), false, paint)
			Kit.Print.say(b, b.accessibility_name, Rect2(side + 28, 0, b.size.x - side - 40, b.size.y), 23, Kit.BRIGHT if on else Color(Kit.FAINT, 0.85) if shut else Kit.INK, HORIZONTAL_ALIGNMENT_LEFT, 13)
		else:
			if on:
				Kit.Album.gild(b, box.grow(-1))
			else:
				b.draw_style_box(UiTheme.box(Color(Kit.FAINT, 0.07), Color(Kit.FAINT, 0.3), 1, 0, 8), box.grow(-1))
			var side := b.size.y - 34.0
			b.draw_texture_rect(tex, Rect2((b.size.x - side) * 0.5, 7, side, side), false, paint)
			Kit.Print.say(b, b.accessibility_name, Rect2(3, b.size.y - 27.0, b.size.x - 6, 22), 17, Kit.RED if on else Color(Kit.FAINT, 0.85) if shut else Kit.INK, HORIZONTAL_ALIGNMENT_CENTER, 10)
		_adorn(b, id))
	b.pressed.connect(turn_to.bind(id))
	return b


func _dress_close() -> void:
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.accessibility_name = T.t("settings.close")
	ClickFx.sounds(close_button, "page_pick")
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		close_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	close_button.draw.connect(func() -> void:
		var mid := close_button.size * 0.5
		var lift := close_button.is_hovered()
		close_button.draw_circle(mid, 23.0, Color(Kit.RED, 0.16 if lift else 0.07), true, -1.0, true)
		close_button.draw_arc(mid, 23.0, 0.0, TAU, 40, Color(Kit.RED, 0.9 if lift else 0.6), 2.2, true)
		for turn: float in [1.0, -1.0]:
			close_button.draw_line(mid + Vector2(-9, -9 * turn), mid + Vector2(9, 9 * turn), Kit.RED, 4.0, true))
