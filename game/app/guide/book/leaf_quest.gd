## 모험: 어디에서 무엇을 하고, 언제 열리고, 무엇을 받는지. 풍경 그림 한 폭에 하나씩
extends "res://game/app/guide/book/guide_leaf.gd"

const VIEWS := {
	"story": ["res://art/story/ch_forest.jpg", Vector2(0.5, 0.55)], "raid": ["res://art/raid/guide_field.png", Vector2(0.62, 0.3)],
	"endless": ["res://art/gacha/summon_bg.jpg", Vector2(0.5, 0.045)], "ranking": ["res://art/ui/lobby_bg.jpg", Vector2(0.5, 0.5)],
}


func _build() -> void:
	var grid := GridContainer.new()
	grid.columns = 2 if wide else 1
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 12)
	add_child(grid)
	for id: String in VIEWS:
		grid.add_child(_place(id))


static func open_now(id: String) -> bool:
	match id:
		"raid":
			return Kit.SideLink.boss_unlocked()
		"endless":
			return EndlessPlan.unlocked()
	return true


func _place(id: String) -> Control:
	var card := Kit.plate(Vector2(10, 10), Color("b08a45"), 0.13)
	var col := Kit.column(7)
	card.add_child(col)
	col.add_child(_view(id))
	var facts := Kit.column(5, col)
	facts.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for fact: Array in _facts(id):
		var line := Kit.row(8, facts)
		line.add_child(Kit.picture(Kit.emblem(str(fact[0])), 34))
		line.add_child(Kit.text(str(fact[1]), 19))
	var act := func() -> void: left.emit("battle" if id == "story" else id)
	var go := Kit.go(T.t("guidebook.go"), act, 46, 19)
	go.size_flags_horizontal = Control.SIZE_SHRINK_END
	col.add_child(go)
	return card


## 풍경 띠: 물감이 종이에 스민 가장자리 · 이름 · 잠금
func _view(id: String) -> Control:
	var view := Control.new()
	view.custom_minimum_size.y = 118
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var tex := load(str(VIEWS[id][0])) as Texture2D
	var focus: Vector2 = VIEWS[id][1]
	var locked := not open_now(id)
	view.draw.connect(func() -> void:
		var full := tex.get_size()
		var crop := Vector2(full.x, full.x * view.size.y / view.size.x)
		var from := ((focus * full - crop * 0.5) as Vector2).clamp(Vector2.ZERO, full - crop)
		var box := Rect2(Vector2.ZERO, view.size)
		view.draw_texture_rect_region(tex, box, Rect2(from, crop), Color(0.55, 0.52, 0.5) if locked else Color.WHITE)
		var low := Color(0.10, 0.06, 0.03, 0.78)
		var clear := Color(0.10, 0.06, 0.03, 0.0)
		view.draw_polygon(PackedVector2Array([Vector2(0, box.end.y - 66), Vector2(box.end.x, box.end.y - 66), box.end, Vector2(0, box.end.y)]), PackedColorArray([clear, clear, low, low]))
		view.draw_rect(box, Color(Kit.INK, 0.65), false, 2.0)
		Kit.Print.say(view, T.t("guidebook.quest.%s" % id), Rect2(12, box.end.y - 42, box.size.x - 24, 36), 26, Kit.BRIGHT, HORIZONTAL_ALIGNMENT_LEFT)
		if locked:
			Kit.Print.say(view, T.t("guidebook.quest.locked", [GameDB.stage_code(_gate(id))]), Rect2(12, 8, box.size.x - 24, 26), 18, Color("ffd2a6"), HORIZONTAL_ALIGNMENT_RIGHT))
	return view


static func _gate(id: String) -> String:
	return str(GameDB.bal("boss.unlock_stage" if id == "raid" else "endless.unlock_stage", ""))


## [그림, 글] 줄들
static func _facts(id: String) -> Array[Array]:
	match id:
		"story":
			var shares: Array = GameDB.bal("story.star_circle", [0.5, 0.9])
			var chests: Array = (GameDB.bal("story.chests", []) as Array).map(func(chest: Dictionary) -> int: return int(chest.stars))
			return [["res://art/ui/battle/icon_stone.png", T.t("guidebook.quest.story_goal")],
				["res://art/story/star_on.png", T.t("guidebook.quest.story_stars", [roundi(float(shares[0]) * 100.0), roundi(float(shares[1]) * 100.0)])],
				["res://art/story/chest_ready.png", T.t("guidebook.quest.story_chests", chests)]]
		"raid":
			var gift: Dictionary = GameDB.bal("boss.clear_reward", {})
			return [["boss", T.t("guidebook.quest.raid_goal")],
				[Kit.CLAW, T.t("guidebook.quest.raid_gift", [int(gift.claws), int(gift.scales), int(gift.gems)])],
				["res://art/ui/shortcuts/attendance.png", T.t("guidebook.quest.raid_day", [int(GameDB.bal("boss.clears_per_day", 0))])]]
		"endless":
			return [["res://art/ui/shortcuts/endless.png", T.t("guidebook.quest.endless_goal", [roundi(float(GameDB.bal("endless.ring_sec", 60.0)))])],
				["res://art/ui/supply/arrow_dmg.png", T.t("guidebook.quest.endless_gift")]]
	return [["res://art/ui/shortcuts/ranking.png", T.t("guidebook.quest.ranking_goal")], ["res://art/story/star_on.png", T.t("guidebook.quest.ranking_kinds")]]
