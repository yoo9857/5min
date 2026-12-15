## 시즌 배너 → 오늘의 무료 기회 → 세 종류의 뽑기와 확정까지 남은 횟수. 작은 화면에서도 마지막 종류까지 스크롤한다.
class_name GachaHome
extends Control

signal pool_picked(pool: String)

const FREE_SLIDE := "free"
const SEASON_SLIDE := "season"
const BANNER_ART := "res://art/gacha/%s.jpg"
const CAROUSEL_HEIGHT := 302
const ROW_HEIGHT := 116
const DAY_SEC := 86400
const FREE_ART := "res://art/ui/icons/gacha.png"
const FREE_COLOR := Color(1.0, 0.45, 0.5)
const FREE_TEXT := ShopSkin.MINT

var carousel: GachaCarousel
var free_button: Button
var rows: Dictionary = {}
var _row_parts: Dictionary = {}
var _event_reset: Label
var _clock := 1.0
var _season_tail: Label
var _next: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := ShopSkin.list_in(self, 11)
	var frame := ShopSkin.card(CAROUSEL_HEIGHT, ShopSkin.GOLD, true)
	col.add_child(frame)
	carousel = GachaCarousel.new()
	carousel.picked.connect(_on_slide_picked)
	ShopSkin.place(frame, carousel, 8, 8, -8, -8)
	var event := _build_event()
	event.visible = bool(GameDB.bal("gacha.free_daily", false))
	col.add_child(event)
	var head := ShopSkin.header(T.t("gacha.home.list"))
	_season_tail = ShopSkin.text("", 20, ShopSkin.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_season_tail.clip_text = false
	head.add_child(_season_tail)
	col.add_child(head)
	for id: String in Gacha.POOLS:
		col.add_child(_build_row(id))
	_next = ShopSkin.text("", 19, ShopSkin.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_next.custom_minimum_size.y = 34
	col.add_child(_next)
	refresh()


## 무료가 남은 첫 묶음 ("" = 오늘은 다 씀)
static func free_pool() -> String:
	for id: String in Gacha.POOLS:
		if Gacha.free_ready(id):
			return id
	return ""


static func free_left() -> int:
	return Gacha.POOLS.filter(func(id: String) -> bool: return Gacha.free_ready(id)).size()


## 하루가 바뀔 때(무료 뽑기 초기화)까지 남은 초 — 서버 모드면 서버 기준
static func seconds_to_reset() -> int:
	return Gacha.seconds_to_next_day()


static func banner(banner_name: String) -> Texture2D:
	var path := BANNER_ART % banner_name
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## "종료까지 29일" / 마지막 날은 "오늘 종료"
static func season_left_text(season: Dictionary) -> String:
	var days := Gacha.days_until(str(season.get("end", "")))
	return T.t("gacha.season.left", [days]) if days > 0 else T.t("gacha.season.last")


static func clock_text(seconds: int) -> String:
	@warning_ignore("integer_division")
	return "%02d:%02d:%02d" % [seconds / 3600, seconds / 60 % 60, seconds % 60]


func refresh() -> void:
	if carousel == null:
		return
	var slides: Array[Dictionary] = []
	var season := Gacha.season()
	if not season.is_empty():
		var star := Gacha.pickup(Gacha.POOLS[0])
		slides.append({ "id": SEASON_SLIDE, "kicker": T.t("gacha.season"), "title": Gacha.season_name(season), "sub": Gacha.season_sub(season),
				"tail": season_left_text(season), "color": Gacha.season_color(season, UiTheme.GOLD), "art": banner("season_" + str(season["id"])),
				"texture": Gacha.item_texture(Gacha.POOLS[0], star) if star != "" else null, "free": false })
	if bool(GameDB.bal("gacha.free_daily", false)):
		slides.append({ "id": FREE_SLIDE, "kicker": T.t("gacha.home.events"), "title": T.t("gacha.event.free.title"), "sub": T.t("gacha.event.free.desc"),
				"color": FREE_COLOR, "art": banner("free"), "texture": load(FREE_ART) as Texture2D if ResourceLoader.exists(FREE_ART) else null, "free": free_left() > 0 })
	for id: String in Gacha.POOLS:
		var rates := Gacha.rates(id)
		slides.append({ "id": id, "kicker": T.t("gacha.pool." + id), "title": T.t("gacha.title." + id), "sub": T.t("gacha.sub." + id),
				"color": GachaStage.POOL_COLORS.get(id, Color.WHITE), "art": banner("pool_" + id),
				"texture": Gacha.item_texture(id, str(rates[0]["item"])) if not rates.is_empty() else null, "free": Gacha.free_ready(id) })
	carousel.set_slides(slides)
	_season_tail.text = "%s · %s" % [Gacha.season_name(season), season_left_text(season)] if not season.is_empty() else ""
	_season_tail.add_theme_color_override("font_color", Gacha.season_color(season, UiTheme.TEXT_DIM))
	var coming := Gacha.next_season()
	_next.visible = not coming.is_empty()
	if not coming.is_empty():
		_next.text = T.t("gacha.season.next", [Gacha.season_name(coming), Gacha.days_until(str(coming["start"]))])
	free_button.text = T.t("gacha.event.free.go", [free_left(), Gacha.POOLS.size()])
	free_button.disabled = free_left() == 0
	_tick_clock()
	for id: String in rows:
		var parts: Dictionary = _row_parts[id]
		var free := Gacha.free_ready(id)
		var ticket := not free and Gacha.ticket_ready(id, 1)
		(parts["icon"] as Control).visible = not free and not ticket
		var cost: Label = parts["cost"]
		cost.text = T.t("gacha.pull.free") if free else T.t("gacha.pull.ticket", [Profile.tickets(id)]) if ticket else str(Gacha.cost(id, 1))
		cost.add_theme_color_override("font_color", FREE_TEXT if free or ticket else UiTheme.TEXT)
		var pity: Label = parts["pity"]
		pity.visible = Gacha.pity_limit(id) > 0
		pity.text = T.t("gacha.pity", [TowerPage.rarity_name(Gacha.top_rarity(id)), Gacha.pity_left(id)])
		var track: ProgressBar = parts["track"]
		track.max_value = maxi(1, Gacha.pity_limit(id))
		track.value = Gacha.pity_limit(id) - Gacha.pity_left(id)
		track.visible = pity.visible and track.value > 0
		var pick := Gacha.pickup(id)
		var up: Label = parts["up"]
		up.visible = pick != ""
		up.text = T.t("gacha.pickup.line", [Gacha.item_name(id, pick)]) if pick != "" else ""
		up.add_theme_color_override("font_color", Gacha.season_color(season, UiTheme.GOLD))
		var rates := Gacha.rates(id)
		(parts["thumb"] as TextureRect).texture = Gacha.item_texture(id, pick if pick != "" else str(rates[0]["item"])) if not rates.is_empty() else null


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock += delta
	if _clock >= 1.0:
		_clock = 0.0
		_tick_clock()


func _tick_clock() -> void:
	_event_reset.text = T.t("gacha.event.reset", [clock_text(seconds_to_reset())])


func _on_slide_picked(id: String) -> void:
	if id == FREE_SLIDE:
		_go_free()
	else:
		pool_picked.emit(Gacha.POOLS[0] if id == SEASON_SLIDE else id)


func _go_free() -> void:
	var id := free_pool()
	pool_picked.emit(id if id != "" else Gacha.POOLS[0])


func _build_event() -> Control:
	var card := ShopSkin.card(128, ShopSkin.GOLD)
	ShopSkin.place(card, ShopArt.create("daily", ShopSkin.GOLD), 14, 8, 124, -8, Rect2(0, 0, 0, 1))
	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 1)
	ShopSkin.place(card, content, 134, 6, -222, -6)
	var title := ShopSkin.text(T.t("gacha.event.free.title"), 27, ShopSkin.GOLD)
	ShopSkin.fit(title, 27)
	content.add_child(title)
	var desc := ShopSkin.text(T.t("gacha.event.free.desc"), 20, ShopSkin.MUTED)
	ShopSkin.fit(desc, 20)
	content.add_child(desc)
	_event_reset = ShopSkin.text("", 20, ShopSkin.MINT)
	content.add_child(_event_reset)
	free_button = Button.new()
	ShopSkin.action(free_button, 24)
	free_button.pressed.connect(_go_free)
	ShopSkin.place(card, free_button, -210, -35, -20, 31, Rect2(1, 0.5, 0, 0))
	return card


func _build_row(id: String) -> Button:
	var row := Button.new()
	row.custom_minimum_size.y = ROW_HEIGHT
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed"]:
		row.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	row.pressed.connect(func() -> void: pool_picked.emit(id))
	var tone: Color = GachaStage.POOL_COLORS[id]
	ShopSkin.background(row, tone)
	var ring := TextureRect.new()
	ring.texture = preload("res://art/gacha/circle_outer.png")
	ring.modulate = Color(tone, 0.48)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ring.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ShopSkin.place(row, ring, 21, -47, 115, 47, Rect2(0, 0.5, 0, 0))
	var thumb := TextureRect.new()
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ShopSkin.place(row, thumb, 14, -54, 122, 54, Rect2(0, 0.5, 0, 0))
	var info := VBoxContainer.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 0)
	ShopSkin.place(row, info, 136, 4, -190, -4)
	var title := ShopSkin.text(T.t("gacha.title." + id), 28, ShopSkin.IVORY)
	info.add_child(title)
	var up := ShopSkin.text("", 20, tone)
	info.add_child(up)
	var pity := ShopSkin.text("", 19, ShopSkin.MUTED)
	info.add_child(pity)
	var track := ProgressBar.new()
	track.show_percentage = false
	track.custom_minimum_size.y = 5
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_theme_stylebox_override("background", UiTheme.box(Color("090f1d"), Color.TRANSPARENT, 0, 0, 3))
	track.add_theme_stylebox_override("fill", UiTheme.box(tone, Color.TRANSPARENT, 0, 0, 3))
	info.add_child(track)
	var price := HBoxContainer.new()
	price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price.alignment = BoxContainer.ALIGNMENT_END
	price.add_theme_constant_override("separation", 6)
	ShopSkin.place(row, price, -185, -27, -59, 27, Rect2(1, 0.5, 0, 0))
	var icon := IconView.create(str(GachaPage.CURRENCY_ICONS.get(Gacha.currency(id), "coin")), 28)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	price.add_child(icon)
	var cost := ShopSkin.text("", 23)
	cost.clip_text = false
	price.add_child(cost)
	var arrow := ArrowMark.new()
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShopSkin.place(row, arrow, -51, -18, -15, 18, Rect2(1, 0.5, 0, 0))
	rows[id] = row
	_row_parts[id] = { "icon": icon, "cost": cost, "pity": pity, "up": up, "thumb": thumb, "track": track }
	return row
