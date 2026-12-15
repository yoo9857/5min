## 공통 탭은 고정하고 각 상품 목록은 독립적으로 스크롤한다. 지급과 결제는 Backend가 담당한다.
class_name ShopPage
extends Control

signal notice_requested(text: String)
signal purchased(item_id: String)

const SECTIONS: Array[String] = ["gacha", "special", "packages", "currency"]
const LobbyButton := preload("res://game/ui/lobby_button.gd")
const Banner := preload("res://game/app/pages/shop_banner.gd")
const Display := preload("res://game/app/pages/shop_display.gd")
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
## 현금 상품의 청약철회 제한 안내 (환불 정책 3조 — 구매 화면에 미리 표시)
var confirm_refund: Label
var _confirm_art: Control
var _review: Label
var _price_caption: Label
var _difference: Label
var _accept: LobbyButton
var _balance: Label
var _perks: Dictionary = {}
var _tiers: Dictionary = {}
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
	Profile.currency_changed.connect(_wallet_changed)
	show_section(_section)
	visibility_changed.connect(_on_visibility_changed)


func _build_tabs() -> void:
	var bar := ShopSkin.panel(Color("0b1226"), Color("946d42"), 9, 2)
	ShopSkin.place(self, bar, SIDE, 5, -SIDE, TAB_HEIGHT - 3, Rect2(0, 0, 1, 0))
	_marker = ShopSkin.panel(Color("263e72"), Color("f1c777"), 7, 2)
	bar.add_child(_marker)
	ShopSkin.place(_marker, ShopSkin.panel(Color("ffffff0f"), Color.TRANSPARENT, 4, 0), 4, 4, -4, 0, Rect2(0, 0, 1, 0.42))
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
	BattlePage.fit_font(chip.get_meta("title"), sizes, Vector2(chip.size.x - 61, 0))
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
		var b: LobbyButton = buy_buttons[id]
		var status := _unavailable(id)
		b.disabled = _buying or status != ""
		var face := LobbyButton.Face.ENHANCE if row["pay"] == "gems" else LobbyButton.Face.DEPLOY
		b.display(LobbyButton.Face.LOCKED if b.disabled else face, status if status != "" else price_of(row))
		if _limits.has(id):
			(_limits[id] as Control).visible = status == ""
	for perk: String in _perks:
		for tag: Label in _perks[perk]:
			tag.visible = Profile.has_perk(perk)
	_refresh_balance()
	if confirm_open():
		if _unavailable(_pending) != "":
			_cancel()
		else:
			_refresh_review()


func _wallet_changed(key: String, _amount: int) -> void:
	if key == "gems":
		_refresh_balance()
		if confirm_open():
			_refresh_review()


func _refresh_balance() -> void:
	_balance.text = T.t("shop.gem_balance", [grouped(Profile.currency("gems"))])


## 같은 혜택만 주는 상품은 다른 묶음으로 혜택을 모두 받았을 때도 잠근다.
static func _unavailable(id: String) -> String:
	var row: Dictionary = GameDB.shop[id]
	if row["once"] and Profile.bought(id) > 0:
		return T.t("shop.bought")
	var perks := GameDB.shop_perks(row)
	if not perks.is_empty() and int(row["coins"]) + _gem_total(row) == 0 \
			and GameDB.shop_items(row).is_empty() and GameDB.shop_tickets(row).is_empty() \
			and perks.all(Profile.has_perk):
		return T.t("shop.owned")
	return ""


static func _gem_total(row: Dictionary) -> int:
	return int(row.get("gems", 0)) + int(row.get("bonus", 0))


static func _test_store() -> bool:
	if Backend.is_online():
		return GameDB.bal("backend.store", "test") == "test"
	return bool(GameDB.bal("shop.test_purchase", true))


## 가격 단추 글: 원 상품은 "19,000원", 보석 상품은 "보석 250"
static func price_of(row: Dictionary) -> String:
	if str(row.get("pay", "krw")) == "gems":
		return T.t("shop.price_gems", [grouped(int(row.get("price", 0)))])
	return price_text(int(row.get("price", 0)))


## 목록 · 구매 확인 · 완료 안내가 모두 보너스를 합산한 지급량을 쓴다.
static func title_of(item_id: String) -> String:
	var row: Dictionary = GameDB.shop.get(item_id, {})
	if str(row.get("kind", "")) == "currency":
		if int(row.get("gems", 0)) > 0:
			return T.t("shop.gems", [grouped(_gem_total(row))])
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
static func contents(item_id: String, review := false) -> Array[String]:
	var row: Dictionary = GameDB.shop.get(item_id, {})
	var out: Array[String] = []
	for perk: String in GameDB.shop_perks(row):
		var held := "  ·  " + T.t("shop.owned") if review and Profile.has_perk(perk) else ""
		out.append(T.t("shop.perk." + perk) + held)
	if int(row.get("gems", 0)) > 0:
		out.append(T.t("shop.gems", [grouped(_gem_total(row))]))
	if int(row.get("bonus", 0)) > 0:
		out.append(T.t("shop.gem_base", [grouped(int(row["gems"])), grouped(int(row["bonus"]))]))
	if int(row.get("coins", 0)) > 0:
		out.append(T.t("shop.coins", [grouped(int(row["coins"]))]))
	var tickets := GameDB.shop_tickets(row)
	for pool: String in tickets:
		out.append(T.t("shop.tickets", [T.t("gacha.pool." + pool), int(tickets[pool])]))
	for pair: Array in GameDB.shop_items(row):
		var key := "shop.item_extra" if review and Profile.owned(pair[0], pair[1]) > 0 else "shop.item"
		out.append(T.t(key, [Gacha.item_name(pair[0], pair[1])]))
	return out


## 구매 단추 → 확인 창 (테스트 결제 안내). 확인하면 confirm_purchase
func ask_purchase(item_id: String) -> void:
	if _buying or confirm_open() or not GameDB.shop.has(item_id):
		return
	if _unavailable(item_id) != "":
		return
	var row: Dictionary = GameDB.shop[item_id]
	_pending = item_id
	_refresh_review()
	for old: Node in _confirm_art.get_children():
		_confirm_art.remove_child(old)
		old.queue_free()
	var subject := item_id
	if row["kind"] == "currency":
		subject = "gems" if int(row["gems"]) > 0 else "coins"
	var art := ShopArt.create(subject, row["color"], _tiers.get(item_id, 0))
	ShopSkin.place(_confirm_art, art, 0, 0, 0, 0)
	_confirm.visible = true
	if _modal != null:
		_modal.kill()
	_modal = create_tween().set_parallel().set_ease(Tween.EASE_OUT)
	_modal.tween_property(_confirm, "modulate:a", 1.0, 0.15).from(0.0)
	_modal.tween_property(_dialog, "scale", Vector2.ONE, 0.23).from(Vector2.ONE * 0.95).set_trans(Tween.TRANS_BACK)


func _refresh_review() -> void:
	var row: Dictionary = GameDB.shop[_pending]
	var cash: bool = row["pay"] == "krw"
	var remaining := Profile.currency("gems") - int(row["price"])
	_review.text = T.t("shop.review" if cash else "shop.exchange_review")
	_confirm_title.text = title_of(_pending)
	var lines := contents(_pending, true)
	if row["kind"] == "currency":
		lines.pop_front()
		if lines.is_empty():
			lines.append(T.t("shop.gem_balance", [grouped(Profile.currency("gems"))]))
	_confirm_body.text = "\n".join(lines)
	_difference.visible = not cash or GameDB.shop_perks(row).any(Profile.has_perk)
	_difference.text = T.t("shop.no_stack")
	var short := not cash and remaining < 0
	if not cash:
		_difference.text = T.t("shop.gem_short", [grouped(-remaining)]) if short else T.t("shop.gem_after", [grouped(remaining)])
	_difference.add_theme_color_override("font_color", GOLD if cash else Color("ffaca4") if short else ShopSkin.MINT)
	_price_caption.text = T.t("shop.pay_total" if cash else "shop.gem_cost")
	_confirm_price.text = price_of(row)
	_confirm_price.add_theme_color_override("font_color", GOLD if cash else Color("8de4ff"))
	_confirm_note.visible = cash and _test_store()
	confirm_refund.visible = cash
	_accept.disabled = short
	var face := LobbyButton.Face.DEPLOY if cash else LobbyButton.Face.ENHANCE
	_accept.display(LobbyButton.Face.LOCKED if short else face, T.t("shop.confirm" if cash else "shop.exchange"))


func _cancel() -> void:
	_pending = ""
	_confirm.visible = false


## 확인 창의 [구매하기]: Backend 에 요청 (돌아오면 _on_bought). 거절되지 않았으면 true (local 은 바로 끝난다)
func confirm_purchase() -> bool:
	_confirm.visible = false
	var id := _pending
	_pending = ""
	if id == "" or _buying or _unavailable(id) != "":
		return false
	var row: Dictionary = GameDB.shop[id]
	if row["pay"] == "gems" and Profile.currency("gems") < int(row["price"]):
		notice_requested.emit(T.t("shop.no_gems"))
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
	notice_requested.emit(T.t("shop.exchanged" if GameDB.shop[id]["pay"] == "gems" else "shop.thanks", [title_of(id)]))
	purchased.emit(id)


func confirm_open() -> bool:
	return _confirm.visible


func _buy(id: String) -> Button:
	var button := LobbyButton.new()
	button.pressed.connect(ask_purchase.bind(id))
	buy_buttons[id] = button
	return button


func _limit(card: Control, id: String) -> void:
	if not GameDB.shop[id]["once"]:
		return
	var stamp := ShopSkin.badge(T.t("shop.limit"), false)
	_limits[id] = stamp
	ShopSkin.place(card, stamp, 16, 14, 16, 44, Rect2())


func _grid(col: VBoxContainer, count: int, stretch := 1.0) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = count
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.size_flags_stretch_ratio = stretch
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	col.add_child(grid)
	return grid


func _caption(parent: Control, value: String, px: int, tone: Color, top: float, bottom: float, pad := 10) -> Label:
	var label := ShopSkin.text(value, px, tone, HORIZONTAL_ALIGNMENT_CENTER)
	ShopSkin.fit(label, px)
	var anchor := 1 if top < 0 else 0
	ShopSkin.place(parent, label, pad, top, -pad, bottom, Rect2(0, anchor, 1, 0))
	return label


func _banner(col: VBoxContainer, id: String, height: int) -> Control:
	var banner := Banner.create(id)
	banner.custom_minimum_size.y = height
	banner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	banner.size_flags_stretch_ratio = 1.35 if id == "hero_bundle" else 1.0
	col.add_child(banner)
	_limit(banner, id)
	return banner


static func _item_names(row: Dictionary) -> String:
	var names := PackedStringArray()
	for pair: Array in GameDB.shop_items(row):
		names.append(Gacha.item_name(pair[0], pair[1]))
	return " · ".join(names)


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
			var hero := _banner(col, id, 318)
			var title := ShopSkin.text(title_of(id), 42, GOLD)
			ShopSkin.fit(title, 42)
			ShopSkin.place(hero, title, 24, -105, -282, -51, Rect2(0, 1, 1, 0))
			var desc := ShopSkin.text(_item_names(row), 22)
			ShopSkin.fit(desc, 22)
			ShopSkin.place(hero, desc, 25, -53, -274, -15, Rect2(0, 1, 1, 0))
			ShopSkin.place(hero, _buy(id), -256, -91, -19, -19, Rect2(1, 1, 0, 0))
	if not tickets.is_empty():
		col.add_child(ShopSkin.header(T.t("shop.head.tickets")))
		var grid := _grid(col, 3, 0.91)
		for id: String in tickets:
			var tone: Color = GameDB.shop[id]["color"]
			var ticket := Display.create("ticket", 229, tone)
			grid.add_child(ticket)
			ShopSkin.place(ticket, ShopArt.create(id, tone), 5, 4, -5, -110)
			_caption(ticket, title_of(id), 23, IVORY, -108, -72, 4)
			ShopSkin.place(ticket, _buy(id), 7, -68, -7, -3, Rect2(0, 1, 1, 0))
	if not chests.is_empty():
		col.add_child(ShopSkin.header(T.t("shop.head.chests")))
		var boxes := HBoxContainer.new()
		boxes.size_flags_vertical = Control.SIZE_EXPAND_FILL
		boxes.add_theme_constant_override("separation", 12)
		col.add_child(boxes)
		for id: String in chests:
			boxes.add_child(_chest(id))


func _chest(id: String) -> Control:
	var row: Dictionary = GameDB.shop[id]
	var tone: Color = row["color"]
	var chest := Display.create(id, 248, tone)
	var ruby := _gem_total(row) > 0
	chest.size_flags_stretch_ratio = 1.38 if ruby else 1.0
	_caption(chest, title_of(id), 26, tone.lightened(0.54), 9, 47)
	ShopSkin.place(chest, ShopArt.create(id, tone), 10, 44, -10, -121)
	_purse(chest, row, -118, -82)
	ShopSkin.place(chest, _buy(id), 20, -80, -20, -13, Rect2(0, 1, 1, 0))
	return chest


func _purse(parent: Control, row: Dictionary, top: int, bottom: int) -> void:
	ShopSkin.place(parent, _amounts(row), 10, top, -10, bottom, Rect2(0, 1, 1, 0))


func _amounts(row: Dictionary) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 7)
	for group: String in ["gems", "coins"]:
		var amount := _gem_total(row) if group == "gems" else int(row["coins"])
		if amount <= 0:
			continue
		if line.get_child_count() > 0:
			var gap := Control.new()
			gap.custom_minimum_size.x = 7
			line.add_child(gap)
		var token := IconView.create("gem" if group == "gems" else "coin", 28, Color.WHITE, false)
		token.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(token)
		var label := ShopSkin.text(grouped(amount), 23, IVORY)
		label.clip_text = false
		line.add_child(label)
	return line


## 대표 묶음의 전 구성과 나머지 두 상품을 한 화면에서 비교한다.
func _build_packages(col: VBoxContainer) -> void:
	var singles: Array[String] = []
	for id: String in GameDB.shop_ids():
		var row: Dictionary = GameDB.shop[id]
		if not row["kind"] in ["vip", "package"]:
			continue
		if GameDB.shop_perks(row).is_empty() or GameDB.shop_items(row).is_empty():
			singles.append(id)
			continue
		var hero := _banner(col, id, 376)
		var title := ShopSkin.text(title_of(id), 46, GOLD)
		ShopSkin.fit(title, 46)
		ShopSkin.place(hero, title, 25, 51, 388, 114, Rect2())
		var list := VBoxContainer.new()
		list.add_theme_constant_override("separation", 8)
		list.alignment = BoxContainer.ALIGNMENT_CENTER
		ShopSkin.place(hero, list, 29, 114, 366, -104, Rect2(0, 0, 0, 1))
		var names := ShopSkin.text(_item_names(row), 23, IVORY)
		ShopSkin.fit(names, 23)
		list.add_child(names)
		var goods := _amounts(row)
		goods.alignment = BoxContainer.ALIGNMENT_BEGIN
		list.add_child(goods)
		var rule := ShopSkin.panel(Color("efbf7d60"), Color.TRANSPARENT, 0, 0)
		rule.custom_minimum_size.y = 1
		list.add_child(rule)
		_benefits(list, row)
		ShopSkin.place(hero, _buy(id), 23, -94, 325, -17, Rect2(0, 1, 0, 0))
	var grid := _grid(col, 2, 0.94)
	for id: String in singles:
		var row: Dictionary = GameDB.shop[id]
		var tone: Color = row["color"]
		var card := Display.create(id, 350, tone)
		grid.add_child(card)
		_limit(card, id)
		ShopSkin.place(card, ShopArt.create(id, tone), 8, 34, -8, -205)
		_caption(card, title_of(id), 32, tone.lightened(0.57), -211, -167, 18)
		if not GameDB.shop_perks(row).is_empty():
			var items := VBoxContainer.new()
			items.alignment = BoxContainer.ALIGNMENT_CENTER
			items.add_theme_constant_override("separation", 6)
			ShopSkin.place(card, items, 20, -168, -20, -98, Rect2(0, 1, 1, 0))
			_benefits(items, row, true)
		else:
			_purse(card, row, -166, -134)
			_caption(card, T.t("shop.item", [_item_names(row)]), 22, IVORY, -133, -98)
		ShopSkin.place(card, _buy(id), 20, -86, -20, -15, Rect2(0, 1, 1, 0))


func _benefits(list: VBoxContainer, row: Dictionary, centered := false) -> void:
	for perk: String in GameDB.shop_perks(row):
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		list.add_child(line)
		var align := HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
		var label := ShopSkin.text(("" if centered else "✦   ") + T.t("shop.perk." + perk), 22, IVORY if centered else GOLD, align)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ShopSkin.fit(label, 22)
		line.add_child(label)
		var tag := ShopSkin.text(T.t("shop.owned"), 18, ShopSkin.MINT)
		tag.clip_text = false
		line.add_child(tag)
		if not _perks.has(perk):
			_perks[perk] = []
		_perks[perk].append(tag)


func _build_currency(col: VBoxContainer) -> void:
	var top := ShopSkin.header(T.t("shop.head.gems"))
	if _test_store():
		var test := ShopSkin.text(T.t("shop.test_price"), 20, ShopSkin.MINT)
		test.clip_text = false
		top.add_child(test)
	col.add_child(top)
	var grid := _grid(col, 3, 2.0)
	var coins: Array[String] = []
	for id: String in GameDB.shop_ids():
		var row: Dictionary = GameDB.shop[id]
		if row["kind"] != "currency":
			continue
		if int(row["coins"]) > 0:
			coins.append(id)
			continue
		var tier := grid.get_child_count()
		_tiers[id] = tier
		var gem := Display.create("gems", 240, Color("ff6487"))
		grid.add_child(gem)
		ShopSkin.place(gem, ShopArt.create("gems", Color("ff7393"), tier), 7, 3, -7, -141)
		_caption(gem, grouped(_gem_total(row)), 34, IVORY, -147, -103)
		if int(row["bonus"]) > 0:
			_caption(gem, T.t("shop.included", [grouped(int(row["bonus"]))]), 19, ShopSkin.MINT, -107, -78)
		ShopSkin.place(gem, _buy(id), 5, -72, -5, -6, Rect2(0, 1, 1, 0))
	var head := ShopSkin.header(T.t("shop.head.coins"))
	_balance = ShopSkin.text("", 21, Color("97deff"))
	_balance.clip_text = false
	head.add_child(_balance)
	col.add_child(head)
	var counter := VBoxContainer.new()
	counter.size_flags_vertical = Control.SIZE_EXPAND_FILL
	counter.add_theme_constant_override("separation", 5)
	col.add_child(counter)
	for id: String in coins:
		var tier := counter.get_child_count()
		_tiers[id] = tier
		var offer := Display.create("coins", 83, GOLD)
		counter.add_child(offer)
		ShopSkin.place(offer, ShopArt.create("coins", GOLD, tier), 4, 1, 155, -1, Rect2(0, 0, 0, 1))
		var amount := ShopSkin.text(title_of(id), 27, GOLD)
		ShopSkin.fit(amount, 27)
		ShopSkin.place(offer, amount, 165, 0, -258, 0)
		ShopSkin.place(offer, _buy(id), -236, -33, -12, 33, Rect2(1, 0.5, 0, 0))


func _build_confirm() -> ColorRect:
	var dim := ColorRect.new()
	dim.color = Color("050917e6")
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.visible = false
	dim.z_index = OVERLAY_Z
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	_dialog = PanelContainer.new()
	_dialog.custom_minimum_size = Vector2(602, 0)
	_dialog.add_theme_stylebox_override("panel", UiTheme.box(Color("121e38"), Color("f3c47c"), 2, 21, 16))
	_dialog.resized.connect(func() -> void: _dialog.pivot_offset = _dialog.size * 0.5)
	center.add_child(_dialog)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_dialog.add_child(box)
	_review = ShopSkin.text("", 24, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(_review)
	_confirm_art = Control.new()
	_confirm_art.custom_minimum_size = Vector2(330, 128)
	_confirm_art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_confirm_art)
	_confirm_title = ShopSkin.text("", 34, IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	ShopSkin.fit(_confirm_title, 34)
	box.add_child(_confirm_title)
	_confirm_body = _note(box, 22, MUTED)
	_difference = _note(box, 21, ShopSkin.MINT)
	var price := PanelContainer.new()
	price.add_theme_stylebox_override("panel", UiTheme.box(Color("080f21"), Color("3c506c"), 1, 13, 8))
	box.add_child(price)
	var cost := HBoxContainer.new()
	price.add_child(cost)
	_price_caption = ShopSkin.text("", 22, MUTED)
	_price_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cost.add_child(_price_caption)
	_confirm_price = ShopSkin.text("", 32, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_confirm_price.clip_text = false
	cost.add_child(_confirm_price)
	_confirm_note = _note(box, 20, ShopSkin.MINT)
	_confirm_note.text = T.t("shop.test_note")
	confirm_refund = _note(box, 19, MUTED)
	var inset := UiTheme.box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 4)
	inset.content_margin_left = 60
	inset.content_margin_right = 60
	confirm_refund.add_theme_stylebox_override("normal", inset)
	confirm_refund.text = T.t("shop.refund_note")
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 14)
	box.add_child(buttons)
	var cancel := LobbyButton.new()
	cancel.display(LobbyButton.Face.LOCKED, T.t("shop.cancel"))
	cancel.pressed.connect(_cancel)
	_accept = LobbyButton.new()
	_accept.pressed.connect(confirm_purchase)
	for button: LobbyButton in [cancel, _accept]:
		button.custom_minimum_size.y = 76
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(button)
	return dim


func _note(box: VBoxContainer, px: int, tone: Color) -> Label:
	var label := ShopSkin.text("", px, tone, HORIZONTAL_ALIGNMENT_CENTER)
	label.clip_text = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(label)
	return label
