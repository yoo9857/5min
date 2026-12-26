## 신의 축복: 세 가지 축복이 저마다 누구에게 붙고, 단계마다 무엇이 들고, 무엇이 보이는지
extends "res://game/app/guide/book/guide_leaf.gd"

## 날개와 오로라는 용사보다 한참 뒤 층에 그려진다 → 배경 앞으로 나오게 통째로 올린다
const LIFT := 40
const NIGHT := Color("141a38")
const HALL := preload("res://art/gacha/summon_bg.jpg")
const TONES: Array[Color] = [Color("c8661c"), Color("b98512"), Color("b3341c")]


func _build() -> void:
	add_child(Kit.text(T.t("guidebook.bless.rule", [Aura.percent(1)]), 22))
	var spread := BoxContainer.new()
	spread.vertical = not wide
	spread.add_theme_constant_override("separation", 12)
	add_child(spread)
	var hero := Profile.selected_class()
	spread.add_child(_blessing("character", hero))
	spread.add_child(_blessing(Aura.STRIKE, Aura.SHARED))
	spread.add_child(_wings(hero))
	var foot := BoxContainer.new()
	foot.vertical = not wide
	foot.add_theme_constant_override("separation", 14)
	add_child(foot)
	foot.add_child(Kit.way(load(Kit.SCALE) as Texture2D, T.t("guidebook.bless.scales", [Kit.grouped(Profile.currency("scales"))]), T.t("guidebook.bless.scales_note"), func() -> void: turned.emit("stuff")))
	var go := Kit.go(T.t("guidebook.bless.go"), func() -> void: left.emit("bless"), 58, 21)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	foot.add_child(go)


func _card(kind: String, tex: Texture2D) -> VBoxContainer:
	var card := Kit.plate(Vector2(14, 12), Color("b08a45"), 0.13)
	card.size_flags_stretch_ratio = 1.0
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var col := Kit.column(8)
	card.add_child(col)
	var top := Kit.row(10, col)
	top.add_child(_jewel(tex))
	var words := Kit.column(-2, top)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(Kit.line(T.t("radiance.%s" % kind), 25, Kit.RED))
	words.add_child(Kit.text(T.t("guidebook.bless.%s" % kind), 17))
	col.set_meta("card", card)
	return col


## 빛은 밝은 종이에서 보이지 않는다 → 밤빛 구슬에 담고 금테를 두른다
static func _jewel(tex: Texture2D) -> Control:
	var gem := Control.new()
	gem.custom_minimum_size = Vector2(86, 86)
	gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gem.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	gem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gem.draw.connect(func() -> void:
		var mid := gem.size * 0.5
		gem.draw_circle(mid, 36.0, NIGHT, true, -1.0, true)
		var side := tex.get_size() * 58.0 / maxf(tex.get_width(), tex.get_height())
		gem.draw_texture_rect(tex, Rect2(mid - side * 0.5, side), false)
		gem.draw_arc(mid, 37.0, 0.0, TAU, 48, Color("a8772e"), 5.0, true)
		gem.draw_arc(mid, 38.0, 0.0, TAU, 48, Color("ffe2a0"), 1.6, true))
	return gem


func _blessing(pool: String, id: String) -> Control:
	var col := _card(pool, HeroLook.portrait(id) if pool == "character" else SkillArt.icon("holy_light"))
	var now := Aura.step(pool, id)
	for at: int in range(1, Aura.max_step() + 1):
		var row := Kit.plate(Vector2(12, 11 if wide else 7), TONES[at - 1], 0.22 if at <= now else 0.07)
		col.add_child(row)
		var inside := Kit.column(1)
		row.add_child(inside)
		var head := Kit.row(8, inside)
		head.add_child(Kit.line("%d" % at, 28, TONES[at - 1].darkened(0.25)))
		var title := Kit.line(T.t("aura.%s_%d" % [pool, at]), 22)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(title)
		if at <= now:
			head.add_child(Kit.line(T.t("guidebook.bless.done"), 16, Kit.GREEN))
		inside.add_child(Kit.text(T.t("aura.%s_%d_note" % [pool, at]), 17, Kit.FAINT))
		var price := Kit.row(6, inside)
		price.add_child(Kit.art(Kit.SCALE, 30))
		price.add_child(Kit.line("×%d" % int((GameDB.bal("aura.scales", []) as Array)[at - 1]), 19))
		price.add_child(Kit.art(Kit.COIN, 28))
		price.add_child(Kit.line(Kit.grouped(int((GameDB.bal("aura.coins", []) as Array)[at - 1])), 19))
		var gain := Kit.line("+%d%%" % Aura.percent(at), 18, Kit.GREEN)
		gain.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gain.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		price.add_child(gain)
	return col.get_meta("card")


func _wings(hero: String) -> Control:
	var col := _card("wings", load("res://art/ui/icons/wings.png") as Texture2D)
	if HeroWings.worn() == "":
		var sample := Kit.art("res://art/ui/icons/wings.png", 190, 232)
		sample.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		sample.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(sample)
		col.add_child(Kit.text(T.t("guidebook.bless.looks"), 17, Kit.FAINT, HORIZONTAL_ALIGNMENT_CENTER))
		return col.get_meta("card")
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(190, 244 if wide else 320)
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.clip_contents = true
	stage.draw.connect(func() -> void:
		var crop := Vector2(HALL.get_width(), HALL.get_width() * stage.size.y / maxf(1.0, stage.size.x))
		var from := Vector2(0, clampf(HALL.get_height() * 0.86 - crop.y, 0.0, HALL.get_height() - crop.y))
		var box := Rect2(Vector2.ZERO, stage.size)
		stage.draw_texture_rect_region(HALL, box, Rect2(from, crop), Color(0.62, 0.62, 0.78))
		stage.draw_rect(box, Color("a8772e"), false, 3.0))
	col.add_child(stage)
	var figure := HeroPreview.new()
	figure.mouse_filter = Control.MOUSE_FILTER_IGNORE
	figure.ready.connect(func() -> void:
		figure.show_hero(hero, Profile.worn_weapon(hero))
		figure.travel(Vector2.DOWN)
		figure.travel(Vector2.ZERO))
	figure.z_index = LIFT
	stage.add_child(figure)
	figure.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.add_child(Kit.text(T.t("guidebook.bless.looks"), 17, Kit.FAINT, HORIZONTAL_ALIGNMENT_CENTER))
	return col.get_meta("card")
