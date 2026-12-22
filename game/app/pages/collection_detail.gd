## 용사와 무기 도감에서 공통으로 쓰는 전투 수치 비교와 스킬 설명.
extends Control

const Choice := preload("res://game/app/pages/collection_choice.gd")
const Glyph := preload("res://game/app/pages/collection_glyph.gd")
const SkillText := preload("res://game/app/pages/collection_skill.gd")
const INK := UiTheme.PAPER_TEXT
const BROWN := UiTheme.PAPER_DIM
const TOP := Rect2(0, 0, 1, 0)
const END := Rect2(1, 0, 0, 1)
const UP := Color("006253")
const DOWN := Color("b32922")
## 공명 필살기 표시: 짝(용사 쪽이면 장착한 무기, 무기 탭이면 장착할 용사)도 같은 자동 스킬을 가지면 딱지를 「공명」으로 하고
## 효과 줄을 공명 수치(SkillText twin, 강화 단계는 전투처럼 용사 · 무기 중 높은 쪽)로 금빛에. 짝 쪽이 아직 잠겨 있으면 딱지 자리에 흐린 금빛 "짝 +N 강화 시 공명"
const RESONANCE := Color("9a6a08")
const STATS := [
	["damage", "tower.stat.damage", 1], ["attack_interval", "collection.interval", 2],
	["attack_range", "tower.stat.range", 1], ["pierce", "collection.pierce", 0],
	["projectile_count", "collection.shots", 0], ["projectile_speed", "weapon.shot_speed", 1],
	["max_hp", "collection.health", 0], ["move_speed", "collection.speed", 1],
]

var _title: Label
var _tab_bar := HBoxContainer.new()
var _tabs: Array[Choice] = []
var _stats: VBoxContainer
var _skills: VBoxContainer
var _summary: Label
var previous := {}
var _arrows := {}
var _cache := {}
var _font_sizes := {}
var _skill_copy := {}
var _pool := "character"
var _reference_id := ""
var _id := ""
var _definition := {}
var _compact := false
var values := {}
var changes := {}
var _rows := []
var _transition: Tween


func _ready() -> void:
	_title = _label(36)
	ShopSkin.place(self, _title, 0, -4, 0, 45, TOP)
	var tabs := _tab_bar
	tabs.add_theme_constant_override("separation", 6)
	ShopSkin.place(self, tabs, -3, 48, 2, 104, TOP)
	for key: String in ["collection.stats", "collection.skills"]:
		var tab := Choice.new()
		tab.setup(key)
		tab.pressed.connect(show_skills.bind(key == "collection.skills"))
		_tabs.append(tab)
		tabs.add_child(tab)
	_summary = _label(17, BROWN, HORIZONTAL_ALIGNMENT_RIGHT)
	ShopSkin.place(self, _summary, 0, 106, 0, 132, TOP)
	_stats = VBoxContainer.new()
	_stats.add_theme_constant_override("separation", 0)
	ShopSkin.place(self, _stats, 0, 133, 0, 0)
	for entry: Array in STATS:
		var row := _row(_stats)
		var glyph := Glyph.new()
		glyph.key = entry[0]
		ShopSkin.place(row, glyph, 0, -13, 26, 13, Rect2(0, 0.5, 0, 0))
		var title := _label(19, BROWN)
		title.text = T.t(entry[1])
		ShopSkin.place(row, title, 32, 0, -207, 0)
		var prior := _label(17, BROWN, HORIZONTAL_ALIGNMENT_RIGHT)
		ShopSkin.place(row, prior, -206, 0, -152, 0, END)
		previous[entry[0]] = prior
		var arrow := _label(20, BROWN, HORIZONTAL_ALIGNMENT_CENTER)
		arrow.text = "→"
		ShopSkin.place(row, arrow, -149, 0, -126, 0, END)
		_arrows[entry[0]] = arrow
		var value := _label(22, INK, HORIZONTAL_ALIGNMENT_RIGHT)
		ShopSkin.place(row, value, -125, 0, -63, 0, END)
		values[entry[0]] = value
		var delta := _label(19, INK, HORIZONTAL_ALIGNMENT_RIGHT)
		ShopSkin.place(row, delta, -59, 0, 0, 0, END)
		changes[entry[0]] = delta
	_skills = VBoxContainer.new()
	_skills.add_theme_constant_override("separation", 0)
	ShopSkin.place(self, _skills, 0, 113, 0, 0)
	for slot: String in HeroSkills.SLOTS:
		var row := _row(_skills)
		var group := Control.new()
		ShopSkin.place(row, group, 0, -36, 0, 36, Rect2(0, 0.5, 1, 0))
		var icon := SkillArt.view(56.0)
		ShopSkin.place(group, icon, 0, 8, 56, 64, Rect2())
		var title := _label(22)
		ShopSkin.place(group, title, 65, 0, -113, 28, TOP)
		var status := _label(16, BROWN, HORIZONTAL_ALIGNMENT_RIGHT)
		ShopSkin.place(group, status, -112, 0, 0, 28, Rect2(1, 0, 0, 0))
		var condition := _label(17, BROWN)
		ShopSkin.place(group, condition, 65, 27, 0, 49, TOP)
		var effect := _label(18)
		ShopSkin.place(group, effect, 65, 48, 0, 72, TOP)
		_rows.append([icon, title, status, condition, effect])
	show_skills(false)


func compact_layout(on: bool) -> void:
	_compact = on
	_title.offset_bottom = 35 if on else 45
	_fit(_title, 30 if on else 36)
	_tab_bar.offset_top = 37 if on else 48
	_tab_bar.offset_bottom = 85 if on else 104
	_summary.offset_top = 87 if on else 106
	_summary.offset_bottom = 110 if on else 132
	_stats.offset_top = 111 if on else 133
	_skills.offset_top = 94 if on else 113


func _label(px: int, tone := INK, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := ShopSkin.text("", px, tone, align)
	label.add_theme_constant_override("outline_size", 0)
	label.resized.connect(_fit.bind(label, px))
	return label


func _fit(label: Label, px: int) -> void:
	if label.size.x < 1 or label.text.is_empty():
		return
	if _compact and label == _title:
		px = mini(px, 30)
	var key := "%s|%d|%d" % [label.text, px, int(label.size.x)]
	if _font_sizes.has(key):
		px = int(_font_sizes[key])
	else:
		var font := label.get_theme_font("font")
		while px > 14 and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > label.size.x:
			px -= 1
		if _font_sizes.size() >= 768:
			_font_sizes.clear()
		_font_sizes[key] = px
	if label.get_theme_font_size("font_size") != px:
		label.add_theme_font_size_override("font_size", px)


func _row(parent: Control) -> Control:
	var row := Control.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(row)
	ShopSkin.place(row, ShopSkin.panel(Color("b17d3b78"), Color.TRANSPARENT, 0, 0), 0, 0, 0, 1, TOP)
	return row


func show_skills(on: bool) -> void:
	var animate := is_visible_in_tree() and _skills.visible != on
	_skills.visible = on
	_stats.visible = not on
	_summary.visible = not on
	if not _id.is_empty():
		_fill_active_tab()
	_tabs[0].highlight(not on, animate)
	_tabs[1].highlight(on, animate)
	if _transition != null:
		_transition.kill()
	_stats.modulate = Color.WHITE
	_skills.modulate = Color.WHITE
	if animate:
		_transition = create_tween()
		_transition.tween_property(_skills if on else _stats, "modulate:a", 1.0, 0.14).from(0.45)


## 도감이 새로 열리거나 장착·강화·서버 동기화가 끝나면 페이지에서 비운다.
func clear_stats() -> void:
	_cache.clear()
	_skill_copy.clear()


func combat_stats(cls: String, id: String) -> Dictionary:
	var hero_level := Enhance.level("character", cls)
	var weapon_level := Enhance.level("weapon", id)
	var key := cls if _pool == "character" else id
	var entry: Dictionary = _cache.get(key, {})
	if entry.is_empty() or entry.weapon != id or entry.hero != cls or entry.hero_level != hero_level or entry.weapon_level != weapon_level:
		entry = {"hero": cls, "weapon": id, "hero_level": hero_level, "weapon_level": weapon_level, "stats": HeroLoadout.stats(cls, id)}
		_cache[key] = entry
	return entry.stats


func _stats_for(id: String) -> Dictionary:
	return combat_stats(id, Profile.worn_weapon(id))


func present(reference_id: String, id: String, title: String, baseline: String, definition: Dictionary) -> void:
	_reference_id = reference_id
	_id = id
	_definition = definition
	_title.text = title
	_fit(_title, 36)
	var header := T.t("collection.equipped") if reference_id == id else T.t("collection.compare", [baseline])
	if _summary.text != header:
		_summary.text = header
		_fit(_summary, 17)
	_fill_active_tab()


func _fill_active_tab() -> void:
	if _skills.visible:
		_fill_skills()
		return
	var before := _stats_for(_reference_id)
	var after := _stats_for(_id) if _id != _reference_id else before
	for entry: Array in STATS:
		var key: String = entry[0]
		var digits: int = entry[2]
		var value: Label = values[key]
		var change: Label = changes[key]
		var prior: Label = previous[key]
		var arrow: Label = _arrows[key]
		var interval := key == "attack_interval"
		var amount := String.num(float(after[key]), digits)
		var old := String.num(float(before[key]), digits)
		var delta := amount.to_float() - old.to_float()
		var neutral := is_zero_approx(delta)
		prior.visible = not neutral
		arrow.visible = not neutral
		change.visible = not neutral
		var target_right := -63 if _id != _reference_id else 0
		if value.offset_right != target_right:
			value.offset_left = -125 if _id != _reference_id else -89
			value.offset_right = target_right
		var formatted := T.t("collection.seconds", [amount]) if interval else amount
		if value.text != formatted:
			value.text = formatted
			_fit(value, 22)
		change.text = "–" if neutral else ("+" if delta > 0 else "") + String.num(delta, digits)
		if neutral:
			continue
		var prior_text := T.t("collection.seconds", [old]) if interval else old
		if prior.text != prior_text:
			prior.text = prior_text
			_fit(prior, 17)
		var tone := UP if (delta < 0) == interval else DOWN
		if change.get_theme_color("font_color") != tone:
			change.add_theme_color_override("font_color", tone)
			arrow.add_theme_color_override("font_color", tone)
		_fit(change, 19)


func _descriptions() -> Array:
	var level := Enhance.level(_pool, _id)
	var partner := _partner_skills()
	var mates := HeroSkills.shared(HeroSkills.of(_definition, level), partner)
	var partner_level := {}
	for s: Dictionary in partner:
		partner_level[str(s["id"])] = int(s["level"])
	var waits := {}
	for id: String in mates:
		if not mates[id]:
			waits[id] = _partner_unlock(id)
	var key := "%s/%d/%s/%s/%s" % [_id, level, str(mates), str(waits), str(partner_level)]
	if _skill_copy.has(key):
		return _skill_copy[key]
	var descriptions := []
	var twin: Dictionary = GameDB.bal("hero_skills.resonance", {})
	var on_weapon := _pool == "weapon"
	for skill: Dictionary in HeroSkills.of(_definition, level):
		var unlocked := bool(skill["open"])
		var kind := str(skill["def"].get("kind", "auto"))
		var id := str(skill["id"])
		var resonant := unlocked and bool(mates.get(id, false))
		var waiting := unlocked and waits.has(id)
		var tone := RESONANCE if resonant else (Color("235286") if kind == "passive" else Color("9e350a"))
		var shown := skill
		if resonant:
			shown = skill.duplicate()
			shown["level"] = maxi(int(skill["level"]), int(partner_level.get(id, 0)))
		var lines := SkillText.lines(shown, twin if resonant else {})
		var badge := T.t("skill.kind." + kind) if unlocked else T.t("skill.locked", [int(skill["unlock"])])
		if resonant:
			badge = T.t("hud.resonance_tag")
		elif waiting:
			badge = T.t("weapon.resonance_wait" if on_weapon else "collection.resonance_wait", [int(waits[id])])
		var words := [HeroSkills.skill_name(id), badge, lines[0], lines[1]]
		var colors := [tone, RESONANCE.lerp(BROWN, 0.35) if waiting else tone, BROWN, RESONANCE if resonant else INK]
		descriptions.append({"id":skill["id"], "open":unlocked, "words":words, "colors":colors})
	_skill_copy[key] = descriptions
	return descriptions


## 같이 싸우는 짝의 스킬 (HeroSkills.of): 용사 도감이면 장착한 무기 — 같은 자동 스킬이면 전투에서 공명 필살기가 된다.
## 무기 탭(weapon_detail)은 장착할 용사로 바꾼다. 짝이 없는 화면(무기 도감)은 빈 배열
func _partner_skills() -> Array[Dictionary]:
	var none: Array[Dictionary] = []
	if _pool != "character" or not GameDB.classes.has(_id):
		return none
	var weapon := Profile.worn_weapon(_id)
	return HeroSkills.of(GameDB.weapons.get(weapon, {}), Profile.enhance_level("weapon", weapon))


## 짝 쪽에서 그 스킬이 열리는 강화 단계 ("강화하면 공명" 안내)
func _partner_unlock(id: String) -> int:
	for s: Dictionary in _partner_skills():
		if str(s["id"]) == id:
			return int(s["unlock"])
	return 0


func _fill_skills() -> void:
	var skills := _descriptions()
	for i: int in _rows.size():
		(_skills.get_child(i) as Control).visible = i < skills.size()
		if i >= skills.size():
			continue
		var skill: Dictionary = skills[i]
		SkillArt.show_in(_rows[i][0], skill.id, skill.open)
		var words: Array = skill.words
		for j: int in words.size():
			var label: Label = _rows[i][j + 1]
			var color: Color = skill.colors[j] if skill.open else Color("775332")
			if label.get_theme_color("font_color") != color:
				label.add_theme_color_override("font_color", color)
			if label.text != words[j]:
				label.text = words[j]
				_fit(label, int([22, 16, 17, 18][j]))
