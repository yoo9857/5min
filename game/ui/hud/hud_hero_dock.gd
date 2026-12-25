## 전투 HUD 의 용사 쪽 (Hud 가 조립한다): 이동 조이스틱 · 머리 위 체력 막대 · 기술 칸 · 시전 표시.
## 기술 칸은 타워 설치 판 위 오른쪽 아래 모서리의 부채꼴: 첫 칸(큰 칸, 공명 필살기가 있으면 그것)이 모서리에, 나머지(최대 3)는 그 둘레
## 사분원 위에 왼쪽 → 위로 (용사 스킬 → 무기 스킬). 칸 수에 맞춰 호가 벌어지고, 빈 칸은 숨긴다.
## 기술을 쓰면 시전 표시: 버튼 둘레를 금색 고리가 돌며 차고 용사 머리 위에 시전 막대(기술 이름) → 다 차면 발동 → 쿨타임 부채꼴.
## 디펜스가 목표라 용사 레벨·경험치는 보여 주지 않는다. 용사 체력은 머리 위, 레이드에서는 발밑에 둔다.
class_name HudHeroDock
extends RefCounted

signal skill_requested(slot: int)
## 시전이 끝나 기술이 발동하는 순간
signal skill_fired(slot: int)

const HEAD_BAR_SIZE := Vector2(104, 16)
const RAID_BAR_SIZE := Vector2(78, 12)
const RAID_FOOT_GAP := 10.0
const RAID_SWITCH_MARGIN := 26.0
const HP_COLOR := Color(0.95, 0.3, 0.35)
## 기술 칸: 모서리 큰 칸 지름 · 호 위 작은 칸 지름 · 큰 칸 중심에서 작은 칸 중심까지 · 칸 수(큰 칸 뺀)별 호 위 각도 (도, 180 = 왼쪽, 270 = 위)
const SKILL_SIZE := 112.0
const ARC_SIZE := 80.0
const ARC_RADIUS := 138.0
const ARC_ANGLES := { 1: [225.0], 2: [195.0, 255.0], 3: [180.0, 225.0, 270.0] }
const SKILL_LIFT_GAP := 14.0
## 부채꼴 받침: 작은 칸들 뒤의 부드러운 그림자 (테두리 · 금선 없이 가장자리와 양끝이 서서히 사라진다).
## 두께 = 작은 칸 지름의 비율 · 양끝이 칸 밖으로 나오는 각도 · 가운데 진하기 · 각도 조각 수 · 두께 방향 칸 수 (빈틈 없는 그물로 그린다)
const FAN_BAND := 1.2
const FAN_SPILL_DEG := 20.0
const FAN_SHADE := Color(0.03, 0.02, 0.08, 0.42)
const FAN_SEGMENTS := 36
const FAN_RINGS := 6
const CAST_BAR_SIZE := Vector2(120, 14)
const CAST_BAR_GAP := 6.0
const CAST_COLOR := Color(1.0, 0.82, 0.32)

var _last_count := -1
var joystick: JoystickView
var head_bar: GaugeBar
var cast_bar: GaugeBar
var cast_name: Label
var skill_buttons: Array[SkillButton] = []
## 칸 → { title, fired, cast, cast_total, cool, cool_total } 진행 중인 기술
var skill_runs: Dictionary = {}
var _play_layer: Control
var _above := false
var _raid := false
var _auto: SkillRunner
## 칸 순서 → SkillRunner.timers() 의 줄 번호 (공명 → 용사 스킬 → 무기 스킬) · 칸마다 끼운 스킬 id (터질 때 그 칸을 튀긴다)
var _order: Array[int] = []
var _slot_ids: Array[String] = []
## 무기 표시용 작은 그림 (큰 무기 그림을 줄이면 지글거려서 한 번 줄여 밉맵을 만들어 둔다)
static var _badges: Dictionary = {}
const BADGE_PX := 96
const Frame := preload("res://game/ui/hud/hud_frame.gd")
## 가로: 화면 아래와의 틈 · 성벽과 부채꼴 사이의 최소 틈
const WIDE_BOTTOM := 18.0
const WIDE_CLEAR := 14.0
## 가로 화면에서 설치 판이 차지하는 네모 (조작 층 좌표, 세로 = 빈 네모)
var _castle := Rect2()
## 부채꼴 받침 (칸들보다 먼저 붙여 뒤에 그린다) · 지금 보이는 작은 칸 수 · 큰 칸 중심 (오른쪽 아래 모서리 기준)
var _fan_back: Control
var _fan_arcs := 0
var _pivot := Vector2.ZERO


func make_joystick(play_layer: Control) -> void:
	_play_layer = play_layer
	joystick = JoystickView.new()
	play_layer.add_child(joystick)


## 머리 위 체력 막대와 그 위 시전 막대 · 기술 이름 (처음엔 숨김, 매 프레임 용사를 따라간다)
func make_head_marks(play_layer: Control) -> void:
	head_bar = GaugeBar.create(HP_COLOR, HEAD_BAR_SIZE.y)
	head_bar.size = HEAD_BAR_SIZE
	head_bar.visible = false
	play_layer.add_child(head_bar)
	cast_bar = GaugeBar.create(CAST_COLOR, CAST_BAR_SIZE.y)
	cast_bar.size = CAST_BAR_SIZE
	cast_bar.visible = false
	play_layer.add_child(cast_bar)
	cast_name = HudKit.label("", 18)
	cast_name.visible = false
	play_layer.add_child(cast_name)


## 오른쪽 아래 기술 버튼. 빈 칸은 숨기고 장착할 때 원래 자리에 표시한다.
func make_skill_buttons(play_layer: Control) -> void:
	_fan_back = Control.new()
	_fan_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fan_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fan_back.draw.connect(_draw_fan)
	_fan_back.visible = false
	play_layer.add_child(_fan_back)
	Events.hero_skill_fired.connect(_on_skill_fired)
	for i: int in int(GameDB.bal("ui.skill_slots", 2)):
		var btn := SkillButton.create(i, SKILL_SIZE)
		btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		btn.pressed_slot.connect(func(slot: int) -> void: skill_requested.emit(slot))
		play_layer.add_child(btn)
		skill_buttons.append(btn)


## 부채꼴 배치: 타워 설치 판(과 그 위 한 줄 설명) 바로 위 오른쪽 모서리에 큰 칸, 나머지 count - 1 칸은 그 둘레 호 위에.
## count 는 보일 칸 수 (기본 = 칸 전부)
## 화면을 돌린 뒤 같은 칸 수로 다시 놓는다. castle = 가로 화면의 설치 판 네모 (세로 = 빈 네모)
func refit_skills(castle := Rect2()) -> void:
	_castle = castle
	place_skill_buttons(_last_count)


func place_skill_buttons(count := -1) -> void:
	_last_count = count
	var shown := skill_buttons.size() if count < 0 else clampi(count, 0, skill_buttons.size())
	var bottom_gap := float(GameDB.bal("ui.build_bar_bottom", 24.0))
	var bottom := -bottom_gap - HudBuildBar.BUILD_BAR_HEIGHT - HudBuildBar.RAMPART_MERLON - HudBuildBar.BUILD_HINT_HEIGHT - SKILL_LIFT_GAP
	var arcs := mini(shown - 1, ARC_ANGLES.size())
	if _castle.has_area():
		var reach := HudKit.MARGIN + SKILL_SIZE * 0.5 + (ARC_RADIUS + ARC_SIZE * 0.5 if arcs > 0 else SKILL_SIZE * 0.5)
		var beside := _play_layer.size.x - reach >= _castle.end.x + WIDE_CLEAR
		bottom = -WIDE_BOTTOM if beside else _castle.position.y - _play_layer.size.y - HudBuildBar.BUILD_HINT_HEIGHT - SKILL_LIFT_GAP
	var pivot := Vector2(-HudKit.MARGIN - SKILL_SIZE * 0.5, bottom - SKILL_SIZE * 0.5)
	_pivot = pivot
	_fan_arcs = maxi(arcs, 0)
	if _fan_back != null:
		_fan_back.queue_redraw()
	for i: int in skill_buttons.size():
		var btn := skill_buttons[i]
		var d := SKILL_SIZE if i == 0 else ARC_SIZE
		var at := pivot
		if i > 0:
			var angles: Array = ARC_ANGLES.get(arcs, ARC_ANGLES[ARC_ANGLES.size()])
			at += Vector2.from_angle(deg_to_rad(float(angles[mini(i - 1, angles.size() - 1)]))) * ARC_RADIUS
		btn.custom_minimum_size = Vector2(d, d)
		btn.size = btn.custom_minimum_size
		btn.offset_left = at.x - d * 0.5
		btn.offset_right = at.x + d * 0.5
		btn.offset_top = at.y - d * 0.5
		btn.offset_bottom = at.y + d * 0.5


func set_skill(slot: int, title: String, icon: Texture2D = null) -> void:
	if slot >= 0 and slot < skill_buttons.size():
		skill_buttons[slot].set_skill(title, icon)


func set_skill_cooldown(slot: int, remain: float, total: float) -> void:
	if slot >= 0 and slot < skill_buttons.size():
		skill_buttons[slot].set_cooldown(remain, total)


## 기술을 쓴다 (화면 표시): cast_sec 동안 시전(버튼 둘레 고리 + 머리 위 시전 막대) → 발동 → cooldown_sec 쿨타임.
## 시전 · 쿨타임 중이거나 없는 칸이면 false. 발동 순간은 skill_fired(slot) 로 알린다
func start_skill(slot: int, title: String, cast_sec: float, cooldown_sec: float) -> bool:
	if slot < 0 or slot >= skill_buttons.size() or skill_runs.has(slot):
		return false
	skill_runs[slot] = { "title": title, "fired": false, "cast": maxf(0.0, cast_sec), "cast_total": maxf(0.0, cast_sec),
			"cool": maxf(0.0, cooldown_sec), "cool_total": maxf(0.0, cooldown_sec) }
	update_skill_runs(0.0)
	return true


func is_casting() -> bool:
	return cast_bar.visible


## 스킬 타이머 (설정 skill_timer): 기술 칸에 용사의 자동 스킬 그림 + 다음 발동까지의 쿨타임 부채꼴 · 초. 누르는 버튼이 아니다.
## 이 판의 SkillRunner 를 처음 보는 프레임에 칸을 채운다 (다시 하기로 새 판이 서면 다시 찾는다)
func update_auto_skills() -> void:
	if _raid or skill_buttons.is_empty():
		return
	if _auto == null or not is_instance_valid(_auto):
		_auto = _play_layer.get_tree().get_first_node_in_group("skill_runners") as SkillRunner
		if _auto == null:
			return
		_bind_auto_skills(_auto.timers())
	var on := bool(Profile.setting("skill_timer"))
	_fan_back.visible = on and not _order.is_empty()
	var timers := _auto.timers()
	for i: int in _order.size():
		if _order[i] < timers.size():
			skill_buttons[i].shown = on
			skill_buttons[i].set_cooldown(float(timers[_order[i]][1]), float(timers[_order[i]][2]))


## 이 판의 자동 스킬을 칸에 끼운다: 공명 필살기가 먼저 (모서리 큰 칸), 그다음 용사 스킬, 무기 스킬. 칸보다 많으면 뒤는 버린다 (지금 규칙상 최대 4)
func _bind_auto_skills(timers: Array[Array]) -> void:
	var rows: Array[int] = []
	rows.assign(range(timers.size()))
	rows.sort_custom(func(a: int, b: int) -> bool: return _rank(timers[a], a) < _rank(timers[b], b))
	_order = rows.slice(0, skill_buttons.size())
	_slot_ids.clear()
	for i: int in skill_buttons.size():
		var btn := skill_buttons[i]
		var row: Array = timers[_order[i]] if i < _order.size() else []
		var id := str(row[0]) if not row.is_empty() else ""
		_slot_ids.append(id)
		btn.auto = id != ""
		btn.resonance = id != "" and bool(row[4])
		btn.condition = "low_hp" if id != "" and row.size() > 6 and str(row[6]) == "low_hp" else ""
		btn.badge = _weapon_badge(str(row[5])) if id != "" and str(row[3]) == "weapon" and not btn.resonance else null
		btn.set_skill(HeroSkills.skill_name(id) if id != "" else "", SkillArt.icon(id) if id != "" else null)
	place_skill_buttons(_order.size())


## 받침: 작은 칸이 있으면 그 각도 범위(양끝 FAN_SPILL_DEG 더)에 그림자. 각도 × 두께 방향 그물의 꼭짓점마다 진하기를 정해
## (두께 방향은 가운데만 진하게, 각도 방향은 양끝이 0) 사각형끼리 모서리를 공유하게 채우므로 겹친 줄무늬가 생기지 않는다. 칸 배치가 바뀔 때만 다시 그린다
func _draw_fan() -> void:
	if _fan_arcs <= 0:
		return
	var center := _fan_back.size + _pivot
	var angles: Array = ARC_ANGLES[_fan_arcs]
	var from := deg_to_rad(float(angles[0]) - FAN_SPILL_DEG)
	var to := deg_to_rad(float(angles[angles.size() - 1]) + FAN_SPILL_DEG)
	var band := ARC_SIZE * FAN_BAND
	for s: int in FAN_SEGMENTS:
		for k: int in FAN_RINGS:
			var corners := PackedVector2Array()
			var colors := PackedColorArray()
			for corner: Vector2i in [Vector2i(s, k), Vector2i(s + 1, k), Vector2i(s + 1, k + 1), Vector2i(s, k + 1)]:
				var u := float(corner.x) / FAN_SEGMENTS
				var v := float(corner.y) / FAN_RINGS * 2.0 - 1.0
				var angle := lerpf(from, to, u)
				corners.append(center + Vector2.from_angle(angle) * (ARC_RADIUS + v * band * 0.5))
				var depth := pow(sin(PI * u), 0.8) * pow(1.0 - v * v, 1.6)
				colors.append(Color(FAN_SHADE, FAN_SHADE.a * depth))
			_fan_back.draw_polygon(corners, colors)


static func _rank(row: Array, index: int) -> int:
	return (0 if bool(row[4]) else (1 if str(row[3]) != "weapon" else 2)) * 100 + index


static func _weapon_badge(weapon_id: String) -> Texture2D:
	var path := "res://art/weapons/%s.png" % weapon_id
	if weapon_id == "" or not ResourceLoader.exists(path):
		return null
	if not _badges.has(weapon_id):
		var image := (load(path) as Texture2D).get_image()
		if image.is_compressed():
			image.decompress()
		image.resize(BADGE_PX, BADGE_PX, Image.INTERPOLATE_LANCZOS)
		image.generate_mipmaps()
		_badges[weapon_id] = ImageTexture.create_from_image(image)
	return _badges[weapon_id]


## 스킬이 실제로 터졌다: 그 스킬을 끼운 칸을 튀긴다 (레이드 · 다른 판의 소식은 무시)
func _on_skill_fired(skill_id: String, _at: Vector3, _radius: float) -> void:
	if _raid or _play_layer == null or not is_instance_valid(_play_layer):
		return
	for i: int in mini(_slot_ids.size(), skill_buttons.size()):
		if _slot_ids[i] == skill_id:
			skill_buttons[i].pop()


func is_skill_busy(slot: int) -> bool:
	return skill_runs.has(slot)


## 시전 → 쿨타임 진행. 멈춘 동안(일시정지 · 카드 고르기)은 흐르지 않는다
func update_skill_runs(delta: float) -> void:
	var step := 0.0 if _play_layer.get_tree().paused else delta
	var casting := {}
	for slot: int in skill_runs.keys():
		var run: Dictionary = skill_runs[slot]
		var btn := skill_buttons[slot]
		if not bool(run["fired"]):
			run["cast"] = float(run["cast"]) - step
			if float(run["cast"]) > 0.0:
				casting = run
				btn.set_cast(float(run["cast_total"]) - float(run["cast"]), float(run["cast_total"]))
				continue
			run["fired"] = true
			btn.set_cast(0.0, 0.0)
			btn.set_cooldown(float(run["cool"]), float(run["cool_total"]))
			skill_fired.emit(slot)
			continue
		run["cool"] = float(run["cool"]) - step
		btn.set_cooldown(float(run["cool"]), float(run["cool_total"]))
		if float(run["cool"]) <= 0.0:
			skill_runs.erase(slot)
	cast_bar.visible = not casting.is_empty() and head_bar.visible
	cast_name.visible = cast_bar.visible
	if not casting.is_empty():
		cast_bar.max_value = float(casting["cast_total"])
		cast_bar.value = float(casting["cast_total"]) - float(casting["cast"])
		cast_name.text = str(casting["title"])


func skill_rect(slot: int) -> Rect2:
	return skill_buttons[slot].get_global_rect()


func set_raid() -> void:
	_raid = true
	for button: SkillButton in skill_buttons:
		button.hide()
	if _fan_back != null:
		_fan_back.hide()
	head_bar.custom_minimum_size = RAID_BAR_SIZE
	head_bar.size = RAID_BAR_SIZE


## 레이드 근접전에서 용의 약점을 가리지 않게 용사 발밑에 둔다.
## 하단 설치 판 근처에서만 머리 위로 올린다. 경계에서 위치가 튀지 않게 복귀 여백을 둔다.
func update_head_bar(modal_open: bool, foot_limit := 0.0) -> void:
	var cam := _play_layer.get_viewport().get_camera_3d()
	var player := _play_layer.get_tree().get_first_node_in_group("players") as Player
	var on_screen := cam != null and player != null and not modal_open and not player.downed
	head_bar.visible = on_screen
	if on_screen:
		var head := player.head_bar_point(float(GameDB.bal("ui.head_bar_gap", 0.3)))
		if cam.is_position_behind(head):
			head_bar.visible = false
			return
		if foot_limit > 0.0:
			var foot := Frame.local(_play_layer, cam.unproject_position(player.global_position))
			var y := foot.y + RAID_FOOT_GAP
			_above = y + RAID_BAR_SIZE.y > foot_limit - (RAID_SWITCH_MARGIN if _above else 0.0)
			if _above:
				y = Frame.local(_play_layer, cam.unproject_position(head)).y - RAID_BAR_SIZE.y * 0.5
			var x := clampf(foot.x - RAID_BAR_SIZE.x * 0.5, 0, _play_layer.size.x - RAID_BAR_SIZE.x)
			head_bar.position = Vector2(x, y).round()
			return
		head_bar.position = Frame.local(_play_layer, cam.unproject_position(head)) - HEAD_BAR_SIZE * 0.5
		cast_bar.position = head_bar.position + Vector2((HEAD_BAR_SIZE.x - CAST_BAR_SIZE.x) * 0.5, -CAST_BAR_SIZE.y - CAST_BAR_GAP)
		cast_name.position = cast_bar.position + Vector2((CAST_BAR_SIZE.x - cast_name.size.x) * 0.5, -cast_name.size.y)


func on_player_hp(current: float, maximum: float) -> void:
	if current < head_bar.value - 0.01 and head_bar.max_value == maxf(1.0, maximum):
		Profile.vibrate_hit()
	HudKit.set_bar(head_bar, current, maximum)


## 보이는 기술 버튼의 배치 구역
func zones() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for btn: SkillButton in skill_buttons:
		if btn.visible:
			out.append(HudKit.zone("skill_%d" % btn.slot, "기술 %d" % (btn.slot + 1), "action", btn.get_global_rect()))
	return out
