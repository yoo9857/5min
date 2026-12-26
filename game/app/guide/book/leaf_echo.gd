## 공명: 용사를 고르면 그 용사의 스킬 셋과, 같은 스킬을 가진 무기가 옆에 늘어선다. 짝을 끼우면 무엇이 좋아지는지는 맨 위 그림에서
extends "res://game/app/guide/book/guide_leaf.gd"

var hero := ""
var cells: Array[Button] = []


func _build() -> void:
	if hero == "":
		hero = Profile.selected_class()
	add_child(_rule())
	var grid := GridContainer.new()
	grid.columns = GameDB.classes.size() if wide else 7
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	add_child(grid)
	cells.clear()
	for id: String in roll():
		var b := _face(id)
		grid.add_child(b)
		cells.append(b)
	for skill: Dictionary in HeroSkills.of(GameDB.classes[hero], Profile.enhance_level("character", hero)):
		add_child(_match(skill))
	var go := Kit.go(T.t("guidebook.echo.go"), func() -> void: left.emit("weapon"), 48, 20)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(go)


func _rule() -> Control:
	var card := Kit.plate(Vector2(12, 10), Color("b08a45"), 0.14)
	var line := BoxContainer.new()
	line.vertical = not wide
	line.add_theme_constant_override("separation", 16 if wide else 8)
	card.add_child(line)
	var scene := LessonScene.new(Vector2(350, 148) if wide else Vector2(560, 237))
	scene.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	line.add_child(scene)
	scene.play("resonance")
	var words := Kit.column(7, line)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(Kit.text(T.t("guidebook.echo.rule"), 21))
	var gain: Dictionary = GameDB.bal("hero_skills.resonance", {})
	words.add_child(Kit.text(T.t("guidebook.echo.auto", [_times(gain.power), _times(gain.reach)]), 18, Kit.GREEN))
	words.add_child(Kit.text(T.t("guidebook.echo.passive", [_times(gain.passive)]), 18, Kit.GREEN))
	return card


## 가진 용사부터
static func roll() -> Array[String]:
	var mine: Array[String] = []
	var others: Array[String] = []
	for id: String in GameDB.classes:
		(mine if Profile.has("character", id) else others).append(id)
	mine.append_array(others)
	return mine


static func _times(value: Variant) -> String:
	return ("%.1f" % float(value)).trim_suffix(".0")


func _face(id: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 82
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.accessibility_name = Gacha.item_name("character", id)
	b.set_meta(ClickFx.KEEP_SCALE, true)
	ClickFx.sounds(b, "page_pick")
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var tex := HeroLook.portrait(id)
	var mine := Profile.has("character", id)
	b.draw.connect(func() -> void:
		var box := Rect2(Vector2.ZERO, b.size).grow(-2)
		if id == hero:
			Kit.Album.gild(b, box)
		else:
			b.draw_style_box(UiTheme.box(Color(Kit.FAINT, 0.13 if b.is_hovered() else 0.05), Color(Kit.FAINT, 0.35), 1, 0, 8), box)
		if tex != null:
			var side := tex.get_size() * minf(54.0 / tex.get_height(), (b.size.x - 8.0) / tex.get_width())
			b.draw_texture_rect(tex, Rect2(Vector2(b.size.x * 0.5, 33.0) - side * 0.5, side), false, Color.WHITE if mine else Color(0.75, 0.7, 0.62, 0.62))
		Kit.Print.say(b, b.accessibility_name, Rect2(3, 61, b.size.x - 6, 20), 15, Kit.RED if id == hero else Kit.INK if mine else Kit.FAINT, HORIZONTAL_ALIGNMENT_CENTER, 9))
	b.pressed.connect(func() -> void:
		hero = id
		rebuild())
	return b


## 그 스킬을 가진 무기들: 가진 것 먼저
static func mates(skill: String) -> Array[String]:
	var mine: Array[String] = []
	var others: Array[String] = []
	for id: String in GameDB.weapons:
		if HeroSkills.of(GameDB.weapons[id], 0).any(func(own: Dictionary) -> bool: return own.id == skill):
			(mine if Profile.has("weapon", id) else others).append(id)
	mine.append_array(others)
	return mine


## 스킬 한 줄: 왼쪽 = 그림 · 이름 · 종류, 오른쪽 = 짝이 되는 무기들
func _match(skill: Dictionary) -> Control:
	var id := str(skill.id)
	var worn := Profile.worn_weapon(hero)
	var card := Kit.plate(Vector2(10, 7), Kit.NAVY, 0.07)
	var line := BoxContainer.new()
	line.vertical = not wide
	line.add_theme_constant_override("separation", 10 if wide else 6)
	card.add_child(line)
	var head := Kit.row(9, line)
	head.custom_minimum_size.x = 258 if wide else 0
	head.add_child(Kit.picture(SkillArt.icon(id), 58))
	var words := Kit.column(-2, head)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(Kit.line(HeroSkills.skill_name(id), 21))
	var auto := str(skill.def.get("kind", "")) == "auto"
	var note := T.t("guidebook.echo.kind_auto" if auto else "guidebook.echo.kind_passive")
	if not bool(skill.open):
		note = T.t("skill.locked", [int(skill.unlock)])
	words.add_child(Kit.line(note, 15, Kit.FAINT if bool(skill.open) else Kit.RED))
	var shelf := HFlowContainer.new()
	shelf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shelf.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	shelf.add_theme_constant_override("h_separation", 6)
	shelf.add_theme_constant_override("v_separation", 5)
	line.add_child(shelf)
	for weapon: String in mates(id):
		shelf.add_child(_weapon(weapon, weapon == worn))
	return card


func _weapon(id: String, worn: bool) -> Control:
	var cell := Control.new()
	cell.custom_minimum_size = Vector2(88, 80)
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var tex := WeaponArt.of(id)
	var mine := Profile.has("weapon", id)
	var tone: Color = Kit.Album.TONES.get(str(GameDB.weapons[id].get("rarity", "common")), Kit.FAINT)
	cell.draw.connect(func() -> void:
		var box := Rect2(Vector2.ZERO, cell.size).grow(-1)
		if worn:
			Kit.Album.gild(cell, box)
		else:
			cell.draw_style_box(UiTheme.box(Color(tone, 0.14 if mine else 0.03), Color(tone, 0.7 if mine else 0.25), 1, 0, 7), box)
		if tex != null:
			var side := tex.get_size() * 52.0 / maxf(tex.get_width(), tex.get_height())
			cell.draw_texture_rect(tex, Rect2(Vector2(cell.size.x * 0.5, 31.0) - side * 0.5, side), false, Color.WHITE if mine else Color(0.62, 0.55, 0.48, 0.72))
		Kit.Print.say(cell, WeaponPage.weapon_name(id), Rect2(3, 58, cell.size.x - 6, 19), 14, Kit.RED if worn else Kit.INK if mine else Kit.FAINT, HORIZONTAL_ALIGNMENT_CENTER, 9))
	return cell
