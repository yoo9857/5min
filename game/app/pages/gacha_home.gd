## 시즌 배너에 무료 보상을 걸고, 용사 원화 아래에 단조와 발굴을 나란히 둔다.
class_name GachaHome
extends Control

signal pool_picked(pool: String)
signal day_changed

const FREE_SLIDE := "free"
const SEASON_SLIDE := "season"
const BANNER_ART := "res://art/gacha/%s.jpg"
const CAROUSEL_HEIGHT := 302
const DAILY_HEIGHT := 76
const DAILY_OVERLAP := 10
const HERO_HEIGHT := 210
const PAIR_HEIGHT := 246
const PAIR_RATIO := 1.16
const ROW_LEAST := 150.0
const DAY_SEC := 86400
const FREE_ART := "res://art/ui/icons/gacha.png"
const FREE_COLOR := Color(1.0, 0.45, 0.5)
const PoolRow := preload("res://game/app/pages/gacha_home_row.gd")
const SummonSkin := preload("res://game/app/pages/summon_skin.gd")
const Action := preload("res://game/app/pages/summon_action.gd")
const Split := preload("res://game/app/pages/wide_split.gd")

## 가로 화면: 왼쪽 = 큰 배너와 무료 보상, 오른쪽 = 세 묶음을 위에서 아래로
var wide := false
var carousel: GachaCarousel
var free_button: Button
var rows: Dictionary = {}
var _row_parts: Dictionary[String, PoolRow] = {}
var _daily_face: Action
var _column: VBoxContainer
var _feature: Control
var _frame: Control
var _day := ""
var _event_reset: Label
var _clock := 1.0
var _season_tail: Label
var _heading: HBoxContainer
var _next: Label
var _pair := BoxContainer.new()
var _split: Split


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column = ShopSkin.list_in(self, 10)
	_feature = Control.new()
	_feature.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var daily := bool(GameDB.bal("gacha.free_daily", false))
	_column.add_child(_feature)
	_frame = Control.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.draw.connect(SummonSkin.border.bind(_frame))
	ShopSkin.place(_feature, _frame, 0, 0, 0, CAROUSEL_HEIGHT, Rect2(0, 0, 1, 0))
	carousel = GachaCarousel.new()
	carousel.picked.connect(_on_slide_picked)
	ShopSkin.place(_frame, carousel, 6, 6, -6, -6)
	var trim := Control.new()
	trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trim.draw.connect(SummonSkin.corners.bind(trim))
	ShopSkin.place(_frame, trim, 6, 6, -6, -6)
	var event := _build_event()
	event.visible = daily
	ShopSkin.place(_feature, event, 10, -DAILY_HEIGHT, -10, 0, Rect2(0, 1, 1, 0))
	_heading = ShopSkin.header(T.t("gacha.home.list"))
	_season_tail = ShopSkin.text("", 20, ShopSkin.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_season_tail.clip_text = false
	_heading.add_child(_season_tail)
	_column.add_child(_heading)
	_column.add_child(_build_row("character"))
	_pair.add_theme_constant_override("separation", 12)
	_pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pair.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pair.size_flags_stretch_ratio = PAIR_RATIO
	_column.add_child(_pair)
	for id: String in Gacha.POOLS:
		if id != "character":
			_pair.add_child(_build_row(id))
	_next = ShopSkin.text("", 19, ShopSkin.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_column.add_child(_next)
	_split = Split.new(_column, [_feature] as Array[Control])
	resized.connect(_fit_home)
	_fit_home()
	refresh()


func arrange(on: bool) -> void:
	wide = on
	_pair.vertical = on
	_pair.size_flags_stretch_ratio = 2.06 if on else PAIR_RATIO
	_feature.size_flags_vertical = Control.SIZE_EXPAND_FILL if on else Control.SIZE_FILL
	for part: PoolRow in _row_parts.values():
		part.roomy = on
	_fit_home()


func _fit_wide(ribbon: int) -> void:
	_split.arrange(true, 0.5, 460.0, 820.0)
	_heading.visible = true
	_frame.custom_minimum_size.y = 0
	_feature.custom_minimum_size.y = 0
	ShopSkin.pin(_frame, 0, 0, 0, -ribbon)
	_column.add_theme_constant_override("separation", 12)
	_next.custom_minimum_size.y = 26
	for pool: String in rows:
		(rows[pool] as Button).custom_minimum_size.y = ROW_LEAST


## 짧은 화면에서도 세 단추가 먼저 보이도록 배너와 원화 여백부터 줄인다.
## 최소 높이보다 작아질 때는 기존 스크롤을 쓴다.
func _fit_home() -> void:
	var ribbon := DAILY_HEIGHT - DAILY_OVERLAP if bool(GameDB.bal("gacha.free_daily", false)) else 0
	if wide:
		_fit_wide(ribbon)
		return
	_split.arrange(false, 0.0, 0.0, 0.0)
	ShopSkin.pin(_frame, 0, 0, 0, CAROUSEL_HEIGHT, Rect2(0, 0, 1, 0))
	var t := clampf((size.y - ribbon - 678.0) / 192.0, 0.0, 1.0)
	var height := roundi(lerpf(207, CAROUSEL_HEIGHT, t))
	var tight := size.y < ribbon + 655
	_heading.visible = not tight
	if tight:
		height = 190
	_frame.custom_minimum_size.y = height
	_frame.offset_bottom = height
	_feature.custom_minimum_size.y = height + ribbon
	_column.add_theme_constant_override("separation", roundi(lerpf(5, 10, t)))
	_next.custom_minimum_size.y = roundi(lerpf(24, 30, t))
	for pool: String in rows:
		var target := lerpf(185, HERO_HEIGHT, t) if pool == "character" else lerpf(201, PAIR_HEIGHT, t)
		if tight:
			target = 177.0 if pool == "character" else 180.0
		(rows[pool] as Button).custom_minimum_size.y = roundi(target)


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
	if carousel == null or not is_visible_in_tree():
		return
	_day = Gacha.today()
	var slides: Array[Dictionary] = []
	var season := Gacha.season()
	var left := free_left()
	if not season.is_empty():
		var star := Gacha.pickup(Gacha.POOLS[0])
		var key := "season_" + str(season["id"])
		var portrait := SummonSkin.portrait(star)
		var art := banner(key) if portrait == null else null
		slides.append({ "id": SEASON_SLIDE, "kicker": T.t("gacha.season"), "title": Gacha.season_name(season), "sub": Gacha.season_sub(season),
				"tail": season_left_text(season), "color": Gacha.season_color(season, UiTheme.GOLD), "art": art, "hero": star, "portrait": portrait, "season_key": key,
				"texture": Gacha.item_texture(Gacha.POOLS[0], star) if portrait == null and art == null and star != "" else null, "free": false })
	if bool(GameDB.bal("gacha.free_daily", false)):
		var daily := banner("free")
		var subtitle := T.t("gacha.event.free.desc") if left > 0 else T.t("gacha.event.free.done")
		slides.append({ "id": FREE_SLIDE, "kicker": T.t("gacha.home.events"), "title": T.t("gacha.event.free.title"), "sub": subtitle,
				"color": FREE_COLOR, "art": daily, "texture": load(FREE_ART) as Texture2D if daily == null and ResourceLoader.exists(FREE_ART) else null, "free": left > 0 })
	for id: String in Gacha.POOLS:
		var pick := Gacha.pickup(id)
		var item := pick
		if item.is_empty():
			var rates := Gacha.rates(id)
			item = str(rates[0]["item"]) if not rates.is_empty() else ""
		var picture := banner("pool_" + id)
		var free := Gacha.free_ready(id)
		_row_parts[id].display(picture, item, pick != "", Gacha.season_color(season, UiTheme.GOLD))
		var slide := { "id": id, "kicker": T.t("gacha.pool." + id), "title": T.t("gacha.title." + id), "sub": T.t("gacha.sub." + id),
				"color": GachaStage.POOL_COLORS.get(id, Color.WHITE), "art": picture,
				"texture": Gacha.item_texture(id, item) if picture == null and item != "" else null, "free": free }
		if id == "character":
			for row: Dictionary in Gacha.rates(id):
				var hero := str(row["item"])
				if hero == pick:
					continue
				slide["portrait"] = SummonSkin.portrait(hero)
				slide["hero"] = hero
				slide["season_key"] = "pool_character"
				break
		slides.append(slide)
	carousel.set_slides(slides)
	_season_tail.text = "%s · %s" % [Gacha.season_name(season), season_left_text(season)] if not season.is_empty() else ""
	_season_tail.add_theme_color_override("font_color", Gacha.season_color(season, UiTheme.TEXT_DIM))
	var coming := Gacha.next_season()
	_next.visible = not coming.is_empty()
	if not coming.is_empty():
		_next.text = T.t("gacha.season.next", [Gacha.season_name(coming), Gacha.days_until(str(coming["start"]))])
	_daily_face.daily(left, Gacha.POOLS.size())
	_tick_clock()


func _process(delta: float) -> void:
	if not get_parent_control().is_visible_in_tree():
		return
	_clock += delta
	if _clock >= 1.0:
		_clock = 0.0
		var today := Gacha.today()
		if today != _day:
			_day = today
			day_changed.emit()
		elif is_visible_in_tree():
			_tick_clock()


func _tick_clock() -> void:
	_event_reset.text = T.t("gacha.event.reset", [clock_text(seconds_to_reset())])
	ShopSkin.fit_now(_event_reset, 18)


func _on_slide_picked(id: String) -> void:
	if id == FREE_SLIDE:
		_go_free()
	else:
		pool_picked.emit(Gacha.POOLS[0] if id == SEASON_SLIDE else id)


func _go_free() -> void:
	var id := free_pool()
	pool_picked.emit(id if id != "" else Gacha.POOLS[0])


func _build_event() -> Control:
	var card := Control.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.draw.connect(_draw_ribbon.bind(card))
	ShopSkin.place(card, ShopArt.create("daily", ShopSkin.GOLD), -1, -12, 86, 3, Rect2(0, 0, 0, 1))
	var title := ShopSkin.text(T.t("gacha.event.free.title"), 22, ShopSkin.GOLD)
	ShopSkin.fit(title, 22)
	ShopSkin.place(card, title, 95, 8, 270, 40, Rect2())
	_event_reset = ShopSkin.text("", 18, ShopSkin.MINT, HORIZONTAL_ALIGNMENT_RIGHT)
	ShopSkin.fit(_event_reset, 18)
	ShopSkin.place(card, _event_reset, 272, 8, -202, 40, Rect2(0, 0, 1, 0))
	var desc := ShopSkin.text(T.t("gacha.event.free.desc"), 19, ShopSkin.IVORY)
	ShopSkin.fit(desc, 19)
	ShopSkin.place(card, desc, 95, 37, -202, 66, Rect2(0, 0, 1, 0))
	card.resized.connect(_fit_event.bind(card, title, desc))
	free_button = Button.new()
	_daily_face = Action.new(free_button, Action.Role.DAILY)
	ShopSkin.place(free_button, _daily_face, 0, 0, 0, 0)
	free_button.pressed.connect(_go_free)
	ShopSkin.place(card, free_button, -190, -28, -16, 28, Rect2(1, 0.5, 0, 0))
	return card


## 좁은 띠(가로 화면)에서는 남은 시간이 잘리지 않게 둘째 줄로 내리고 설명을 뺀다
func _fit_event(card: Control, title: Label, desc: Label) -> void:
	var narrow := card.size.x < 640
	desc.visible = not narrow
	_event_reset.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if narrow else HORIZONTAL_ALIGNMENT_RIGHT
	if narrow:
		ShopSkin.pin(title, 95, 8, -202, 40, Rect2(0, 0, 1, 0))
		ShopSkin.pin(_event_reset, 95, 37, -202, 66, Rect2(0, 0, 1, 0))
	else:
		ShopSkin.pin(title, 95, 8, 270, 40, Rect2())
		ShopSkin.pin(_event_reset, 272, 8, -202, 40, Rect2(0, 0, 1, 0))


func _draw_ribbon(card: Control) -> void:
	var w := card.size.x
	var h := card.size.y
	if w < 100:
		return
	var top := [ShopSkin.INK, Color("ffedaf"), Color("8b6035"), Color("344677")]
	var low := [ShopSkin.INK, Color("a96c28"), Color("f6d080"), Color("10162d")]
	for i: int in top.size():
		var d := float(i) * 1.5
		var vertices := PackedVector2Array([Vector2(d, d), Vector2(w - d, d), Vector2(w - d, h - 24),
				Vector2(w - 24, h - d), Vector2(24, h - d), Vector2(d, h - 24)])
		card.draw_polygon(vertices, PackedColorArray([top[i], top[i], low[i], low[i], low[i], low[i]]))
	card.draw_line(Vector2(82, 15), Vector2(82, h - 14), Color("ebc27288"), 1.5)
	card.draw_line(Vector2(96, h - 6), Vector2(w - 195, h - 6), Color("ebc27244"), 1.0)


func _build_row(id: String) -> Button:
	var row := Button.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.pressed.connect(func() -> void: pool_picked.emit(id))
	var face := PoolRow.new()
	face.setup(row, id)
	ShopSkin.place(row, face, 0, 0, 0, 0)
	rows[id] = row
	_row_parts[id] = face
	return row
