## 용사 원화를 크게 본다. 확대 중에는 로비 입력을 가린다. 좌우 탐색은 출전 선택이나 현재 상세를 바꾸지 않는다.
## 원화가 제 빛(흐린 같은 그림) 속에 놓인다. 가로 = 이름 · 소개는 원화의 왼쪽 아래, 단추는 오른쪽 아래. 세로 = 원화 아래의 빈자리에 이름 · 소개와 단추.
extends CanvasLayer

signal inspected(id: String)

const Artwork := preload("res://game/app/pages/collection_art.gd")
const Album := preload("res://game/app/pages/collection_album.gd")
const Crest := preload("res://game/app/pages/collection_crest.gd")
const LobbyButton := preload("res://game/ui/lobby_button.gd")
const WidePage := preload("res://game/app/wide_page.gd")
const LateArt := preload("res://game/ui/late_art.gd")
const EDGE := preload("res://game/app/pages/gallery_edge.gdshader")
const CREAM := Color("fff0cf")
const MIST := Color(0.46, 0.45, 0.5)
## 원화의 폭 : 높이
const RATIO := 2.0 / 3.0
const SWAP_SEC := 0.6
const FEATHER := 0.14
const MARGIN := 44.0
const ARROW := 66.0
## 세로: 원화 아래에 남기는 글의 자리 · 원화의 아래 끝이 빛 속으로 스미는 몫
const TALE := 236.0
const FOOT := 0.10

var current := ""
## 글과 단추. 가로 화면에서는 도감 책과 같은 배율로 키운다
var side := Control.new()
var arrows: Array[Button] = []
var words: Label
var inspect := LobbyButton.new()
var _ids: Array[String] = []
var _theater := ColorRect.new()
var _mist := TextureRect.new()
var _mist_last := TextureRect.new()
var _poster := TextureRect.new()
var _close: Button
var _crest := Crest.new()
var _title: Label
var _count: Label
var _column := VBoxContainer.new()
var _down := Vector2.ZERO
var _fade: Tween
var _paint := ShaderMaterial.new()
var _melt := 1.0
var _waits := ""


func _ready() -> void:
	layer = 30
	hide()
	set_process(false)
	_theater.color = Color("060a14")
	_theater.theme = UiTheme.get_theme()
	_theater.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_theater.gui_input.connect(_touch)
	add_child(_theater)
	for sheet: TextureRect in [_mist_last, _mist, _poster]:
		sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sheet.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if sheet in [_mist, _mist_last] else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ShopSkin.place(_theater, sheet, 0, 0, 0, 0)
	_paint.shader = EDGE
	_paint.set_shader_parameter("fibre", Album.FIBRE)
	_poster.material = _paint
	_build_side()
	_theater.resized.connect(_fit)


func _exit_tree() -> void:
	_forget()


func _build_side() -> void:
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_theater.add_child(side)
	for right: bool in [false, true]:
		var arrow := _token(func(b: Button) -> void: _chevron(b, 1.0 if right else -1.0))
		arrow.accessibility_name = T.t("collection.next" if right else "collection.prev")
		arrow.pressed.connect(cycle.bind(1 if right else -1))
		ClickFx.sounds(arrow, "")
		arrows.append(arrow)
	_close = _token(_cross)
	_close.accessibility_name = T.t("settings.close")
	_close.pressed.connect(shut)
	ClickFx.sounds(_close, "")
	inspect.paper = true
	inspect.deploy_mark = "gallery"
	inspect.display(LobbyButton.Face.DEPLOY, T.t("collection.inspect"))
	inspect.pressed.connect(_choose)
	ClickFx.sounds(inspect, "")
	side.add_child(inspect)
	_count = ShopSkin.text("", 19, CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	_count.add_theme_constant_override("outline_size", 0)
	_count.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_count.add_theme_stylebox_override("normal", Album.label_box(Album.TAG, 22, 22))
	side.add_child(_count)
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.alignment = BoxContainer.ALIGNMENT_END
	_column.add_theme_constant_override("separation", 10)
	side.add_child(_column)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 14)
	_column.add_child(head)
	_crest.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_crest.custom_minimum_size = Vector2(66, 66)
	_crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(_crest)
	_title = _write(46)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_title)
	ShopSkin.fit(_title, 46, 22)
	words = _write(21)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.clip_text = false
	_column.add_child(words)


## 그림 빛 위의 글: 테두리 대신 부드러운 그늘
func _write(px: int) -> Label:
	var label := ShopSkin.text("", px, CREAM)
	label.add_theme_constant_override("outline_size", 0)
	label.add_theme_color_override("font_shadow_color", Color("0a0610a0"))
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_outline_size", 8)
	return label


func _token(sign_of: Callable) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.draw.connect(func() -> void:
		var mode := button.get_draw_mode()
		var tone := Color(0.8, 0.8, 0.8) if mode == BaseButton.DRAW_PRESSED else Color(1.2, 1.2, 1.2) if mode == BaseButton.DRAW_HOVER else Color.WHITE
		button.draw_texture_rect(Album.TOKEN, Rect2(Vector2.ZERO, button.size), false, tone)
		sign_of.call(button))
	side.add_child(button)
	return button


func _chevron(button: Button, way: float) -> void:
	var at := button.size * 0.5
	button.draw_polyline(PackedVector2Array([at + Vector2(-5 * way, -11), at + Vector2(6 * way, 0), at + Vector2(-5 * way, 11)]), Color("ffe2a0"), 3.4, true)


func _cross(button: Button) -> void:
	var at := button.size * 0.5
	for way: float in [-1.0, 1.0]:
		button.draw_line(at + Vector2(-8, -8 * way), at + Vector2(8, 8 * way), Color("ffe2a0"), 3.2, true)


func open(id: String, ids: Array[String]) -> void:
	_ids = ids
	show()
	side.show()
	_fit()
	display(id, false)


func shut() -> void:
	if not visible:
		return
	hide()
	Sfx.play("paper_open", Vector3.INF, 0.86)
	_forget()
	if _fade != null:
		_fade.kill()
	for sheet: TextureRect in [_mist, _mist_last, _poster]:
		sheet.texture = null
	_dry()
	current = ""


## 보는 중에 화면을 돌렸거나 목록이 바뀌었을 때
func renew(ids: Array[String], fallback: String) -> void:
	if visible:
		open(current if current in ids else fallback, ids)


func _fit() -> void:
	if _theater.size.y < 1.0 or not visible:
		return
	var wide := _theater.size.x > _theater.size.y
	var k := WidePage.zoom(_theater.size) if wide else 1.0
	var room := _theater.size / k
	side.scale = Vector2.ONE * k
	side.size = room
	var safe := SafeArea.margins(get_viewport())
	var hem := Vector4(float(safe["left"]), float(safe["top"]), float(safe["right"]), float(safe["bottom"])) / k
	_paint.set_shader_parameter("feather", FEATHER if wide else 0.0)
	_paint.set_shader_parameter("foot", 0.0 if wide else FOOT)
	_poster.anchor_bottom = 1.0 if wide else 0.0
	_poster.offset_top = 0.0
	_poster.offset_bottom = 0.0
	if wide:
		_fit_wide(room, hem)
	else:
		_fit_tall(room, hem)
	ShopSkin.fit_now(_title, 46, 22)


func _fit_wide(room: Vector2, hem: Vector4) -> void:
	var left := MARGIN + hem.x
	var right := room.x - MARGIN - hem.z
	var half := minf(room.y * RATIO, room.x) * 0.5
	var middle := room.x * 0.5
	var foot := room.y - 40.0 - hem.w
	for i: int in 2:
		arrows[i].size = Vector2.ONE * ARROW
		arrows[i].position = Vector2(middle + (half + 4.0) * (i * 2.0 - 1.0) - ARROW * 0.5, (room.y - ARROW) * 0.5)
	_close.size = Vector2.ONE * 58.0
	_close.position = Vector2(right - 58.0, 34.0)
	var span := minf(250.0, right - middle - half - 14.0)
	inspect.size = Vector2(span, 66.0)
	inspect.position = Vector2(right - span, foot - 66.0)
	_count.position = Vector2(left, 38.0)
	_count.size = Vector2(124.0, 46.0)
	_column.position = Vector2(left, foot - 340.0)
	_column.size = Vector2(minf(430.0, middle - half - left - 14.0), 340.0)


## 세로: 원화는 위에서부터 온 폭으로, 그 아래 빈자리(화면이 길수록 넓다)에 이름 · 소개와 단추. 화살표는 원화의 양옆 가장자리에
func _fit_tall(room: Vector2, hem: Vector4) -> void:
	var foot := room.y - 26.0 - hem.w
	var art := minf(room.x / RATIO, room.y - hem.w - TALE)
	_poster.offset_bottom = art
	for i: int in 2:
		arrows[i].size = Vector2.ONE * ARROW
		arrows[i].position = Vector2(12.0 if i == 0 else room.x - ARROW - 12.0, (art - ARROW) * 0.5)
	_close.size = Vector2.ONE * 58.0
	_close.position = Vector2(room.x - 78.0, 22.0 + hem.y)
	_count.position = Vector2(20.0, 28.0 + hem.y)
	_count.size = Vector2(124.0, 46.0)
	var high := minf(foot - art, 260.0)
	inspect.size = Vector2(236.0, 66.0)
	inspect.position = Vector2(room.x - 236.0 - 26.0, foot - 66.0)
	_column.position = Vector2(30.0, foot - high)
	_column.size = Vector2(room.x - 236.0 - 26.0 - 30.0 - 18.0, high)


func display(id: String, melts := true) -> void:
	_forget()
	var card := Artwork.ROOT + "cards/" + id + ".jpg"
	var small := load(card) as Texture2D if ResourceLoader.exists(card) else HeroLook.portrait(id)
	var full := Artwork.ROOT + id + ".png"
	if melts:
		_keep()
	current = id
	_poster.texture = small
	if ResourceLoader.has_cached(full):
		_poster.texture = load(full) as Texture2D
	elif ResourceLoader.exists(full):
		_waits = full
		set_process(true)
	_mist.texture = haze(small)
	_tell(id)
	_swap(melts)


func _tell(id: String) -> void:
	var hero := T.data("class", id, "hero", "")
	var kind := T.data("class", id, "name", str((GameDB.classes.get(id, {}) as Dictionary).get("name", id)))
	var place := _ids.find(id) + 1
	_count.text = "%d / %d" % [place, _ids.size()]
	_title.text = kind
	ShopSkin.fit_now(_title, 46, 22)
	_crest.display(Enhance.rarity("character", id))
	var bio := T.data("class", id, "bio", "")
	if TranslationServer.get_locale().begins_with("ko"):
		bio = bio.replace(". ", ".\n")
	words.text = hero + ("\n" if hero != "" and bio != "" else "") + bio


## 바꾸기 직전: 지금 보이는 그림을 물감에 맡긴다 (번지던 중이면 그 앞의 것까지)
func _keep() -> void:
	_mist_last.texture = _mist.texture
	_paint.set_shader_parameter("has_older", 0.0)
	if _melt < 1.0:
		_paint.set_shader_parameter("older", _paint.get_shader_parameter("before"))
		_paint.set_shader_parameter("older_bloom", _melt)
		_paint.set_shader_parameter("has_older", 1.0)
	_paint.set_shader_parameter("before", _poster.texture)


## 도감의 원화처럼 얼굴부터 번지며 바뀐다. 뒤의 흐린 빛은 같이 서서히
func _swap(melts: bool) -> void:
	if _fade != null:
		_fade.kill()
	_mist_last.modulate = MIST
	_mist.modulate = MIST
	if not melts:
		_dry()
		return
	_soak(0.0)
	_fade = create_tween().set_trans(Tween.TRANS_SINE)
	_fade.tween_method(_soak, 0.0, 1.0, SWAP_SEC)
	_fade.parallel().tween_property(_mist, "modulate:a", 1.0, SWAP_SEC).from(0.0)
	_fade.tween_callback(_dry)


func _soak(part: float) -> void:
	_melt = part
	_paint.set_shader_parameter("bloom", part)


func _dry() -> void:
	_soak(1.0)
	_mist_last.texture = null
	for key: String in ["before", "older"]:
		_paint.set_shader_parameter(key, null)


## 화면을 채울 흐린 빛: 원화를 아주 작게 줄였다가 부드럽게 키운다 (셰이더로 흐리면 화면 전체를 여러 번 읽어야 한다)
static func haze(picture: Texture2D) -> Texture2D:
	var image := picture.get_image() if picture != null else null
	if image == null or image.is_empty():
		return null
	if image.is_compressed():
		image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGB8)
	image.resize(26, 39, Image.INTERPOLATE_LANCZOS)
	image.resize(130, 195, Image.INTERPOLATE_CUBIC)
	return ImageTexture.create_from_image(image)


func _process(_delta: float) -> void:
	var path := _waits
	if path == "":
		set_process(false)
		return
	var picture := LateArt.take(path)
	if picture != null:
		_poster.texture = picture
	if not LateArt.waiting(path):
		_waits = ""


func _forget() -> void:
	if _waits != "":
		LateArt.drop(_waits)
		_waits = ""


func cycle(step: int) -> void:
	if not _ids.is_empty():
		Sfx.play("page_turn")
		display(_ids[posmod(_ids.find(current) + step, _ids.size())])


func _choose() -> void:
	var id := current
	shut()
	inspected.emit(id)


func _touch(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_down = event.position
			return
		var diff: Vector2 = event.position - _down
		if absf(diff.x) > maxf(48.0, absf(diff.y)):
			cycle(-1 if diff.x > 0 else 1)
		elif diff.length() < 20.0:
			side.visible = not side.visible


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		shut()
	elif event.is_action_pressed("ui_left"):
		cycle(-1)
	elif event.is_action_pressed("ui_right"):
		cycle(1)
	else:
		return
	get_viewport().set_input_as_handled()
