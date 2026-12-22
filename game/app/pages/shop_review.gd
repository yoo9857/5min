## 상품 확인. 가격, 결제 안내, 취소와 확정은 고정하고 긴 구성 내역만 스크롤한다.
extends PanelContainer

const LobbyButton := preload("res://game/ui/lobby_button.gd")
const Trim := preload("res://game/ui/side_trim.gd")
const GOLD := ShopSkin.GOLD
const IVORY := ShopSkin.IVORY
const MUTED := ShopSkin.MUTED

var heading: Label
var artwork: Control
var product: Label
var contents: Label
var difference: Label
var total: Label
var price: Label
var test_note: Label
var refund: Label
var accept: LobbyButton
var cancel: LobbyButton
var safe_height := 0.0
var _limit: Control
var _list: VBoxContainer
var _inside: HBoxContainer
var _scroll: ScrollContainer
var _items: Control
var _space: Control


func build(view: Control) -> void:
	_space = view
	custom_minimum_size.x = 650
	var inset := StyleBoxEmpty.new()
	inset.set_content_margin_all(24)
	add_theme_stylebox_override("panel", inset)
	resized.connect(func() -> void: pivot_offset = size * 0.5)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 10)
	add_child(_list)
	heading = ShopSkin.text("", 27, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	heading.custom_minimum_size.y = 42
	_list.add_child(heading)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	_list.add_child(header)
	product = ShopSkin.text("", 33)
	ShopSkin.fit(product, 33)
	product.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(product)
	_limit = ShopSkin.badge(T.t("shop.limit"), false)
	_limit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_limit)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_deadzone = 10
	_list.add_child(_scroll)
	_inside = HBoxContainer.new()
	_inside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inside.add_theme_constant_override("separation", 15)
	_scroll.add_child(_inside)
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", UiTheme.box(Color("0b1125"), Color("675337"), 2, 6, 14))
	plate.custom_minimum_size.x = 194
	_inside.add_child(plate)
	artwork = Control.new()
	artwork.custom_minimum_size.y = 136
	plate.add_child(artwork)
	var body := VBoxContainer.new()
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inside.add_child(body)
	_items = VBoxContainer.new()
	body.add_child(_items)
	contents = _note(body, 22, IVORY)
	contents.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	contents.add_theme_constant_override("line_spacing", 4)
	difference = _note(_list, 22, ShopSkin.MINT)
	var plate_price := PanelContainer.new()
	plate_price.add_theme_stylebox_override("panel", UiTheme.box(Color("090f20"), Color("51627d"), 2, 13, 10))
	_list.add_child(plate_price)
	var cost := HBoxContainer.new()
	plate_price.add_child(cost)
	total = ShopSkin.text("", 23, MUTED)
	total.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cost.add_child(total)
	price = ShopSkin.text("", 33, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	price.clip_text = false
	cost.add_child(price)
	test_note = _note(_list, 20, ShopSkin.MINT)
	test_note.text = T.t("shop.test_note")
	refund = _note(_list, 19, MUTED)
	refund.text = T.t("shop.refund_note")
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 14)
	_list.add_child(actions)
	cancel = LobbyButton.new()
	cancel.display(LobbyButton.Face.LOCKED, T.t("shop.cancel"))
	accept = LobbyButton.new()
	for button: LobbyButton in [cancel, accept]:
		button.custom_minimum_size.y = 74
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(button)
	_inside.minimum_size_changed.connect(_fit, Object.CONNECT_DEFERRED)
	_list.minimum_size_changed.connect(_fit, Object.CONNECT_DEFERRED)
	view.resized.connect(_fit, Object.CONNECT_DEFERRED)


func prepare(once: bool, amounts: HBoxContainer) -> void:
	_limit.visible = once
	_scroll.scroll_vertical = 0
	for child: Node in _items.get_children():
		_items.remove_child(child)
		child.queue_free()
	_items.visible = amounts != null
	if amounts != null:
		amounts.alignment = BoxContainer.ALIGNMENT_BEGIN
		_items.add_child(amounts)
	_fit.call_deferred()


func _fit() -> void:
	if not is_visible_in_tree() or _space.size.y <= 0:
		return
	var fixed := _list.get_combined_minimum_size().y - _scroll.custom_minimum_size.y
	var room := maxf(80, _space.size.y - safe_height - fixed - 86)
	_scroll.custom_minimum_size.y = minf(room, _inside.get_combined_minimum_size().y)


func _draw() -> void:
	if size.x < 200 or size.y < 100:
		return
	var box := Rect2(Vector2.ZERO, size)
	Trim._shadow(self, box, 20, 18, 0.75)
	Trim.band(self, box, 22, Color("ffebaf"), Color("955126"))
	Trim.band(self, box.grow(-2), 21, Color("583315"), Color("f5c980"))
	Trim.band(self, box.grow(-5), 18, Color("1f3558"), Color("0c1226"))
	Trim._halo(self, size.x * 0.5, 39, size.x - 20, 100, Color("2163c497"))
	var mid := size.x * 0.5
	for side: float in [-1, 1]:
		var edge := mid + (mid - 31) * side
		var tip := mid + (mid - 68) * side
		draw_line(Vector2(edge, 45), Vector2(tip, 45), Color("ffe1a7"), 2.0)
		Trim.stone(self, Vector2(tip, 45), Vector2(10, 9), Color("43ddff"))
		draw_line(Vector2(edge, 73), Vector2(mid, 73), Color("ddac6385"), 1.4)
	Trim.stone(self, Vector2(mid, 73), Vector2(9, 5), GOLD)


static func _note(box: VBoxContainer, px: int, tone: Color) -> Label:
	var label := ShopSkin.text("", px, tone, HORIZONTAL_ALIGNMENT_CENTER)
	label.clip_text = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(label)
	return label
