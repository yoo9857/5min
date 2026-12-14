## 로비 [상점] 탭: 위 칩 네 개로 [뽑기](GachaPage 그대로) · [스페셜](용사 묶음 · 뽑기권 · 골드 · 보석 꾸러미) · [패키지](VIP · 묶음) · [재화](보석 · 코인 칸 격자)를 바꾼다.
## 상품은 data/source/shop.csv. 결제는 아직 스토어와 이어지지 않았다 → balance shop.test_purchase 이면 확인 창에서 바로 지급 (Profile.grant_purchase).
class_name ShopPage
extends Control

signal notice_requested(text: String)
## 구매가 끝나 지갑 · 혜택이 바뀌었다 (로비가 프로필 칩 · 재화를 다시 그린다)
signal purchased(item_id: String)

const SECTIONS: Array[String] = ["gacha", "special", "packages", "currency"]
const SIDE := 20.0
const CHIP_ROW := 66.0
const CHIP_WIDTH := 156.0
const TILE_COLUMNS := 3
const TILE_HEIGHT := 250.0
const TILE_ICON := 84.0
const TILE_BUY := Vector2(0, 64)
const CARD_GAP := 16
const CARD_RADIUS := 22
const CARD_PAD := 22
const BUY_SIZE := Vector2(230, 84)
const BADGE_SIZE := Vector2(132, 40)
const ART_SIZE := 150.0
const CONFIRM_WIDTH := 600.0
const OVERLAY_Z := 100
const DONE_TINT := Color(0.55, 0.55, 0.6)
const BUY_GREEN := Color(0.3, 0.78, 0.2)
const BUY_EDGE := Color(0.12, 0.42, 0.08)

var gacha: GachaPage
var _section := "gacha"
var _chips: Dictionary = {}
var _hosts: Dictionary = {}
var _list: VBoxContainer
## 상품 id → 구매 단추
var buy_buttons: Dictionary = {}
var _confirm: ColorRect
var _confirm_title: Label
var _confirm_body: Label
var _pending := ""
## 구매 요청이 Backend 에서 돌아오기를 기다리는 중
var _buying := false
var _last_ok := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var chips := HBoxContainer.new()
	chips.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	chips.offset_top = 8
	chips.offset_bottom = CHIP_ROW
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("separation", 12)
	add_child(chips)
	for id: String in SECTIONS:
		var chip := Button.new()
		chip.focus_mode = Control.FOCUS_NONE
		chip.text = T.t("shop.tab." + id)
		chip.custom_minimum_size = Vector2(CHIP_WIDTH, CHIP_ROW - 12)
		chip.add_theme_font_size_override("font_size", UiTheme.FONT_SIZE - 2)
		chip.pressed.connect(show_section.bind(id))
		chips.add_child(chip)
		_chips[id] = chip
		var host := Control.new()
		host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		host.offset_top = CHIP_ROW + 4
		host.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(host)
		_hosts[id] = host
	gacha = GachaPage.new()
	gacha.notice_requested.connect(func(text: String) -> void: notice_requested.emit(text))
	(_hosts["gacha"] as Control).add_child(gacha)
	(_hosts["special"] as Control).add_child(_build_cards(["special"]))
	(_hosts["packages"] as Control).add_child(_build_cards(["vip", "package"]))
	(_hosts["currency"] as Control).add_child(_build_currency())
	_confirm = _build_confirm()
	add_child(_confirm)
	show_section(_section)


func section() -> String:
	return _section


func show_section(id: String) -> void:
	if not _hosts.has(id):
		return
	_section = id
	for key: String in _hosts:
		var on: bool = key == id
		(_hosts[key] as Control).visible = on
		var chip: Button = _chips[key]
		chip.add_theme_stylebox_override("normal", UiTheme.skin_or("chip_active" if on else "chip", UiTheme.box(UiTheme.GOLD if on else Color(0, 0, 0, 0.5), UiTheme.GOLD_DARK, 2, 6, 26)))
		chip.add_theme_stylebox_override("hover", chip.get_theme_stylebox("normal"))
		chip.add_theme_stylebox_override("pressed", chip.get_theme_stylebox("normal"))
		chip.add_theme_color_override("font_color", Color(0.2, 0.12, 0.02) if on else UiTheme.TEXT)
		chip.add_theme_color_override("font_hover_color", chip.get_theme_color("font_color"))
	if id != "gacha":
		refresh()


## 구매 상태가 바뀌면 단추 글자 · 잠금을 다시
func refresh() -> void:
	for id: String in buy_buttons:
		var row: Dictionary = GameDB.shop[id]
		var b: Button = buy_buttons[id]
		var sold_out := bool(row.get("once", false)) and Profile.bought(id) > 0
		b.disabled = sold_out
		b.text = T.t("shop.bought") if sold_out else price_of(row)
		b.modulate = DONE_TINT if sold_out else Color.WHITE


## 가격 단추 글: 원 상품은 "19,000원", 보석 상품은 "보석 250"
static func price_of(row: Dictionary) -> String:
	if str(row.get("pay", "krw")) == "gems":
		return T.t("shop.price_gems", [grouped(int(row.get("price", 0)))])
	return price_text(int(row.get("price", 0)))


## 상품 이름: 재화 상품은 이름 대신 수량 ("보석 650" · "코인 55,000")
static func title_of(item_id: String) -> String:
	var row: Dictionary = GameDB.shop.get(item_id, {})
	if str(row.get("kind", "")) == "currency":
		if int(row.get("gems", 0)) > 0:
			return T.t("shop.gems", [grouped(int(row["gems"]))])
		return T.t("shop.coins", [grouped(int(row.get("coins", 0)))])
	return T.t("shop.%s.name" % item_id)


static func price_text(won: int) -> String:
	return T.t("shop.price", [grouped(won)])


## 1234567 → "1,234,567"
static func grouped(n: int) -> String:
	var digits := str(absi(n))
	var out := ""
	for i: int in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += ","
		out += digits[i]
	return ("-" if n < 0 else "") + out


## 상품 카드에 보일 줄: 평생 혜택 → 재화 → 함께 주는 물건
static func contents(item_id: String) -> Array[String]:
	var row: Dictionary = GameDB.shop.get(item_id, {})
	var out: Array[String] = []
	for perk: String in GameDB.shop_perks(row):
		out.append(T.t("shop.perk." + perk))
	if int(row.get("gems", 0)) > 0:
		out.append(T.t("shop.gems", [grouped(int(row["gems"]))]))
	if int(row.get("bonus", 0)) > 0:
		out.append(T.t("shop.bonus", [grouped(int(row["bonus"]))]))
	if int(row.get("coins", 0)) > 0:
		out.append(T.t("shop.coins", [grouped(int(row["coins"]))]))
	var tickets := GameDB.shop_tickets(row)
	for pool: String in tickets:
		out.append(T.t("shop.tickets", [T.t("gacha.pool." + pool), int(tickets[pool])]))
	for pair: Array in GameDB.shop_items(row):
		out.append(T.t("shop.item", [Gacha.item_name(str(pair[0]), str(pair[1]))]))
	return out


## 구매 단추 → 확인 창 (테스트 결제 안내). 확인하면 confirm_purchase
func ask_purchase(item_id: String) -> void:
	if not GameDB.shop.has(item_id):
		return
	_pending = item_id
	var row: Dictionary = GameDB.shop[item_id]
	_confirm_title.text = title_of(item_id)
	var lines := contents(item_id)
	lines.append("")
	lines.append(price_of(row))
	if str(row.get("pay", "krw")) == "krw" and bool(GameDB.bal("shop.test_purchase", true)):
		lines.append(T.t("shop.test_note"))
	_confirm_body.text = "\n".join(lines)
	_confirm.visible = true


## 확인 창의 [구매하기]: Backend 에 요청 (돌아오면 _on_bought). 거절되지 않았으면 true (local 은 바로 끝난다)
func confirm_purchase() -> bool:
	_confirm.visible = false
	var id := _pending
	_pending = ""
	if id == "" or _buying:
		return false
	_buying = true
	_last_ok = true
	for b: Button in buy_buttons.values():
		b.disabled = true
	Backend.buy(id, _on_bought.bind(id))
	return _last_ok


func buying() -> bool:
	return _buying


func _on_bought(result: Dictionary, id: String) -> void:
	_buying = false
	refresh()
	if not bool(result["ok"]):
		_last_ok = false
		Sfx.play("deny")
		var error := str(result.get("error", ""))
		var known := { Backend.ERR_SHORT: "shop.no_gems", Backend.ERR_SOLD_OUT: "shop.already", Backend.ERR_STORE: "shop.store_soon" }
		notice_requested.emit(T.t(known[error]) if known.has(error) else NetText.error(error))
		return
	Sfx.play("click")
	notice_requested.emit(T.t("shop.thanks", [title_of(id)]))
	purchased.emit(id)


func confirm_open() -> bool:
	return _confirm.visible


## 상품 카드 목록 (패키지처럼 큰 카드): kinds 에 드는 상품만 표 순서대로
func _build_cards(kinds: Array[String]) -> Control:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = SIDE
	scroll.offset_right = -SIDE
	scroll.offset_bottom = -10
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", CARD_GAP)
	scroll.add_child(_list)
	for id: String in GameDB.shop_ids():
		if kinds.has(str(GameDB.shop[id].get("kind", ""))):
			_list.add_child(_card(id))
	return scroll


## [재화]: 보석(원으로) 묶음 + 코인(보석으로) 묶음, 각각 3칸 격자
func _build_currency() -> Control:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = SIDE
	scroll.offset_right = -SIDE
	scroll.offset_bottom = -10
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 12)
	scroll.add_child(col)
	for group: String in ["gems", "coins"]:
		var head := UiTheme.label(T.t("shop.head." + group), UiTheme.FONT_SIZE, UiTheme.GOLD)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		head.add_theme_constant_override("outline_size", 6)
		head.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		col.add_child(head)
		var grid := GridContainer.new()
		grid.columns = TILE_COLUMNS
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 18)
		col.add_child(grid)
		for id: String in GameDB.shop_ids():
			var row: Dictionary = GameDB.shop[id]
			if str(row.get("kind", "")) == "currency" and int(row.get(group, 0)) > 0:
				grid.add_child(_tile(id, group))
	return scroll


## 재화 칸: 모서리 띠 · 큰 아이콘 · 수량 · 보너스 · 가격 단추
func _tile(id: String, group: String) -> Control:
	var row: Dictionary = GameDB.shop[id]
	var tone: Color = row.get("color", UiTheme.GOLD)
	var wrap := VBoxContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.add_theme_constant_override("separation", 0)
	var badge_key := str(row.get("badge", ""))
	var ribbon := PanelContainer.new()
	ribbon.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var ribbon_style := UiTheme.box(Color(0.9, 0.18, 0.28), Color(0.45, 0.05, 0.1), 3, 4, 10)
	ribbon_style.content_margin_left = 12
	ribbon_style.content_margin_right = 12
	ribbon.add_theme_stylebox_override("panel", ribbon_style)
	var ribbon_text := UiTheme.label(T.t("shop.badge." + badge_key) if badge_key != "" else " ", UiTheme.SMALL_SIZE - 2, Color.WHITE)
	ribbon.add_child(ribbon_text)
	ribbon.modulate.a = 1.0 if badge_key != "" else 0.0
	wrap.add_child(ribbon)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, TILE_HEIGHT)
	var style := UiTheme.box(tone.darkened(0.66), tone, 3, 12, 18)
	style.shadow_color = Color(0, 0, 0, 0.4)
	style.shadow_size = 6
	card.add_theme_stylebox_override("panel", style)
	wrap.add_child(card)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	var icon := IconView.create("gem" if group == "gems" else "coin", TILE_ICON, tone)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(icon)
	var amount := UiTheme.label(grouped(int(row.get(group, 0))), UiTheme.FONT_SIZE + 2, Color.WHITE)
	amount.add_theme_constant_override("outline_size", 6)
	amount.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	box.add_child(amount)
	var bonus := int(row.get("bonus", 0))
	var bonus_label := UiTheme.label(T.t("shop.bonus", [grouped(bonus)]) if bonus > 0 else " ", UiTheme.SMALL_SIZE - 2, Color(0.55, 1.0, 0.45))
	box.add_child(bonus_label)
	var buy := Button.new()
	buy.focus_mode = Control.FOCUS_NONE
	buy.custom_minimum_size = TILE_BUY
	buy.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE + 2)
	buy.add_theme_color_override("font_color", Color.WHITE)
	buy.add_theme_color_override("font_outline_color", BUY_EDGE)
	buy.add_theme_constant_override("outline_size", 6)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var look := UiTheme.box(BUY_GREEN, BUY_EDGE, 3, 4, 14)
		if state == "hover":
			look.bg_color = BUY_GREEN.lightened(0.12)
		elif state == "pressed":
			look.bg_color = BUY_GREEN.darkened(0.15)
		elif state == "disabled":
			look.bg_color = DONE_TINT
		buy.add_theme_stylebox_override(state, look)
	buy.pressed.connect(ask_purchase.bind(id))
	box.add_child(buy)
	buy_buttons[id] = buy
	return wrap


## 상품 카드: 상품 색 판 + 왼쪽 위 이름 · 설명 · 구성 줄, 오른쪽 큰 그림(아이콘), 아래 오른쪽 가격 단추, 모서리 띠
func _card(id: String) -> Control:
	var row: Dictionary = GameDB.shop[id]
	var tone: Color = row.get("color", UiTheme.GOLD)
	var card := PanelContainer.new()
	var style := UiTheme.box(tone.darkened(0.62), tone, 4, CARD_PAD, CARD_RADIUS)
	style.bg_color = tone.darkened(0.62)
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 8
	card.add_theme_stylebox_override("panel", style)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	card.add_child(body)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 6)
	body.add_child(text)
	var title := UiTheme.label(T.t("shop.%s.name" % id), UiTheme.HEADING_SIZE, tone.lightened(0.35))
	title.add_theme_constant_override("outline_size", 8)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	text.add_child(title)
	var desc := UiTheme.label(T.t("shop.%s.desc" % id), UiTheme.SMALL_SIZE, UiTheme.TEXT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	text.add_child(desc)
	for line: String in contents(id):
		var item := UiTheme.label("• " + line, UiTheme.SMALL_SIZE + 2, UiTheme.GOLD)
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		text.add_child(item)
	var side := VBoxContainer.new()
	side.alignment = BoxContainer.ALIGNMENT_END
	side.add_theme_constant_override("separation", 10)
	body.add_child(side)
	var art := IconView.create(_art_kind(row), ART_SIZE, tone.lightened(0.2))
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	side.add_child(art)
	var buy := Button.new()
	buy.focus_mode = Control.FOCUS_NONE
	buy.custom_minimum_size = BUY_SIZE
	buy.add_theme_font_size_override("font_size", UiTheme.HEADING_SIZE - 4)
	buy.add_theme_color_override("font_color", Color.WHITE)
	buy.add_theme_color_override("font_outline_color", BUY_EDGE)
	buy.add_theme_constant_override("outline_size", 8)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var look := UiTheme.box(BUY_GREEN if state != "disabled" else DONE_TINT, BUY_EDGE, 4, 8, 18)
		if state == "hover":
			look.bg_color = BUY_GREEN.lightened(0.12)
		elif state == "pressed":
			look.bg_color = BUY_GREEN.darkened(0.15)
		buy.add_theme_stylebox_override(state, look)
	buy.pressed.connect(ask_purchase.bind(id))
	side.add_child(buy)
	buy_buttons[id] = buy
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 0)
	var badge_key := str(row.get("badge", ""))
	if badge_key != "":
		var ribbon := PanelContainer.new()
		ribbon.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var ribbon_style := UiTheme.box(Color(0.9, 0.18, 0.28), Color(0.45, 0.05, 0.1), 3, 6, 12)
		ribbon_style.content_margin_left = 16
		ribbon_style.content_margin_right = 16
		ribbon.add_theme_stylebox_override("panel", ribbon_style)
		var ribbon_text := UiTheme.label(T.t("shop.badge." + badge_key), UiTheme.SMALL_SIZE + 2, Color.WHITE)
		ribbon_text.add_theme_constant_override("outline_size", 6)
		ribbon_text.add_theme_color_override("font_outline_color", Color(0.35, 0.02, 0.06))
		ribbon.add_child(ribbon_text)
		wrap.add_child(ribbon)
	wrap.add_child(card)
	return wrap


static func _art_kind(row: Dictionary) -> String:
	if str(row.get("kind", "")) == "vip":
		return "vip"
	if not GameDB.shop_tickets(row).is_empty():
		return "gacha"
	if GameDB.shop_items(row).any(func(pair: Array) -> bool: return pair[0] == "character") and str(row.get("kind", "")) == "special":
		return "character"
	if str(row.get("kind", "")) == "special" and GameDB.shop_items(row).is_empty():
		return "gem" if int(row.get("gems", 0)) > 0 else "coin"
	return "gift" if GameDB.shop_items(row).is_empty() else "chest"


func _build_confirm() -> ColorRect:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.visible = false
	dim.z_index = OVERLAY_Z
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(CONFIRM_WIDTH, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	_confirm_title = UiTheme.panel_label("", UiTheme.HEADING_SIZE)
	box.add_child(_confirm_title)
	_confirm_body = UiTheme.panel_label("", UiTheme.FONT_SIZE - 2)
	_confirm_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_confirm_body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var cancel := UiTheme.button(T.t("shop.cancel"), 76)
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.pressed.connect(func() -> void:
		_pending = ""
		dim.visible = false)
	row.add_child(cancel)
	var ok := UiTheme.button(T.t("shop.confirm"), 76)
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.primary(ok)
	ok.pressed.connect(confirm_purchase)
	row.add_child(ok)
	return dim
