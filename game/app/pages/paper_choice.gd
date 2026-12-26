## 책 위의 드롭박스: 지금 값이 적힌 칸을 누르면 종이 쪽지에 고를 것이 펴진다 (도감의 정렬과 같은 칸 · 같은 쪽지). 바깥을 누르거나 뒤로 가면 접힌다.
## 창(host) 위에 얹혀 스크롤에 잘리지 않는다. 고를 것 = 글자 표의 키 <key>.<값>
extends Control

signal chosen(id: String)

const Choice := preload("res://game/app/pages/collection_choice.gd")
const Slip := preload("res://game/app/pages/collection_slip.gd")
const SHADE := Color("2b140830")

var button := Choice.new()
var slip := Slip.new()
## 책은 큰 화면에서 통째로 커진다 → 쪽지도 단추와 같은 배율로 편다
var _page := Control.new()
var value := ""
var _key := ""
var _ids: Array[String] = []


func _init(key: String, ids: Array[String], now: String) -> void:
	_key = key
	_ids = ids
	var shade := ColorRect.new()
	shade.color = SHADE
	shade.gui_input.connect(_outside)
	ShopSkin.place(self, shade, 0, 0, 0, 0)
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page)
	_page.add_child(slip)
	slip.chosen.connect(func(picked: String) -> void: pick(picked.trim_prefix(_key + ".")))
	button.setup(key, true)
	button.paper = true
	button.custom_minimum_size = Vector2(264, 50)
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(open)
	button.resized.connect(func() -> void: show_value(value))
	show_value(now)
	hide()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process_input(false)


func open() -> void:
	show()
	set_process_input(true)
	_page.scale = button.get_global_transform().get_scale() / get_global_transform().get_scale()
	var spot := _page.get_global_transform().affine_inverse() * button.get_global_rect()
	slip.offer(_ids.map(func(id: String) -> String: return _text(id)), _text(value), spot, size.y / _page.scale.y - Slip.Album.BOTTOM, spot.size.x)


func fold() -> void:
	hide()
	slip.hide()
	set_process_input(false)


func pick(id: String) -> void:
	fold()
	if id != value:
		show_value(id)
		chosen.emit(id)


func show_value(id: String) -> void:
	value = id
	button.sort_caption(_text(id))
	button.accessibility_name = "%s: %s" % [T.t(_key), T.t(_text(id))]


func _text(id: String) -> String:
	return "%s.%s" % [_key, id]


func _outside(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		fold()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		fold()
		get_viewport().set_input_as_handled()
