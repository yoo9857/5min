## 공통 탭은 고정하고 각 상품 목록은 독립적으로 스크롤한다. 지급과 결제는 Backend가 담당한다.
class_name ShopPage
extends Control

signal notice_requested(text: String)
signal purchased(item_id: String)

const SECTIONS: Array[String] = ["gacha", "special", "packages", "currency"]
const TAB_ART := {
	"gacha": preload("res://art/gacha/circle.png"),
	"special": preload("res://art/story/star_on.png"),
	"packages": preload("res://art/story/chest_open.png"),
	"currency": preload("res://art/ui/icons/gem.png"),
}
const TAB_HEIGHT := 80
const OVERLAY_Z := 100
const GOLD := ShopSkin.GOLD
const IVORY := ShopSkin.IVORY
const MUTED := ShopSkin.MUTED
const SIDE := ShopSkin.SIDE

var gacha: GachaPage
var _section := "gacha"
var _chips: Dictionary = {}
var _hosts: Dictionary = {}
var _marker: Panel
var _switch: Tween
var _modal: Tween
var _dialog: PanelContainer
var _confirm_price: Label
var _confirm_note: Label
var _confirm_art: Control
var _limits: Dictionary = {}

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
	var sky := TextureRect.new()
	sky.texture = preload("res://art/gacha/summon_bg.jpg")
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.modulate = Color("757ca2")
	ShopSkin.place(self, sky, 0, 0, 0, 0)
	ShopSkin.place(self, ShopSkin.panel(Color("0c1526ac"), Color.TRANSPARENT, 0, 0), 0, 0, 0, 0)
	_build_tabs()
	for id: String in SECTIONS:
		var host := Control.new()
		host.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var inset := 0 if id == "gacha" else SIDE
		ShopSkin.place(self, host, inset, TAB_HEIGHT + 6, -inset, -10)
		_hosts[id] = host
	gacha = GachaPage.new()
	gacha.notice_requested.connect(func(text: String) -> void: notice_requested.emit(text))
	(_hosts["gacha"] as Control).add_child(gacha)
	_build_special(ShopSkin.list_in(_hosts["special"]))
	_build_packages(ShopSkin.list_in(_hosts["packages"], 16))
	_build_currency(ShopSkin.list_in(_hosts["currency"], 10))
	_confirm = _build_confirm()
	add_child(_confirm)
	show_section(_section)
	visibility_changed.connect(_on_visibility_changed)


func _build_tabs() -> void:
	var bar := ShopSkin.panel(Color("101b31"), Color("947448"), 15, 2)
	ShopSkin.place(self, bar, SIDE, 5, -SIDE, TAB_HEIGHT - 3, Rect2(0, 0, 1, 0))
	_marker = ShopSkin.panel(Color("57412e"), Color("f1c777"), 11, 2)
	bar.add_child(_marker)
	ShopSkin.place(_marker, ShopSkin.panel(GOLD, Color.TRANSPARENT, 1, 0), 0, -4, 0, 0, Rect2(0.25, 1, 0.5, 0))
	for i: int in SECTIONS.size():
		var id := SECTIONS[i]
		var chip := Button.new()
		chip.focus_mode = Control.FOCUS_NONE
		for state: String in ["normal", "hover", "pressed"]:
			chip.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		chip.pressed.connect(show_section.bind(id))
		ShopSkin.place(bar, chip, 3, 4, -3, -4, Rect2(i * 0.25, 0, 0.25, 1))
		_chips[id] = chip
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_theme_constant_override("separation", 6)
		ShopSkin.place(chip, line, 0, 0, 0, 0)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(36, 36)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = TAB_ART[id]
		icon.pivot_offset = Vector2(18, 18)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(icon)
		var label := ShopSkin.text(T.t("shop.tab." + id), 24)
		label.clip_text = false
		line.add_child(label)
		chip.set_meta("title", label)
		chip.set_meta("icon", icon)
		chip.resized.connect(_fit_tab.bind(chip))


func _fit_tab(chip: Button) -> void:
	var sizes: Array[int] = [24, 22, 20, 18, 16]
	BattlePage.fit_font(chip.get_meta("title"), sizes, Vector2(chip.size.x - 50, 0))
	if chip == _chips[_section]:
		_marker.size = chip.size
		_marker.position = chip.position


func section() -> String:
	return _section


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		_cancel()
	else:
		refresh()


func show_section(id: String) -> void:
	if not _hosts.has(id) or confirm_open():
		return
	var direction := signi(SECTIONS.find(id) - SECTIONS.find(_section))
	var animate := direction != 0 and is_visible_in_tree()
	_section = id
	if _switch != null and _switch.is_valid():
		_switch.kill()
	for key: String in _hosts:
		var on := key == id
		var host: Control = _hosts[key]
		host.visible = on
		host.position.y = TAB_HEIGHT + 6
		host.modulate = Color.WHITE
		var chip: Button = _chips[key]
		var icon: TextureRect = chip.get_meta("icon")
		icon.modulate = Color.WHITE if on else Color("c5c8de")
		icon.scale = Vector2.ONE
		icon.rotation = 0.0
		(chip.get_meta("title") as Label).add_theme_color_override("font_color", GOLD if on else MUTED)
	var active: Button = _chips[id]
	_marker.size = active.size
	if animate:
		var page: Control = _hosts[id]
		var art: TextureRect = active.get_meta("icon")
		_switch = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		_switch.tween_property(_marker, "position", active.position, 0.22)
		_switch.tween_property(art, "scale", Vector2.ONE, 0.32).from(Vector2.ONE * 0.77).set_trans(Tween.TRANS_BACK)
		_switch.tween_property(art, "rotation", 0.0, 0.33).from(direction * -0.24).set_trans(Tween.TRANS_BACK)
		_switch.tween_property(page, "position:y", TAB_HEIGHT + 6, 0.22).from(TAB_HEIGHT + 24)
		_switch.tween_property(page, "modulate:a", 1.0, 0.18).from(0.24)
	else:
		_marker.position = active.position
	refresh()


func refresh() -> void:
	for id: String in buy_buttons:
		var row: Dictionary = GameDB.shop[id]
		var b: Button = buy_buttons[id]
		var sold_out := bool(row.get("once", false)) and Profile.bought(id) > 0
		b.disabled = _buying or sold_out
		b.text = T.t("shop.bought") if sold_out else price_of(row)
		if _limits.has(id):
			(_limits[id] as Control).visible = not sold_out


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
	if _buying or confirm_open() or not GameDB.shop.has(item_id):
		return
	var row: Dictionary = GameDB.shop[item_id]
	if bool(row.get("once", false)) and Profile.bought(item_id) > 0:
		return
	_pending = item_id
	_confirm_title.text = title_of(item_id)
	var lines := contents(item_id)
	if int(row.get("bonus", 0)) > 0:
		var total := grouped(int(row["gems"]) + int(row["bonus"]))
		lines.append(T.t("shop.total", [T.t("shop.gems", [total])]))
	_confirm_price.text = price_of(row)
	var test: bool = row["pay"] == "krw" and bool(GameDB.bal("shop.test_purchase", true))
	_confirm_note.visible = test
	_confirm_body.text = "\n".join(lines)
	for old: Node in _confirm_art.get_children():
		_confirm_art.remove_child(old)
		old.queue_free()
	var subject := item_id
	if row["kind"] == "currency":
		subject = "gems" if int(row["gems"]) > 0 else "coins"
	var art := ShopArt.create(subject, row["color"])
	ShopSkin.place(_confirm_art, art, 0, 0, 0, 0)
	_confirm.visible = true
	if _modal != null:
		_modal.kill()
	_modal = create_tween().set_parallel().set_ease(Tween.EASE_OUT)
	_modal.tween_property(_confirm, "modulate:a", 1.0, 0.15).from(0.0)
	_dialog.pivot_offset = _dialog.size * 0.5
	_modal.tween_property(_dialog, "scale", Vector2.ONE, 0.23).from(Vector2.ONE * 0.95).set_trans(Tween.TRANS_BACK)


func _cancel() -> void:
	_pending = ""
	_confirm.visible = false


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


func _buy(id: String, font_size: int = 26) -> Button:
	var button := Button.new()
	ShopSkin.action(button, font_size, GameDB.shop[id]["pay"] == "gems")
	button.pressed.connect(ask_purchase.bind(id))
	buy_buttons[id] = button
	return button


func _flags(card: Control, id: String) -> void:
	var row: Dictionary = GameDB.shop[id]
	var key := str(row.get("badge", ""))
	var flags := HBoxContainer.new()
	flags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flags.add_theme_constant_override("separation", 8)
	ShopSkin.place(card, flags, 14, 12, -12, 42, Rect2(0, 0, 1, 0))
	if not key.is_empty():
		flags.add_child(ShopSkin.badge(T.t("shop.badge." + key)))
	if bool(row.get("once", false)):
		var limit := ShopSkin.badge(T.t("shop.limit"), false)
		flags.add_child(limit)
		_limits[id] = limit


func _grid(col: VBoxContainer, count: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = count
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 14)
	col.add_child(grid)
	return grid


## 스페셜의 첫 칸은 네 명을 동시에 보여 주고, 뽑기권과 상자는 각각 가격을 가로로 비교한다.
func _build_special(col: VBoxContainer) -> void:
	var tickets: Array[String] = []
	var chests: Array[String] = []
	for id: String in GameDB.shop_ids():
		var row: Dictionary = GameDB.shop[id]
		if row["kind"] != "special":
			continue
		if not GameDB.shop_tickets(row).is_empty():
			tickets.append(id)
		elif GameDB.shop_items(row).is_empty():
			chests.append(id)
		else:
			var tone: Color = row["color"]
			var card := ShopSkin.card(248, tone, true)
			col.add_child(card)
			ShopSkin.place(card, ShopArt.create(id, tone), 0, 5, -9, -6, Rect2(0.43, 0, 0.57, 1))
			_flags(card, id)
			var title := ShopSkin.text(title_of(id), 38)
			ShopSkin.fit(title, 38)
			ShopSkin.place(card, title, 22, 48, 0, 96, Rect2(0, 0, 0.46, 0))
			var desc := ShopSkin.text(T.t("shop.%s.desc" % id), 21, MUTED)
			desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ShopSkin.place(card, desc, 22, 96, -8, 156, Rect2(0, 0, 0.46, 0))
			ShopSkin.place(card, _buy(id, 28), 22, -82, 248, -20, Rect2(0, 1, 0, 0))
	if not tickets.is_empty():
		col.add_child(ShopSkin.header(T.t("shop.head.tickets")))
		var grid := _grid(col, 3)
		for id: String in tickets:
			grid.add_child(_small_offer(id, true))
	if not chests.is_empty():
		col.add_child(ShopSkin.header(T.t("shop.head.chests")))
		var grid := _grid(col, 2)
		for id: String in chests:
			grid.add_child(_small_offer(id, false))


func _small_offer(id: String, ticket: bool) -> Control:
	var row: Dictionary = GameDB.shop[id]
	var tone: Color = row["color"]
	var card := ShopSkin.card(256 if ticket else 262, tone)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ShopSkin.place(card, ShopArt.create(id, tone), 12, 22 if ticket else 12, -12, -110 if ticket else -132)
	var title := ShopSkin.text(title_of(id), 24, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	ShopSkin.fit(title, 24)
	var y := -114 if ticket else -142
	ShopSkin.place(card, title, 10, y, -10, y + 36, Rect2(0, 1, 1, 0))
	if not ticket:
		var info := HBoxContainer.new()
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		info.add_theme_constant_override("separation", 7)
		for key: String in ["gems", "coins"]:
			if int(row[key]) <= 0:
				continue
			var token := IconView.create("gem" if key == "gems" else "coin", 25, Color.WHITE, false)
			token.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			info.add_child(token)
			var qty := grouped(int(row[key]))
			if key == "gems" and int(row["bonus"]) > 0:
				qty += " +" + grouped(int(row["bonus"])) + "  "
			var label := ShopSkin.text(qty, 21, IVORY)
			label.clip_text = false
			info.add_child(label)
		ShopSkin.place(card, info, 10, -111, -10, -80, Rect2(0, 1, 1, 0))
	ShopSkin.place(card, _buy(id, 25), 14, -74, -14, -17, Rect2(0, 1, 1, 0))
	_flags(card, id)
	return card


## 패키지의 제목과 혜택, 오른쪽 그림과 가격을 같은 축에 정렬한다.
func _build_packages(col: VBoxContainer) -> void:
	for id: String in GameDB.shop_ids():
		var row: Dictionary = GameDB.shop[id]
		if not row["kind"] in ["vip", "package"]:
			continue
		var tone: Color = row["color"]
		var rewards := contents(id)
		var card := ShopSkin.card(maxf(254, 132 + rewards.size() * 31), tone, row["kind"] == "vip")
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(card)
		_flags(card, id)
		var title := ShopSkin.text(title_of(id), 34, tone.lightened(0.52))
		ShopSkin.fit(title, 34)
		ShopSkin.place(card, title, 22, 50, 0, 97, Rect2(0, 0, 0.6, 0))
		var items := VBoxContainer.new()
		items.alignment = BoxContainer.ALIGNMENT_CENTER
		items.add_theme_constant_override("separation", 2)
		ShopSkin.place(card, items, 24, 104, -6, -20, Rect2(0, 0, 0.57, 1))
		for line: String in rewards:
			var label := ShopSkin.text("✦  " + line, 22, IVORY)
			ShopSkin.fit(label, 22)
			items.add_child(label)
		ShopSkin.place(card, ShopArt.create(id, tone), 0, 16, -16, -94, Rect2(0.59, 0, 0.41, 1))
		ShopSkin.place(card, _buy(id, 28), 0, -84, -20, -20, Rect2(0.59, 1, 0.41, 0))


func _build_currency(col: VBoxContainer) -> void:
	for group: String in ["gems", "coins"]:
		col.add_child(ShopSkin.header(T.t("shop.head." + group)))
		var grid := _grid(col, 3)
		grid.size_flags_stretch_ratio = 2.15 if group == "gems" else 1.0
		for id: String in GameDB.shop_ids():
			var row: Dictionary = GameDB.shop[id]
			if row["kind"] == "currency" and int(row.get(group, 0)) > 0:
				grid.add_child(_currency_tile(id, group, grid.get_child_count()))


func _currency_tile(id: String, group: String, tier: int) -> Control:
	var row: Dictionary = GameDB.shop[id]
	var gems := group == "gems"
	var tone := Color("e98eac") if gems else GOLD
	var card := ShopSkin.card(248 if gems else 216, tone)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var inset := 40 if tier >= 3 and not str(row.get("badge", "")).is_empty() else 18
	ShopSkin.place(card, ShopArt.create(group, tone, tier), 12, inset, -12, -144 if gems else -112)
	var top := -148 if gems else -116
	var amount := ShopSkin.text(grouped(int(row[group])), 30, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	ShopSkin.place(card, amount, 8, top, -8, top + 42, Rect2(0, 1, 1, 0))
	var extra := int(row.get("bonus", 0))
	if extra > 0:
		var bonus := ShopSkin.text(T.t("shop.bonus", [grouped(extra)]), 20, ShopSkin.MINT, HORIZONTAL_ALIGNMENT_CENTER)
		ShopSkin.place(card, bonus, 8, -111, -8, -81, Rect2(0, 1, 1, 0))
	ShopSkin.place(card, _buy(id, 24), 14, -74, -14, -17, Rect2(0, 1, 1, 0))
	_flags(card, id)
	return card


func _build_confirm() -> ColorRect:
	var dim := ColorRect.new()
	dim.color = Color("050917dc")
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.visible = false
	dim.z_index = OVERLAY_Z
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	_dialog = PanelContainer.new()
	_dialog.custom_minimum_size = Vector2(566, 0)
	_dialog.add_theme_stylebox_override("panel", UiTheme.box(Color("18243c"), GOLD, 3, 26, 24))
	center.add_child(_dialog)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 9)
	_dialog.add_child(box)
	var header := ShopSkin.text(T.t("shop.review"), 23, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(header)
	_confirm_art = Control.new()
	_confirm_art.custom_minimum_size = Vector2(310, 138)
	_confirm_art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_confirm_art)
	_confirm_title = ShopSkin.text("", 34, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(_confirm_title)
	_confirm_body = ShopSkin.text("", 22, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_confirm_body.clip_text = false
	_confirm_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_confirm_body)
	_confirm_price = ShopSkin.text("", 32, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_confirm_price.custom_minimum_size.y = 62
	_confirm_price.add_theme_stylebox_override("normal", UiTheme.box(ShopSkin.INK, Color("43516d"), 1, 5, 12))
	box.add_child(_confirm_price)
	_confirm_note = ShopSkin.text(T.t("shop.test_note"), 20, ShopSkin.MINT, HORIZONTAL_ALIGNMENT_CENTER)
	_confirm_note.clip_text = false
	_confirm_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_confirm_note)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 14)
	box.add_child(buttons)
	for accept: bool in [false, true]:
		var button := UiTheme.button(T.t("shop.confirm" if accept else "shop.cancel"), 72)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ShopSkin.action(button, 27, not accept)
		button.pressed.connect(confirm_purchase if accept else _cancel)
		buttons.add_child(button)
	return dim
