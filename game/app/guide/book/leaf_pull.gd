## 뽑기: 지금 확률이 오른 것 · 늦어도 몇 번 안에 나오나 · 등급마다의 확률과 내가 가진 것 · 또 나온 카드의 쓸모. 확률은 뽑기 화면과 같은 곳(Gacha)에서 읽는다
extends "res://game/app/guide/book/guide_leaf.gd"

const HALL := preload("res://art/gacha/summon_bg.jpg")
const RAYS := preload("res://art/gacha/rays_stage.png")
const DOT := preload("res://art/gacha/spark_dot.png")
const EDGE := Color("a8772e")
const NAMES := { "character": "guidebook.enhance.character", "weapon": "guidebook.enhance.weapon", "part": "guidebook.stuff.parts" }
const PICTURE := 54.0

var pool := "character"
var bands: Dictionary[String, float] = {}


## 첫 탭의 용사 얼굴들
static func pictures() -> Array[String]:
	var out: Array[String] = []
	for id: String in GameDB.classes:
		out.append(HeroLook.SPRITE_DIR + "portraits/" + id + ".png")
	return out


func _build() -> void:
	var top := Kit.row(12)
	add_child(top)
	var names: Array[String] = []
	for id: String in Gacha.POOLS:
		names.append(T.t(str(NAMES[id])))
	var tabs := Kit.tabs(names, 21, 48.0, func(at: int) -> void:
		pool = Gacha.POOLS[at]
		rebuild())
	Kit.choose(tabs, Gacha.POOLS.find(pool))
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tabs)
	if wide:
		top.add_child(_door())
	var spread := BoxContainer.new()
	spread.vertical = not wide
	spread.add_theme_constant_override("separation", 12)
	add_child(spread)
	if Gacha.pickup(pool) != "":
		spread.add_child(_season(Gacha.pickup(pool)))
	spread.add_child(_promise())
	add_child(_odds())
	if pool != "part":
		add_child(Kit.way(load("res://art/gacha/card_back.png") as Texture2D, T.t("guidebook.pull.twin"), T.t("guidebook.pull.twin_note"), func() -> void: turned.emit("enhance"), "", true, 21))
	if not wide:
		var door := _door()
		door.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		add_child(door)


func _door() -> Button:
	return Kit.go(T.t("guidebook.pull.go"), func() -> void: left.emit("pull:" + pool), 54, 21)


## 이번 시즌에 확률이 오른 것: 소환의 방에 세워 둔다
func _season(item: String) -> Control:
	var season := Gacha.season()
	var tex := Gacha.item_texture(pool, item)
	var tone := Gacha.season_color(season, Kit.BRIGHT)
	var card := Kit.plate(Vector2(12, 12), Color("b08a45"), 0.14)
	var inside := Kit.row(16)
	card.add_child(inside)
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(212, 176)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	stage.draw.connect(func() -> void:
		var area := Rect2(Vector2.ZERO, stage.size)
		var crop := Vector2(HALL.get_width(), HALL.get_width() * area.size.y / area.size.x)
		stage.draw_texture_rect_region(HALL, area, Rect2(Vector2(0, clampf(HALL.get_height() * 0.84 - crop.y, 0.0, HALL.get_height() - crop.y)), crop), Color(0.6, 0.6, 0.8))
		var mid := area.get_center()
		stage.draw_texture_rect(DOT, Rect2(mid - Vector2.ONE * 104, Vector2.ONE * 208), false, Color(tone, 0.55))
		var part := Vector2(RAYS.get_width(), RAYS.get_width() * area.size.y / area.size.x) * 0.8
		stage.draw_texture_rect_region(RAYS, area, Rect2((RAYS.get_size() - part) * 0.5, part), Color(tone.lightened(0.4), 0.34))
		if tex != null:
			var side := tex.get_size() * 150.0 / maxf(tex.get_width(), tex.get_height())
			stage.draw_texture_rect(tex, Rect2(mid - side * 0.5, side), false)
		stage.draw_rect(area, EDGE, false, 3.0))
	inside.add_child(stage)
	var words := Kit.column(4, inside)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(Kit.text(T.t("guidebook.pull.season", [String.num(float(season.get("boost", 1.0)), 1).trim_suffix(".0")]), 25, Kit.RED))
	words.add_child(Kit.text(Gacha.item_name(pool, item), 24))
	words.add_child(Kit.text("%s · %s" % [Gacha.season_name(season), T.t("guidebook.pull.days", [Gacha.days_until(str(season.get("end", Gacha.today()))) + 1])], 18, Kit.FAINT))
	return card


## 늦어도 몇 번 안에 가장 높은 등급이 나오나: 지금까지 뽑은 만큼 별이 찬다
func _promise() -> Control:
	var limit := Gacha.pity_limit(pool)
	var done := limit - Gacha.pity_left(pool)
	var card := Kit.plate(Vector2(16, 12), Color("b08a45"), 0.14)
	var col := Kit.column(6)
	card.add_child(col)
	col.add_child(Kit.text(T.t("guidebook.pull.promise", [limit, TowerPage.rarity_name(Gacha.top_rarity(pool))]), 25, Kit.RED))
	var gauge := Control.new()
	gauge.custom_minimum_size.y = 30
	gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gauge.draw.connect(func() -> void:
		var step := gauge.size.x / maxf(1.0, limit)
		for i: int in limit:
			var last := i == limit - 1
			var cell := Rect2(step * i + 1.0, 4.0 if last else 9.0, step - 2.0, 22.0 if last else 12.0)
			gauge.draw_style_box(UiTheme.box(Color("e09a26") if last else Kit.GREEN if i < done else Color(Kit.FAINT, 0.24), Color(EDGE, 0.8) if last else Color.TRANSPARENT, 1 if last else 0, 0, 4), cell))
	col.add_child(gauge)
	col.add_child(Kit.text(T.t("guidebook.pull.left", [limit - done]), 20, Kit.GREEN))
	var price := Kit.row(8, col)
	var coin := load(Kit.COIN if Gacha.currency(pool) == "coins" else Kit.GEM) as Texture2D
	for count: int in [1, Gacha.ten_count()]:
		price.add_child(Kit.line(T.t("guidebook.pull.times", [count]), 19, Kit.FAINT))
		price.add_child(Kit.picture(coin, 30))
		var sum := Kit.line(Kit.grouped(Gacha.cost(pool, count)), 21)
		sum.custom_minimum_size.x = 74
		price.add_child(sum)
	var free := Gacha.free_ready(pool)
	col.add_child(Kit.text(T.t("guidebook.pull.free_now" if free else "guidebook.pull.free_done"), 18, Kit.GREEN if free else Kit.FAINT))
	return card


func _odds() -> Control:
	var col := Kit.column(7)
	col.add_child(Kit.head(T.t("guidebook.pull.odds"), 23))
	bands.clear()
	var rates := Gacha.rates(pool)
	var sums := Gacha.rarity_rates(pool)
	for grade: String in TowerPage.RARITIES:
		if not sums.has(grade):
			continue
		bands[grade] = float(sums[grade])
		var tone: Color = (TowerPage.RARITY_COLORS[grade] as Color).darkened(0.42)
		var band := Kit.plate(Vector2(14, 5), tone, 0.12)
		col.add_child(band)
		var row := Kit.row(8)
		band.add_child(row)
		var words := Kit.column(-3, row)
		words.custom_minimum_size.x = 112
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		words.add_child(Kit.line(TowerPage.rarity_name(grade), 22, tone))
		words.add_child(Kit.line(Gacha.percent_text(float(sums[grade])), 21))
		var list := HFlowContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.mouse_filter = Control.MOUSE_FILTER_IGNORE
		list.add_theme_constant_override("h_separation", 4)
		list.add_theme_constant_override("v_separation", 2)
		row.add_child(list)
		for one: Dictionary in rates:
			if one.rarity == grade:
				var pic := Kit.picture(Gacha.item_texture(pool, str(one.item)), PICTURE if pool == "character" else 44.0)
				pic.modulate.a = 1.0 if Profile.has(pool, str(one.item)) else 0.34
				list.add_child(pic)
	col.add_child(Kit.text(T.t("guidebook.pull.odds_note", [T.t("gacha.rates")]), 16, Kit.FAINT))
	return col
