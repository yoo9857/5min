## 상품 확인. 가격, 결제 안내, 취소와 확정은 고정하고 긴 구성 내역만 스크롤한다.
extends PanelContainer

const AgeBand := preload("res://game/net/age_band.gd")
const Gilt := preload("res://game/ui/gilt_frame.gd")
const Plate := preload("res://game/ui/gilt_plate.gd")
## 내용에서 금테까지 (좌우, 위 · 아래) · 제목 명판의 가운데와 글 폭
const RIM := Vector2(22, 12)
const FOOT := 24.0
const TITLE_AT := 38.0
const TITLE_ROOM := 312.0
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
var accept: Plate.Press
var cancel: Plate.Press
var safe_height := 0.0
## 가로 화면에서 창을 키운 배율 (shop_layout.fit_review)
var zoom := 1.0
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
	inset.set_content_margin_all(30)
	inset.content_margin_top = 20
	add_theme_stylebox_override("panel", inset)
	add_child(Gilt.new(Color("82edff"), false, RIM, FOOT, TITLE_AT))
	resized.connect(func() -> void: pivot_offset = size * 0.5)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 10)
	add_child(_list)
	heading = ShopSkin.text("", 36, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	heading.custom_minimum_size = Vector2(TITLE_ROOM, 80)
	heading.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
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
	var plate := Plate.board("stat", Vector2(10, 10))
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
	var plate_price := Plate.board("stat", Vector2(22, 14))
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
	refund = _note(_list, 18, MUTED)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 14)
	_list.add_child(actions)
	cancel = Plate.key(T.t("shop.cancel"), false, "", 84)
	accept = Plate.key("", true, "", 84)
	actions.add_child(cancel)
	actions.add_child(accept)
	actions.sort_children.connect(fit_buttons)
	_inside.minimum_size_changed.connect(_fit, Object.CONNECT_DEFERRED)
	_list.minimum_size_changed.connect(_fit, Object.CONNECT_DEFERRED)
	view.resized.connect(_fit, Object.CONNECT_DEFERRED)


func fit_buttons() -> void:
	var pair: Array[Button] = [cancel, accept]
	Plate.even(pair, 31, 25, 18)


func prepare(once: bool, amounts: HBoxContainer) -> void:
	refund.text = refund_text()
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
	var room := maxf(80, (_space.size.y - safe_height) / zoom - fixed - 86)
	_scroll.custom_minimum_size.y = minf(room, _inside.get_combined_minimum_size().y)


static func _note(box: VBoxContainer, px: int, tone: Color) -> Label:
	var label := ShopSkin.text("", px, tone, HORIZONTAL_ALIGNMENT_CENTER)
	label.clip_text = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(label)
	return label


## 결제 아래 작은 글: 환불하는 곳. Apple 이 미성년자라고 알려 준 사람에게는 보호자 승인 안내를 앞에
static func refund_text() -> String:
	var refunds := T.t("shop.refund_note_apple" if FrameRate.apple else "shop.refund_note")
	return T.t("shop.minor_note") + "\n" + refunds if AgeBand.minor() else refunds
