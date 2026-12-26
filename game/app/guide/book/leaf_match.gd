## 타워 상성: 적을 고르면 다섯 타워가 잘 통하는 차례로 선다. 배수 표 대신 전투와 같은 화살표로 말하고, 까닭은 속성과 몸으로 한 줄씩 (docs/DESIGN_ELEMENTS.md)
extends "res://game/app/guide/book/guide_leaf.gd"

const Slot := preload("res://game/ui/hud/build_slot.gd")
const TOWER := "res://art/sprites/tower_%s/frame_00.png"
## 이만큼 크면 화살표 둘
const STRONG := 1.35
const WEAK := 0.72
## 칸이 이보다 좁으면 이름을 적지 않는다 (고른 마물의 이름은 아래에 크게 나온다)
const NAME_ROOM := 90.0
## 장마다의 쪽. 1장은 웨이브에서, 뒤의 장은 명단(frost_roster.gd)에서 마물을 모은다
const CHAPTERS := ["forest", "pass", "isle"]

var chapter := 0
var picked := 0
var cells: Array[Button] = []
var rows: Array[Control] = []


static func pictures() -> Array[String]:
	var out: Array[String] = []
	for at: int in CHAPTERS.size():
		for foe: Dictionary in foes(at):
			out.append(Kit.FOE % Kit.FrostRoster.sprite(foe.stage, foe.role))
	for id: String in GameDB.elements:
		out.append(Affinity.MEDAL % id)
	return out


## 그 챕터에 나오는 마물: [{ stage, role, name }], 졸개 → 정예 → 보스
static func foes(at: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if at == 0:
		var met: Array[String] = []
		for stage: String in GameDB.stage_ids().slice(0, 10):
			for wave: Dictionary in GameDB.stage_waves(stage):
				if not met.has(str(wave.monster)):
					met.append(str(wave.monster))
		for role: String in met:
			out.append({ "stage": GameDB.stage_ids()[0], "role": role, "name": T.foe(GameDB.stage_ids()[0], role) })
	else:
		var seen: Array[String] = []
		for stage: String in GameDB.stage_ids(CHAPTERS[at]):
			for role: String in Kit.FrostRoster.ROLES:
				var kind := Kit.FrostRoster.species(stage, role)
				if not seen.has(kind):
					seen.append(kind)
					out.append({ "stage": stage, "role": role, "name": T.foe(stage, role) })
	var weight := func(foe: Dictionary) -> int:
		var def := GameDB.foe_def(foe.stage, foe.role)
		return 2 if bool(def.get("is_boss", false)) else 1 if bool(def.get("is_elite", false)) else 0
	var order: Array[Dictionary] = []
	for tier: int in 3:
		for foe: Dictionary in out:
			if int(weight.call(foe)) == tier:
				order.append(foe)
	return order


## 그 판의 대표 적을 고른다
func find(stage: String) -> void:
	var role := Kit.FrostRoster.featured_role(stage, str((GameDB.stages.get(stage, {}) as Dictionary).get("threat", "")))
	chapter = maxi(0, CHAPTERS.find(str((GameDB.stages.get(stage, {}) as Dictionary).get("chapter", ""))))
	var kind := Kit.FrostRoster.sprite(stage, role)
	picked = maxi(0, foes(chapter).find_custom(func(foe: Dictionary) -> bool: return Kit.FrostRoster.sprite(foe.stage, foe.role) == kind))
	rebuild()


## 전투의 화살표와 같은 기준: -2 ~ 2
static func grade(edge: float) -> int:
	if edge >= STRONG:
		return 2
	if edge >= 1.0 + Slot.EDGE_STEP:
		return 1
	if edge <= WEAK:
		return -2
	return -1 if edge <= 1.0 - Slot.EDGE_STEP else 0


func _build() -> void:
	var names: Array[String] = []
	for id: String in CHAPTERS:
		names.append(T.t("chapter.%s.name" % id))
	var bar := Kit.tabs(names, 20, 46, func(at: int) -> void:
		chapter = at
		picked = 0
		rebuild())
	Kit.choose(bar, chapter)
	bar.custom_minimum_size.x = 560 if wide else 0
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if wide:
		var top := Kit.row(10)
		add_child(top)
		bar.size_flags_horizontal = Control.SIZE_FILL
		top.add_child(bar)
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(gap)
		top.add_child(_chart())
	else:
		add_child(bar)
	var list := foes(chapter)
	var strip := GridContainer.new()
	strip.columns = list.size() if wide else 5
	strip.add_theme_constant_override("h_separation", 6)
	strip.add_theme_constant_override("v_separation", 6)
	add_child(strip)
	cells.clear()
	for i: int in list.size():
		var b := _face(list[i], i)
		strip.add_child(b)
		cells.append(b)
	var foe := list[picked]
	var spread := BoxContainer.new()
	spread.vertical = not wide
	spread.add_theme_constant_override("separation", 14)
	add_child(spread)
	spread.add_child(_about(foe))
	spread.add_child(_ranking(GameDB.foe_def(foe.stage, foe.role)))
	if not wide:
		var chart := _chart()
		chart.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		add_child(chart)


## 열네 속성의 관계도로
func _chart() -> Button:
	return Kit.go(T.t("guidebook.match.chart"), func() -> void: left.emit("elements"), 46, 18)


func _face(foe: Dictionary, at: int) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 106
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.accessibility_name = str(foe.name)
	b.set_meta(ClickFx.KEEP_SCALE, true)
	ClickFx.sounds(b, "page_pick")
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var tex := Kit.foe_picture(foe.stage, foe.role)
	var medal := Affinity.medal(str(GameDB.foe_def(foe.stage, foe.role).get("element", "")))
	b.draw.connect(func() -> void:
		var box := Rect2(Vector2.ZERO, b.size).grow(-2)
		if at == picked:
			Kit.Album.gild(b, box)
		else:
			b.draw_style_box(UiTheme.box(Color(Kit.FAINT, 0.13 if b.is_hovered() else 0.05), Color(Kit.FAINT, 0.38), 1, 0, 8), box)
		var named := b.size.x >= NAME_ROOM
		if tex != null:
			var tall := 66.0
			var side := tex.get_size() * minf(tall / tex.get_height(), (b.size.x - 10.0) / tex.get_width())
			b.draw_texture_rect(tex, Rect2(Vector2(b.size.x * 0.5, 41.0 if named else 58.0) - side * 0.5, side), false)
		if medal != null:
			b.draw_texture_rect(medal, Rect2(5, 5, 26, 26), false)
		if named:
			Kit.Print.say(b, str(foe.name), Rect2(4, 78, b.size.x - 8, 22), 16, Kit.RED if at == picked else Kit.INK, HORIZONTAL_ALIGNMENT_CENTER, 10))
	b.pressed.connect(func() -> void:
		picked = at
		rebuild())
	return b


## 고른 적: 크게 · 속성 · 몸 · 약점
func _about(foe: Dictionary) -> Control:
	var def := GameDB.foe_def(foe.stage, foe.role)
	var card := Kit.plate(Vector2(14, 12), Color("b08a45"), 0.16)
	card.size_flags_horizontal = Control.SIZE_FILL if wide else Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.x = 292 if wide else 0
	var body := BoxContainer.new()
	body.vertical = wide
	body.add_theme_constant_override("separation", 10)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(body)
	var pic := Kit.picture(Kit.foe_picture(foe.stage, foe.role), 190, 168 if wide else 150)
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(pic)
	var facts := Kit.column(8, body)
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	facts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title := Kit.line(str(foe.name), 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if wide else HORIZONTAL_ALIGNMENT_LEFT
	facts.add_child(title)
	facts.add_child(_fact("guidebook.match.element", [str(def.get("element", ""))], ""))
	facts.add_child(_fact("guidebook.match.body", [], T.t("hide.%s.name" % str(def.get("hide", "")))))
	facts.add_child(_fact("guidebook.match.weak", Array(Affinity.losses(str(def.get("element", "")))), ""))
	return card


func _fact(key: String, medals: Array, words: String) -> Control:
	var line := Kit.row(7)
	var name_of := Kit.line(T.t(key), 18, Kit.FAINT)
	name_of.custom_minimum_size.x = 52
	line.add_child(name_of)
	for id: Variant in medals:
		line.add_child(ElementMedal.new(str(id), 32))
		line.add_child(Kit.line(Affinity.name_of(str(id)), 20))
	if words != "":
		line.add_child(Kit.line(words, 20))
	return line


## 다섯 타워를 잘 통하는 차례로, 그 아래에 내 특별 타워 셋
func _ranking(foe: Dictionary) -> Control:
	var col := Kit.column(7)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.clear()
	var order: Array[Array] = []
	for id: String in GameDB.towers:
		var def: Dictionary = GameDB.towers[id]
		if str(def.get("kind", "basic")) != "basic":
			continue
		var heals := str(def.attack) == "heal"
		order.append([-1.0 if heals else Affinity.edge(str(def.element), Affinity.tower_strike(def), foe), id])
	order.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	for pair: Array in order:
		var def: Dictionary = GameDB.towers[str(pair[1])]
		var row := _tower_row(load(TOWER % str(pair[1])) as Texture2D, T.t("tower.%s.name" % str(pair[1])), T.t("guidebook.match.role.%s" % str(pair[1])), def, foe, float(pair[0]))
		col.add_child(row)
		rows.append(row)
	col.add_child(Kit.head(T.t("guidebook.match.mine"), 19))
	var mine := Kit.row(7, col)
	for hero_id: String in GameDB.hero_towers:
		var def := TowerCraft.tower_def(hero_id, GameDB.hero_towers[hero_id], Profile.hero_parts(hero_id), GameDB.tower_parts, GameDB.part_sets)
		mine.add_child(_special(GameDB.hero_towers.keys().find(hero_id) + 1, def, Affinity.edge(str(def.get("element", "")), Affinity.tower_strike(def), foe)))
	return col


func _tower_row(tex: Texture2D, title: String, role: String, def: Dictionary, foe: Dictionary, edge: float) -> Control:
	var heals := edge < 0.0
	var mark := 0 if heals else grade(edge)
	var tone := Kit.GREEN if mark > 0 else Kit.RED if mark < 0 else Kit.FAINT
	var card := Kit.plate(Vector2(10, 4), tone, 0.13 if mark != 0 else 0.05)
	var line := Kit.row(10)
	card.add_child(line)
	line.add_child(Kit.picture(tex, 54, 58))
	var words := Kit.column(0, line)
	words.custom_minimum_size.x = 214 if wide else 190
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(Kit.line(title, 21))
	var small := Kit.line(role, 15, Kit.FAINT)
	small.clip_text = true
	words.add_child(small)
	ShopSkin.fit(small, 15, 10)
	line.add_child(_arrows(mark))
	var say := Kit.column(0, line)
	say.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	say.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var words_of := T.t("guidebook.match.heals") if heals else T.t("guidebook.match.grade_%d" % (mark + 2))
	var verdict := Kit.line(words_of, 20, tone if mark != 0 else Kit.INK)
	say.add_child(verdict)
	if not heals:
		var why := Kit.line(_why(def, foe, mark), 15, Kit.FAINT)
		why.clip_text = true
		say.add_child(why)
		ShopSkin.fit(why, 15, 10)
	if wide and not heals:
		line.add_child(ElementMedal.new(str(def.get("element", "")), 30))
	return card


## 까닭 한 줄: 속성과 때리는 방식 가운데 판정과 같은 쪽으로 가장 크게 기운 것 하나. 서로 지우면 비긴다고 말한다
static func _why(def: Dictionary, foe: Dictionary, mark: int) -> String:
	var why := { 1: "", -1: "" }
	var most := { 1: 0.0, -1: 0.0 }
	var weigh := func(edge: float, words: String) -> void:
		var side := 1 if edge > 1.0 else -1
		if absf(log(edge)) > float(most[side]) + 0.001:
			most[side] = absf(log(edge))
			why[side] = words
	var element := Affinity.element_edge(str(def.get("element", "")), str(foe.get("element", "")))
	if str(def.get("element", "")) == str(foe.get("element", "")):
		weigh.call(element, T.t("guidebook.match.element_same"))
	elif not is_equal_approx(element, 1.0):
		weigh.call(element, T.t("guidebook.match.element_%s" % ("good" if element > 1.0 else "bad"), [Affinity.name_of(str(def.element)), Affinity.name_of(str(foe.element))]))
	var strike := Affinity.tower_strike(def)
	var hit := Affinity.strike_edge(strike, str(foe.get("hide", "")))
	if strike != "" and not is_equal_approx(hit, 1.0):
		weigh.call(hit, T.t("guidebook.match.strike_%s" % ("good" if hit > 1.0 else "bad"), [T.t("strike.%s" % strike), T.t("hide.%s.name" % str(foe.hide))]))
	if mark != 0:
		return str(why[signi(mark)])
	if why[1] != "" and why[-1] != "":
		return T.t("guidebook.match.even")
	return str(why[1]) + str(why[-1]) if why[1] != "" or why[-1] != "" else T.t("guidebook.match.plain")


## 전투의 설치 칸에 뜨는 바로 그 화살표
static func _arrows(mark: int) -> Control:
	var box := Control.new()
	box.custom_minimum_size = Vector2(66, 44)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.draw.connect(func() -> void:
		if mark == 0:
			box.draw_line(Vector2(22, 22), Vector2(44, 22), Color(Kit.FAINT, 0.7), 5.0, true)
			return
		for i: int in absi(mark):
			Slot.draw_edge(box, Vector2(33.0 + (i - (absi(mark) - 1) * 0.5) * 30.0, 22.0), mark > 0, 1.45))
	return box


func _special(number: int, def: Dictionary, edge: float) -> Control:
	var mark := grade(edge)
	var card := Kit.plate(Vector2(10, 5), Kit.GREEN if mark > 0 else Kit.RED if mark < 0 else Kit.FAINT, 0.10)
	var line := Kit.row(8)
	card.add_child(line)
	line.add_child(ElementMedal.new(str(def.get("element", "")), 34))
	var name_of := Kit.line(T.t("tower.preset", [number]), 19)
	name_of.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_of.clip_text = true
	line.add_child(name_of)
	ShopSkin.fit(name_of, 19, 12)
	line.add_child(_arrows(mark))
	return card
