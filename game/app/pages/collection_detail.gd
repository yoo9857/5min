## 용사와 무기 도감에서 공통으로 쓰는 전투 수치 비교와 스킬 설명 (책에 인쇄한 표: 가로 = 두 단, 세로 = 한 단).
## 비교는 차이만 적는다 — 폭이 좁은 단에서 "전 → 후 · 차이" 셋은 숫자 숲이 된다. 어디쯤인지는 숫자 아래의 잉크 막대가 말한다.
extends Control

const Choice := preload("res://game/app/pages/collection_choice.gd")
const Glyph := preload("res://game/app/pages/collection_glyph.gd")
const SkillText := preload("res://game/app/pages/collection_skill.gd")
const Gauge := preload("res://game/app/pages/collection_gauge.gd")
const INK := UiTheme.PAPER_TEXT
## 옅은 글도 짙은 잉크로 (종이 무늬에 묻히지 않게)
const SOFT := Color("4f3018")
const TOP := Rect2(0, 0, 1, 0)
const END := Rect2(1, 0, 0, 1)
const UP := Color("006253")
const DOWN := Color("b32922")
## 공명 필살기 표시: 짝(용사 쪽이면 장착한 무기, 무기 탭이면 장착할 용사)도 같은 자동 스킬을 가지면 딱지를 「공명」으로 하고
## 효과 줄을 공명 수치(SkillText twin, 강화 단계는 전투처럼 용사 · 무기 중 높은 쪽)로 금빛에. 짝 쪽이 아직 잠겨 있으면 딱지 자리에 흐린 금빛 "짝 +N 강화 시 공명"
const RESONANCE := Color("9a6a08")
const TITLE_OPEN := 46
const STATS := [
	["damage", "tower.stat.damage", 1], ["attack_interval", "collection.interval", 2],
	["attack_range", "tower.stat.range", 1], ["pierce", "collection.pierce", 0],
	["projectile_count", "collection.shots", 0], ["projectile_speed", "weapon.shot_speed", 1],
	["max_hp", "collection.health", 0], ["move_speed", "collection.speed", 1],
]

var _title: Label
var _tab_bar := HBoxContainer.new()
var _tabs: Array[Choice] = []
var _stats: GridContainer
var _skills: GridContainer
## 이 용사의 기본 공격이 때리는 방식 (장갑 상성, Affinity.hero_strike). 공격력 이름 바로 뒤에 작게
var _strike: Label
var _damage: Label
var _cache := {}
var _font_sizes := {}
var _skill_copy := {}
var _pool := "character"
var _reference_id := ""
var _id := ""
var _definition := {}
var _glyphs: Array[Glyph] = []
var values := {}
var gauges := {}
## 수치마다 도감 전체의 가장 낮은 값 · 가장 높은 값 (잉크 막대의 양 끝)
var _span := {}
var changes := {}
var _rows := []
var _marks: Array[ElementMedal] = []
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
	_stats = _table()
	ShopSkin.place(self, _stats, 0, 133, 0, 0)
	for entry: Array in STATS:
		var row := _row(_stats)
		var glyph := Glyph.new()
		glyph.inked = true
		glyph.key = entry[0]
		_glyphs.append(glyph)
		ShopSkin.place(row, glyph, 0, -13, 26, 13, Rect2(0, 0.5, 0, 0))
		var title := _label(19, SOFT)
		title.text = T.t(entry[1])
		ShopSkin.place(row, title, 32, 0, -132, 0)
		if entry[0] == "damage":
			_damage = title
			_strike = _label(14, Color("9e350a"))
			ShopSkin.place(row, _strike, 32, 0, -132, 0)
			_damage.resized.connect(_say_strike)
		var value := _label(22, INK, HORIZONTAL_ALIGNMENT_RIGHT)
		ShopSkin.place(row, value, -125, 0, -63, 0, END)
		values[entry[0]] = value
		var delta := _label(19, INK, HORIZONTAL_ALIGNMENT_RIGHT)
		ShopSkin.place(row, delta, -59, 0, 0, 0, END)
		changes[entry[0]] = delta
		var gauge := Gauge.new()
		ShopSkin.place(row, gauge, 0, -5, 0, 5, Rect2(0, 1, 1, 0))
		gauges[entry[0]] = gauge
	_skills = _table()
	ShopSkin.place(self, _skills, 0, 113, 0, 0)
	for slot: String in HeroSkills.SLOTS:
		var row := _row(_skills)
		var group := Control.new()
		ShopSkin.place(row, group, 0, -36, 0, 36, Rect2(0, 0.5, 1, 0))
		var icon := SkillArt.view(56.0)
		ShopSkin.place(group, icon, 0, 8, 56, 64, Rect2())
		var mark := ElementMedal.new("", 26.0)
		ShopSkin.place(group, mark, 34, 42, 60, 68, Rect2())
		_marks.append(mark)
		var title := _label(22)
		ShopSkin.place(group, title, 65, 0, -113, 28, TOP)
		var status := _label(16, SOFT, HORIZONTAL_ALIGNMENT_RIGHT)
		ShopSkin.place(group, status, -112, 0, 0, 28, Rect2(1, 0, 0, 0))
		var condition := _label(17, SOFT)
		ShopSkin.place(group, condition, 65, 27, 0, 49, TOP)
		var effect := _label(18)
		ShopSkin.place(group, effect, 65, 48, 0, 72, TOP)
		_rows.append([icon, title, status, condition, effect])
	show_skills(false)


## 능력치 · 스킬 줄이 들어가는 표
func _table() -> GridContainer:
	var table := GridContainer.new()
	table.add_theme_constant_override("h_separation", 0)
	table.add_theme_constant_override("v_separation", 0)
	return table


## 탭 줄과 표의 자리: top · wide · high = 탭 줄의 위 · 폭 · 높이, below = 표의 위, columns = 표의 단
func lay_open(top: float, wide: float, high: float, below: float, columns: int) -> void:
	ShopSkin.pin(_tab_bar, -3, top, wide, top + high, Rect2())
	for table: GridContainer in [_stats, _skills]:
		table.columns = columns
		table.add_theme_constant_override("h_separation", 30 if columns > 1 else 0)
		table.offset_top = below
	_say_strike()


func _label(px: int, tone := INK, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := ShopSkin.text("", px, tone, align)
	label.add_theme_constant_override("outline_size", 0)
	label.resized.connect(_fit.bind(label, px))
	return label


func _fit(label: Label, px: int) -> void:
	if label.size.x < 1 or label.text.is_empty():
		return
	var key := "%s|%d|%d" % [label.text, px, int(label.size.x)]
	if _font_sizes.has(key):
		px = int(_font_sizes[key])
	else:
		var font := label.get_theme_font("font")
		var longest := label.text
		for line: String in label.text.split("\n"):
			if longest == label.text or font.get_string_size(line).x > font.get_string_size(longest).x:
				longest = line
		px = FitText.size(font, longest, px, 12, label.size.x)
		if _font_sizes.size() >= 768:
			_font_sizes.clear()
		_font_sizes[key] = px
	if label.get_theme_font_size("font_size") != px:
		label.add_theme_font_size_override("font_size", px)


func _row(parent: Control) -> Control:
	var row := Control.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(row)
	ShopSkin.place(row, ShopSkin.panel(Color("b17d3b78"), Color.TRANSPARENT, 0, 0), 0, 0, 0, 1, TOP)
	return row


func show_skills(on: bool) -> void:
	var animate := is_visible_in_tree() and _skills.visible != on
	_skills.visible = on
	_stats.visible = not on
	_say_strike()
	if not _id.is_empty():
		_fill_active_tab()
	_tabs[0].highlight(not on)
	_tabs[1].highlight(on)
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
	_span.clear()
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


static func _reach(label: Label) -> float:
	return label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x


func _say_strike() -> void:
	if _id.is_empty():
		return
	_strike.text = T.t("strike." + Affinity.hero_strike(_fighter()))
	var value: Label = values["damage"]
	ShopSkin.pin(_strike, 32 + _reach(_damage) + 8, 0, value.offset_right - _reach(value) - 10, 0)
	_fit(_strike, 16)


## 이 수치로 싸우는 용사 (때리는 방식은 용사가 정한다)
func _fighter() -> String:
	return _id


func _stats_for(id: String) -> Dictionary:
	return combat_stats(id, Profile.worn_weapon(id))


func present(reference_id: String, id: String, title: String, definition: Dictionary) -> void:
	_reference_id = reference_id
	_id = id
	_definition = definition
	_title.text = title
	_fit(_title, TITLE_OPEN)
	_fill_active_tab()


func _fill_active_tab() -> void:
	_say_strike()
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
		var interval := key == "attack_interval"
		var amount := String.num(float(after[key]), digits)
		var old := String.num(float(before[key]), digits)
		var delta := amount.to_float() - old.to_float()
		var neutral := is_zero_approx(delta)
		var gauge: Gauge = gauges[key]
		gauge.visible = _standing(key, after) >= 0.0
		if gauge.visible:
			gauge.show_value(_standing(key, after), _standing(key, before))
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
		var tone := UP if (delta < 0) == interval else DOWN
		if change.get_theme_color("font_color") != tone:
			change.add_theme_color_override("font_color", tone)
		_fit(change, 19)
	_say_strike()


## 도감 전체에서 이 수치가 놓인 자리 0 ~ 1 (간격은 짧을수록 높다). 모두 같은 수치면 -1
func _standing(key: String, stats: Dictionary) -> float:
	if _span.is_empty():
		for entry: Array in STATS:
			_span[entry[0]] = Vector2(INF, -INF)
		for id: String in _everyone():
			var each := _stats_for(id)
			for stat: String in _span:
				var amount := float(each[stat])
				_span[stat] = Vector2(minf(_span[stat].x, amount), maxf(_span[stat].y, amount))
	var ends: Vector2 = _span[key]
	if ends.y - ends.x < 0.001:
		return -1.0
	var part := clampf((float(stats[key]) - ends.x) / (ends.y - ends.x), 0.0, 1.0)
	return 1.0 - part if key == "attack_interval" else part


func _everyone() -> Array:
	return GameDB.classes.keys()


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
		var boost := twin
		if not resonant:
			var power := HeroSkills.power_of(skill["def"], _pool, false)
			boost = {} if power == 1.0 else { "power": power }
		var lines := SkillText.lines(shown, boost)
		var badge := T.t("skill.kind." + kind) if unlocked else T.t("skill.locked", [int(skill["unlock"])])
		if resonant:
			badge = T.t("hud.resonance_tag")
		elif waiting:
			badge = T.t("weapon.resonance_wait" if on_weapon else "collection.resonance_wait", [int(waits[id])])
		var words := [HeroSkills.skill_name(id), badge, lines[0], lines[1]]
		var colors := [tone, RESONANCE.lerp(SOFT, 0.35) if waiting else tone, SOFT, RESONANCE if resonant else INK]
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
		_marks[i].of(Affinity.skill_element(str(skill.id)))
		var words: Array = skill.words
		## 줄이 낮다: 공명 덤까지 두 줄인 패시브는 "항상 적용"(딱지가 이미 말한다)을 빼고 그 자리부터 적는다
		var twice := str(words[3]).contains("\n")
		(_rows[i][3] as Label).visible = not twice
		(_rows[i][4] as Label).offset_top = 26 if twice else 48
		(_rows[i][4] as Label).add_theme_constant_override("line_spacing", 0)
		for j: int in words.size():
			var label: Label = _rows[i][j + 1]
			var color: Color = skill.colors[j] if skill.open else Color("775332")
			if label.get_theme_color("font_color") != color:
				label.add_theme_color_override("font_color", color)
			if label.text != words[j]:
				label.text = words[j]
				_fit(label, int([22, 16, 17, 18][j]))
