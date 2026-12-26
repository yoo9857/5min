## 보급 카드: 싸우는 동안 언제 오고, 무엇이 있고, 몇 번까지 쌓이나. 전투에서 고르는 그 그림 그대로 모두 펼쳐 놓는다
extends "res://game/app/guide/book/guide_leaf.gd"

const RAYS := preload("res://art/gacha/rays_stage.png")
const DOT := preload("res://art/gacha/spark_dot.png")
const BACK := preload("res://art/gacha/card_back.png")
## 전투의 카드 창(HudUpgradeSheet)과 같은 그림 · 색. 그 스크립트를 부르면 로비가 전투를 통째로 읽게 되어 값만 맞춘다 (guide.test_book_cards_and_pull 이 맞춰 본다)
const CARD_ART := "res://art/ui/supply/%s.png"
const TOWER_ART := "res://art/sprites/tower_%s/frame_00.png"
const RUNE_TONE := Color(0.75, 0.45, 1.0)
const ALL_TONE := Color(1.0, 0.85, 0.3)
const EDGE := Color("a8772e")
const NIGHT := Color("141a38")

var cells: Array[Control] = []


static func pictures() -> Array[String]:
	var out: Array[String] = []
	out.assign(GameDB.upgrades.map(func(card: Dictionary) -> String: return CARD_ART % str(card.id)))
	for id: String in GameDB.towers:
		out.append(TOWER_ART % id)
	return out


func _build() -> void:
	var rules: Dictionary = GameDB.bal("supply", {})
	var card := Kit.plate(Vector2(16, 12), Color("b08a45"), 0.14)
	add_child(card)
	var col := Kit.column(4)
	card.add_child(col)
	var times: Array = rules.get("at_sec", [])
	col.add_child(Kit.text(T.t("guidebook.cards.rule", [times.size()]) + " " + T.t("guidebook.cards.choose", [int(rules.get("choices", 0))]), 21))
	col.add_child(_clock(times))
	add_child(Kit.text(T.t("guidebook.cards.tip"), 21, Kit.GREEN))
	var grid := GridContainer.new()
	grid.columns = 7 if wide else 4
	grid.add_theme_constant_override("h_separation", 9)
	grid.add_theme_constant_override("v_separation", 10)
	add_child(grid)
	cells.clear()
	for each: Dictionary in GameDB.upgrades:
		var tile := _tile(each)
		grid.add_child(tile)
		cells.append(tile)


## 5분의 길 위에 카드가 오는 때를 찍는다. 맨 끝 = 보스를 쓰러뜨렸을 때
func _clock(times: Array) -> Control:
	var road := Control.new()
	road.custom_minimum_size.y = 92
	road.mouse_filter = Control.MOUSE_FILTER_IGNORE
	road.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var whole := float(GameDB.bal("battle_duration_sec", 300))
	var boss := Kit.emblem("boss")
	road.draw.connect(func() -> void:
		var y := 40.0
		var from := 26.0
		var to := road.size.x - 116.0
		road.draw_line(Vector2(from, y), Vector2(to, y), Color(Kit.FAINT, 0.55), 5.0, true)
		for sec: float in [0.0, whole]:
			var x := lerpf(from, to, sec / whole)
			road.draw_circle(Vector2(x, y), 6.0, Kit.FAINT, true, -1.0, true)
			Kit.Print.say(road, _time(sec), Rect2(x - 40, 66, 80, 22), 17, Kit.FAINT)
		for sec: float in times:
			var x := lerpf(from, to, sec / whole)
			road.draw_texture_rect(DOT, Rect2(x - 46, y - 46, 92, 92), false, Color(1.0, 0.72, 0.25, 0.6))
			road.draw_texture_rect(BACK, Rect2(x - 20, y - 30, 40, 60), false)
			Kit.Print.say(road, _time(sec), Rect2(x - 40, 70, 80, 22), 18, Kit.RED)
		road.draw_texture_rect(boss, Rect2(road.size.x - 88, y - 32, 62, 62), false)
		Kit.Print.say(road, "+1", Rect2(road.size.x - 36, y - 16, 36, 30), 24, Kit.GREEN)
		Kit.Print.say(road, T.t("guidebook.cards.boss"), Rect2(road.size.x - 104, 70, 96, 22), 17, Kit.RED))
	return road


static func _time(sec: float) -> String:
	@warning_ignore("integer_division")
	return "%d:%02d" % [int(sec) / 60, int(sec) % 60]


func _tile(card: Dictionary) -> Control:
	var target := str(card.get("target", UpgradeSystem.ALL))
	var tower: Dictionary = GameDB.towers.get(target, {})
	var tone := RUNE_TONE if str(card.get("kind", "")) == UpgradeSystem.RUNE else Color.from_string(str(tower.get("color", "")), ALL_TONE)
	var badge := load(TOWER_ART % target) as Texture2D if not tower.is_empty() else null
	var tex := load(CARD_ART % str(card.id)) as Texture2D
	var box := Kit.column(0)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.set_meta("id", str(card.id))
	var pane := Control.new()
	pane.custom_minimum_size.y = 142.0 if wide and room.x > 1000.0 else 116.0
	pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pane.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pane.draw.connect(func() -> void:
		var area := Rect2(Vector2.ZERO, pane.size).grow(-2)
		pane.draw_style_box(UiTheme.box(tone.darkened(0.74).lerp(NIGHT, 0.35), Color.TRANSPARENT, 0, 0, 10), area)
		var mid := area.get_center()
		pane.draw_texture_rect(DOT, Rect2(mid - Vector2.ONE * 58, Vector2.ONE * 116), false, Color(tone.lightened(0.2), 0.75))
		var part := Vector2(RAYS.get_width(), RAYS.get_width() * area.size.y / area.size.x) * 0.7
		pane.draw_texture_rect_region(RAYS, area, Rect2((RAYS.get_size() - part) * 0.5, part), Color(tone.lightened(0.55), 0.26))
		if tex != null:
			var side := tex.get_size() * (pane.size.y - 18.0) / maxf(tex.get_width(), tex.get_height())
			pane.draw_texture_rect(tex, Rect2(mid - side * 0.5, side), false)
		pane.draw_style_box(UiTheme.box(Color.TRANSPARENT, EDGE, 3, 0, 10), area)
		if badge != null:
			var one := badge.get_size() * 38.0 / maxf(badge.get_width(), badge.get_height())
			pane.draw_texture_rect(badge, Rect2(area.position + Vector2(5, 4), one), false)
		var most := Rect2(area.end - Vector2(40, 27), Vector2(38, 25))
		pane.draw_style_box(UiTheme.box(Color(NIGHT, 0.86), Color.TRANSPARENT, 0, 0, 8), most)
		Kit.Print.say(pane, "×%d" % int(card.max_stack), most, 18, Kit.BRIGHT))
	box.add_child(pane)
	var title := Kit.line(UpgradeSystem.card_name(card), 21)
	title.clip_text = true
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	ShopSkin.fit(title, 21, 13)
	var note := Kit.text(UpgradeSystem.card_desc(card), 17 if wide else 15, Kit.FAINT, HORIZONTAL_ALIGNMENT_CENTER)
	note.add_theme_constant_override("line_spacing", -2)
	box.add_child(note)
	return box
