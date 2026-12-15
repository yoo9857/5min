## 전투 HUD 의 용사 쪽 (Hud 가 조립한다): 이동 조이스틱 · 머리 위 체력 막대 · 기술 버튼 · 시전 표시.
## 기술 버튼은 타워 설치 판 위 오른쪽에 같은 크기로 세로로 쌓는다 (엄지 자리, 첫 칸이 아래). 빈 칸은 숨기고 장착할 때 원래 자리에 표시한다.
## 기술을 쓰면 시전 표시: 버튼 둘레를 금색 고리가 돌며 차고 용사 머리 위에 시전 막대(기술 이름) → 다 차면 발동 → 쿨타임 부채꼴.
## 디펜스가 목표라 용사 레벨·경험치는 보여 주지 않는다. 용사 체력은 머리 위.
class_name HudHeroDock
extends RefCounted

signal skill_requested(slot: int)
## 시전이 끝나 기술이 발동하는 순간
signal skill_fired(slot: int)

const HEAD_BAR_SIZE := Vector2(104, 16)
const HP_COLOR := Color(0.95, 0.3, 0.35)
## 기술 버튼: 오른쪽에 세로로 쌓는다 (첫 칸이 아래, 다음 칸이 그 위)
const SKILL_SIZE := 116.0
const SKILL_GAP := 14.0
const SKILL_LIFT_GAP := 14.0
const CAST_BAR_SIZE := Vector2(120, 14)
const CAST_BAR_GAP := 6.0
const CAST_COLOR := Color(1.0, 0.82, 0.32)

var joystick: JoystickView
var head_bar: GaugeBar
var cast_bar: GaugeBar
var cast_name: Label
var skill_buttons: Array[SkillButton] = []
## 칸 → { title, fired, cast, cast_total, cool, cool_total } 진행 중인 기술
var skill_runs: Dictionary = {}
var _play_layer: Control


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
	for i: int in int(GameDB.bal("ui.skill_slots", 2)):
		var btn := SkillButton.create(i, SKILL_SIZE)
		btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		btn.pressed_slot.connect(func(slot: int) -> void: skill_requested.emit(slot))
		play_layer.add_child(btn)
		skill_buttons.append(btn)


## 타워 설치 판(과 그 위 한 줄 설명) 바로 위, 오른쪽 가장자리에 세로로. 같은 크기, 첫 칸이 아래
func place_skill_buttons() -> void:
	var bottom_gap := float(GameDB.bal("ui.build_bar_bottom", 24.0))
	var center_x := -HudKit.MARGIN - SKILL_SIZE * 0.5
	var bottom := -bottom_gap - HudBuildBar.BUILD_BAR_HEIGHT - HudBuildBar.RAMPART_MERLON - HudBuildBar.BUILD_HINT_HEIGHT - SKILL_LIFT_GAP
	for btn: SkillButton in skill_buttons:
		var d := btn.custom_minimum_size.x
		btn.offset_left = center_x - d * 0.5
		btn.offset_right = center_x + d * 0.5
		btn.offset_bottom = bottom
		btn.offset_top = bottom - d
		bottom -= d + SKILL_GAP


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


## 용사 머리 위 체력 막대: 화면 좌표로 매 프레임 따라간다. 창이 열려 있으면 숨긴다
func update_head_bar(modal_open: bool) -> void:
	var cam := _play_layer.get_viewport().get_camera_3d()
	var player := _play_layer.get_tree().get_first_node_in_group("players") as Player
	var on_screen := cam != null and player != null and not modal_open and not player.downed
	head_bar.visible = on_screen
	if on_screen:
		var head := player.head_bar_point(float(GameDB.bal("ui.head_bar_gap", 0.3)))
		if cam.is_position_behind(head):
			head_bar.visible = false
			return
		head_bar.position = cam.unproject_position(head) - _play_layer.global_position - HEAD_BAR_SIZE * 0.5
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
