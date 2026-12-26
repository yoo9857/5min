## 전투 머리줄 (Hud 가 조립하고 Events 를 받아 넘겨준다). 자리는 header_plan.gd 하나가 정한다: 시계를 축으로 왼쪽 = 지킬 것(수호석), 오른쪽 = 막을 것(다음 적 · 보스).
## 재질도 하나다: 로비 책의 남색 천 판 + 가는 금선 (hud_plate.gd). 급한 것만 진홍.
## 체력의 색이 남은 양을 말한다: 넉넉 → 절반 이하(노랑) → 4분의 1 이하(빨강 + 얼굴 둘레가 숨 쉰다).
## 보스가 나오면 오른쪽 날개가 보스가 되고, 다음 적은 약점과 마주 보는 쪽지로 내려간다. 미니맵을 누르면 머리줄 아래에서 크게 펼쳐진다.
## 전투 속도(VIP 평생 혜택 speed_x2) 단추는 누를 때마다 ×1 ↔ ×2, 켜지면 금빛.
class_name HudHeader
extends RefCounted

## 마지막 LOW_TIME_SEC 초 동안 초가 바뀔 때마다
signal last_second(sec: int)
signal details_requested
signal pause_requested
signal speed_requested
## 다음에 올 적이 바뀌었다 (role "" = 없음)
signal foe_changed(stage: String, role: String)
## 미니맵이 자리를 옮겼다 (안내 띠가 펼친 지도를 피해 다시 놓인다)
signal minimap_moved

const Plan := preload("res://game/ui/hud/header_plan.gd")
const Clock := preload("res://game/ui/hud/clock_plate.gd")
const UnitBar := preload("res://game/ui/hud/unit_bar.gd")
const NextTag := preload("res://game/ui/hud/next_tag.gd")
const WeakTag := preload("res://game/ui/hud/weak_tag.gd")
const RaidMeter := preload("res://game/ui/hud/hud_raid_meter.gd")
const RaidCue := preload("res://game/ui/hud/raid_cue.gd")
const LOW_TIME_SEC := 10.0
const OVERTIME_COLOR := Color(1.0, 0.84, 0.36)
const CIRCLE_WARN_RATIO := 0.5
const CIRCLE_DANGER_RATIO := 0.25
const CIRCLE_COLOR := Color("33cdbb")
const CIRCLE_WARN_COLOR := Color("ffc24a")
const CIRCLE_DANGER_COLOR := Color("ff5550")
const CIRCLE_PULSE_SPEED := 7.0
const BOSS_COLOR := Color("ee4350")
const NEXT_COLOR := Color("ffc24a")
const BOSS_HIDE_DELAY := 1.2
## 다음 적: 막대가 이만큼 남았을 때부터 줄어들고, 이만큼 남으면 붉어진다
const WAVE_FUSE_SEC := 30.0
const WAVE_SOON_SEC := 10.0
const FACES := "res://art/ui/battle/foe_%s.png"
const STONE := preload("res://art/ui/battle/icon_stone.png")
## 얼굴 그림이 원보다 커지는 배수 (둘레의 빈자리만큼)
const STONE_GROW := 0.98
const FOE_GROW := 1.0
const KEY_MARKS := { "pause": preload("res://art/ui/battle/hud_pause.png"), "stats": preload("res://art/ui/battle/hud_stats.png"), "speed": preload("res://art/ui/battle/hud_speed.png") }
const KEY_INSET := 17
const HOVER_TINT := Color(1.18, 1.18, 1.22)
const SPEED_ON := Color("ffe08a")
const SPEED_FONT := 18
const SPEED_POP := Vector2(1.12, 1.12)
const SPEED_POP_SEC := 0.16

var stage_id := ""
var story_waves: Array = []
var home: Control
var plan: Plan
var time_plate: Clock
var time_label: Label
var details_button: Button
var pause_button: Button
## VIP 만 있다 (없으면 null)
var speed_button: Button
var circle_row: UnitBar
var circle_bar: GaugeBar
var next_row: UnitBar
var next_tag: NextTag
var weak_tag: WeakTag
var boss_row: UnitBar
var boss_bar: GaugeBar
var boss_name: Label
## 싸우고 있는 보스 ("" = 없음)
var boss_role := ""
var minimap: Minimap
## 첫 줄의 아래 끝 — 펼친 미니맵 · 안내 띠가 이 아래에서 시작한다
var bottom := 0.0
var _boss_hide_t := 0.0
var _last_second := 0
var _circle_ratio := 1.0
var _pulse_t := 0.0
var _minimap_big := false
var _play_layer: Control
var _raid_meter: RaidMeter
## 레이드의 패턴 판 (레이드가 아니면 null)
var cue: RaidCue
var _speed_icon: TextureRect
var _speed_label: Label
## 지금 기다리는 웨이브와 그것이 맞는 시간 구간 [앞 웨이브 시작, 이 웨이브 시작)
var _next_wave: Dictionary = {}
var _wave_span := Vector2.ZERO
## 다음 적 자리에 지금 적힌 것 (_changed) · 한 줄로 쓴 글
var _shown: Array = []
var _next_text := ""
var _foe := ["", ""]
var _foe_face: Texture2D


func build(root: Control, endless: bool) -> void:
	home = root
	plan = Plan.new(self)
	details_button = _key("stats")
	details_button.accessibility_name = T.t("details.title")
	details_button.pressed.connect(func() -> void: details_requested.emit())
	pause_button = _key("pause")
	pause_button.accessibility_name = T.t("boss.hud.pause")
	pause_button.pressed.connect(func() -> void: pause_requested.emit())
	weak_tag = WeakTag.new()
	next_tag = NextTag.new()
	circle_row = UnitBar.new(UnitBar.Kind.ALLY, CIRCLE_COLOR)
	circle_row.show_face(STONE, STONE_GROW)
	circle_row.call_it(T.t("battle.stone"))
	circle_bar = circle_row.bar
	next_row = UnitBar.new(UnitBar.Kind.NEXT, NEXT_COLOR)
	boss_row = UnitBar.new(UnitBar.Kind.FOE, BOSS_COLOR)
	boss_bar = boss_row.bar
	boss_name = boss_row.title
	time_plate = Clock.new("00:00" if endless else "5:00")
	time_label = time_plate.label
	for part: Control in [pause_button, details_button, weak_tag, next_tag, circle_row, next_row, boss_row, time_plate]:
		root.add_child(part)
	for part: Control in [weak_tag, next_tag, next_row, boss_row]:
		part.hide()
	root.resized.connect(arrange)


## 화면 모양에 맞춘다
func fit(landscape: bool) -> void:
	plan.wide = landscape
	arrange()


func arrange() -> void:
	if plan == null:
		return
	var boss := boss_row.visible and _raid_meter == null
	weak_tag.visible = boss and weak_tag.any()
	next_tag.visible = boss and not _next_text.is_empty()
	next_row.visible = not boss_row.visible and _raid_meter == null and not _next_text.is_empty()
	plan.arrange()
	place_minimap()


## 둘째 줄의 쪽지가 떠 있는가 (안내 띠가 그 사이나 아래로 간다)
func tags_shown() -> bool:
	return weak_tag.visible or next_tag.visible


## 보이는 단추를 바깥(일시정지)부터
func keys() -> Array[Button]:
	var out: Array[Button] = []
	for key: Button in [pause_button, details_button, speed_button]:
		if key != null and key.visible:
			out.append(key)
	return out


## 레이드: 오른쪽 날개가 용의 세 겹 비늘 (hud_raid_meter.gd), 시계 아래에 패턴 판 (raid_cue.gd)
func set_raid() -> void:
	if _raid_meter != null:
		return
	_raid_meter = RaidMeter.new()
	boss_row.add_child(_raid_meter)
	_raid_meter.setup(boss_row)
	cue = RaidCue.new()
	home.add_child(cue)
	_boss_hide_t = 0.0
	boss_row.show()
	arrange()


func raid_clock(timeline: RaidTimeline) -> void:
	if _raid_meter != null:
		cue.sync(timeline)
		_raid_meter.sync(timeline, cue.id)


func is_raid() -> bool:
	return _raid_meter != null


## 네모 단추: 천 판 + 가운데 그림
func _key(kind: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.pressed.connect(func() -> void: Sfx.play("click"))
	b.add_theme_stylebox_override("normal", HudPlate.new("key"))
	b.add_theme_stylebox_override("hover", HudPlate.new("key", Vector2.ZERO, 1.0, HOVER_TINT))
	b.add_theme_stylebox_override("pressed", HudPlate.new("key", Vector2.ZERO, 1.0, UiTheme.PRESSED_TINT))
	var icon := TextureRect.new()
	icon.texture = KEY_MARKS[kind]
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, KEY_INSET)
	return b


## 전투 속도 단추 (VIP 평생 혜택이 있을 때 전투가 부른다): 위에 두 겹 화살, 아래에 배수
func add_speed_key() -> void:
	if speed_button != null:
		return
	speed_button = _key("speed")
	speed_button.pressed.connect(func() -> void: speed_requested.emit())
	_speed_icon = speed_button.get_child(0) as TextureRect
	_speed_icon.offset_bottom = -28.0
	_speed_icon.offset_top = 12.0
	_speed_label = HudKit.plain("", SPEED_FONT, Color("fff5de"))
	speed_button.add_child(_speed_label)
	_speed_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_speed_label.offset_top = -33.0
	_speed_label.offset_bottom = -9.0
	home.add_child(speed_button)
	home.move_child(speed_button, details_button.get_index())
	speed_button.visibility_changed.connect(arrange)
	arrange()


## 지금 배수를 단추에 보인다: ×2 이상 = 금빛 화살과 글자. pop 이면 눌렀을 때처럼 한 번 튄다
func set_speed(mult: float, pop := false) -> void:
	if speed_button == null:
		return
	var tone := SPEED_ON if mult > 1.0 else Color("fff5de")
	_speed_icon.modulate = SPEED_ON if mult > 1.0 else Color.WHITE
	_speed_label.text = "×%d" % roundi(mult)
	_speed_label.add_theme_color_override("font_color", tone)
	speed_button.accessibility_name = T.t("battle.speed_name", [roundi(mult)])
	if pop:
		speed_button.pivot_offset = speed_button.size * 0.5
		speed_button.scale = SPEED_POP
		speed_button.create_tween().set_ignore_time_scale().tween_property(speed_button, "scale", Vector2.ONE, SPEED_POP_SEC).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 수호석이 4분의 1 이하면 얼굴 둘레가 붉게 숨 쉰다 (step = 멈추면 0)
func pulse(step: float) -> void:
	_pulse_t += step
	circle_row.alarm = (0.35 + 0.6 * absf(sin(_pulse_t * CIRCLE_PULSE_SPEED))) if is_stone_low() else 0.0


## 쓰러진 보스의 날개를 잠깐 뒤 거두고 다음 적을 다시 세운다
func tick_boss(step: float) -> void:
	if _boss_hide_t > 0.0:
		_boss_hide_t -= step
		if _boss_hide_t <= 0.0:
			boss_row.visible = false
			arrange()


func show_minimap(layout: MapLayout, cam_back: float, play_layer: Control) -> void:
	_play_layer = play_layer
	minimap = Minimap.new()
	_play_layer.add_child(minimap)
	_play_layer.move_child(minimap, 0)
	minimap.setup(layout, cam_back)
	var tap := Button.new()
	tap.flat = true
	tap.focus_mode = Control.FOCUS_NONE
	tap.set_anchors_preset(Control.PRESET_FULL_RECT)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		tap.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	tap.pressed.connect(toggle_minimap)
	minimap.add_child(tap)
	arrange()


func toggle_minimap() -> void:
	_minimap_big = not _minimap_big
	if _minimap_big:
		_play_layer.move_child(minimap, -1)
	else:
		_play_layer.move_child(minimap, 0)
	place_minimap()


func is_minimap_big() -> bool:
	return _minimap_big


func place_minimap() -> void:
	if minimap == null:
		return
	var half := minimap.extent()
	var seat := plan.map_rect(half.y / half.x, _minimap_big)
	minimap.position = seat.position
	minimap.size = seat.size
	minimap_moved.emit()


## 머리줄이 지금 차지한 맨 아래 (전장 구역이 이 아래에서 시작한다)
func floor_y() -> float:
	return next_tag.position.y + next_tag.size.y if tags_shown() else bottom


func use_stage(id: String) -> Array:
	stage_id = id
	story_waves = GameDB.stage_waves(id)
	_wave_span = Vector2.ZERO
	return story_waves


func on_time(remaining: float, total: float) -> void:
	if remaining < 0.0:
		_on_overtime(-remaining)
		return
	var s := ceili(remaining)
	time_plate.say(_mmss(s))
	time_label.modulate = Color(1, 0.35, 0.35) if remaining <= LOW_TIME_SEC else Color.WHITE
	time_plate.gone = 1.0 - remaining / maxf(1.0, total)
	if remaining <= LOW_TIME_SEC and s != _last_second and s > 0:
		last_second.emit(s)
	_last_second = s
	if _raid_meter == null:
		time_plate.boss_at = _boss_time() / maxf(1.0, total)
		_refresh_next_wave(total - remaining)


## 시간표에서 보스가 오는 때 (없으면 음수)
func _boss_time() -> float:
	for e: Dictionary in story_waves:
		if bool((GameDB.monsters.get(str(e.get("monster", "")), {}) as Dictionary).get("is_boss", false)):
			return float(e.get("start", -1.0))
	return -1.0


## 마지막 결전 (Showdown): 5분이 지난 뒤의 시간을 위로 세고, 다음 적 자리에 이길 조건을 적는다
func _on_overtime(sec: float) -> void:
	time_plate.say("+" + EndlessPlan.clock(sec))
	time_label.modulate = OVERTIME_COLOR
	time_plate.gone = 1.0
	_expect(stage_id, "")
	if _changed(["showdown"]):
		_next_text = T.t("battle.showdown_goal")
		next_tag.say(_next_text, "", null, true)
		next_row.call_it(_next_text)
		next_row.count("", "")
		arrange()


## elapsed 다음에 시작할 웨이브. 같은 웨이브를 기다리는 동안(_wave_span)은 다시 찾지 않는다
func _wave_after(elapsed: float) -> Dictionary:
	if elapsed >= _wave_span.x and elapsed < _wave_span.y:
		return _next_wave
	_next_wave = {}
	_wave_span = Vector2(-INF, INF)
	for e: Dictionary in (story_waves if not story_waves.is_empty() else GameDB.waves):
		var start := float(e.get("start", 0.0))
		if start <= elapsed:
			_wave_span.x = maxf(_wave_span.x, start)
		elif start < _wave_span.y:
			_wave_span.y = start
			_next_wave = e
	return _next_wave


## 다음에 시작할 웨이브까지 남은 시간과 몬스터. 임박하면(WAVE_SOON_SEC) 붉게
func _refresh_next_wave(elapsed: float) -> void:
	var next := _wave_after(elapsed)
	if next.is_empty():
		if not _next_text.is_empty():
			_next_text = ""
			_shown = []
			_expect(stage_id, "")
			arrange()
		return
	var wait := float(next["start"]) - elapsed
	var id := str(next["monster"])
	_expect(stage_id, id)
	_burn(wait / WAVE_FUSE_SEC)
	if _changed([stage_id, id, ceili(wait)]):
		var left := _mmss(ceili(wait))
		var title := T.foe(stage_id, id)
		_announce(title, left, T.t("wave.next_tag"), T.t("wave.next", [left, title]), wait <= WAVE_SOON_SEC)


## 무한 모드: 시계는 버틴 시간(위로), 다음 적 자리는 지금 고리와 다음 고리까지
func show_endless(elapsed: float, ring: int, ring_left: float) -> void:
	time_plate.say(EndlessPlan.clock(elapsed))
	time_label.modulate = Color.WHITE
	time_plate.gone = 1.0 - ring_left / EndlessPlan.ring_sec()
	_expect("", EndlessPlan.lead_foe(ring + 1))
	_burn(ring_left / EndlessPlan.ring_sec())
	var left := _mmss(ceili(ring_left))
	if _changed([ring, left]):
		var title := T.t("endless.ring", [ring])
		_announce(title, left, title, T.t("endless.status", [ring, left]), ring_left <= WAVE_SOON_SEC)


static func _mmss(sec: int) -> String:
	return "%d:%02d" % [sec / 60, sec % 60]


## 적을 것(says)이 지난번과 달라졌는가. 글자 폭 재기와 테마 바꾸기는 비싸서 달라졌을 때만 한다 (전에는 매 프레임 0.5ms)
func _changed(says: Array) -> bool:
	var now := says + [TranslationServer.get_locale()]
	if now == _shown:
		return false
	_shown = now
	return true


## 날개에는 이름 · 남은 시간, 쪽지에는 짧은 말 · 남은 시간
func _announce(title: String, left: String, short: String, whole: String, soon: bool) -> void:
	var first := _next_text.is_empty()
	_next_text = whole
	next_row.call_it(title)
	next_row.count(left, "  " + short if short != title else "")
	next_row.accessibility_name = whole
	next_row.amount.add_theme_color_override("font_color", HudKit.NOTICE_COLOR if soon else UnitBar.IVORY)
	next_tag.say(short, left, _foe_face, soon)
	if first:
		arrange()


## 남은 시간의 막대 (0 ~ 1)
func _burn(share: float) -> void:
	next_row.bar.max_value = 1.0
	next_row.bar.settle(share)


func _expect(stage: String, role: String) -> void:
	if _foe[0] == stage and _foe[1] == role:
		return
	_foe = [stage, role]
	_foe_face = face_of(stage, role)
	next_row.show_face(_foe_face, FOE_GROW)
	next_row.wear(str(GameDB.foe_def(stage, role).get("element", "")) if role != "" else "")
	foe_changed.emit(stage, role)


func next_wave_text() -> String:
	return _next_text


func on_circle_hp(current: float, maximum: float) -> void:
	_circle_ratio = clampf(current / maxf(1.0, maximum), 0.0, 1.0)
	circle_row.set_hp(current, maximum)
	var tone := circle_tone(_circle_ratio)
	if circle_bar.color != tone:
		circle_bar.color = tone
		circle_bar.queue_redraw()


## 수호석이 곧 깨질 만큼 위험한지 (막대가 빨갛게 깜빡이는 때)
func is_stone_low() -> bool:
	return _circle_ratio <= CIRCLE_DANGER_RATIO and _circle_ratio > 0.0


## 남은 비율이 말하는 색: 넉넉 → 절반 이하 → 4분의 1 이하
static func circle_tone(ratio: float) -> Color:
	if ratio <= CIRCLE_DANGER_RATIO:
		return CIRCLE_DANGER_COLOR
	return CIRCLE_WARN_COLOR if ratio <= CIRCLE_WARN_RATIO else CIRCLE_COLOR


## 보스가 나오면 얼굴 · 이름 · 체력 · 약점. 쓰러지면 잠깐 뒤 거둔다
func on_boss_spawned(monster_id: String) -> void:
	boss_row.visible = true
	boss_row.arrive()
	_boss_hide_t = 0.0
	if _raid_meter == null:
		boss_row.call_it(T.foe(stage_id, monster_id))
		boss_row.show_face(face_of(stage_id, monster_id), FOE_GROW)
		weak_tag.of(GameDB.foe_def(stage_id, monster_id))
		boss_role = monster_id
		if minimap != null:
			minimap.mark_boss(monster_id)
		if _foe[1] == "":
			foe_changed.emit(stage_id, "")
	arrange()


## 마물의 얼굴 (2장의 마물은 자리마다 다른 종이 선다)
static func face_of(stage: String, role: String) -> Texture2D:
	var path := FACES % GameDB.FROST.sprite(stage, role)
	return load(path) as Texture2D if role != "" and ResourceLoader.exists(path) else null


func on_boss_hp(current: float, maximum: float) -> void:
	if _raid_meter != null:
		_raid_meter.show_hp(current, maximum)
		return
	boss_row.set_hp(current, maximum)
	if current <= 0.0:
		_boss_hide_t = BOSS_HIDE_DELAY
		boss_row.fall()
		boss_role = ""


func is_boss_bar_shown() -> bool:
	return boss_row.visible


## 머리줄의 배치 구역
func zones() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append(HudKit.zone("details", "전투 정보", "action", details_button.get_global_rect()))
	out.append(HudKit.zone("pause", pause_button.accessibility_name, "action", pause_button.get_global_rect()))
	if speed_button != null and speed_button.visible:
		out.append(HudKit.zone("speed", "전투 속도", "action", speed_button.get_global_rect()))
	out.append(HudKit.zone("time", "남은 시간", "status", time_plate.get_global_rect()))
	out.append(HudKit.zone("circle", T.t("battle.stone"), "status", circle_row.get_global_rect()))
	if boss_row.visible:
		out.append(HudKit.zone("boss", boss_name.text, "status", boss_row.get_global_rect()))
	if cue != null and cue.visible:
		out.append(HudKit.zone("cue", "레이드 안내", "alert", cue.get_global_rect()))
	for part: Array in [["wave", "다음 적", next_row], ["next", "다음 적", next_tag], ["weak", "보스의 약점", weak_tag]]:
		if (part[2] as Control).visible:
			out.append(HudKit.zone(part[0], part[1], "alert", (part[2] as Control).get_global_rect()))
	if minimap != null:
		out.append(HudKit.zone("minimap", "미니맵 (누르면 펼침)", "action", minimap.get_global_rect()))
	return out
