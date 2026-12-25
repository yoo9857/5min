## 게임 소리 섞임 검증: 실제 전투에서 Master 버스(리미터 뒤)를 녹음해 여러 소리가 겹칠 때 깨지는지 · 크기가 어떻게 흐르는지 본다.
## 소리 장치가 필요하므로 --headless 없이:  godot --path . res://tools/verify/sound_mix.tscn
## 장면: 타워 8대 + 몬스터를 계속 채워 용사 · 타워가 치고 쓰러뜨림 → 마지막에 72마리 한꺼번에 처치 (필살기 대역)
## -- no-limiter: Master 리미터를 끄고 녹음 (리미터가 막아 주는 잘림을 비교)
## 결과: evidence/sound_mix_<시각>/mix.wav · summary.json (틀어진 소리 횟수) → python tools/audio/mix_report.py <폴더>
extends Node

const SECONDS := 10.0
const TOWERS := 8
const CROWD := 60
const MASS_KILL := 72
## 녹음하는 동안 마법진 · 용사가 쓰러지지 않게 (전투가 끝나면 소리가 멈춘다)
const UNHURT := 1.0e9
## 보스는 처음 한 번만 (실제 전투처럼) — 무리에는 넣지 않는다
const BOSS := "golem_boss"
const SHOT_AUDIO := preload("res://tools/verify/shot_audio.gd")

var _dir := ""
var _battle: Battle
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 7
	_dir = "res://evidence/sound_mix_%s/" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	Profile.open("user://verify_profile.json")
	_battle = (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	_battle.enter({ "class_id": "swordsman" })
	add_child(_battle)
	for i: int in 10:
		await get_tree().process_frame
	_battle._spawner._entries.clear()
	_battle._supplies = SupplySchedule.new([], false)
	_build_towers()
	_battle._circle.max_hp = UNHURT
	_battle._circle.hp = UNHURT
	for hero: Player in _battle._players:
		hero.stats["max_hp"] = UNHURT
		hero.hp = UNHURT
	if OS.get_cmdline_user_args().has("no-limiter"):
		AudioServer.set_bus_effect_enabled(0, 0, false)
	var rec := AudioEffectRecord.new()
	rec.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(0, rec)
	var played_before := Sfx.played.duplicate()
	rec.set_recording_active(true)
	var t := 0.0
	while t < SECONDS:
		_fill()
		await get_tree().process_frame
		t += get_process_delta_time()
	var boss := _spawn(BOSS)
	var victims: Array[Monster] = []
	if boss != null:
		victims.append(boss)
	for i: int in MASS_KILL:
		var m := _spawn()
		if m != null:
			victims.append(m)
	await get_tree().process_frame
	for m: Monster in victims:
		if m.is_alive():
			m.take_damage(1.0e12)
	var tail := 0.0
	while tail < 1.5:
		await get_tree().process_frame
		tail += get_process_delta_time()
	rec.set_recording_active(false)
	var wav := rec.get_recording()
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	var played := {}
	for k: String in Sfx.played:
		var n := int(Sfx.played[k]) - int(played_before.get(k, 0))
		if n > 0:
			played[k] = n
	var limiter := AudioServer.get_bus_effect(0, 0) is AudioEffectHardLimiter and AudioServer.is_bus_effect_enabled(0, 0)
	if wav != null:
		wav.save_to_wav(ProjectSettings.globalize_path(_dir + "mix.wav"))
	var state := _battle.state
	_battle.queue_free()
	await SHOT_AUDIO.drain(get_tree())
	var checks := _verify_mix()
	await SHOT_AUDIO.drain(get_tree())
	JsonIO.write(_dir + "summary.json", { "seconds": SECONDS, "played": played, "master_limiter": limiter, "battle_state": state,
			"voices": Sfx._voices.size(), "mix_rate": AudioServer.get_mix_rate(), "recorded": wav != null, "checks": checks }, false)
	print("소리 섞임 → %s  limiter=%s  played=%s  checks=%s" % [ProjectSettings.globalize_path(_dir), limiter, JSON.stringify(played), JSON.stringify(checks)])
	get_tree().quit(0 if wav != null and not checks.values().has(false) else 1)


## 실제 녹음이 끝난 뒤 별도로 검사한다. 화면 정위, 전투 신호 연결, 혼잡할 때의 우선순위와 감쇠를 확인한다.
func _verify_mix() -> Dictionary:
	var checks := {}
	var muted := AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0, true)
	var camera := Camera3D.new()
	add_child(camera)
	camera.make_current()
	var size := get_viewport().get_visible_rect().size
	var left := camera.project_position(size * Vector2(0.1, 0.5), 5.0)
	var right := camera.project_position(size * Vector2(0.9, 0.5), 5.0)
	for id: String in GameDB.skills:
		if GameDB.skills[id]["kind"] == "auto":
			Events.hero_skill_fired.emit(id, left, 1.0)
			checks["skill_" + id] = _heard("skill_" + id, &"Battle Left")
	for id: String in GameDB.weapon_types:
		Events.hero_attacked.emit(id, right)
		checks["atk_" + id] = _heard("atk_" + id, &"Battle Right")
	for id: String in GameDB.monsters:
		Sfx._crowd_until = 0
		Events.monster_attacked.emit(id, left, left)
		checks["foe_" + id] = _heard("foe_" + id, &"Battle Left")
	for stage: String in GameDB.FROST.SETS:
		Sfx.stage_id = stage
		for role: String in GameDB.FROST.ROLES:
			Sfx._crowd_until = 0
			var look := GameDB.FROST.look(stage, role)
			Events.monster_attacked.emit(role, left, left)
			checks["foe_" + look] = _heard("foe_" + look, &"Battle Left")
	Sfx.stage_id = ""
	Sfx._crowd_until = 0
	Events.monster_attacked.emit("slime", left, left)
	Events.monster_attacked.emit("bat", left, left)
	checks["one_foe_per_group"] = _heard("foe_slime", &"Battle Left") and not _heard("foe_bat", &"Battle Left")
	Sfx.play("warn")
	Sfx.play("skill_meteor")
	for i: int in Sfx._voices.size() * 2:
		Sfx._last_ms.erase("hit")
		Sfx.play("hit")
	checks["warning_kept"] = _heard("warn", &"Master")
	checks["skill_kept"] = _heard("skill_meteor", &"Master")
	checks["duck"] = Sfx._voices.any(func(v: Sfx.Voice) -> bool: return v.playing and v.volume_db < v.gain - 3.0)
	camera.queue_free()
	Sfx.stop("hit")
	AudioServer.set_bus_mute(0, muted)
	return checks


func _heard(sound: String, bus: StringName) -> bool:
	for voice: AudioStreamPlayer in Sfx._voices:
		if voice.playing and voice.bus == bus and (Sfx._streams.get(sound, []) as Array).has(voice.stream):
			Sfx.stop(sound)
			return true
	return false


func _build_towers() -> void:
	var defs := Battle.deck_basic()
	var c := _battle._circle.global_position
	for i: int in TOWERS:
		var def: Dictionary = defs[i % defs.size()]
		var a := TAU * i / TOWERS
		var at := Vector2(c.x + cos(a) * 5.0, c.z + sin(a) * 5.0)
		var tower := Tower.new()
		_battle._world.add_child(tower)
		tower.position = Vector3(at.x, _battle._layout.height_at(at), at.y)
		tower.setup(def, _battle._tower_stats(str(def["id"])), _battle._layout)
		_battle._towers.append(tower)


func _fill() -> void:
	var alive := get_tree().get_nodes_in_group("monsters").size()
	for i: int in maxi(0, CROWD - alive):
		_spawn()


func _spawn(only: String = "") -> Monster:
	var ids: Array = (_battle._monster_pools.keys() as Array).filter(func(k: Variant) -> bool: return str(k) != BOSS)
	var id := only if only != "" else str(ids[_rng.randi() % ids.size()])
	var m := (_battle._monster_pools[id] as ObjectPool).acquire() as Monster
	if m == null:
		return null
	var c := _battle._circle.global_position
	var a := _rng.randf() * TAU
	var r := _rng.randf_range(2.0, 8.0)
	var at := Vector2(c.x + cos(a) * r, c.z + sin(a) * r)
	m.spawn(id, GameDB.get_monster(id), Vector3(at.x, _battle._layout.height_at(at), at.y), 0.4, PackedVector2Array(), 4.0, _battle._layout)
	return m
