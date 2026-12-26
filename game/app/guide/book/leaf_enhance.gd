## 강화: 지금 내 용사(무기)가 어디까지 왔고, 다음 단계에 무엇이 몇 개 들고, 올리면 무엇이 좋아지는지. 열다섯 단계를 세 구간으로 나눠 한눈에 보인다
extends "res://game/app/guide/book/guide_leaf.gd"

const TIERS: Array[int] = [5, 10, 15]
const CRESTS: Array[Texture2D] = [preload("res://art/ui/battle/crest_bronze.png"), preload("res://art/ui/battle/crest_silver.png"), preload("res://art/ui/battle/crest_gold.png")]
const TONES: Array[Color] = [Color("3f7fc4"), Color("c08a1c"), Color("c4491f")]
## 재료 하나가 옆으로 이만큼은 있어야 숫자가 잘리지 않는다. 모자라면 위아래로 쌓는다
const ABREAST := 62.0
const POOLS: Array[String] = ["character", "weapon"]

var pool := "character"
## 고른 단계 (0 = 다음에 올릴 단계)
var step := 0
var cells: Array[Button] = []


func _item() -> String:
	var hero := Profile.selected_class()
	return hero if pool == "character" else Profile.worn_weapon(hero)


func _picture() -> Texture2D:
	return HeroLook.portrait(_item()) if pool == "character" else Gacha.item_texture("weapon", _item())


func _build() -> void:
	var now := Enhance.level(pool, _item())
	var top := row_of_owner(now)
	add_child(top)
	if not wide:
		add_child(_pools())
	cells.clear()
	for tier: int in TIERS.size():
		add_child(_band(tier, now))
	add_child(_detail(now))


func row_of_owner(now: int) -> Control:
	var line := Kit.row(12)
	line.add_child(Kit.picture(_picture(), 62))
	var words := Kit.column(-2, line)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(Kit.line("%s  %s" % [Gacha.item_name(pool, _item()), T.t("enhance.level", [now])], 26))
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(Kit.text(T.t("guidebook.enhance.sure"), 18, Kit.GREEN))
	if wide:
		line.add_child(_pools())
	return line


func _pools() -> Control:
	var bar := Kit.tabs([T.t("guidebook.enhance.character"), T.t("guidebook.enhance.weapon")], 20, 46, func(at: int) -> void:
		pool = POOLS[at]
		step = 0
		rebuild())
	bar.custom_minimum_size.x = 290
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Kit.choose(bar, POOLS.find(pool))
	return bar


## 한 구간: 월계관 · 이 구간의 재료 이야기 · 다섯 칸
func _band(tier: int, now: int) -> Control:
	var card := Kit.plate(Vector2(12, 8), TONES[tier], 0.10)
	var line := BoxContainer.new()
	line.vertical = not wide
	line.add_theme_constant_override("separation", 10 if wide else 6)
	card.add_child(line)
	var head := Kit.row(8, line)
	head.custom_minimum_size.x = 262 if wide else 0
	head.add_child(Kit.picture(CRESTS[tier], 62 if wide else 48))
	var words := Kit.column(-2, head)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(Kit.line(T.t("guidebook.enhance.tier_%d" % tier), 21, TONES[tier].darkened(0.35)))
	words.add_child(Kit.text(T.t("guidebook.enhance.tier_%d_note" % tier), 16, Kit.FAINT))
	var steps := Kit.row(6, line)
	steps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for at: int in range(TIERS[tier] - 4, mini(TIERS[tier], Enhance.max_level()) + 1):
		var cell := _cell(at, now, TONES[tier])
		steps.add_child(cell)
		cells.append(cell)
	return card


func _cell(at: int, now: int, tone: Color) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = clampf((room.y - 262.0) / 3.0 - 16.0, 92.0, 120.0) if wide else 118.0
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.accessibility_name = T.t("enhance.level", [at])
	b.set_meta(ClickFx.KEEP_SCALE, true)
	ClickFx.sounds(b, "page_pick")
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var spent := Enhance.spent_for(at)
	var marks: Array[Array] = [[load(Kit.COIN), Lobby._short_number(price(at))]]
	if int(spent.dupes) > 0:
		marks.append([_picture(), "×%d" % int(spent.dupes)])
	if int(spent.claws) > 0:
		marks.append([load(Kit.CLAW), "×%d" % int(spent.claws)])
	b.draw.connect(func() -> void: _draw_cell(b, at, now, tone, marks))
	b.pressed.connect(func() -> void:
		step = at
		rebuild())
	return b


## 이 단계로 올리는 코인
func price(at: int) -> int:
	var base := float((GameDB.bal("enhance.coin_base", {}) as Dictionary).get(Enhance.rarity(pool, _item()), 100))
	return roundi(base * pow(float(GameDB.bal("enhance.coin_growth", 1.0)), at - 1))


func picked(now: int) -> int:
	return step if step > 0 else mini(now + 1, Enhance.max_level())


func _draw_cell(b: Button, at: int, now: int, tone: Color, marks: Array[Array]) -> void:
	var box := Rect2(Vector2.ZERO, b.size).grow(-2)
	var done := at <= now
	if at == picked(now):
		Kit.Album.gild(b, box)
	else:
		b.draw_style_box(UiTheme.box(Color(tone, 0.20 if done else 0.05), Color(tone, 0.75 if b.is_hovered() else 0.38), 1, 0, 8), box)
	Kit.Print.say(b, "+%d" % at, Rect2(box.position + Vector2(8, 4), Vector2(56, 30)), 25, tone.darkened(0.45) if done else Kit.INK, HORIZONTAL_ALIGNMENT_LEFT)
	if done:
		var tick := Vector2(box.end.x - 18, box.position.y + 18)
		b.draw_polyline(PackedVector2Array([tick + Vector2(-8, 0), tick + Vector2(-2, 6), tick + Vector2(9, -7)]), Kit.GREEN, 3.5, true)
	elif at == int((GameDB.bal("enhance.unlock", [0, 0]) as Array)[-1]):
		var flag := T.t("guidebook.enhance.skill")
		Kit.Print.say(b, flag, Rect2(box.position + Vector2(48, 6), Vector2(box.size.x - 54, 24)), 15, Kit.RED, HORIZONTAL_ALIGNMENT_RIGHT)
	var tall := 27.0
	var beside := (box.size.x - 10.0) / marks.size() >= ABREAST
	var each := (box.size.x - 10.0) / marks.size() if beside else box.size.x - 10.0
	for i: int in marks.size():
		var tex: Texture2D = marks[i][0]
		var at_x := 6.0 + (each * i if beside else 0.0)
		var up := 0.0 if beside else (tall + 4.0) * (marks.size() - 1 - i)
		var seat := Rect2(box.position + Vector2(at_x, box.size.y - tall - 8.0 - up), Vector2(each, tall))
		if tex != null:
			var side := tex.get_size() * tall / maxf(tex.get_width(), tex.get_height())
			b.draw_texture_rect(tex, Rect2(seat.position + (Vector2(tall, tall) - side) * 0.5, side), false, Color(1, 1, 1, 0.45 if done else 1.0))
		Kit.Print.say(b, str(marks[i][1]), Rect2(seat.position + Vector2(tall + 3, 0), Vector2(each - tall - 5, tall)), 17, Color(Kit.INK, 0.5 if done else 1.0), HORIZONTAL_ALIGNMENT_LEFT, 11)


## 고른 단계의 준비물과 좋아지는 것
func _detail(now: int) -> Control:
	var at := picked(now)
	var card := Kit.plate(Vector2(18, 18 if wide else 14), Color("b08a45"), 0.16)
	var line := BoxContainer.new()
	line.vertical = not wide
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 22 if wide else 10)
	card.add_child(line)
	var spent := Enhance.spent_for(at)
	var title := Kit.column(0, line)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.add_child(Kit.line(T.t("guidebook.enhance.to", [at]), 32, Kit.RED))
	title.add_child(Kit.line(_gains(at), 20, Kit.GREEN))
	if at == int((GameDB.bal("enhance.unlock", [0, 0]) as Array)[-1]):
		title.add_child(Kit.line(T.t("guidebook.enhance.skill_long"), 17, Kit.RED))
	var needs := Kit.row(20, line)
	needs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	needs.alignment = BoxContainer.ALIGNMENT_CENTER
	if at <= now:
		needs.add_child(Kit.line(T.t("guidebook.enhance.passed"), 22, Kit.GREEN))
	else:
		needs.add_child(Kit.cost(load(Kit.COIN) as Texture2D, price(at), Profile.currency("coins")))
		if int(spent.dupes) > 0:
			needs.add_child(Kit.cost(_picture(), int(spent.dupes), Enhance.dupes_have(pool, _item())))
		if int(spent.claws) > 0:
			needs.add_child(Kit.cost(load(Kit.CLAW) as Texture2D, int(spent.claws), Profile.currency("claws")))
	var acts := Kit.row(8, line)
	acts.alignment = BoxContainer.ALIGNMENT_CENTER
	acts.add_child(Kit.go(T.t("guidebook.where"), func() -> void: turned.emit("stuff"), 50, 19))
	acts.add_child(Kit.go(T.t("guidebook.enhance.go"), func() -> void: left.emit(pool), 50, 19))
	return card


## 그 단계에서 처음보다 좋아진 만큼
func _gains(at: int) -> String:
	var parts := PackedStringArray()
	for mod: Dictionary in HeroSkills.level_mods(pool, at, Enhance.rarity(pool, _item())):
		parts.append(T.t("guidebook.gain.%s" % mod.stat, [roundi((float(mod.value) - 1.0) * 100.0)]))
	return "  ".join(parts)
