## 마물의 공격 연출: 겉모습마다 제 타격 효과 · 공격 소리 · 처치 소리가 있는지, 무리가 몰려도 그리는 양이 정한 만큼인지,
## 등을 보이고 때릴 때 효과가 몸보다 앞에 놓이는지, 정예 · 보스만 땅을 가르고 팔을 들 때 빛을 모으는지, 겨루는 곳마다 제 배경음악이 나는지.
extends "res://tests/suite.gd"

const FOE_FX := preload("res://game/battle/foe_fx.gd")
const FROST := preload("res://game/entities/frost_roster.gd")


func _looks() -> Dictionary:
	var looks := {}
	for id: String in GameDB.monsters:
		looks[id] = id
	for stage: String in FROST.SETS:
		for role: String in FROST.ROLES:
			looks[FROST.look(stage, role)] = role
	return looks


func test_every_look() -> void:
	var fx := FOE_FX.new()
	var missing: PackedStringArray = []
	var looks := _looks()
	for look: String in looks:
		var def := fx.spec_of(look)
		if def.is_empty() or (def.get("parts", []) as Array).size() < 3:
			missing.append(look + " 효과")
		if not Sfx._streams.has("foe_" + look):
			missing.append(look + " 공격 소리")
		if not Sfx._streams.has("kill_" + look):
			missing.append(look + " 처치 소리")
		var big := bool(def.get("grand", false))
		if big != def.has("kick") or big != def.has("rise"):
			missing.append(look + " 정예 연출")
	check(looks.size() >= 20 and missing.is_empty(), "마물 공격: 겉모습 %d종마다 제 타격 효과 · 공격 소리 · 처치 소리, 정예와 보스는 힘 모으기와 화면 흔들림까지 %s" % [looks.size(), ", ".join(missing)])


func test_drawing() -> void:
	var stage := Node3D.new()
	add_child(stage)
	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 14.0, 11.0), Vector3.ZERO)
	cam.make_current()
	var fx := FOE_FX.new()
	fx.setup(stage)
	fx.tick(0.016, cam, null)
	var side := fx.strike("goblin", Vector3.ZERO, Vector3.RIGHT * 2.0)
	fx.clear()
	fx.tick(1.0, cam, null)
	var away := fx.strike("goblin", Vector3.ZERO, Vector3.FORWARD * 2.0)
	check(side.is_finite() and away.is_finite() and Vector2(away.x, away.z).length() > Vector2(side.x, side.z).length() + 0.3,
			"마물 공격: 화면 안쪽을 때릴 때는 효과를 몸보다 더 앞에 그린다 (옆 %.2f, 안쪽 %.2f)" % [Vector2(side.x, side.z).length(), Vector2(away.x, away.z).length()])
	fx.clear()
	fx.tick(1.0, cam, null)
	var drawn := 0
	for i: int in 60:
		drawn += int(fx.strike("slime", Vector3(i * 1.5, 0.0, 0.0), Vector3(i * 1.5 + 1.0, 0.0, 0.0)).is_finite())
	var boss := fx.strike("golem_boss", Vector3.ZERO, Vector3.RIGHT * 4.0)
	fx.tick(0.05, cam, null)
	check(drawn == 1 and boss.is_finite() and fx.scars.shown() == 1 and fx._mesh.visible_instance_count <= FOE_FX.QUADS,
			"마물 공격: 60마리가 한꺼번에 때려도 작은 것은 하나씩, 보스는 건너뛰지 않고 땅까지 갈라짐 (그린 판 %d)" % fx._mesh.visible_instance_count)
	for i: int in 9:
		fx.strike("belfry", Vector3.ZERO, Vector3.RIGHT * 4.0)
	fx.tick(0.05, cam, null)
	var full := fx.scars.shown() <= 4 and fx._mesh.visible_instance_count <= FOE_FX.QUADS
	fx.gather("slime", stage, Vector3.RIGHT, 0.4)
	var quiet := fx._runs.size()
	fx.gather("golem_boss", stage, Vector3.RIGHT, 0.4)
	var gathers := fx._runs.size() == quiet + 1 or quiet == FOE_FX.RUNS
	for i: int in 20:
		fx.tick(0.1, cam, null)
	check(full and gathers and fx._mesh.visible_instance_count == 0 and fx.scars.shown() == 0, "마물 공격: 보스가 연달아 때려도 그리는 양이 정해져 있고, 끝나면 하나도 남지 않음")
	stage.queue_free()
	await get_tree().process_frame


func test_songs() -> void:
	var music: MusicPlayer = Sfx.music
	var before: Dictionary = Router.current_params
	var modes: Dictionary = music._spec.get("boss_modes", {})
	var events: Dictionary = music._spec.get("events", {})
	var heard := {}
	for mode: String in ["raid", "endless", "story"]:
		music.leave()
		Router.current_params = { "stage_id": "forest_5" if mode == "story" else "", "mode": mode }
		music._on_event("boss_spawned")
		heard[mode] = music.current
	music._on_battle_ended(true)
	var hushed := music.current == ""
	music._process(float(music._spec.get("victory_delay_sec", 0.0)) + 0.1)
	var won := music.current
	music._on_battle_ended(false)
	music._process(9.0)
	var lost := music.current == "" and music._pending == ""
	music._on_battle_ended(true)
	music.leave()
	music._process(9.0)
	var left := music.current == ""
	music.leave()
	Router.current_params = before
	check(heard["raid"] == modes["raid"] and heard["endless"] == modes["endless"] and heard["story"] == events["boss_spawned"]
			and heard["raid"] != heard["story"], "배경음악: 레이드 · 무한 모드 · 이야기의 보스가 저마다 제 곡 (%s)" % str(heard))
	check(hushed and won != "" and won == str(events["battle_won"]) and lost and left,
			"배경음악: 이기면 승리 소리가 지나간 뒤 승리 곡, 지거나 그 전에 화면을 떠나면 조용함")
