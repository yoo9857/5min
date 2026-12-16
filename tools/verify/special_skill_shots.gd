## 스페셜 스킬 시안 실행 검증: 실제 전투 화면의 기술 버튼 자리에 스페셜 스킬을 얹어 찍고, 기본 스킬 메달과 나란히 비교한다.
## 화면이 필요하므로 --headless 없이:  godot --path . res://tools/verify/special_skill_shots.tscn
## 결과: evidence/special_skill_<날짜_시각>/ hud.png · showcase.png · anim_NN.png (빛이 한 바퀴 도는 동안, gif 는 python 으로 묶는다) · summary.json
extends Node

const SPECIAL_SPEC := "res://art/skills/special/prompts.json"
## 비교용: 스페셜마다 같은 갈래의 기본 스킬 메달
const BASIC_PAIR := { "phoenix_descent": "fireball", "eternal_winter": "frost_nova", "judgement_light": "holy_light" }
const HUD_SIDE := 116.0
const BIG_SIDE := 220.0
const ANIM_FRAMES := 32
const ANIM_STEP := 0.1

var _dir := ""
var _errors_before := 0
var _shots: Array[String] = []


func _ready() -> void:
	Profile.unlock_all = true
	_dir = "res://evidence/special_skill_%s/" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_errors_before = GameLog.error_count
	Profile.open("user://verify_profile.json")
	var spec: Dictionary = JsonIO.read(SPECIAL_SPEC)["data"]
	var listed: Array = (spec["specials"] as Dictionary).keys()
	var ids: Array = listed.filter(func(sid: Variant) -> bool: return not SkillArt.special(str(sid)).is_empty())
	if ids.is_empty():
		GameLog.error("Verify", "스페셜 스킬 그림이 하나도 없다 → python tools/art/gen_skills.py special-generate")
		get_tree().quit(1)
		return
	var battle := (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	battle.enter({ "class_id": "pyromancer" })
	add_child(battle)
	await _wait(0.6)
	battle.set_process(false)
	var hud: Hud = battle._hud
	var views: Array[SpecialSkillView] = []
	for slot: int in hud.hero.skill_buttons.size():
		var btn: Control = hud.hero.skill_buttons[slot]
		var view := SpecialSkillView.new()
		hud.add_child(view)
		view.global_position = btn.global_position
		view.size = btn.size
		view.setup(str(ids[slot % ids.size()]))
		btn.modulate.a = 0.0
		views.append(view)
	views[1].set_cooldown(7.4, 18.0)
	await _shot("hud", 0.8)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(center)
	center.add_child(_showcase(spec, ids))
	await _shot("showcase", 0.6)
	for i: int in ANIM_FRAMES:
		await _shot("anim_%02d" % i, ANIM_STEP)
	var summary := { "shots": _shots, "specials": ids, "errors_logged": GameLog.error_count - _errors_before,
			"missing_art": listed.filter(func(sid: Variant) -> bool: return not ids.has(sid)) }
	JsonIO.write(_dir + "summary.json", summary, false)
	print("스페셜 스킬 검증 → %s  %s" % [ProjectSettings.globalize_path(_dir), JSON.stringify(summary)])
	get_tree().quit(int(summary["errors_logged"]))


## 가운데 판: 위 = 스페셜 크게 (준비 완료 · 쿨타임 · 준비 완료 번쩍임), 아래 = 기술 버튼 크기에서 기본 메달과 나란히
func _showcase(spec: Dictionary, ids: Array) -> Control:
	var board := PanelContainer.new()
	board.add_theme_stylebox_override("panel", UiTheme.box(Color(0.06, 0.07, 0.11, 0.94), UiTheme.GOLD_DARK, 3, 0, 18))
	board.custom_minimum_size = Vector2(680, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	board.add_child(col)
	var big := HBoxContainer.new()
	big.alignment = BoxContainer.ALIGNMENT_CENTER
	big.add_theme_constant_override("separation", 6)
	col.add_child(big)
	var small := HBoxContainer.new()
	small.alignment = BoxContainer.ALIGNMENT_CENTER
	small.add_theme_constant_override("separation", 22)
	col.add_child(small)
	for i: int in ids.size():
		var sid := str(ids[i])
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 4)
		big.add_child(cell)
		var view := SpecialSkillView.new()
		view.custom_minimum_size = Vector2(BIG_SIDE, BIG_SIDE)
		cell.add_child(view)
		view.setup(sid)
		if i == 1:
			view.set_cooldown(11.0, 18.0)
		elif i == 2:
			view.flash_ready()
		var name_label := UiTheme.label(str(spec["specials"][sid]["name_ko"]), 26, UiTheme.GOLD)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(name_label)
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 8)
		small.add_child(pair)
		var basic := SkillArt.view(HUD_SIDE * 0.8)
		SkillArt.show_in(basic, str(BASIC_PAIR.get(sid, "")), true)
		basic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pair.add_child(basic)
		var special := SpecialSkillView.new()
		special.custom_minimum_size = Vector2(HUD_SIDE, HUD_SIDE)
		pair.add_child(special)
		special.setup(sid)
	return board


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _shot(label: String, delay: float) -> void:
	await _wait(delay)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		GameLog.error("Verify", "스크린샷 실패 (--headless 로 실행했나요?)")
		return
	if img.save_png(_dir + "%s.png" % label) == OK:
		_shots.append(label)
