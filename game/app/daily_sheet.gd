## 일일 미션. 달성한 미션을 수령해야 점수가 올라가며 점수 상자가 열린다.
## 미션 완료 · 진행 · 수령 순으로 정렬하고, 날짜나 서버 상태가 바뀌면 달라진 줄만 교체한다.
class_name DailySheet
extends ColorRect

signal notice_requested(text: String)
signal claimed
signal go_requested(event: String)

const Opt := preload("res://game/ui/option_skin.gd")
const SideSkin := preload("res://game/ui/side_skin.gd")
const Halves := preload("res://game/ui/window_halves.gd")
const HONEY := Color("ffdf83")
const MINT := Color("8cf3c9")
const PENDING := Color("8adbff")
const FOOT_INDENT := 16.0

var buttons: Dictionary = {}
var chest_buttons: Array[Button] = []
var claim_all_button: Button
var _list: VBoxContainer
var _points: Label
var _pending: Label
var _track: ScoreTrack
var _reset: Label
var _completed: Label
var _next_chest: Label
var _day := ""
var _clock_t := 0.0
var _rows: Dictionary = {}
var _waiting := false
var _all_claimed := false
var _targets: Array = []
var _request_day := ""
var _collected := 0
var _receipt: Dictionary = {}
var _origin: Control
var _opened := false
var _halves: Halves
## 가로 두 칸에서 방향이 바뀌는 칸들: 점수 머리 · 막대와 상자 · 상자 셋 · 맨 아래
var _head := BoxContainer.new()
var _ladder := BoxContainer.new()
var _chest_row := BoxContainer.new()
var _foot := BoxContainer.new()
var _score_px := 24


func _ready() -> void:
	var box := Opt.mount(self, "daily", T.t("daily.title"))
	var points := _build_points()
	box.add_child(points)
	_list = Opt.scroll(box, 860)
	_list.add_theme_constant_override("separation", 2)
	box.add_child(_build_footer())
	_halves = Halves.new(self, box, _list.get_meta("scroll"), [points, _foot] as Array[Control])
	_halves.turned.connect(_arrange.bind(points))
	_halves.follow()
	resized.connect(_resize_rows)
	visibility_changed.connect(func() -> void: set_process(is_visible_in_tree()))
	set_process(is_visible_in_tree())
	if visible:
		refresh()


## 가로 두 칸: 왼쪽에 점수와 위에서 아래로 쌓은 보물 상자 셋, 그 아래 [보상 모두 받기]. 오른쪽에 미션 전부
func _arrange(on: bool, card: Control) -> void:
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL if on else Control.SIZE_FILL
	_head.vertical = on
	_head.add_theme_constant_override("separation", 2 if on else 12)
	for line: Label in [_pending, _reset]:
		line.add_theme_font_size_override("font_size", 21 if on else 18)
	_score_px = 32 if on else 24
	_points.custom_minimum_size.y = 44 if on else 34
	_points.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if on else HORIZONTAL_ALIGNMENT_LEFT
	_reset.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if on else HORIZONTAL_ALIGNMENT_RIGHT
	_ladder.vertical = not on
	_ladder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_track.upright = on
	_track.custom_minimum_size = Vector2(26, 0) if on else Vector2(0, 22)
	_chest_row.vertical = on
	for chest: Button in chest_buttons:
		(chest as ChestSlot).widen(on)
	_foot.vertical = on
	_indent(0.0 if on else FOOT_INDENT)
	for line: Label in [_completed, _next_chest]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if on else HORIZONTAL_ALIGNMENT_LEFT
	_fit_points()


## 세로 화면에서는 맨 아래 글이 왼쪽 모서리 장식 옆에 선다
func _indent(room: float) -> void:
	var pad := StyleBoxEmpty.new()
	pad.content_margin_left = room
	for line: Label in [_completed, _next_chest]:
		line.add_theme_stylebox_override("normal", pad)


func open() -> void:
	refresh()
	visible = true


static func mission_state(mission_id: String) -> String:
	if Profile.daily_claimed(mission_id):
		return "claimed"
	return "ready" if Profile.daily_done(mission_id) else "doing"


static func ordered() -> Array[String]:
	var ready_ids: Array[String] = []
	var active: Array[String] = []
	var taken: Array[String] = []
	for id: String in GameDB.mission_ids():
		match mission_state(id):
			"ready": ready_ids.append(id)
			"doing": active.append(id)
			"claimed": taken.append(id)
	ready_ids.append_array(active)
	ready_ids.append_array(taken)
	return ready_ids


static func max_points() -> int:
	var total := 0
	for id: String in GameDB.mission_ids():
		total += int((GameDB.missions[id] as Dictionary).get("points", 0))
	return total


func refresh() -> void:
	var points := Profile.daily_points()
	var total := max_points()
	var ids := ordered()
	var done := 0
	var pending := 0
	for i: int in ids.size():
		var id := ids[i]
		var state := mission_state(id)
		if state != "doing":
			done += 1
		if state == "ready":
			pending += int(GameDB.missions[id].get("points", 0))
		_update_row(i, id, state)
	_resize_rows()
	_completed.text = T.t("daily.completed", [done, ids.size()])
	_all_claimed = done == ids.size() and not Profile.daily_claimable()
	_points.text = T.t("daily.points", [points, total])
	_pending.visible = pending > 0
	_pending.text = T.t("daily.pending_points", [pending])
	_fit_points()
	_track.update_score(points, pending, total, is_visible_in_tree() and _day == Gacha.today())
	_day = Gacha.today()
	_tick_clock()
	var chests: Array = GameDB.bal("missions.chests", [])
	var available := 0
	var projected := 0
	var next := 0
	for i: int in chest_buttons.size():
		var reward: Dictionary = chests[i]
		var state := "closed"
		if Profile.daily_chest_claimed(i):
			state = "open"
		elif Profile.daily_chest_ready(i):
			state = "ready"
			available += 1
		elif points + pending >= int(reward["points"]):
			state = "preview"
			projected += 1
		else:
			var missing := int(reward["points"]) - points
			next = missing if next == 0 else mini(missing, next)
		_style_chest(chest_buttons[i], reward, state)
	if projected > 0:
		_next_chest.text = T.t("daily.chests_included", [available + projected])
	elif available > 0:
		_next_chest.text = T.t("daily.chests_ready", [available])
	elif next > 0:
		_next_chest.text = T.t("daily.next_chest", [next])
	else:
		_next_chest.text = T.t("daily.chests_done")
	_next_chest.visible = not chests.is_empty()
	_update_buttons()


## 한 번 받기와 모두 받기는 같은 서버 요청을 쓴다. 상자 자격은 미션 지급을 확인한 뒤에 판단한다.
func collecting() -> bool:
	return _waiting


func claim_all() -> void:
	if _waiting or not Profile.daily_claimable():
		return
	var targets: Array = []
	for id: String in GameDB.mission_ids():
		if mission_state(id) == "ready":
			targets.append(id)
	for index: int in chest_buttons.size():
		targets.append(index)
	_start(targets, claim_all_button)


func claim(mission_id: String) -> void:
	if not _waiting and mission_state(mission_id) == "ready":
		_start([mission_id], buttons.get(mission_id))


func claim_chest(index: int) -> void:
	if not _waiting and Profile.daily_chest_ready(index):
		_start([index], chest_buttons[index])


func _start(targets: Array, origin: Control) -> void:
	_origin = origin
	_opened = false
	_targets = targets
	_request_day = Gacha.today()
	_waiting = true
	_collected = 0
	_receipt = { "coins": 0, "gems": 0, "tickets": {} }
	_update_buttons()
	_continue()


func _continue(last_key: String = "") -> void:
	if _request_day != Gacha.today():
		_finish(T.t("daily.new_day"), false)
		return
	while not _targets.is_empty():
		var target: Variant = _targets.pop_front()
		if target is String:
			if mission_state(str(target)) == "ready":
				Backend.claim_daily(str(target), _received.bind("daily.got"))
				return
		elif Profile.daily_chest_ready(int(target)):
			_opened = true
			_origin = chest_buttons[int(target)]
			Backend.claim_daily_chest(int(target), _received.bind("daily.chest_got"))
			return
	var loot := RewardUi.text(_receipt)
	_finish(T.t(last_key, [loot]) if _collected == 1 else T.t("daily.collected", [_collected]) + "\n" + loot)


func _received(result: Dictionary, key: String) -> void:
	if not bool(result["ok"]):
		if _request_day != Gacha.today():
			_finish(T.t("daily.new_day"), false)
			return
		Sfx.play("deny")
		var error := str(result.get("error", ""))
		var known := { Backend.ERR_NOT_DONE: "daily.not_done", Backend.ERR_LOCKED: "daily.chest_locked", Backend.ERR_ALREADY: "daily.already" }
		var reason := T.t(known[error]) if known.has(error) else NetText.error(error)
		_finish(T.t("daily.partial", [_collected]) + "\n" + reason if _collected > 0 else reason, false)
		return
	_collected += 1
	for currency: String in ["coins", "gems"]:
		_receipt[currency] += int(result.get(currency, 0))
	var tickets: Dictionary = _receipt["tickets"]
	for pool: Variant in result.get("tickets", {}):
		tickets[pool] = int(tickets.get(pool, 0)) + int(result["tickets"][pool])
	_continue(key)


func _finish(message: String, success: bool = true) -> void:
	_waiting = false
	_targets.clear()
	if success and _collected > 0:
		SideSkin.celebrate(self, _origin if is_instance_valid(_origin) else claim_all_button, _receipt, _opened)
	_origin = null
	refresh()
	notice_requested.emit(message)
	if _collected > 0:
		if success:
			Sfx.play("supply")
		claimed.emit()


func _update_buttons() -> void:
	for id: String in buttons:
		(buttons[id] as Button).disabled = _waiting or Profile.daily_claimed(id)
	for i: int in chest_buttons.size():
		chest_buttons[i].disabled = _waiting or not Profile.daily_chest_ready(i)
	claim_all_button.disabled = _waiting or not Profile.daily_claimable()
	claim_all_button.text = T.t("daily.collecting") if _waiting else T.t("daily.claimed_all") if _all_claimed else T.t("daily.claim_all")


func _build_points() -> Control:
	var card := SideSkin.card("royal", 15)
	card.ornament = _stars.bind(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(col)
	_head.add_theme_constant_override("separation", 12)
	col.add_child(_head)
	_points = UiTheme.label("", 24, HONEY)
	_points.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_points.add_theme_constant_override("outline_size", 4)
	_points.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_points.size_flags_stretch_ratio = 1.25
	_points.custom_minimum_size.y = 34
	_points.clip_text = true
	_points.resized.connect(_fit_points)
	_head.add_child(_points)
	_pending = UiTheme.label("", 18, PENDING)
	_pending.add_theme_constant_override("outline_size", 3)
	_head.add_child(_pending)
	_reset = UiTheme.label("", 18, Color("ccd9ff"))
	_reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reset.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_reset.add_theme_constant_override("outline_size", 3)
	_head.add_child(_reset)
	_ladder.vertical = true
	_ladder.add_theme_constant_override("separation", 8)
	col.add_child(_ladder)
	_track = ScoreTrack.new()
	_track.custom_minimum_size.y = 22
	_ladder.add_child(_track)
	_chest_row.add_theme_constant_override("separation", 10)
	_chest_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ladder.add_child(_chest_row)
	var chests: Array = GameDB.bal("missions.chests", [])
	for i: int in chests.size():
		var reward: Dictionary = chests[i]
		_track.marks.append(int(reward["points"]))
		var b := _build_chest(reward)
		b.pressed.connect(claim_chest.bind(i))
		_chest_row.add_child(b)
		chest_buttons.append(b)
	_chest_row.visible = not chest_buttons.is_empty()
	return card


static func _stars(card: Control) -> void:
	var span := card.size - Vector2(45, 55)
	if span.x < 0 or span.y < 0:
		return
	for i: int in 26:
		var pos := Vector2(21, 42) + Vector2(fposmod(i * 0.618, 1.0), fposmod(i * 0.753, 1.0)) * span
		if i % 6 == 2:
			card.draw_texture_rect(SideSkin.Trim.STAR, Rect2(pos - Vector2.ONE * 9, Vector2.ONE * 18), false, Color("ffebac9a"))
		else:
			card.draw_circle(pos, 1.3, Color("c1d5ff7a"), true, -1, true)


func _fit_points() -> void:
	if _points.size.x <= 0:
		return
	var font := _points.get_theme_font("font")
	var px := _score_px
	while px > 16 and font.get_string_size(_points.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > _points.size.x:
		px -= 1
	if px != _points.get_theme_font_size("font_size"):
		_points.add_theme_font_size_override("font_size", px)


class ChestSlot extends Button:
	const LIGHT := preload("res://art/gacha/spark_dot.png")
	const STAR := preload("res://art/gacha/spark_star.png")
	const ICON := 65.0
	const ICON_WIDE := 88.0
	var frame: StyleBox
	var shine: Color
	## [그림 · 점수] 와 보상: 세로 화면은 위아래, 가로 두 칸은 한 줄
	var inner := BoxContainer.new()

	func _init() -> void:
		var bare := StyleBoxEmpty.new()
		for key: String in ["normal", "disabled", "hover", "pressed", "hover_pressed", "focus"]:
			add_theme_stylebox_override(key, bare)

	func widen(on: bool) -> void:
		inner.vertical = not on
		inner.add_theme_constant_override("separation", 8 if on else 4)
		size_flags_vertical = Control.SIZE_EXPAND_FILL if on else Control.SIZE_FILL
		inner.alignment = BoxContainer.ALIGNMENT_BEGIN if on else BoxContainer.ALIGNMENT_CENTER
		inner.offset_left = 18 if on else 0
		inner.offset_right = -22 if on else 0
		var loot: HBoxContainer = get_meta("loot")
		loot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		loot.alignment = BoxContainer.ALIGNMENT_END if on else BoxContainer.ALIGNMENT_CENTER
		(get_meta("icon_art") as Control).custom_minimum_size = Vector2.ONE * (ICON_WIDE if on else ICON)

	func show_state(state: String) -> void:
		match state:
			"ready":
				frame = UiTheme.skin("tab_cell_active")
				shine = Color("ffef9985")
			"open":
				frame = UiTheme.box(Color("103841c2"), Color("55bea363"), 1, 0, 12)
				shine = Color("1ae8b54a")
			"preview":
				frame = UiTheme.box(Color("0d365dc7"), Color("64cfffbb"), 2, 0, 12)
				shine = Color("47c2ff78")
			_:
				frame = UiTheme.box(Color("0c163573"), Color("879bc333"), 1, 0, 12)
				shine = Color("5c7acd50")
		queue_redraw()

	func _draw() -> void:
		if frame == null or size.x < 48:
			return
		var active: bool = get_meta("state", "") == "ready"
		var factor := 0.65 if active else 1.0
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * factor)
		draw_style_box(frame, Rect2(Vector2.ZERO, size / factor))
		draw_set_transform(Vector2.ZERO)
		var interior := Rect2(6, 6, size.x - 12, size.y - 12)
		draw_texture_rect(LIGHT, interior, false, shine)
		if active:
			draw_texture_rect(STAR, Rect2(size.x - 42, -6, 42, 42), false)
			if get_draw_mode() == BaseButton.DRAW_PRESSED:
				draw_texture_rect(LIGHT, interior, false, Color("9e4103b0"))
			elif get_draw_mode() == BaseButton.DRAW_HOVER:
				draw_texture_rect(LIGHT, interior, false)
		elif get_meta("state", "") == "preview":
			draw_texture_rect(LIGHT, Rect2(18, 2, size.x - 36, 11), false, Color("85e1ff"))


func _build_chest(reward: Dictionary) -> Button:
	var b := ChestSlot.new()
	b.custom_minimum_size = Vector2(0, 112)
	b.focus_mode = Control.FOCUS_NONE
	b.set_meta(ClickFx.KEEP_SCALE, true)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var inner := b.inner
	inner.vertical = true
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.add_theme_constant_override("separation", 4)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(inner)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 10)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(top)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2.ONE * ChestSlot.ICON
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(icon)
	b.set_meta("icon_art", icon)
	var labels := VBoxContainer.new()
	labels.alignment = BoxContainer.ALIGNMENT_CENTER
	labels.add_theme_constant_override("separation", 0)
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(labels)
	var tag := UiTheme.label(T.t("daily.chest", [int(reward["points"])]), 23, HONEY)
	tag.add_theme_constant_override("outline_size", 3)
	labels.add_child(tag)
	b.set_meta("tag", tag)
	var status := UiTheme.label("", 18)
	status.add_theme_constant_override("outline_size", 2)
	labels.add_child(status)
	b.set_meta("status", status)
	var loot := RewardUi.reward_line(reward, 0, true)
	inner.add_child(loot)
	b.set_meta("loot", loot)
	return b


func _style_chest(b: Button, reward: Dictionary, state: String) -> void:
	if str(b.get_meta("state", "")) == state:
		return
	var opened := state == "open"
	var can_open := state == "ready"
	var projected := state == "preview"
	var animate := b.has_meta("state") and is_visible_in_tree() and _day == _request_day
	b.set_meta("state", state)
	(b as ChestSlot).show_state(state)
	var tag: Label = b.get_meta("tag")
	tag.add_theme_color_override("font_color", MINT if opened else Color("512007") if can_open else PENDING if projected else Color("e7eeff"))
	tag.add_theme_color_override("font_outline_color", Color("fff5bd") if can_open else Color("11132b"))
	var loot: HBoxContainer = b.get_meta("loot")
	for part: Control in loot.get_children():
		if part is Label:
			part.add_theme_color_override("font_color", Color("542507") if can_open else Color.WHITE)
			part.add_theme_color_override("font_outline_color", Color("fff5bd") if can_open else Color("11132b"))
	var status: Label = b.get_meta("status")
	status.visible = opened or can_open
	status.text = T.t("daily.done") if opened else T.t("daily.claim") if can_open else ""
	status.add_theme_color_override("font_color", MINT if opened else Color("fff7d4"))
	status.add_theme_stylebox_override("normal", UiTheme.box(Color("0d403b") if opened else Color("ac2912"), Color.TRANSPARENT, 0, 1, 11))
	b.accessibility_name = " · ".join([tag.text, RewardUi.text(reward), status.text if status.visible else T.t("daily.chest_locked")])
	b.tooltip_text = b.accessibility_name
	var icon: TextureRect = b.get_meta("icon_art")
	var art_key: String = StarTrack.CHEST_ART["closed" if projected else state]
	icon.texture = StoryArt.tex(art_key)
	if not opened and not can_open and icon.texture != null and icon.texture.get_size() == Vector2(256, 256):
		var chest := AtlasTexture.new()
		chest.atlas = icon.texture
		chest.region = Rect2(0, 0, 244, 256)
		icon.texture = chest
	if animate and (can_open or opened):
		icon.pivot_offset = icon.size * 0.5
		icon.scale = Vector2.ONE * 0.78
		icon.create_tween().tween_property(icon, "scale", Vector2.ONE, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _build_footer() -> Control:
	_foot.add_theme_constant_override("separation", 12)
	var summary := VBoxContainer.new()
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary.alignment = BoxContainer.ALIGNMENT_CENTER
	summary.add_theme_constant_override("separation", 2)
	_foot.add_child(summary)
	_completed = Opt.ink("", 25)
	_completed.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	summary.add_child(_completed)
	_next_chest = Opt.ink("", 20, true)
	_next_chest.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	summary.add_child(_next_chest)
	_indent(FOOT_INDENT)
	claim_all_button = Opt.command(T.t("daily.claim_all"), 76, true)
	claim_all_button.custom_minimum_size.x = 308
	claim_all_button.pressed.connect(claim_all)
	_foot.add_child(claim_all_button)
	return _foot


func _update_row(at: int, id: String, state: String) -> void:
	var mission: Dictionary = GameDB.missions[id]
	var action := str(mission["event"])
	var goal := int(mission["goal"])
	var amount := mini(Profile.daily_progress(action), goal)
	var row: Control = _rows.get(id)
	if row != null and (row.get_meta("state") != state or row.get_meta("amount") != amount):
		_list.remove_child(row)
		row.queue_free()
		row = null
	if row == null:
		row = RewardUi.mission_row(RewardUi.mission_title(id, goal), action, amount, goal, mission,
				int(mission.get("points", 0)), state, claim.bind(id), _go.bind(action))
		row.set_meta("state", state)
		row.set_meta("amount", amount)
		_rows[id] = row
		buttons[id] = row.get_meta("button")
		_list.add_child(row)
	if row.get_index() != at:
		_list.move_child(row, at)


func _go(action: String) -> void:
	if not _waiting:
		visible = false
		go_requested.emit(action)


func _resize_rows() -> void:
	var height := 105.0 + clampf(floorf((size.y - 1280) / 14.0), 0.0, 14.0)
	for row: Control in _rows.values():
		row.custom_minimum_size.y = height


func _process(delta: float) -> void:
	_clock_t -= delta
	if _clock_t <= 0.0:
		_clock_t = 1.0
		if _day != Gacha.today():
			refresh()
		else:
			_tick_clock()


func _tick_clock() -> void:
	_reset.text = T.t("daily.reset", [GachaHome.clock_text(Gacha.seconds_to_next_day())])


## 받을 점수는 파란색으로 미리 보여 준다. 금색 채움과 상자 개방은 지급 확인 뒤에만 바뀐다.
class ScoreTrack extends Control:
	var marks: Array[int] = []
	## 위에서 아래로 (가로 두 칸: 상자가 세로로 쌓인다)
	var upright := false:
		set(value):
			upright = value
			queue_redraw()
	var _total := 1
	var _score := -1
	var _projected := 0
	var _shown := 0.0
	var _motion: Tween

	func update_score(value: int, pending: int, total: int, animate: bool) -> void:
		var projected := clampi(value + pending, 0, total)
		if projected != _projected:
			_projected = projected
			queue_redraw()
		if value == _score and total == _total:
			return
		_total = maxi(total, 1)
		_score = clampi(value, 0, _total)
		if _motion != null:
			_motion.kill()
		if animate and _score > _shown:
			_motion = create_tween()
			_motion.tween_method(_show_value, _shown, float(_score), 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			_show_value(float(_score))

	func _show_value(value: float) -> void:
		_shown = value
		queue_redraw()

	## 구간마다 실제 상자 문턱에 도달할 때 그 상자의 중앙 보석까지 채운다.
	func _point(value: float) -> Vector2:
		var run := _run(value, size.y if upright else size.x)
		return Vector2(size.x * 0.5, run) if upright else Vector2(run, size.y * 0.5)

	func _run(value: float, length: float) -> float:
		var x := 10.0
		var before := 0
		for i: int in marks.size():
			var mark := marks[i]
			var center := (length + 10.0) * (i + 0.5) / marks.size() - 5.0
			if value <= mark:
				var part := (value - before) / maxi(mark - before, 1)
				return lerpf(x, center, part)
			x = center
			before = mark
		return lerpf(x, length - 10.0, (value - before) / maxi(_total - before, 1))

	func _draw() -> void:
		if maxf(size.x, size.y) < 24:
			return
		var mid := size * 0.5
		var start := Vector2(mid.x, 10) if upright else Vector2(10, mid.y)
		var end := Vector2(mid.x, size.y - 10) if upright else Vector2(size.x - 10, mid.y)
		var up := (Vector2.LEFT if upright else Vector2.UP) * 2.0
		draw_line(start, end, Color("566591"), 10, true)
		draw_line(start, end, Color("0d142b"), 7, true)
		if _projected > _shown:
			var preview := _point(_projected)
			draw_line(start, preview, PENDING.darkened(0.32), 7, true)
			draw_line(start + up, preview + up, PENDING, 3, true)
		if _shown > 0:
			var tip := _point(_shown)
			draw_line(start, tip, Color("f9ab31"), 7, true)
			draw_line(start + up, tip + up, Color("ffe998"), 3, true)
		for value: int in marks:
			var middle := _point(value)
			var lit := _shown >= value
			_diamond(middle, 11, Color("0d1327"))
			_diamond(middle, 9, Color("ffe18c") if lit else PENDING if _projected >= value else Color("839cc5"))
			_diamond(middle, 5, Color("fa9f27") if lit else Color("273c5a"))

	func _diamond(at: Vector2, radius: float, shade: Color) -> void:
		var x := Vector2.RIGHT * radius
		var y := Vector2.DOWN * radius
		draw_colored_polygon(PackedVector2Array([at - x, at - y, at + x, at + y]), shade)
