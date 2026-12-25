## 60Hz 전투에서 두 전장의 방향 전환과 재공격을 촬영한다. --fixed-fps 60 res://tools/verify/forest_duels.tscn -- before
## 소형 마물은 첫 공격을 보기 위해 촬영 중 체력만 4배로 둔다. HUD와 피해, 용사 자동 공격, 표적 선정은 게임을 따른다.
extends Node

const SETS := [["slime","goblin","bat","orc_elite","golem_boss"],
		["thorn_snail","axe_mantis","lantern_jelly","iron_pangolin","rose_hydra"]]
const ROOT := "res://evidence/chapter1/motion/"
const DURATION := 300
var _folder: String
var _guards := false
var _chase := false
var _evade_at := -1
var _battle: Battle
var _units: Array[Monster] = []
var _clock: int
var _heavy: bool
var _hits := {}
var _log: Array = []
var _missing: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_folder = ROOT+("before_field/" if "before" in OS.get_cmdline_user_args() else "after_field/")
	_chase = "chase" in OS.get_cmdline_user_args()
	_guards = _chase or "guards" in OS.get_cmdline_user_args()
	if _guards:
		var series := "impact/" if "impact" in OS.get_cmdline_user_args() else "rear/"
		_folder = ROOT+series+("before/" if "before" in OS.get_cmdline_user_args() else "after/")
	if _chase:
		_folder = ROOT+"restart/field/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_folder))
	Profile.unlock_all = true
	Profile.open("user://forest_duels.json")
	Profile.set_setting("language","ko")
	Events.monster_attacked.connect(_record_hit)
	var errors := GameLog.error_count
	if _guards:
		for scene: int in (2 if _chase else 3):
			await _duel(scene,true)
	else:
		for chapter: int in 2:
			for heavy: int in 2:
				await _duel(chapter,heavy>0)
	JsonIO.write(_folder+"timeline.json",{"samples":_log,"hits":_hits,"missing":_missing},false)
	print("FIELD ",_hits," missing ",_missing," errors=",GameLog.error_count-errors)
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	var required := 2 if _guards else 10
	get_tree().quit(0 if _missing.is_empty() and errors==GameLog.error_count and _hits.size()==required else 1)


func _record_hit(id: String,_pos: Vector3,_target: Vector3) -> void:
	if not _hits.has(id):
		_hits[id] = []
	_hits[id].append(_clock)
	if _chase and _evade_at<0:
		_evade_at = _clock+8


func _drive() -> Vector2:
	if _chase and _evade_at>=0 and _clock>=_evade_at and _clock<_evade_at+41:
		return Vector2(0.52,-0.85)
	if _heavy:
		return Vector2.ZERO
	if _clock>=108 and _clock<142:
		return Vector2(0.9,0.34)
	if _clock>=158 and _clock<193:
		return Vector2(0.3,-0.88)
	if _clock>=228 and _clock<253:
		return Vector2.LEFT
	return Vector2.ZERO


func _world(at: Vector2) -> Vector3:
	var c := _battle._circle.global_position
	var p := at+Vector2(c.x,c.z)
	return Vector3(p.x,_battle._layout.height_at(p),p.y)


func _add(id: String,at: Vector2,bend: Vector2,phase: float) -> void:
	if not _battle._monster_pools.has(id):
		_missing.append(id)
		return
	var monster := (_battle._monster_pools[id] as ObjectPool).acquire() as Monster
	var path := PackedVector2Array()
	for p: Vector2 in [at,bend]:
		var here := _world(p)
		path.append(Vector2(here.x,here.z))
	monster.spawn(id,GameDB.get_monster(id),_world(at),1.0 if _heavy else 4.0,path,0.0,_battle._layout)
	if _chase:
		# 연출 검사에서만 플레이어를 고정 표적으로 둔다. 공격 시계와 이동은 그대로 둔다.
		monster._path_i = path.size()
		monster._target = _battle._players[0]
		monster._retarget_cd = 10.
	monster._motion._gait = phase
	_units.append(monster)


func _duel(group: int,heavy: bool) -> void:
	_heavy = heavy
	_clock = 0
	_evade_at = -1
	seed(7744+group)
	_battle = (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	_battle.enter({"class_id":"swordsman","stage_id":"forest_8" if group and not _guards else "forest_1"})
	add_child(_battle)
	await get_tree().process_frame
	_battle._spawner._entries.clear()
	_battle._supplies = SupplySchedule.new([],false)
	for pool: ObjectPool in _battle._monster_pools.values():
		pool.release_all()
	var player := _battle._players[0]
	player.global_position = _world(Vector2(-0.5,3.9) if heavy else Vector2(-0.9,4.3))
	player.set_move_driver(_drive)
	for tick: int in 45:
		await get_tree().process_frame
	var ids: Array = SETS[0 if _guards else group]
	_units.clear()
	if _guards and group<2:
		_add(ids[3+group],Vector2(-0.5,7.0 if _chase else 7.6),Vector2(-0.5,3.95),0.17)
	elif heavy:
		_add(ids[3],Vector2(-4.65,5.4),Vector2(-3.55,2.18),0.39)
		_add(ids[4],Vector2(4.35,4.8),Vector2(4.25,2.50),0.12)
	else:
		_add(ids[0],Vector2(2.1,6.5),Vector2(2.12,3.4),0.11)
		_add(ids[1],Vector2(-4.9,2.65),Vector2(-3.55,3.34),0.67)
		_add(ids[2],Vector2(3.85,8.65),Vector2(0.4,7.4),0.35)
	var start := (group if _guards else group*2+int(heavy))*DURATION
	for tick: int in DURATION:
		_clock = tick
		await RenderingServer.frame_post_draw
		var sample := {}
		for m: Monster in _units:
			if m.is_alive():
				var s := m._sprite
				var at := _battle._cam.unproject_position(m.global_position)
				sample[m.monster_id] = [s.animation,s.frame,s.flip_h,roundi(at.x),roundi(at.y),snappedf(s.offset.x,0.1),snappedf(s.offset.y-m._rest_offset,0.1)]
		_log.append(sample)
		if tick%2==0 and get_viewport().get_texture().get_image().save_jpg(_folder+"%04d.jpg" % ((start+tick)/2),0.949)!=OK:
			_missing.append("image")
	print("DUEL ",group," ",heavy," ",_hits," hp ",player.hp," circle ",_battle._circle.hp)
	_battle.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
