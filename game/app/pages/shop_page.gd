## 공통 탭은 고정하고 각 상품 목록은 독립적으로 스크롤한다. 지급과 결제는 Backend가 담당한다.
class_name ShopPage
extends Control

signal notice_requested(text: String)
signal purchased(item_id: String)
## 스팀판 「보석 모으기」 카드 → 그 창 (attendance · daily · 이벤트 id)
signal earn_requested(id: String)

const StoreDoor := preload("res://game/net/store_door.gd")
const SECTIONS: Array[String] = ["gacha", "special", "packages", "currency"]
const LobbyButton := preload("res://game/ui/lobby_button.gd")
const Banner := preload("res://game/app/pages/shop_banner.gd")
const Review := preload("res://game/app/pages/shop_review.gd")
const Display := preload("res://game/app/pages/shop_display.gd")
const WidePage := preload("res://game/app/wide_page.gd")
const Layout := preload("res://game/app/pages/shop_layout.gd")
const GemSources := preload("res://game/app/pages/gem_sources.gd")
const TAB_ART := {
	"gacha": preload("res://art/gacha/circle.png"),
	"special": preload("res://art/story/star_on.png"),
	"packages": preload("res://art/story/chest_open.png"),
	"currency": preload("res://art/ui/icons/gem.png"),
}
const Slices := preload("res://core/slices.gd")
const TAB_HEIGHT := 80
const GOLD := ShopSkin.GOLD
const IVORY := ShopSkin.IVORY

var gacha: GachaPage
var earn: GemSources
## 가로 배치에서 자리를 옮기는 부품 (shop_layout). 상품 부품은 { card, title, art, buy … }
var wide := false
var top := TAB_HEIGHT + 6.0
var bar: Control
var splits: Dictionary = {}
var bundles: Array[Dictionary] = []
var offers: Array[Dictionary] = []
var singles: Array[Dictionary] = []
var coins: Array[Dictionary] = []
var single_grid: GridContainer
## 확인 창을 로비 전체에 걸었나 (mount_review)
var mounted := false
var safe := { "top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0 }
var _section := "gacha"
var _chips: Dictionary = {}
var _hosts: Dictionary = {}
var _marker: Control
var _currency_scroll: ScrollContainer
var _coin_group: Control
var _prices := {}
var _jump: Button
var _switch: Tween
var _modal: Tween
var _dialog: Review
var _center := CenterContainer.new()
var _confirm_price: Label
var _confirm_note: Label
## 현금 상품의 청약철회 제한 안내 (환불 정책 3조 — 구매 화면에 미리 표시)
var confirm_refund: Label
var _confirm_art: Control
var _review: Label
var _price_caption: Label
var _difference: Label
var _accept: Review.Plate.Press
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
	Backend.store_changed.connect(_reprice)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Layout.backdrop(self)
	_build_tabs()
	for id: String in SECTIONS:
		var host := Control.new()
		host.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var inset := 0 if id == "gacha" else ShopSkin.SIDE
		ShopSkin.place(self, host, inset, TAB_HEIGHT + 6, -inset, -10)
		_hosts[id] = host
	Slices.build([_add_summons, func() -> void: _build_special(ShopSkin.list_in(_hosts["special"])),
			func() -> void: _build_packages(ShopSkin.list_in(_hosts["packages"], 10)), _build_currency, _build_confirm, _open])


func _add_summons() -> void:
	gacha = GachaPage.new()
	gacha.notice_requested.connect(func(text: String) -> void: notice_requested.emit(text))
	(_hosts["gacha"] as Control).add_child(gacha)


func _open() -> void:
	WidePage.follow(self, _fit_screen)
	Profile.currency_changed.connect(_wallet_changed)
	show_section(_section)
	visibility_changed.connect(_on_visibility_changed)


func _fit_screen() -> void:
	if not is_inside_tree():
		return
	var on := WidePage.suits(self)
	WidePage.place(self, on)
	if on != wide:
		wide = on
		Layout.arrange(self, on)
	Layout.fit(self)
	Layout.fit_review(self)
	_fit_currency()


func _build_tabs() -> void:
	bar = Display.create("rail", 0, GOLD)
	bar.parts = SECTIONS.filter(Edition.has_section).size()
	ShopSkin.place(self, bar, ShopSkin.SIDE, 5, -ShopSkin.SIDE, TAB_HEIGHT - 3, Rect2(0, 0, 1, 0))
	_marker = Display.create("active", 0, GOLD)
	bar.add_child(_marker)
	for i: int in SECTIONS.size():
		var id := SECTIONS[i]
		var span := Edition.section_span(id, SECTIONS)
		var chip := Button.new()
		chip.focus_mode = Control.FOCUS_NONE
		chip.accessibility_name = T.t("shop.tab." + id)
		chip.set_meta(ClickFx.KEEP_SCALE, true)
		for state: String in ["normal", "hover", "pressed"]:
			chip.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		chip.pressed.connect(show_section.bind(id))
		ShopSkin.place(bar, chip, 3, 4, -3, -4, Rect2(span.x, 0, span.y, 1))
		chip.visible = Edition.has_section(id)
		_chips[id] = chip
		var line := BoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_theme_constant_override("separation", 6)
		ShopSkin.place(chip, line, 0, 0, 0, 0)
		chip.set_meta("line", line)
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
		_fit_tab(chip)


func _fit_tab(chip: Button) -> void:
	var sizes: Array[int] = [24, 22, 20, 18, 16]
	FitText.pick(chip.get_meta("title"), sizes, Vector2(chip.size.x - (Layout.TAB_SIDE * 2.0 if wide else 66.0), 0))
	if chip == _chips[_section]:
		_marker.size = chip.size
		_marker.position = chip.position


func section() -> String:
	return _section


func go_back() -> bool:
	if confirm_open():
		_cancel()
		return true
	if _section != "gacha":
		return false
	if gacha.waiting():
		return true
	if gacha.reveal.is_playing():
		if gacha.reveal.is_done():
			gacha.reveal.close()
		else:
			gacha.reveal.skip()
	elif gacha.is_rates_open():
		gacha.close_rates()
	elif not gacha.is_home():
		gacha.show_home()
	else:
		return false
	return true


func show_currency(kind: String) -> void:
	if confirm_open():
		return
	show_section("currency")
	_scroll_currency.call_deferred(kind)


func _scroll_currency(kind: String) -> void:
	if _section != "currency":
		return
	if kind == "coin":
		_currency_scroll.ensure_control_visible(_coin_group)
	else:
		_currency_scroll.scroll_vertical = 0


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		_cancel()
	else:
		refresh()


func show_section(id: String) -> void:
	if not _hosts.has(id) or confirm_open() or gacha.waiting() or gacha.reveal.is_playing():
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
		host.position.y = top
		host.modulate = Color.WHITE
		var chip: Button = _chips[key]
		var icon: TextureRect = chip.get_meta("icon")
		icon.modulate = Color.WHITE if on else Color("c5c8de")
		if on and key == "gacha":
			icon.modulate = Color("642d12")
		icon.scale = Vector2.ONE
		icon.rotation = 0.0
		var title: Label = chip.get_meta("title")
		title.add_theme_constant_override("outline_size", 0 if on else 3)
		title.add_theme_color_override("font_color", Color("4c230e") if on else IVORY)
		Layout.tint_note(chip, on)
	var active: Button = _chips[id]
	_marker.size = active.size
	if animate:
		var page: Control = _hosts[id]
		var art: TextureRect = active.get_meta("icon")
		_switch = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		_switch.tween_property(_marker, "position", active.position, 0.22)
		_switch.tween_property(art, "scale", Vector2.ONE, 0.32).from(Vector2.ONE * 0.77).set_trans(Tween.TRANS_BACK)
		_switch.tween_property(art, "rotation", 0.0, 0.33).from(direction * -0.24).set_trans(Tween.TRANS_BACK)
		_switch.tween_property(page, "position:y", top, 0.22).from(top + 18)
		_switch.tween_property(page, "modulate:a", 1.0, 0.18).from(0.24)
	else:
		_marker.position = active.position
	refresh()


func refresh() -> void:
	for id: String in buy_buttons:
		var row: Dictionary = GameDB.shop[id]
		var b: LobbyButton = buy_buttons[id]
		if not row["once"] and b.disabled == _buying and not b.text.is_empty():
			continue
		var status := _unavailable(id)
		b.disabled = _buying or status != ""
		var face := LobbyButton.Face.ENHANCE if row["pay"] == "gems" else LobbyButton.Face.DEPLOY
		b.display(LobbyButton.Face.LOCKED if b.disabled else face, status if status != "" else _prices[id])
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
	var amount := Profile.currency("gems")
	if _balance.get_meta("amount", -1) != amount:
		_balance.set_meta("amount", amount)
		_balance.text = T.t("shop.gem_balance", [T.number(amount)])


## 같은 혜택만 주는 상품은 다른 묶음으로 혜택을 모두 받았을 때도 잠근다.
static func _unavailable(id: String) -> String:
	var row: Dictionary = GameDB.shop[id]
	if row["once"] and Profile.bought(id) > 0:
		return T.t("shop.bought")
	if str(row.get("perks", "")).is_empty():
		return ""
	var perks := GameDB.shop_perks(row)
	if not perks.is_empty() and int(row["coins"]) + _gem_total(row) == 0 \
			and GameDB.shop_items(row).is_empty() and GameDB.shop_tickets(row).is_empty() \
			and perks.all(Profile.has_perk):
		return T.t("shop.owned")
	return ""


static func _gem_total(row: Dictionary) -> int:
	return int(row.get("gems", 0)) + int(row.get("bonus", 0))


static func _test_store() -> bool:
	if StoreDoor.on():
		return false
	if Backend.is_online():
		return GameDB.bal("backend.store", "test") == "test"
	return bool(GameDB.bal("shop.test_purchase", true))


## 가격 단추 글: 원 상품은 "19,000원", 보석 상품은 "보석 250"
static func price_of(row: Dictionary, id := "") -> String:
	if StoreDoor.on() and StoreDoor.prices.has(id):
		return StoreDoor.prices[id]
	if str(row.get("pay", "krw")) == "gems":
		return T.t("shop.price_gems", [T.number(int(row.get("price", 0)))])
	return "…" if StoreDoor.on() else price_text(int(row.get("price", 0)))


## 목록 · 구매 확인 · 완료 안내가 모두 보너스를 합산한 지급량을 쓴다.
static func title_of(item_id: String) -> String:
	var row: Dictionary = GameDB.shop.get(item_id, {})
	if str(row.get("kind", "")) == "currency":
		if int(row.get("gems", 0)) > 0:
			return T.t("shop.gems", [T.number(_gem_total(row))])
		return T.t("shop.coins", [T.number(int(row.get("coins", 0)))])
	return T.t("shop.%s.name" % item_id)


static func price_text(won: int) -> String:
	return T.t("shop.price", [T.number(won)])


## 상품 카드에 보일 줄: 평생 혜택 → 재화 → 함께 주는 물건
static func contents(item_id: String, review := false) -> Array[String]:
	var row: Dictionary = GameDB.shop.get(item_id, {})
	var out: Array[String] = []
	for perk: String in GameDB.shop_perks(row):
		var held := "  ·  " + T.t("shop.owned") if review and Profile.has_perk(perk) else ""
		out.append(T.t("shop.perk." + perk) + held)
	if int(row.get("gems", 0)) > 0:
		out.append(T.t("shop.gems", [T.number(_gem_total(row))]))
	if int(row.get("bonus", 0)) > 0:
		out.append(T.t("shop.gem_base", [T.number(int(row["gems"])), T.number(int(row["bonus"]))]))
	if int(row.get("coins", 0)) > 0:
		out.append(T.t("shop.coins", [T.number(int(row["coins"]))]))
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
	var goods := _amounts(row) if _separate_amounts(row) else null
	_dialog.prepare(row["once"], goods)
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


static func _separate_amounts(row: Dictionary) -> bool:
	return not GameDB.shop_items(row).is_empty() and _gem_total(row) + int(row["coins"]) > 0


func _refresh_review() -> void:
	var row: Dictionary = GameDB.shop[_pending]
	var cash: bool = row["pay"] == "krw"
	var remaining := Profile.currency("gems") - int(row["price"])
	_review.text = T.t("shop.review" if cash else "shop.exchange_review")
	ShopSkin.fit_now(_review, 36)
	_confirm_title.text = title_of(_pending)
	ShopSkin.fit_now(_confirm_title, 33)
	var lines := contents(_pending, true)
	if _separate_amounts(row):
		lines.erase(T.t("shop.gems", [T.number(_gem_total(row))]))
		lines.erase(T.t("shop.coins", [T.number(int(row["coins"]))]))
	if row["kind"] == "currency":
		lines.pop_front()
		if lines.is_empty():
			lines.append(T.t("shop.gem_balance", [T.number(Profile.currency("gems"))]))
	_confirm_body.text = "\n".join(lines)
	_confirm_body.add_theme_font_size_override("font_size", 22 if lines.size() > 2 else 25)
	_difference.visible = not cash or GameDB.shop_perks(row).any(Profile.has_perk)
	_difference.text = T.t("shop.no_stack")
	var short := not cash and remaining < 0
	if not cash:
		_difference.text = T.t("shop.gem_short", [T.number(-remaining)]) if short else T.t("shop.gem_after", [T.number(remaining)])
	_difference.add_theme_color_override("font_color", GOLD if cash else Color("ffaca4") if short else ShopSkin.MINT)
	_price_caption.text = T.t("shop.pay_total" if cash else "shop.gem_cost")
	_confirm_price.text = price_of(row, _pending)
	_confirm_price.add_theme_color_override("font_color", GOLD if cash else Color("8de4ff"))
	_confirm_note.visible = cash and _test_store()
	confirm_refund.visible = cash
	_accept.disabled = short
	_dialog.cancel.say(T.t("shop.cancel"), short)
	_accept.say(T.t("shop.confirm" if cash else "shop.exchange"), not short)
	_dialog.fit_buttons()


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


## 장터가 그 나라의 값을 알려 줬다 → 단추를 다시 적는다
func _reprice() -> void:
	for id: String in buy_buttons:
		_prices[id] = price_of(GameDB.shop[id], id)
		(buy_buttons[id] as Button).text = ""
	refresh()


func buying() -> bool:
	return _buying


func _on_bought(result: Dictionary, id: String) -> void:
	_buying = false
	refresh()
	if not bool(result["ok"]):
		_last_ok = false
		Sfx.play("deny")
		var error := str(result.get("error", ""))
		var known := { Backend.ERR_SHORT: "shop.no_gems", Backend.ERR_SOLD_OUT: "shop.already", Backend.ERR_STORE: "shop.store_soon",
				"pay_cancelled": "shop.pay_cancelled", "pay_pending": "shop.pay_pending", "pay_later": "shop.pay_later", "pay_failed": "shop.pay_failed" }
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
	_prices[id] = price_of(GameDB.shop[id], id)
	button.accessibility_name = title_of(id) + " · " + str(_prices[id])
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


func _caption(parent: Control, value: String, px: int, tone: Color, above: float, below: float, pad := 10) -> Label:
	var label := ShopSkin.text(value, px, tone, HORIZONTAL_ALIGNMENT_CENTER)
	ShopSkin.fit(label, px)
	var anchor := 1 if above < 0 else 0
	ShopSkin.place(parent, label, pad, above, -pad, below, Rect2(0, anchor, 1, 0))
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
			var hero := _banner(col, id, 286)
			var title := ShopSkin.text(title_of(id), 42, GOLD)
			ShopSkin.fit(title, 42)
			ShopSkin.place(hero, title, 24, -105, -282, -51, Rect2(0, 1, 1, 0))
			var desc := ShopSkin.text(_item_names(row), 22)
			ShopSkin.fit(desc, 22)
			ShopSkin.place(hero, desc, 25, -53, -274, -15, Rect2(0, 1, 1, 0))
			var buy := _buy(id)
			ShopSkin.place(hero, buy, -256, -91, -19, -19, Rect2(1, 1, 0, 0))
			bundles.append({ "card": hero, "title": title, "desc": desc, "buy": buy })
	splits["special"] = Layout.Split.new(col, Layout.cards(bundles))
	if not tickets.is_empty():
		col.add_child(ShopSkin.header(T.t("shop.head.tickets")))
		var grid := _grid(col, mini(3, tickets.size()), 0.91)
		for id: String in tickets:
			var tone: Color = GameDB.shop[id]["color"]
			var ticket := Display.create("ticket", 229, tone)
			grid.add_child(ticket)
			ShopSkin.place(ticket, ShopArt.create(id, tone), 5, 4, -5, -110)
			_caption(ticket, title_of(id), 23, IVORY, -108, -72, 4)
			ShopSkin.place(ticket, _buy(id), 9, -72, -9, -9, Rect2(0, 1, 1, 0))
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


func _purse(parent: Control, row: Dictionary, above: int, below: int) -> Control:
	var line := _amounts(row)
	ShopSkin.place(parent, line, 10, above, -10, below, Rect2(0, 1, 1, 0))
	return line


func _amounts(row: Dictionary) -> HBoxContainer:
	return ShopSkin.amounts({ "gem": _gem_total(row), "coin": int(row["coins"]) })


## 용사가 든 대표 묶음의 전 구성과 나머지 두 상품을 한 화면에서 비교한다.
func _build_packages(col: VBoxContainer) -> void:
	var plain: Array[String] = []
	for id: String in GameDB.shop_ids():
		var row: Dictionary = GameDB.shop[id]
		if not row["kind"] in ["vip", "package"]:
			continue
		if not GameDB.shop_items(row).any(func(pair: Array) -> bool: return str(pair[0]) == "character"):
			plain.append(id)
			continue
		var hero := _banner(col, id, 320)
		var title := ShopSkin.text(title_of(id), 46, GOLD)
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
		if not GameDB.shop_perks(row).is_empty():
			var rule := ShopSkin.panel(Color("efbf7d60"), Color.TRANSPARENT, 0, 0)
			rule.custom_minimum_size.y = 1
			list.add_child(rule)
			_benefits(list, row)
		var buy := _buy(id)
		ShopSkin.place(hero, buy, 23, -94, 325, -17, Rect2(0, 1, 0, 0))
		offers.append({ "card": hero, "title": title, "list": list, "buy": buy })
		hero.resized.connect(Layout.fit_package.bind(self, offers[-1]))
		Layout.fit_package(self, offers[-1])
	splits["packages"] = Layout.Split.new(col, Layout.cards(offers))
	single_grid = _grid(col, 2, 0.94)
	for id: String in plain:
		var row: Dictionary = GameDB.shop[id]
		var tone: Color = row["color"]
		var card := Display.create(id, 290, tone)
		single_grid.add_child(card)
		_limit(card, id)
		var art := ShopArt.create(id, tone)
		ShopSkin.place(card, art, 8, 47, -8, -195)
		var name_tag := _caption(card, title_of(id), 32, tone.lightened(0.57), -200, -158, 18)
		var rows: Array[Control] = []
		if not GameDB.shop_perks(row).is_empty():
			var items := VBoxContainer.new()
			items.alignment = BoxContainer.ALIGNMENT_CENTER
			items.add_theme_constant_override("separation", 6)
			ShopSkin.place(card, items, 20, -157, -20, -88, Rect2(0, 1, 1, 0))
			_benefits(items, row, true)
			rows.append(items)
		else:
			rows.append(_purse(card, row, -156, -124))
			rows.append(_caption(card, T.t("shop.item", [_item_names(row)]), 22, IVORY, -123, -88))
		var buy := _buy(id)
		ShopSkin.place(card, buy, 20, -81, -20, -12, Rect2(0, 1, 1, 0))
		singles.append({ "card": card, "title": name_tag, "art": art, "rows": rows, "buy": buy })
		card.resized.connect(Layout.fit_single.bind(self, singles[-1]))
		Layout.fit_single(self, singles[-1])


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


func _build_currency() -> void:
	var col := ShopSkin.list_in(_hosts["currency"], 10)
	_currency_scroll = col.get_parent_control() as ScrollContainer
	var head_gems := ShopSkin.header(T.t("shop.earn.head" if Edition.steam else "shop.head.gems"))
	if Edition.steam or _test_store():
		var test := ShopSkin.text(T.t("shop.earn.sub" if Edition.steam else "shop.test_price"), 20, ShopSkin.MINT)
		test.clip_text = false
		head_gems.add_child(test)
	col.add_child(head_gems)
	_jump = LobbyButton.new()
	_jump.display(LobbyButton.Face.ENHANCE, T.t("shop.head.coins"))
	_jump.custom_minimum_size = Vector2(248 if Profile.language() == "en" else 174, 52)
	_jump.pressed.connect(_scroll_currency.bind("coin"))
	head_gems.add_child(_jump)
	_currency_scroll.resized.connect(_fit_currency)
	_fit_currency()
	var grid := _grid(col, 3, 2.0)
	var exchange: Array[String] = []
	for id: String in GameDB.shop_ids():
		var row: Dictionary = GameDB.shop[id]
		if row["kind"] != "currency":
			continue
		if int(row["coins"]) > 0:
			exchange.append(id)
			continue
		var tier := grid.get_child_count()
		_tiers[id] = tier
		var gem := Display.create("gems", 250, Color("ff6487").lerp(GOLD, tier * 0.14))
		grid.add_child(gem)
		ShopSkin.place(gem, ShopArt.create("gems", Color("ff7393"), tier), 10, 5, -10, -147)
		_caption(gem, T.number(_gem_total(row)), 34, IVORY, -147, -103)
		if int(row["bonus"]) > 0:
			_caption(gem, T.t("shop.included", [T.number(int(row["bonus"]))]), 19, ShopSkin.MINT, -107, -78)
		ShopSkin.place(gem, _buy(id), 9, -77, -9, -10, Rect2(0, 1, 1, 0))
	var lead: Array[Control] = [head_gems, GemSources.instead(grid, self) if Edition.steam else grid]
	splits["currency"] = Layout.Split.new(col, lead)
	var head := ShopSkin.header(T.t("shop.head.coins"))
	_balance = ShopSkin.text("", 21, Color("97deff"))
	_balance.clip_text = false
	head.add_child(_balance)
	col.add_child(head)
	var counter := VBoxContainer.new()
	counter.size_flags_vertical = Control.SIZE_EXPAND_FILL
	counter.add_theme_constant_override("separation", 5)
	_coin_group = counter
	col.add_child(counter)
	for id: String in exchange:
		var tier := counter.get_child_count()
		_tiers[id] = tier
		var offer := Display.create("coins", 83, GOLD)
		counter.add_child(offer)
		var art := ShopArt.create("coins", GOLD, tier)
		ShopSkin.place(offer, art, 4, 1, 155, -1, Rect2(0, 0, 0, 1))
		var amount := ShopSkin.text(title_of(id), 27, GOLD)
		ShopSkin.fit(amount, 27)
		ShopSkin.place(offer, amount, 165, 0, -258, 0)
		var buy := _buy(id)
		ShopSkin.place(offer, buy, -236, -33, -12, 33, Rect2(1, 0.5, 0, 0))
		coins.append({ "card": offer, "art": art, "amount": amount, "buy": buy })


func _fit_currency() -> void:
	_jump.visible = not wide and _currency_scroll.size.y < 881


## 로비의 고정 메뉴도 덮는다. 독립적으로 생성한 상점은 자체 영역에서 확인한다.
func mount_review(host: Control, margins: Dictionary) -> void:
	_confirm.reparent(host, false)
	_confirm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe = margins
	mounted = true
	_confirm.resized.connect(_refit_review)
	Layout.fit_review(self)


## 가로 폰은 화면을 돌리면 노치가 옆으로 온다 → 안전 영역을 다시 잰다
func _refit_review() -> void:
	if is_inside_tree():
		safe = SafeArea.margins(get_viewport())
		Layout.fit_review(self)


func _build_confirm() -> void:
	var dim := ColorRect.new()
	dim.color = Color("050917e6")
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.visible = false
	dim.z_index = 100
	_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(_center)
	_dialog = Review.new()
	_center.add_child(_dialog)
	_dialog.build(dim)
	_review = _dialog.heading
	_confirm_title = _dialog.product
	_confirm_art = _dialog.artwork
	_confirm_body = _dialog.contents
	_difference = _dialog.difference
	_price_caption = _dialog.total
	_confirm_price = _dialog.price
	_confirm_note = _dialog.test_note
	confirm_refund = _dialog.refund
	_accept = _dialog.accept
	_dialog.cancel.pressed.connect(_cancel)
	_accept.pressed.connect(confirm_purchase)
	_confirm = dim
	add_child(dim)
