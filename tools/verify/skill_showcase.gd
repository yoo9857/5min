## 실제 전투의 용사 기본 공격과 SkillRunner.fire를 정해진 프레임에 기록한다.
## python tools/verify/skill_showcase.py after
extends Node

const ATTACKS := ["swordsman", "lancer", "berserker", "paladin", "assassin", "mage", "priest"]
const SKILLS := ["whirl", "earth_slam", "fireball", "meteor", "ring_shot", "star_rain",
		"frost_nova", "chill_touch", "holy_light", "lightning", "thorns", "shadow_step",
		"void_burst", "second_wind", "prayer", "battle_cry", "bloodlust"]
const CASTERS := {
	"whirl":"swordsman", "earth_slam":"knight", "fireball":"mage", "meteor":"pyromancer",
	"ring_shot":"lancer", "star_rain":"warlock", "frost_nova":"frost_witch", "chill_touch":"frost_witch",
	"second_wind":"swordsman", "prayer":"priest", "battle_cry":"lancer", "bloodlust":"berserker",
	"holy_light":"paladin", "lightning":"mage", "thorns":"druid", "shadow_step":"assassin", "void_burst":"warlock"
}
const ORIGIN := Vector2(0.0, 9.0)
const FPS := 30
const FRAMES := 54
const LEAD := 11

var _battle: Battle
var _hero: Player
var _roster: Dictionary = {}
var _title: Label
var _sub: Label
var _details: Label
var _progress: ColorRect
var _icon: TextureRect
var _events: Array[Dictionary] = []
var _timeline: Array[Dictionary] = []
var _count := 0
var _counting := true


func _ready() -> void:
	var tag := OS.get_environment("SKILL_SHOWCASE")
	if not tag.is_valid_identifier() or Backend.mode() != Backend.MODE_LOCAL or DisplayServer.get_name() == "headless":
		get_tree().quit(1)
		return
	var path := "res://evidence/skill_showcase/" + tag + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	Profile.open("user://showcase.json")
	Profile.set_setting("language", "ko")
	Profile.unlock_all = true
	Sfx._rng.seed = 7
	_battle = (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	_battle.enter({"class_id":"swordsman"})
	add_child(_battle)
	_battle.set_process(false)
	_battle._hud.hide()
	_battle._hud.set_process(false)
	await _wait(2)
	# 자동 발동은 막되(_runs 비움) 여러 번 나눠 때리는 스킬의 뒤따르는 타격은 SkillRunner 가 계속 처리한다
	_battle._skills._runs.clear()
	_battle._fx._rng.seed = 7
	_battle._fx.skill_fx._rng.seed = 7
	_battle._cam.global_position = _ground(ORIGIN) + _battle._cam_offset * 0.78
	_roster["swordsman"] = _battle._players[0]
	var cast_by_class := OS.get_environment("SKILL_CASTERS") == "1"
	for id: String in ATTACKS + (CASTERS.values() if cast_by_class else []):
		if not _roster.has(id):
			var hero := Player.new()
			_battle._world.add_child(hero)
			Sfx._player_hp = -1.0
			hero.setup(id, GameDB.get_class_def(id), _battle._projectile_pool,
					_battle._layout.move_bounds(), 0.4, "", _battle._layout)
			_roster[id] = hero
	for p: Player in _roster.values():
		p.global_position = _ground(ORIGIN)
		p.hide()
		p.remove_from_group("players")
		p.set_physics_process(false)
		p.set_move_driver(func() -> Vector2: return Vector2.ZERO)
	_spawn("goblin", Vector2(2.25, -0.2))
	_spawn("slime", Vector2(-2.5, -1.4))
	_spawn("slime", Vector2(0.25, -3.7))
	_spawn("bat", Vector2(3.5, -2.6))
	_spawn("goblin", Vector2(-2.9, 1.3))
	_spawn("slime", Vector2(1.9, 2.1))
	_overlay()
	Events.hero_attacked.connect(func(w: String, _at: Vector3) -> void: _record("atk_" + w))
	Events.hero_skill_fired.connect(func(id: String, _at: Vector3, _r: float) -> void: _record("skill_" + id))
	var items: Array = ATTACKS + SKILLS
	for i: int in items.size():
		var key: String = items[i]
		var attack := i < ATTACKS.size()
		var name_kr := str(GameDB.get_class_def(key)["name"]) + " 기본 공격" if attack else HeroSkills.skill_name(key)
		if _hero != null:
			_hero.hide()
			_hero.remove_from_group("players")
			_hero.set_physics_process(false)
		_hero = _roster[key if attack else (CASTERS[key] if cast_by_class else "swordsman")]
		Events.hero_spawned.emit(_hero.class_id)
		_hero.show()
		_hero.add_to_group("players")
		_battle._players[0] = _hero
		_battle._skills.player = _hero
		_title.text = name_kr
		_sub.text = "%s     %02d   /   %02d" % ["기본 공격" if attack else "자동 스킬", i+1 if attack else i+1-ATTACKS.size(), ATTACKS.size() if attack else SKILLS.size()]
		_progress.size.x = 504.0 * (i+1) / items.size()
		var gear := GameDB.starter_weapon(_hero.class_id)
		_details.text = str(GameDB.weapons[gear]["name"]) if attack else HeroSkills.skill_desc(key)
		_details.add_theme_font_size_override("font_size",28)
		var span := HudKit.text_width(_details)
		if span > 635.0:
			_details.add_theme_font_size_override("font_size",floori(28.0*635.0/span))
		_icon.texture = (load("res://art/weapons/%s.png" % gear) as Texture2D) if attack else SkillArt.icon(key)
		_timeline.append({"id":key, "caster":_hero.class_id, "title":name_kr, "start":Engine.get_process_frames(), "kind":"attack" if attack else "skill"})
		if not attack:
			_hero._attack_cd = 0.0
			await _wait(LEAD-9)
			_battle._skills.prepare(key, 9.0/FPS)
			await _wait(9)
		else:
			await _wait(LEAD)
		if attack:
			# 한 장면에 공격이 두 번 들어간다 → 콤보의 둘째 타(반대쪽 베기)와 마무리 일격을 보인다
			_hero._attack_cd = 0.0
			_hero._combo = 1
			_hero._combo_idle = 0.0
			_hero.set_physics_process(true)
		else:
			if key in ["second_wind","prayer"]:
				_hero.hp = _hero.stats["max_hp"] * 0.4
				_battle._fx._last_hp = _hero.hp
				Sfx._player_hp = _hero.hp
			_battle._skills.fire({"def":GameDB.skills[key], "level":1, "id":key})
		await _wait(FRAMES - LEAD - 13)
		if attack:
			_hero.set_physics_process(false)
		await _wait(13)
	await _kill_scene(items.size())
	var info := {"fps":FPS, "frames":FRAMES, "timeline":_timeline, "events":_events, "played":Sfx.played,
			"errors_logged":GameLog.error_count, "count":_count, "size":str(get_window().size)}
	JsonIO.write(path+"summary.json",info,false)
	print("SHOWCASE ",info["size"]," count ",_count)
	_battle.queue_free()
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	get_tree().quit(0 if _count == SKILLS.size() and GameLog.error_count == 0 else 1)


## 마지막 장면: 체력이 1 남은 적들을 마무리 일격과 회전 베기로 쓰러뜨린다 (튕겨 나가며 사라짐 · 처치 팝). 스킬 수에는 세지 않는다
func _kill_scene(index: int) -> void:
	_hero.hide()
	_hero.remove_from_group("players")
	_hero.set_physics_process(false)
	_hero = _roster["swordsman"]
	Events.hero_spawned.emit(_hero.class_id)
	_hero.show()
	_hero.add_to_group("players")
	_battle._players[0] = _hero
	_battle._skills.player = _hero
	_title.text = "처치 연출"
	_sub.text = "마무리 일격   +   회전 베기"
	_details.text = "쓰러지는 적이 튕겨 나가며 사라진다"
	_details.add_theme_font_size_override("font_size", 28)
	_icon.texture = SkillArt.icon("whirl")
	_progress.size.x = 504.0
	for node: Node in get_tree().get_nodes_in_group("monsters"):
		(node as Monster).hp = 1.0
	_timeline.append({"id":"kill", "caster":_hero.class_id, "title":"처치 연출", "start":Engine.get_process_frames(), "kind":"attack", "scene":index})
	await _wait(LEAD)
	_hero._attack_cd = 0.0
	_hero._combo = _hero.combo_steps() - 1
	_hero._combo_idle = 0.0
	_hero.set_physics_process(true)
	await _wait(12)
	_hero.set_physics_process(false)
	_counting = false
	_battle._skills.fire({"def":GameDB.skills["whirl"], "level":1, "id":"whirl"})
	await _wait(FRAMES - LEAD - 12)


func _record(id: String) -> void:
	if not _counting:
		return
	if id.begins_with("skill_"):
		_count += 1
	_events.append({"frame":Engine.get_process_frames(), "id":id})


func _ground(at: Vector2) -> Vector3:
	return Vector3(at.x, _battle._layout.height_at(at), at.y)


func _spawn(id: String, delta: Vector2) -> void:
	var m := (_battle._monster_pools[id] as ObjectPool).acquire() as Monster
	var def := GameDB.get_monster(id).duplicate()
	def["move_speed"] = 0.0
	m.spawn(id,def,_ground(ORIGIN + delta),999.0,PackedVector2Array(),0.0,_battle._layout)


func _overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	var root := Control.new()
	root.theme = UiTheme.get_theme()
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for top: bool in [true, false]:
		var edge := TextureRect.new()
		var tex := GradientTexture2D.new()
		tex.gradient = Gradient.new()
		tex.gradient.colors = PackedColorArray([Color("0c1525fa"), Color("0c1525b0"), Color("0c152500")])
		tex.gradient.offsets = PackedFloat32Array([0.0,0.42,1.0])
		tex.fill_to = Vector2.DOWN
		edge.texture = tex
		edge.size = Vector2(720, 318)
		edge.position = Vector2(0, 0 if top else 962)
		edge.flip_v = not top
		root.add_child(edge)
	_title = _line(root, 106.0, 53, Color("fff3d8"))
	_sub = _line(root, 57.0, 23, Color("ffdc8d"))
	_details = _line(root, 1126.0, 28, Color("fff3d8"))
	_icon = SkillArt.view(104)
	_icon.size = Vector2(104,104)
	_icon.position = Vector2(308, 1001)
	root.add_child(_icon)
	var track := ColorRect.new()
	track.position = Vector2(108,1210)
	track.size = Vector2(504,4)
	track.color = Color("dee7fd4b")
	root.add_child(track)
	_progress = ColorRect.new()
	_progress.size = Vector2(1,4)
	_progress.color = Color("ffda8a")
	track.add_child(_progress)


func _line(root: Control, y: float, points: int, color: Color) -> Label:
	var label := HudKit.label("", points)
	label.position = Vector2(0, y)
	label.size = Vector2(720, points + 17)
	label.add_theme_color_override("font_color",color)
	label.add_theme_constant_override("outline_size",4)
	root.add_child(label)
	return label


func _wait(amount: int) -> void:
	for i: int in amount:
		await RenderingServer.frame_post_draw
