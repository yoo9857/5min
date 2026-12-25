## 용사 탭의 정렬 메뉴. 카드와 원화 열람이 같은 순서와 보유 조건을 사용한다.
extends Control

signal chosen(key: String)

const LobbyButton := preload("res://game/ui/lobby_button.gd")
const Choice := preload("res://game/app/pages/collection_choice.gd")
const Slip := preload("res://game/app/pages/collection_slip.gd")
const KEYS := ["collection.by_active", "weapon.by_rarity", "weapon.by_level", "weapon.by_name", "weapon.by_attack", "collection.by_hp"]

var button := Choice.new()
var key: String = KEYS[0]
var options := GridContainer.new()
## 가로 화면의 목록: 책에 끼운 종이 쪽지
var slip := Slip.new()
var _panel := ShopSkin.panel(Color("121a32"), ShopSkin.GOLD, 14, 2)
var _shade := ColorRect.new()


func _init() -> void:
	button.setup(key, true)
	button.size_flags_stretch_ratio = 1.22
	button.pressed.connect(open)


func _ready() -> void:
	_shade.gui_input.connect(_outside)
	ShopSkin.place(self, _shade, 0, 0, 0, 0)
	add_child(slip)
	slip.chosen.connect(select)
	add_child(_panel)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	options.columns = 2
	options.add_theme_constant_override("h_separation", 7)
	options.add_theme_constant_override("v_separation", 3)
	ShopSkin.place(_panel, options, 10, 10, -10, -10)
	for option: String in KEYS:
		var item := LobbyButton.new()
		item.custom_minimum_size = Vector2(202, 64)
		item.pressed.connect(select.bind(option))
		options.add_child(item)
	close()


func _outside(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		close()


func open() -> void:
	_panel.visible = not button.paper
	_shade.color = Color("2b140830") if button.paper else Color("070b1d87")
	if button.paper:
		show()
		set_process_input(true)
		slip.offer(KEYS, key, get_global_transform().affine_inverse() * button.get_global_rect(), size.y - Slip.Album.BOTTOM)
		return
	for i: int in KEYS.size():
		var item: LobbyButton = options.get_child(i)
		item.display(LobbyButton.Face.DEPLOY if KEYS[i] == key else LobbyButton.Face.LOCKED, T.t(KEYS[i]))
	var at := get_global_transform().affine_inverse() * button.global_position
	_panel.size = options.get_combined_minimum_size() + Vector2(20, 20)
	_panel.position.x = at.x + button.size.x - _panel.size.x
	_panel.position.y = at.y - _panel.size.y - 5 if at.y + button.size.y + _panel.size.y > size.y else at.y + button.size.y + 5
	show()
	set_process_input(true)


func close() -> void:
	hide()
	slip.hide()
	set_process_input(false)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func select(option: String) -> void:
	close()
	key = option
	button.sort_caption(key)
	chosen.emit(key)


func ordered(cards: Dictionary, selected: String, stats: Callable) -> Array:
	var ids := cards.keys()
	var priority := {}
	for id: String in ids:
		match key:
			"collection.by_active":
				priority[id] = 2 if id == selected else 1 if Profile.has("character", id) else 0
			"weapon.by_attack":
				priority[id] = float(stats.call(id)["damage"])
			"collection.by_hp":
				priority[id] = float(stats.call(id)["max_hp"])
			"weapon.by_level":
				priority[id] = Enhance.level("character", id)
			"weapon.by_rarity":
				priority[id] = Gacha.rank(Enhance.rarity("character", id))
			_:
				priority[id] = 0
	var initial := {}
	for i: int in ids.size():
		initial[ids[i]] = i
	ids.sort_custom(func(a: String, b: String) -> bool:
		if key == "weapon.by_name":
			return (cards[a] as Button).accessibility_name < (cards[b] as Button).accessibility_name
		return priority[a] > priority[b] if priority[a] != priority[b] else initial[a] < initial[b])
	return ids
