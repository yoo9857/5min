## 재료: 재료 하나를 고르면 왼쪽 = 어디서 얻나, 가운데 = 그 재료와 가진 수, 오른쪽 = 어디에 쓰나. 줄을 누르면 바로 그 화면으로 간다
extends "res://game/app/guide/book/guide_leaf.gd"

## 재료마다 얻는 길과 쓰는 곳: [줄 이름(guidebook.way.*), 그림, 가는 곳]
const ITEMS := {
	"coins": { "art": "res://art/ui/icons/coin.png", "from": ["battle", "attendance", "daily", "stars", "events"], "to": ["enhance", "part_pull", "bless"] },
	"gems": { "art": "res://art/ui/icons/gem.png", "from": ["attendance", "daily", "events", "ranking", "raid", "invite", "shop"], "to": ["hero_pull", "weapon_pull"] },
	"twins": { "art": "res://art/gacha/card_back.png", "from": ["hero_pull", "weapon_pull"], "to": ["enhance_twin"] },
	"claws": { "art": "res://art/ui/icons/claw.png", "from": ["raid"], "to": ["enhance_claw"] },
	"scales": { "art": "res://art/ui/icons/scale.png", "from": ["raid"], "to": ["bless"] },
	"parts": { "art": "res://art/ui/icons/tower.png", "from": ["part_pull"], "to": ["craft"] },
	"tickets": { "art": "res://art/ui/icons/gacha.png", "from": ["attendance", "daily", "events", "ranking", "invite"], "to": ["hero_pull", "weapon_pull", "part_pull"] },
}
const ROADS := {
	"battle": ["res://art/ui/icons/battle.png", "battle"], "attendance": ["res://art/ui/shortcuts/attendance.png", "attendance"],
	"daily": ["res://art/ui/shortcuts/daily.png", "daily"], "stars": ["res://art/story/star_on.png", "battle"], "raid": ["boss", "raid"],
	"events": ["event", "events"], "ranking": ["ranking", "ranking"], "invite": ["invite", "invite"],
	"shop": ["res://art/ui/icons/gacha.png", "gems"], "enhance": ["res://art/ui/icons/character.png", "guide:enhance"], "enhance_twin": ["res://art/ui/icons/character.png", "guide:enhance"],
	"enhance_claw": ["res://art/ui/icons/character.png", "guide:enhance"], "hero_pull": ["res://art/ui/icons/gacha.png", "pull:character"], "weapon_pull": ["res://art/ui/icons/weapon.png", "pull:weapon"],
	"part_pull": ["res://art/ui/icons/tower.png", "pull:part"], "bless": ["res://art/skills/holy_light.png", "guide:bless"], "craft": ["res://art/ui/icons/tower.png", "guide:combo"],
}

var item := "coins"
var cells: Array[Button] = []


func _build() -> void:
	var grid := GridContainer.new()
	grid.columns = ITEMS.size() if wide else 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	add_child(grid)
	cells.clear()
	for id: String in ITEMS:
		var b := _token(id)
		grid.add_child(b)
		cells.append(b)
	add_child(Kit.text(T.t("guidebook.stuff.%s_note" % item), 22 if wide else 20))
	var spread := BoxContainer.new()
	spread.vertical = not wide
	spread.add_theme_constant_override("separation", 16)
	add_child(spread)
	spread.add_child(_roads("from"))
	if wide:
		spread.add_child(_heart())
	spread.add_child(_roads("to"))


static func held(id: String) -> int:
	match id:
		"parts":
			return GameDB.tower_parts.keys().filter(func(part: String) -> bool: return Profile.owned("part", part) > 0).size()
		"tickets":
			return Profile.tickets("character") + Profile.tickets("weapon") + Profile.tickets("part")
		"twins":
			return Enhance.dupes_have("character", Profile.selected_class())
	return Profile.currency(id)


func _token(id: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 126
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.accessibility_name = T.t("guidebook.stuff.%s" % id)
	b.set_meta(ClickFx.KEEP_SCALE, true)
	ClickFx.sounds(b, "page_pick")
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var tex := load(str(ITEMS[id].art)) as Texture2D
	b.draw.connect(func() -> void:
		var box := Rect2(Vector2.ZERO, b.size).grow(-2)
		if id == item:
			Kit.Album.gild(b, box)
		else:
			b.draw_style_box(UiTheme.box(Color(Kit.FAINT, 0.12 if b.is_hovered() else 0.05), Color(Kit.FAINT, 0.4), 1, 0, 9), box)
		var side := tex.get_size() * 58.0 / maxf(tex.get_width(), tex.get_height())
		b.draw_texture_rect(tex, Rect2(Vector2(box.get_center().x, box.position.y + 40.0) - side * 0.5, side), false)
		Kit.Print.say(b, b.accessibility_name, Rect2(6, 75, b.size.x - 12, 26), 19, Kit.RED if id == item else Kit.INK)
		Kit.Print.say(b, T.t("guidebook.have", [Kit.grouped(held(id))]), Rect2(6, 102, b.size.x - 12, 22), 15, Kit.FAINT))
	b.pressed.connect(func() -> void:
		item = id
		rebuild())
	return b


## 가운데의 큰 그림: 얻은 것이 들어와 쓰는 곳으로 나간다
func _heart() -> Control:
	var hub := Control.new()
	hub.custom_minimum_size = Vector2(204, 330)
	hub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hub.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var tex := load(str(ITEMS[item].art)) as Texture2D
	var glow := preload("res://art/gacha/spark_dot.png")
	hub.draw.connect(func() -> void:
		var mid := Vector2(hub.size.x * 0.5, 190)
		hub.draw_texture_rect(glow, Rect2(mid - Vector2.ONE * 110, Vector2.ONE * 220), false, Color(1.0, 0.72, 0.25, 0.55))
		var side := tex.get_size() * (116.0 + 5.0 * sin(Time.get_ticks_msec() / 520.0)) / maxf(tex.get_width(), tex.get_height())
		hub.draw_texture_rect(tex, Rect2(mid - side * 0.5, side), false)
		var run := fposmod(Time.get_ticks_msec() / 1000.0 * 0.7, 1.0)
		for part: int in 2:
			for i: int in 3:
				var k := fposmod(run + i / 3.0, 1.0)
				var x := lerpf(2.0, 34.0, k) if part == 0 else lerpf(hub.size.x - 34.0, hub.size.x - 2.0, k)
				hub.draw_polyline(PackedVector2Array([Vector2(x - 6, mid.y - 11), Vector2(x + 5, mid.y), Vector2(x - 6, mid.y + 11)]), Color(Kit.RED, sin(PI * k) * 0.9), 4.0, true))
	hub.set_meta("lively", true)
	_flow = hub
	return hub


var _flow: Control


func _process(_delta: float) -> void:
	if is_instance_valid(_flow) and is_visible_in_tree():
		_flow.queue_redraw()


func _roads(side: String) -> Control:
	var col := Kit.column(8)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = 1.0
	col.add_child(Kit.head(T.t("guidebook.%s" % side), 23))
	var list: Array = (ITEMS[item][side] as Array).filter(func(road: String) -> bool: return not (road == "shop" and Edition.steam or road == "events" and Profile.events_open().is_empty()))
	var snug := list.size() > 4
	col.add_theme_constant_override("separation", 5 if snug else 8)
	for road: String in list:
		var spec: Array = ROADS[road]
		var where := str(spec[1])
		var act := func() -> void: _travel(where)
		col.add_child(Kit.way(Kit.emblem(str(spec[0])), T.t("guidebook.way.%s" % road), _note(road), act, "", true, 19 if snug and wide else 24, clampf((room.y - 260.0) / maxf(4.0, list.size()) - 6.0, 56.0, 96.0) if wide else 78.0))
	return col


func _travel(where: String) -> void:
	if where.begins_with("guide:"):
		turned.emit(where.trim_prefix("guide:"))
	else:
		left.emit(where)


## 줄마다의 짧은 설명. 숫자는 표에서
static func _note(road: String) -> String:
	var args: Array = []
	match road:
		"raid":
			var gift: Dictionary = GameDB.bal("boss.clear_reward", {})
			args = [int(gift.get("claws", 0)), int(gift.get("scales", 0)), int(gift.get("gems", 0)), int(GameDB.bal("boss.clears_per_day", 0))]
		"hero_pull":
			args = [Kit.grouped(Gacha.cost("character", 1))]
		"weapon_pull":
			args = [Kit.grouped(Gacha.cost("weapon", 1))]
		"part_pull":
			args = [Kit.grouped(Gacha.cost("part", 1))]
		"stars":
			args = (GameDB.bal("story.chests", []) as Array).map(func(chest: Dictionary) -> int: return int(chest.stars))
		"enhance_twin":
			args = ["  ".join(PackedStringArray((GameDB.bal("enhance.dupes", {}) as Dictionary).keys().map(func(at: String) -> String: return "+" + at)))]
		"enhance_claw":
			var steps := (GameDB.bal("enhance.claws", {}) as Dictionary).keys()
			args = [int(str(steps[0])), int(str(steps[-1]))]
	return T.t("guidebook.way.%s_note" % road, args)
