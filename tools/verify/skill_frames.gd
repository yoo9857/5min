## 자동 스킬 몇 개를 실제 전투 장면에서 터뜨리고 프레임을 PNG 로 남긴다 (새 스킬 효과를 눈으로 고칠 때).
## 창이 필요하다:  SKILL_FRAMES=<이름> SKILL_IDS=ink_flick,ink_brush SKILL_HERO=archivist
##   <godot> --path . --resolution 720x1280 --fixed-fps 30 res://tools/verify/skill_frames.tscn
## → evidence/skill_frames/<이름>/<스킬>_<프레임>.png (EVERY 프레임마다 하나, SPAN 프레임 동안 · 환경 변수 SKILL_EVERY · SKILL_SPAN 으로 바꾼다)
extends Node

const ORIGIN := Vector2(0.0, 9.0)
const SPAN := 42
const EVERY := 3

var _battle: Battle
var _hero: Player


func _ready() -> void:
	var tag := OS.get_environment("SKILL_FRAMES")
	var ids := OS.get_environment("SKILL_IDS").split(",", false)
	var hero_id := OS.get_environment("SKILL_HERO")
	if not tag.is_valid_identifier() or ids.is_empty() or DisplayServer.get_name() == "headless":
		get_tree().quit(1)
		return
	var path := "res://evidence/skill_frames/" + tag + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	Profile.open("user://skill_frames.json")
	Profile.set_setting("language", "ko")
	Profile.unlock_all = true
	_battle = (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	_battle.enter({"class_id": hero_id if not hero_id.is_empty() else "swordsman"})
	add_child(_battle)
	_battle.set_process(false)
	_battle._hud.hide()
	_battle._hud.set_process(false)
	await _wait(2)
	_battle._skills._runs.clear()
	_battle._cam.global_position = _ground(ORIGIN) + _battle._cam_offset * 0.78
	_hero = _battle._players[0]
	_hero.global_position = _ground(ORIGIN)
	_hero.set_physics_process(false)
	_hero.set_move_driver(func() -> Vector2: return Vector2.ZERO)
	for spot: Array in [["goblin", Vector2(2.25, -0.2)], ["slime", Vector2(-2.5, -1.4)], ["slime", Vector2(0.25, -3.7)],
			["bat", Vector2(3.5, -2.6)], ["goblin", Vector2(-2.9, 1.3)], ["slime", Vector2(1.9, 2.1)]]:
		_spawn(spot[0], spot[1])
	await _wait(4)
	var span := int(OS.get_environment("SKILL_SPAN")) if OS.get_environment("SKILL_SPAN").is_valid_int() else SPAN
	var every := maxi(1, int(OS.get_environment("SKILL_EVERY"))) if OS.get_environment("SKILL_EVERY").is_valid_int() else EVERY
	var errors := GameLog.error_count
	for id: String in ids:
		if not GameDB.skills.has(id):
			push_error("no skill " + id)
			continue
		_hero._attack_cd = 0.0
		_battle._skills.prepare(id, 9.0 / 30.0)
		await _wait(9)
		_battle._skills.fire({"def": GameDB.skills[id], "level": 1, "id": id})
		for f: int in span:
			await _wait(1)
			if f % every == 0:
				get_viewport().get_texture().get_image().save_png(path + "%s_%02d.png" % [id, f])
		await _wait(20)
	print("SKILL_FRAMES ", path, " errors ", GameLog.error_count - errors)
	get_tree().quit(0 if GameLog.error_count == errors else 1)


func _wait(frames: int) -> void:
	for i: int in frames:
		await RenderingServer.frame_post_draw


func _ground(at: Vector2) -> Vector3:
	return Vector3(at.x, _battle._layout.height_at(at), at.y)


func _spawn(id: String, delta: Vector2) -> void:
	var m := (_battle._monster_pools[id] as ObjectPool).acquire() as Monster
	var def := GameDB.get_monster(id).duplicate()
	def["move_speed"] = 0.0
	m.spawn(id, def, _ground(ORIGIN + delta), 999.0, PackedVector2Array(), 0.0, _battle._layout)
