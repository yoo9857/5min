## 타워 조합: 네 부품이 저마다 무엇을 정하는지 → 「몸체 + 무기」 열세 가지 공식을 한눈에. 가진 부품은 또렷하고 없는 부품은 잉크 그림으로 남는다
extends "res://game/app/guide/book/guide_leaf.gd"

const PART := 49.0
const Forge := preload("res://game/app/pages/tower_skin.gd")

var picked := -1
var cells: Array[Button] = []
var _model: TowerAssembly


## 처음 세워 두는 탑의 부품들
static func pictures() -> Array[String]:
	var parts := _dressed(first())
	var out: Array[String] = []
	for part: String in parts.values():
		out.append(TowerArt.texture_path(TowerArt.art_id(part)))
	out.append(TowerArt.front_path(TowerArt.art_id(str(parts.body))))
	return out.filter(func(path: String) -> bool: return path != "")


## 만들 수 있는 첫 조합 (없으면 맨 앞)
static func first() -> int:
	return maxi(0, GameDB.part_sets.find_custom(func(recipe: Dictionary) -> bool: return _has(recipe.body) and _has(recipe.weapon)))


static func _dressed(at: int) -> Dictionary:
	var parts := Profile.hero_parts(str(GameDB.hero_towers.keys()[0]))
	parts["body"] = GameDB.part_sets[at].body
	parts["weapon"] = GameDB.part_sets[at].weapon
	return parts


func _build() -> void:
	if picked < 0:
		picked = first()
	add_child(_anatomy())
	var head := Kit.head(T.t("guidebook.combo.head"), 23)
	add_child(head)
	var rule := Kit.text(T.t("guidebook.combo.rule"), 16, Kit.FAINT)
	if wide:
		(head.get_child(1) as Control).hide()
		rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(rule)
	else:
		add_child(rule)
	var grid := GridContainer.new()
	grid.columns = 2 if wide else 1
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 4 if wide else 7)
	add_child(grid)
	cells.clear()
	for i: int in GameDB.part_sets.size():
		var b := _formula(i)
		grid.add_child(b)
		cells.append(b)
	if GameDB.part_sets.size() % grid.columns == 1:
		var shop := Kit.way(Kit.Print.part_picture(TowerArt.art_id(str(GameDB.part_sets[0].weapon))), T.t("guidebook.way.part_pull"), T.t("guidebook.combo.pull"), func() -> void: left.emit("pull:part"), "", true, 19)
		grid.add_child(shop)


static func _has(part: Variant) -> bool:
	return Profile.has("part", str(part))


## 지금 고른 조합으로 세운 탑과 네 부품의 할 일
func _anatomy() -> Control:
	var card := Kit.plate(Vector2(12, 8), Color("b08a45"), 0.14)
	var line := Kit.row(14)
	card.add_child(line)
	var recipe: Dictionary = GameDB.part_sets[picked]
	var parts := _dressed(picked)
	_model = TowerAssembly.new()
	_model.custom_minimum_size = Vector2(134, 150 if wide else 230)
	_model.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_model.ready.connect(func() -> void: _model.show_parts(parts))
	line.add_child(_model)
	var side := Kit.column(6, line)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title := Kit.row(10, side)
	var name_of := Kit.line(T.data("set", str(recipe.id), "name", str(recipe.name)), 27, Kit.RED)
	title.add_child(name_of)
	var state := _state(recipe)
	state.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(state)
	if wide:
		title.add_child(_button())
	side.add_child(Kit.text(T.data("set", str(recipe.id), "desc", str(recipe.desc)), 19))
	var jobs := GridContainer.new()
	jobs.columns = 4 if wide else 2
	jobs.add_theme_constant_override("h_separation", 8)
	jobs.add_theme_constant_override("v_separation", 6)
	side.add_child(jobs)
	for slot: String in TowerCraft.SLOTS:
		var id := str(parts[slot])
		var box := Kit.plate(Vector2(8, 5), Kit.RED if slot in ["body", "weapon"] else Kit.FAINT, 0.08)
		var inside := Kit.row(7)
		box.add_child(inside)
		inside.add_child(Kit.picture(Kit.Print.part_picture(TowerArt.art_id(id)), 52 if wide else 44))
		var words := Kit.column(0, inside)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		words.add_child(Kit.line(T.t("tower.slot.%s" % slot), 19))
		var job := Kit.line(T.t("guidebook.combo.job.%s" % slot), 15, Kit.FAINT)
		job.clip_text = true
		words.add_child(job)
		ShopSkin.fit(job, 15, 10)
		jobs.add_child(box)
	if not wide:
		side.add_child(_button())
	return card


func _button() -> Button:
	return Kit.go(T.t("guidebook.combo.go"), func() -> void: left.emit("tower"), 46, 18)


## 완성해 봤나 · 지금 만들 수 있나 · 부품이 모자라나
static func _state(recipe: Dictionary) -> Control:
	if Profile.recipe_known(str(recipe.id)):
		return Kit.line(T.t("guidebook.combo.made"), 17, Kit.GREEN)
	if _has(recipe.body) and _has(recipe.weapon):
		return Kit.line(T.t("guidebook.combo.can"), 17, Kit.NAVY)
	return Kit.line(T.t("guidebook.combo.lack"), 17, Kit.FAINT)


## 공식 한 줄: 몸체 + 무기 = 문장 · 이름 · 효과
func _formula(at: int) -> Button:
	var recipe: Dictionary = GameDB.part_sets[at]
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = PART + (6.0 if wide else 18.0)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var title := T.data("set", str(recipe.id), "name", str(recipe.name))
	var note := T.data("set", str(recipe.id), "desc", str(recipe.desc))
	b.accessibility_name = title
	b.set_meta(ClickFx.KEEP_SCALE, true)
	ClickFx.sounds(b, "page_pick")
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var owned: Array[bool] = [_has(recipe.body), _has(recipe.weapon)]
	var arts: Array[AtlasTexture] = [Kit.Print.part_picture(TowerArt.art_id(str(recipe.body)), not owned[0]), Kit.Print.part_picture(TowerArt.art_id(str(recipe.weapon)), not owned[1])]
	var known := Profile.recipe_known(str(recipe.id))
	b.draw.connect(func() -> void:
		var box := Rect2(Vector2.ZERO, b.size).grow(-2)
		if at == picked:
			Kit.Album.gild(b, box)
		else:
			b.draw_style_box(UiTheme.box(Color(Kit.FAINT, 0.12 if b.is_hovered() else 0.05), Color(Kit.FAINT, 0.38), 1, 0, 8), box)
		var mid := b.size.y * 0.5
		for i: int in 2:
			var seat := Rect2(Vector2(8.0 + i * (PART + 24.0), mid - PART * 0.5), Vector2(PART, PART))
			b.draw_texture_rect(arts[i], seat, false, Color(1, 1, 1, 1.0 if owned[i] else 0.95))
		_sign(b, Vector2(PART + 20.0, mid), true)
		_sign(b, Vector2(PART * 2.0 + 46.0, mid), false)
		var x := PART * 2.0 + 62.0
		Forge.medallion(b, str(recipe.id), Vector2(x + 26.0, mid), 44.0)
		var span := b.size.x - x - 68.0
		Kit.Print.say(b, title, Rect2(x + 60.0, mid - 27.0, span - (26.0 if known else 0.0), 28), 20, Kit.RED if at == picked else Kit.INK, HORIZONTAL_ALIGNMENT_LEFT)
		Kit.Print.say(b, note, Rect2(x + 60.0, mid + 2.0, span, 22), 15, Kit.FAINT, HORIZONTAL_ALIGNMENT_LEFT, 10)
		if known:
			var tick := Vector2(b.size.x - 22, mid - 15)
			b.draw_polyline(PackedVector2Array([tick + Vector2(-8, 0), tick + Vector2(-2, 6), tick + Vector2(9, -7)]), Kit.GREEN, 3.5, true))
	b.pressed.connect(func() -> void:
		picked = at
		rebuild())
	return b


## 잉크로 쓴 더하기 · 는
static func _sign(c: Control, at: Vector2, plus: bool) -> void:
	for y: float in ([0.0] if plus else [-4.5, 4.5]):
		c.draw_line(at + Vector2(-8, y), at + Vector2(8, y), Kit.INK, 3.2, true)
	if plus:
		c.draw_line(at + Vector2(0, -8), at + Vector2(0, 8), Kit.INK, 3.2, true)
