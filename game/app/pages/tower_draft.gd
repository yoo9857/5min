## 타워 책의 조립 도면 (가로 = 왼쪽 장, 세로 = 한 쪽의 위). 기초 위에 지금 탑이 서 있고, 부품을 고르면 이음새가 벌어지며 새 부품이 기중기에 잉크 그림으로 매달린다.
## 카드를 끌어다 도면에 놓거나 [조립]을 누르면 밧줄을 따라 내려와 맞물린다 (움직임 = game/ui/tower_hoist.gd). 오른쪽 이름표 넷 = 탑이 쌓인 순서의 부위.
extends Control

const Album := preload("res://game/app/pages/collection_album.gd")
const Forge := preload("res://game/app/pages/tower_skin.gd")
const Print := preload("res://game/app/pages/tower_print.gd")
const Hoist := preload("res://game/ui/tower_hoist.gd")
const Trial := preload("res://game/ui/tower_trial.gd")
const Bond := preload("res://game/app/pages/tower_bond.gd")
const Tally := preload("res://game/ui/tower_tally.gd")
const BookArt := preload("res://game/app/pages/book_art.gd")
const WHEEL := preload("res://art/collection/album/draft_wheel.png")
## 도면 그림에서 도르래의 가운데 · 그림 전체 폭에 견준 바퀴 지름 (0..1)
const PULLEY := Vector2(0.5008, 0.1292)
const WHEEL_WIDE := 0.0495
## 탑이 서는 돌판 (도면 폭에 견준 몫): 그림의 폭 · 그림 안의 가운데 · 가운데에서 아래 끝까지 · 내려다본 각도(타원의 세로 ÷ 가로, 탑 부품 그림과 같다)
const RING_WIDE := 0.46
const RING_AT := Vector2(0.499, 0.43)
const RING_LOW := 0.096
const RING_TILT := 0.36
## 돌판의 아래 끝이 놓이는 높이 (도면 그림의 세로에 견준 몫)
const RING_END := 0.968
## 돌판의 가운데에서 탑의 앞쪽 밑변까지 · 몬스터의 발까지 (도면 폭에 견준 몫)
const SEAT := 0.045
const MARCH := 0.060
## 도면 그림의 가로를 세로보다 이만큼까지 좁힌다 (기중기가 책 안쪽에 들어오게)
const NARROW := 0.74
## 도면 그림에서 기초 원의 오른쪽 끝까지 · 기둥이 끝나는 자리 (0..1). 특별 타워 탭을 이름 아래로 내리는 폭 (px)
const REACH := 0.70
const MAST := 0.165
## 기둥을 뺄 때: 들보만 남기는 높이 · 기중기가 끝나는 자리 · 그 아래 끝(연장 그림의 위) · 치수선이 끝나는 높이(돌판의 위)
const JIB := 0.24
const YARD := 0.283
const TOOLS := 0.9135
const PLAN_END := 0.835
const STACK_TABS := 500.0
const SQUARE := 21.0
## 위 = 이름과 특별 타워 탭, 아래 = 조합 · 특성 줄
const HEAD := 52.0
const FOOTER := 72.0
const STACK: Array[String] = ["weapon", "rune", "body", "base"]
## 시험 전투의 몬스터가 탑 앞에서 멈추는 자리를 재는 반지름 (도면 폭에 견준 몫)
const FOOT_WIDE := 0.17
const LINE := Color("4a2c17")
## 세로 화면: 이름표는 부위와 이름을 한 줄에 적는다 (부위가 쓰는 폭 · 줄의 높이). 그 아래 조합의 한 줄과 그 오른쪽 끝의 「첫 발견」
const CAPTION_WIDE := 66.0
const CALLOUT := 36.0
const BOND_LINE := 36.0
const FIRST_WIDE := 74.0
## 도면 아래에 비워 두는 높이 (FOOTER 의 몫): 세로는 특성이 많은 조립에서 이름표가 두 줄이 된다
const TAG_ROOM := Vector2(0.36, 0.54)
## 세로의 짧은 특성 줄: 공격 방식을 이미 말해 주는 특성 (범위 폭발 = 폭발 2.24칸). 있으면 방식의 이름표를 뺀다
const TOLD := { "splash": "splash", "slow": "slow_ratio", "beam": "ramp" }
## 싸우는 동안 물러난 잉크의 짙기: 기중기 · 이름표. 도면이 무대로 바뀌는 초
const DIM_PLAN := 0.24
const DIM_WORDS := 0.0
const STAGE_SEC := 0.45
const PLAN_INK := 0.86
## 속성 물감: 탑 뒤에 번지는 크기 (도면 폭에 견준 몫) · 짙기 · 번지는 초와 마르는 초
const WASH_WIDE := 0.86
## 조합의 그림을 두르는 원의 반지름 (도면 폭에 견준 몫)
const BOND_WIDE := 0.305
const WASH_POWER := 0.52
const WASH_RUN := 1.5
const WASH_DRY := 0.28

var page: TowerPage
var title := Print.ink("", 38)
var note := Print.ink("", 21, Print.UP)
var tabs: Array[Button] = []
var callouts := {}
var bond := Control.new()
var tags := HFlowContainer.new()
var trial := Trial.new()
## 탑이 서는 칸 (누르면 그 부위, 카드를 끌어다 놓는 자리)
var stage := Control.new()
## 조합의 그림이 찍히는 자리 (탑 뒤) 와 그 연출
var bonded := Bond.new()
## 방 둘러보기가 이름표를 가리키는 동안: 시험 전투를 쉬어 이름표가 물러나지 않게 한다
var quiet := false
var _again := Button.new()
var _tally := Tally.new()
var _first := false
var _wash := ColorRect.new()
var _wash_paint := ShaderMaterial.new()
var _wash_of := ""
var _wash_run := 0.0
var _wash_load := 0.0
## 이미 싸워 본 조립 (같은 탑을 다시 펴도 되풀이하지 않는다)
var _tried := {}
var _rope := Control.new()
var _links := Control.new()
var _lines := Control.new()
var _plan := Rect2()
var _axis := 0.0
## 돌판 가운데의 높이 · 탑의 그림자가 돌판에 앉은 정도 (받침이 매달려 있으면 0)
var _ring := 0.0
var _seated := 0.0
var _cut := 0.0
## 특성 줄의 자리: 가장 왼쪽 · 보통의 왼쪽 · 오른쪽 끝
var _tag_span := Vector3.ZERO
var _tag_base := 0.0
var _hoist: Hoist
## 이름표가 도면 밖 (세로 화면의 오른쪽 단) 에 있다: 싸우는 동안에도 물러날 까닭이 없다
var _aside := false
var _combo := {}
var _said: Tween
var _wheel := 0.0
var _hook_y := 0.0


func setup(owner_page: TowerPage) -> void:
	page = owner_page
	_hoist = Hoist.new()
	page._assembly = _hoist
	mouse_filter = Control.MOUSE_FILTER_PASS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_rope.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShopSkin.place(self, _rope, 0, 0, 0, 0)
	_rope.draw.connect(_draw_rope)
	add_child(stage)
	stage.gui_input.connect(page.tap_tower)
	ShopSkin.place(stage, _hoist, 0, 0, 0, 0)
	_links.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_links.draw.connect(func() -> void:
		for link: PackedVector2Array in _hoist.links():
			var from := stage.position + link[0]
			var to := stage.position + link[1]
			_cord(_links, PackedVector2Array([from, to]), 3.4)
			for knot: Vector2 in [from, to]:
				_links.draw_circle(knot, 4.4, LINE, true, -1.0, true)
				_links.draw_circle(knot, 2.4, Color("dcb984"), true, -1.0, true))
	bonded.setup(_hoist)
	bonded.dress()
	add_child(bonded)
	move_child(bonded, 0)
	add_child(_links)
	add_child(trial)
	trial.setup(_hoist)
	add_child(bonded.front)
	_hoist.built.connect(func() -> void:
		page.leaf.fitted()
		page.leaf.queue())
	trial.felled.connect(_tally.add)
	trial.finished.connect(_tally.close)
	_wash_paint.shader = Trial.BLOT
	_wash_paint.set_shader_parameter("fibre", Trial.FIBRE)
	_wash_paint.set_shader_parameter("wet", 1.0)
	_wash_paint.set_shader_parameter("seed", 5.3)
	_wash.material = _wash_paint
	_wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_wash)
	move_child(_wash, 0)
	_dress_again()
	add_child(title)
	add_child(note)
	note.hide()
	for i: int in GameDB.hero_towers.size():
		var tab := Print.tab(T.t("tower.preset", [i + 1]), 20, "paper_open")
		tab.pressed.connect(func() -> void:
			_hoist.afresh = true
			page.select_preset(i)
			_hoist.afresh = false)
		add_child(tab)
		tabs.append(tab)
	ShopSkin.place(self, _lines, 0, 0, 0, 0)
	_lines.draw.connect(_draw_lines)
	for slot: String in STACK:
		callouts[slot] = _callout(slot)
	bond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bond.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bond.draw.connect(_draw_bond)
	add_child(bond)
	tags.add_theme_constant_override("h_separation", 6)
	tags.add_theme_constant_override("v_separation", 3)
	add_child(tags)
	stage.set_drag_forwarding(Callable(), _can_drop_data, func(at: Vector2, data: Variant) -> void:
		_drop_data(at + stage.position, data))


## 들보 아래의 작은 글: 누르면 다시 싸운다
func _dress_again() -> void:
	_again.focus_mode = Control.FOCUS_NONE
	_again.set_meta(ClickFx.KEEP_SCALE, true)
	_again.accessibility_name = T.t("tower.trial")
	ClickFx.sounds(_again, "pen_tick")
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		_again.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_again.draw.connect(func() -> void:
		var h := 26.0
		var row := Rect2(0, _again.size.y - h, _again.size.x, h)
		var tint := Print.NAVY if _again.is_hovered() else Album.FAINT
		var px := 18
		var font := _again.get_theme_default_font()
		px = FitText.size(font, T.t("tower.trial"), px, 12, row.size.x - 24.0)
		var wide := font.get_string_size(T.t("tower.trial"), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var left := 4.0
		var tip := Vector2(left + 5.0, row.get_center().y)
		_again.draw_colored_polygon(PackedVector2Array([tip + Vector2(-5, -6), tip + Vector2(6, 0), tip + Vector2(-5, 6)]), tint)
		Print.say(_again, T.t("tower.trial"), Rect2(left + 17.0, row.position.y, wide + 2.0, h), px, tint, HORIZONTAL_ALIGNMENT_LEFT))
	_again.pressed.connect(fire)
	add_child(_again)
	add_child(_tally)


## 지금 끼운 조립으로 시험 전투를 한다
func fire() -> void:
	if not _hoist.settled() or not trial.ready_to_march():
		return
	var parts := Profile.hero_parts(page.hero_id)
	var body: Dictionary = GameDB.tower_parts[parts["body"]]
	_tried[str(parts)] = true
	trial.begin(str(parts["weapon"]), page.stats_with(parts)["traits"], str(body.get("element", "")), str(body.get("look", "fire")))
	_tally.start(trial.tone)


## 도면의 이름표: 부위 · 부품 이름, 그 아래 잉크 줄이 탑의 그 부위까지 이어진다
func _callout(slot: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.set_meta(ClickFx.KEEP_SCALE, true)
	ClickFx.sounds(b, "pen_tick")
	for state: String in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var caption := Print.ink(T.t(str(TowerPage.SLOT_KEYS[slot])), 18, Album.FAINT)
	var part := Print.ink("", 23)
	b.add_child(caption)
	b.add_child(part)
	ShopSkin.fit(caption, 18, 13)
	part.resized.connect(_name_part.bind(b))
	b.set_meta("caption", caption)
	b.set_meta("part", part)
	b.draw.connect(func() -> void:
		var on := page._slot == slot and not page._book.open
		if on or b.is_hovered():
			var high := CALLOUT if _aside else 58.0 + float(b.get_meta("rise", 0.0))
			b.draw_style_box(UiTheme.box(Color(Print.NAVY, 0.10 if on else 0.05), Color.TRANSPARENT, 0, 0, 7), Rect2(-4, b.size.y - high - 2.0, b.size.x + 8, high)))
	b.pressed.connect(page.select_slot.bind(slot))
	add_child(b)
	return b


## leaf = 이름과 도면이 쓰는 자리 (이 칸의 좌표). 폭이 모자란 화면(4:3)에서는 이름 아래로 탭을 내리고, 기중기의 기둥을 책 밖으로 보내 탑을 키운다.
## words = 이름표가 서는 단 (세로 화면). 없으면 도면의 오른쪽에 겹쳐 적는다 (가로 화면)
func fit(leaf: Rect2, words := Rect2()) -> void:
	_aside = words.has_area()
	var stacked := leaf.size.x < STACK_TABS
	var head := HEAD * (2.0 if stacked else 1.0)
	var under := FOOTER * (TAG_ROOM.y if _aside else TAG_ROOM.x)
	var most := (leaf.size.y - head * 0.86 - under) / 0.97
	var side := clampf(leaf.size.x * 0.27, 132.0, 178.0)
	var brim := words.position.x - 20.0 if _aside else leaf.end.x - side
	var room := brim - leaf.position.x - (0.0 if _aside else 8.0)
	_cut = 0.0
	var wide := minf(most, room / REACH)
	if wide < most * NARROW:
		_cut = MAST
		wide = minf(most, room / (REACH - MAST))
	var tall := minf(most, wide / NARROW)
	_axis = leaf.position.x + wide * (PULLEY.x - _cut)
	var top := leaf.end.y - under - tall * 0.99
	_plan = Rect2(leaf.position.x - wide * _cut, top, wide, tall)
	var pulley := top + tall * PULLEY.y
	_ring = top + tall * RING_END - wide * RING_LOW
	var ground := _ring + wide * SEAT
	var tab := (leaf.size.x - 12.0) / 3.0 if stacked else clampf(leaf.size.x * 0.155, 76.0, 104.0)
	var row := leaf.position.y + (HEAD if stacked else 6.0)
	ShopSkin.pin(title, leaf.position.x + 6, leaf.position.y, leaf.end.x - (0.0 if stacked else (tab + 6) * tabs.size() + 10), leaf.position.y + HEAD, Rect2())
	Print.write(title, title.text, 38, 20)
	for i: int in tabs.size():
		var left := leaf.end.x - (tab + 6) * (tabs.size() - i) + 6
		ShopSkin.pin(tabs[i], left, row, left + tab, row + 40, Rect2())
	var reach := minf(_axis - leaf.position.x, brim - _axis) + 40.0
	ShopSkin.pin(stage, _axis - reach, pulley + 10, _axis + reach, ground + TowerAssembly.BOTTOM_MARGIN, Rect2())
	ShopSkin.pin(_hoist, 0, 0, 0, 0)
	if _aside:
		_seat_callouts(words.position.x, words.end.x, words.position.y + 4.0, (words.size.y - BOND_LINE) / STACK.size())
		ShopSkin.pin(bond, words.position.x, words.end.y - BOND_LINE + 6.0, words.end.x, words.end.y, Rect2())
		ShopSkin.pin(note, words.position.x, words.end.y - BOND_LINE + 6.0, words.end.x, words.end.y, Rect2())
	else:
		_seat_callouts(brim, leaf.end.x, pulley - 16.0, (ground - 6.0 - pulley) / STACK.size())
		ShopSkin.pin(bond, _axis + 30, pulley - 24, leaf.end.x, pulley + 18, Rect2())
		ShopSkin.pin(note, _axis + 30, pulley - 20, leaf.end.x, pulley + 14, Rect2())
	var low := leaf.position.x + wide * maxf(0.0, 0.30 - _cut * 2.0)
	_tag_span = Vector3(leaf.position.x + 4.0, low + 6.0, brim if _aside else leaf.end.x)
	tags.position.x = low + 6
	_tag_base = leaf.end.y - (0.0 if _aside else 1.0)
	_seat_tags()
	var share := wide / 640.0
	ShopSkin.pin(trial, 0, 0, 0, 0)
	trial.lay(Vector2(leaf.position.x + 26.0 * share, brim if _aside else leaf.end.x - 24.0 * share), _axis, _ring + wide * MARCH, wide * FOOT_WIDE, trial.cell() * share)
	ShopSkin.pin(_again, leaf.position.x + (0.0 if _cut > 0.0 else wide * (MAST + 0.03)), pulley + 34, _axis - 24.0, pulley + 64, Rect2())
	ShopSkin.pin(_tally, _again.offset_left + 6.0, pulley + 72, _axis - wide * 0.09, pulley + 72 + Tally.HEAD + Tally.ROW * Tally.ROWS + 34.0, Rect2())
	_hoist.snug = 0.7 if _aside else 1.0
	_hoist.pulley = Vector2(_axis, pulley) - stage.position
	var span := wide * WASH_WIDE * 0.5
	var heart := Vector2(_axis, lerpf(pulley, ground, 0.62))
	ShopSkin.pin(_wash, heart.x - span, heart.y - span, heart.x + span, heart.y + span, Rect2())
	ShopSkin.pin(bonded, 0, 0, 0, 0)
	ShopSkin.pin(bonded.front, 0, 0, 0, 0)
	bonded.lay(Vector2(_axis, lerpf(pulley, ground, 0.60)), minf(wide * BOND_WIDE, (ground - pulley) * 0.44), ground, brim)
	queue_redraw()


func _seat_callouts(left: float, right: float, top: float, step: float) -> void:
	for i: int in STACK.size():
		var foot := top + step * (i + 1)
		var b: Button = callouts[STACK[i]]
		ShopSkin.pin(b, left, foot - (step - 2.0 if _aside else 78.0), right, foot, Rect2())
		if _aside:
			ShopSkin.pin(b.get_meta("caption"), 4, -CALLOUT, CAPTION_WIDE - 6.0, -3, Rect2(0, 1, 0, 0))
			ShopSkin.pin(b.get_meta("part"), CAPTION_WIDE, -CALLOUT, 0, -3, Rect2(0, 1, 1, 0))
		else:
			ShopSkin.pin(b.get_meta("caption"), 4, -57, 0, -32, Rect2(0, 1, 1, 0))
			ShopSkin.pin(b.get_meta("part"), 4, -34, 0, -4, Rect2(0, 1, 1, 0))
		(b.get_meta("part") as Label).vertical_alignment = VERTICAL_ALIGNMENT_CENTER if _aside else VERTICAL_ALIGNMENT_BOTTOM
		_name_part(b)


## 속성의 물감: 몸체가 끼워지면 그 색이 종이에 번진다. 다른 속성의 몸체로 바꾸면 먼저 것이 마르고 새것이 번진다
func _wash_over(delta: float) -> void:
	var element := str((GameDB.tower_parts.get(_hoist.part("body"), {}) as Dictionary).get("element", ""))
	var ready_now := not _hoist.hanging.has("body") and not _hoist.is_busy()
	if ready_now and element != _wash_of:
		_wash_load = maxf(0.0, _wash_load - delta / WASH_DRY)
		if _wash_load <= 0.0:
			_wash_of = element
			_wash_run = 0.0
			_wash_paint.set_shader_parameter("tone", Trial.element_tone(element))
	else:
		_wash_load = move_toward(_wash_load, 1.0 if ready_now else 0.35, delta * 2.4)
		_wash_run = minf(1.0, _wash_run + delta / WASH_RUN)
	_wash_paint.set_shader_parameter("grow", 0.30 + 0.70 * (1.0 - pow(1.0 - _wash_run, 3.0)))
	_wash_paint.set_shader_parameter("power", WASH_POWER * _wash_load * (0.55 if bonded.recipe != "" else 1.0))


## 모눈: 제도지처럼 아주 옅게, 가장자리로 갈수록 사라진다
func _draw_squares() -> void:
	var area := Rect2(_plan.position.x + _plan.size.x * 0.18, _plan.position.y + _plan.size.y * 0.17, _plan.size.x * 0.86, _plan.size.y * 0.72)
	var clear := Color(Print.NAVY, 0.0)
	var line := Color(Print.NAVY, 0.105)
	for i: int in range(1, int(area.size.x / SQUARE) + 1):
		var x := area.position.x + i * SQUARE
		var ink := Color(line, line.a * sin(PI * clampf(i * SQUARE / area.size.x, 0.0, 1.0)) * (1.6 if i % 4 == 0 else 1.0))
		draw_polyline_colors(PackedVector2Array([Vector2(x, area.position.y), Vector2(x, area.get_center().y), Vector2(x, area.end.y)]), PackedColorArray([clear, ink, clear]), 1.0, true)
	for i: int in range(1, int(area.size.y / SQUARE) + 1):
		var y := area.position.y + i * SQUARE
		var ink := Color(line, line.a * sin(PI * clampf(i * SQUARE / area.size.y, 0.0, 1.0)) * (1.6 if i % 4 == 0 else 1.0))
		draw_polyline_colors(PackedVector2Array([Vector2(area.position.x, y), Vector2(area.get_center().x, y), Vector2(area.end.x, y)]), PackedColorArray([clear, ink, clear]), 1.0, true)


func _draw() -> void:
	_draw_squares()
	var crane := lerpf(PLAN_INK, DIM_PLAN, trial.stage)
	_print(Rect2(_cut, 0, 1.0 - _cut, JIB), crane)
	if _cut == 0.0:
		_print(Rect2(0, JIB, YARD, TOOLS - JIB), crane)
	_print(Rect2(YARD, JIB, 1.0 - YARD, PLAN_END - JIB))
	var ring := BookArt.tex(BookArt.RING)
	var spread := Vector2(1.0, ring.get_size().y / ring.get_size().x) * _plan.size.x * RING_WIDE
	draw_texture_rect(ring, Rect2(Vector2(_axis, _ring) - spread * RING_AT, spread), false, Color(1, 1, 1, PLAN_INK))
	_draw_seat()


## 돌판에 앉은 탑의 그림자: 받침의 폭만큼, 빛의 반대쪽(오른쪽 아래)으로 조금 비켜서
func _draw_seat() -> void:
	if _seated <= 0.0:
		return
	var half := minf(_hoist.slot_bounds("base").size.x * 0.5, _plan.size.x * 0.17)
	draw_set_transform(Vector2(_axis + half * 0.10, _ring + half * 0.05), 0.0, Vector2(1.0, RING_TILT))
	for k: int in 9:
		draw_circle(Vector2.ZERO, half * (1.28 - k * 0.05), Color(LINE, 0.055 * _seated), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)


## 이름표의 부품 이름: 한 줄로 줄여 넣고, 그래도 길면(영어) 읽히는 크기의 두 줄로
func _name_part(b: Button) -> void:
	var part: Label = b.get_meta("part")
	if _aside:
		part.autowrap_mode = TextServer.AUTOWRAP_OFF
		ShopSkin.fit_now(part, 23, 14)
		b.queue_redraw()
		return
	var font := part.get_theme_font("font")
	var px := 23
	px = FitText.size(font, part.text, px, 17, b.size.x - 4.0)
	var folded := font.get_string_size(part.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > b.size.x - 4.0
	part.add_theme_font_size_override("font_size", px)
	part.add_theme_constant_override("line_spacing", -3)
	part.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if folded else TextServer.AUTOWRAP_OFF
	var rise := 18.0 if folded else 0.0
	part.offset_top = -34.0 - rise
	(b.get_meta("caption") as Label).offset_top = -57.0 - rise
	(b.get_meta("caption") as Label).offset_bottom = -32.0 - rise
	b.set_meta("rise", rise)
	b.queue_redraw()


## 도면 그림의 한 부분 (0..1)
func _print(part: Rect2, ink := PLAN_INK) -> void:
	var plan := BookArt.tex(BookArt.DRAFT)
	draw_texture_rect_region(plan, Rect2(_plan.position + _plan.size * part.position, _plan.size * part.size), Rect2(plan.get_size() * part.position, plan.get_size() * part.size), Color(1, 1, 1, ink))


## 지금 탑의 이름 · 부위 · 특성을 다시 적는다
func sync() -> void:
	Print.write(title, page.tower_name(), 38, 20)
	for i: int in tabs.size():
		Print.press(tabs[i], i == page.preset_index())
	var parts := Profile.hero_parts(page.hero_id)
	for slot: String in STACK:
		var b: Button = callouts[slot]
		var on := slot == page._slot and not page._book.open
		(b.get_meta("caption") as Label).add_theme_color_override("font_color", Print.NAVY if on else Album.FAINT)
		var hung := _hoist.hanging.has(slot)
		(b.get_meta("part") as Label).add_theme_color_override("font_color", Print.NAVY if hung else Color("9a2020") if on else Album.INK)
		(b.get_meta("part") as Label).text = TowerPage.part_name(_hoist.part(slot) if hung else str(parts[slot]))
		_name_part(b)
		b.accessibility_name = T.t("tower.book_edit", [T.t(str(TowerPage.SLOT_KEYS[slot]))]) + " " + TowerPage.part_name(str(parts[slot]))
		b.queue_redraw()
	_follow_bond()
	_lines.queue_redraw()


## 조합을 이루었다. first = 처음 찾아낸 조합
func celebrate(recipe: String, first: bool) -> void:
	_first = first
	bonded.cue(recipe)


## 도면에 보이는 두 부품이 이루는 조합. 아직 못 찾은 조합은 매달려 있는 동안 알려 주지 않는다
func _follow_bond() -> void:
	var parts := _hoist.shown()
	if parts.is_empty():
		return
	var hung := _hoist.hanging.has("body") or _hoist.hanging.has("weapon")
	var id := ""
	for entry: Dictionary in GameDB.part_sets:
		if entry["body"] == parts["body"] and entry["weapon"] == parts["weapon"] and Profile.recipe_known(str(entry["id"])):
			id = str(entry["id"])
	bonded.follow(id, hung)


## 아래 줄: 조합의 문장과 이름 (state = tower_recipes.bond), 이 조립의 특성
func describe(state: Dictionary, def: Dictionary, stats: Dictionary) -> void:
	_combo = state
	bond.queue_redraw()
	Forge.wipe(tags)
	var way := str(def.get("attack", ""))
	if not _aside or float(stats.traits.get(TOLD.get(way, ""), 0.0)) <= 0.0:
		tags.add_child(Forge.tag(T.t(str(TowerPage.ATTACK_KEYS.get(way, TowerPage.ATTACK_KEYS["single"]))), TowerPage.TAG_PLAIN))
	var element := str(def.get("element", ""))
	if element != "":
		tags.add_child(Forge.element_tag(element, page.elements_requested.emit.bind(element)))
	Forge.traits(tags, stats.traits, {}, true)
	Print.reprint(tags)
	_seat_tags()


## 특성 줄: 연장 그림 옆에서 시작하고, 길면 왼쪽으로 물러난다. 세로에서 그래도 길면 두 줄로 (아래로 맞춘다)
func _seat_tags() -> void:
	var need := Print.natural(tags)
	tags.position.x = maxf(_tag_span.x, minf(_tag_span.y, _tag_span.z - need))
	Print.squeeze(tags, _tag_span.z - tags.position.x, _aside)
	tags.position.y = _tag_base - tags.size.y * (1.0 + tags.scale.y) * 0.5


func _draw_bond() -> void:
	if str(_combo.get("text", "")) == "":
		return
	var h := bond.size.y
	var tone := Print.DOWN if _combo.losing else LINE
	var pen := bonded.written()
	if pen <= 0.0:
		return
	var grown := 1.0 + 0.55 * pow(1.0 - pen, 3.0)
	var line := bonded.underline()
	if line.x > 0.0 and line.y > 0.0:
		bond.draw_texture_rect(Trial.STROKE, Rect2(h + 8, h - 9, (bond.size.x - h - 20) * line.x, 9), false, Color(bonded.accent, 0.85 * line.y))
	bond.draw_set_transform(Vector2(0, h * 0.5 * (1.0 - grown)), 0.0, Vector2.ONE * grown)
	Forge.medallion(bond, _combo.recipe, Vector2(h * 0.5 + 2.0, h * 0.5), h * 0.74)
	var first := _first and line.y > 0.0
	Print.say(bond, _combo.text, Rect2(h + 12, 0, bond.size.x - h - 12 - (FIRST_WIDE if first and _aside else 0.0), h), 22, Color(tone, minf(1.0, pen * 2.0)), HORIZONTAL_ALIGNMENT_LEFT, 13)
	bond.draw_set_transform(Vector2.ZERO)
	if first:
		var seat := Rect2(bond.size.x - FIRST_WIDE + 6.0, 0, FIRST_WIDE - 6.0, h) if _aside else Rect2(h + 12, -17, bond.size.x - h - 12, 20)
		Print.say(bond, T.t("tower.book_first"), seat, 17, Color("9a2020", pen * line.y), HORIZONTAL_ALIGNMENT_RIGHT if _aside else HORIZONTAL_ALIGNMENT_LEFT, 12)


## 추천 장착의 결과 같은 짧은 말: 이름 자리에서 잠깐
func tell(words: String) -> void:
	Print.write(note, words, 21)
	note.show()
	note.modulate.a = 1.0
	bond.hide()
	if _said != null:
		_said.kill()
	_said = create_tween()
	_said.tween_interval(2.2)
	_said.tween_property(note, "modulate:a", 0.0, 0.3)
	_said.tween_callback(func() -> void:
		note.hide()
		bond.show())


func _process(delta: float) -> void:
	if _hoist == null or not is_visible_in_tree():
		return
	var y := _hoist.hook().y
	_wheel += (y - _hook_y) * 0.07
	_hook_y = y
	_rope.queue_redraw()
	_links.queue_redraw()
	_wash_over(delta)
	if bonded.playing():
		bond.queue_redraw()
		_lines.queue_redraw()
	var flows: Array[PackedVector2Array] = []
	if bonded.playing():
		flows = [_leader("weapon"), _leader("body")]
	bonded.advance(delta, flows)
	_watch_trial(delta)
	_light_stage(delta)
	var seated := move_toward(_seated, 0.0 if _hoist.hanging.has("base") else 1.0, delta * 5.0)
	if seated != _seated:
		_seated = seated
		queue_redraw()
	if _hoist.stirring() or delta <= 0.0:
		_lines.queue_redraw()


## 싸우는 동안 기중기와 이름표의 잉크가 물러나 탑과 몬스터만 남는다. 이름표를 짚으면 바로 돌아온다
func _light_stage(delta: float) -> void:
	_tally.advance(delta, trial.time_left())
	var asked := callouts.values().any(func(b: Button) -> bool: return b.is_hovered())
	var shade := move_toward(trial.stage, 1.0 if trial.running() and not asked else 0.0, delta / STAGE_SEC)
	if shade == trial.stage:
		return
	trial.stage = shade
	var words := lerpf(1.0, DIM_WORDS, smoothstep(0.0, 1.0, shade))
	for slot: String in STACK:
		(callouts[slot] as Button).modulate.a = 1.0 if _aside else words
	_lines.modulate.a = words
	_rope.modulate.a = lerpf(1.0, 0.35, shade)
	queue_redraw()


## 새 조립이 끝나면 한 번 싸워 보인다. 부품을 매달면 멈춘다
func _watch_trial(delta: float) -> void:
	var whole := _hoist.hanging.is_empty() and not _hoist.is_busy() and not quiet
	_again.modulate.a = move_toward(_again.modulate.a, 1.0 if whole else 0.35, delta * 4.0)
	_again.disabled = not whole
	if not whole:
		if trial.running():
			trial.halt()
		_tally.wipe()
		return
	if trial.running() or bonded.playing() or not _hoist.settled():
		return
	if not _tried.has(str(Profile.hero_parts(page.hero_id))):
		fire()


## 도르래 바퀴 · 밧줄 · 갈고리 · 부품을 잡은 두 갈래. 탑의 뒤에 그린다
func _draw_rope() -> void:
	if _hoist == null:
		return
	var origin := stage.position
	var pulley := _plan.position + _plan.size * PULLEY
	var hook := origin + _hoist.hook()
	var half := _plan.size.x * WHEEL_WIDE * 0.5
	_cord(_rope, PackedVector2Array([pulley, hook]), 4.4)
	_rope.draw_set_transform(pulley, _wheel, Vector2.ONE)
	_rope.draw_texture_rect(WHEEL, Rect2(-Vector2.ONE * half * 1.12, Vector2.ONE * half * 2.24), false)
	_rope.draw_set_transform(Vector2.ZERO)
	for sling: PackedVector2Array in _hoist.slings():
		_cord(_rope, PackedVector2Array([origin + sling[0], origin + sling[1]]), 3.0)
	_rope.draw_circle(hook, 5.2, LINE, true, -1.0, true)
	_rope.draw_circle(hook, 2.6, Album.CREAM, true, -1.0, true)
	_rope.draw_arc(hook + Vector2(0, 11), 6.4, -PI * 0.5, PI * 0.86, 16, LINE, 3.4, true)


## 꼰 밧줄: 잉크 두 줄 사이에 빗금
func _cord(on: Control, points: PackedVector2Array, wide: float) -> void:
	on.draw_polyline(points, LINE, wide, true)
	on.draw_polyline(points, Color("dcb984"), wide - 1.9, true)
	for i: int in points.size() - 1:
		var from := points[i]
		var way := points[i + 1] - from
		var long := way.length()
		if long < 8.0:
			continue
		way /= long
		var tilt := (way + way.orthogonal() * 0.8).normalized() * wide * 0.5
		for step: int in int(long / 7.0):
			var at := from + way * (4.0 + step * 7.0)
			on.draw_line(at - tilt, at + tilt, Color(LINE, 0.65), 1.0, true)


## 이름표의 오른쪽 끝 → 밑줄 → 탑의 그 부위
func _leader(slot: String) -> PackedVector2Array:
	var b: Button = callouts[slot]
	var shelf := b.position + Vector2(0, b.size.y)
	return PackedVector2Array([shelf + Vector2(b.size.x, 0), shelf + Vector2(-20.0, 0), stage.position + _hoist.mark(slot)])


## 이름표에서 탑까지의 지시선 · 벌어진 이음새의 점선
func _draw_lines() -> void:
	if _hoist == null or _hoist._home.is_empty():
		return
	var origin := stage.position
	for joint: PackedVector2Array in _hoist.joints():
		_lines.draw_dashed_line(origin + joint[0], origin + joint[1], Color(Print.NAVY, 0.8), 1.8, 6.0, true, true)
	for slot: String in STACK:
		var on := slot == page._slot and not page._book.open
		var tone := Print.NAVY if on else Color(Album.FAINT, 0.75)
		var path := _leader(slot)
		path.reverse()
		var to := path[0]
		_lines.draw_polyline(path, tone, 2.2 if on else 1.3, true)
		_lines.draw_circle(to, 4.6, Album.CREAM, true, -1.0, true)
		_lines.draw_arc(to, 4.6, 0.0, TAU, 20, tone, 2.0 if on else 1.4, true)
		if on:
			_lines.draw_circle(to, 2.4, tone, true, -1.0, true)


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and (data as Dictionary).has("tower_part") and Profile.has("part", str(data["tower_part"]))


func _drop_data(at: Vector2, data: Variant) -> void:
	page.leaf.assemble(str((data as Dictionary)["tower_part"]), at - stage.position)
