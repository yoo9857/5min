## 첫 로비 · 전투 들어가는 시간을 줄인 곳: 스크립트가 빨리 읽히는지(core/script_kind.gd), 격자 계산을 여러 코어로 나눠도(core/row_bands.gd) 한 번에 한 것과 똑같은지,
## 출전 용사의 그림이 로딩 화면의 미리 읽기 목록(arrival_cache.gd)에 빠짐없이 드는지, 전투 장면이 아직 안 읽혔으면 기다리는지.
extends RefCounted

const RowBands := preload("res://core/row_bands.gd")
const Artwork := preload("res://game/app/arrival_cache.gd")
const ScriptKind := preload("res://core/script_kind.gd")
const Background := preload("res://core/background.gd")
const LINES := 200
const SLOW_RATIO := 25.0


func run(check: Callable) -> void:
	_bands(check)
	_terrain(check)
	_hero_art(check)
	_script_kind(check)
	_waits_for_battle(check)
	_settles(check)
	_stages_effects(check)


## 로비에서 출전하면 전투를 여러 프레임에 나눠 세운다(FieldEntry). 바로 여는 전투와 비교해 효과가 하나라도 덜 준비되면 전투 중에 꺼진다
func _stages_effects(check: Callable) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var plain := BattleFx.new()
	root.add_child(plain)
	var wanted := _wires(plain)
	plain.free()
	var battle := (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	battle.enter({ "stage_id": "forest_1" })
	var sample: Callable = battle.entry.prepare(battle)
	if sample.is_valid():
		sample.call()
	root.add_child(battle)
	battle.process_mode = Node.PROCESS_MODE_DISABLED
	for i: int in 4000:
		if battle.entry.advance(battle):
			break
		OS.delay_msec(1)
	var fx := battle._fx
	var bare: Array[String] = []
	for part: Array in [["plasma", fx.plasma], ["foes", fx.foes], ["towers", fx.towers]]:
		if part[1]._mesh == null:
			bare.append(part[0])
	var made := _wires(fx)
	check.call(battle.entry.staged and bare.is_empty() and not wanted.is_empty() and made == wanted,
			"로비에서 출전: 바로 여는 전투와 똑같이 효과 묶음이 준비되고 신호 %d개가 이어짐, 빈 묶음 %s · 빠진 신호 %s" % [wanted.size(), str(bare), str(wanted.filter(func(w: String) -> bool: return not made.has(w)))])
	if bare.is_empty():
		Events.tower_struck.emit("fire", "", Vector3.UP * 2.0, Vector3.ZERO, 0.7, 1.8, false)
		var lit: int = fx.towers.active()
		fx._process(0.02)
		check.call(lit > 0 and fx.towers._mesh.visible_instance_count > 0, "로비에서 출전: 타워가 때리면 효과가 그려짐")
	battle.free()


## 효과 묶음에 이어진 전투 신호들 ("신호>함수")
func _wires(fx: BattleFx) -> Array[String]:
	var parts: Array[Object] = [fx, fx.skill_fx, fx.plasma, fx.foes, fx.towers]
	var out: Array[String] = []
	for one: Dictionary in Events.get_signal_list():
		for wire: Dictionary in Events.get_signal_connection_list(str(one["name"])):
			var to: Callable = wire["callable"]
			if parts.has(to.get_object()):
				out.append("%s>%s" % [one["name"], to.get_method()])
	out.sort()
	return out


## 뒤에서 하던 일을 남긴 채 꺼지면 비정상 종료된다 → settle 이 끝나면 남은 일이 없어야 한다
func _settles(check: Callable) -> void:
	var done := [false]
	Background.run(func() -> void:
		OS.delay_msec(30)
		done[0] = true)
	var path := "res://art/ui/lobby_bg.jpg"
	var asked := Background.read(path, "Texture2D") == OK
	var busy := Background.waiting()
	Background.settle()
	check.call(asked and busy and done[0] and not Background.waiting(), "뒤에서 하는 일: 꺼질 때 계산과 파일 읽기를 끝까지 기다린다")
	check.call(ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, "뒤에서 하는 일: 기다린 파일은 받아 두어 남지 않는다")


func _bands(check: Callable) -> void:
	var same := true
	for rows: int in [1, 2, 11, 12, 13, 25, 97, 289]:
		var work := func(from: int, to: int) -> PackedFloat32Array:
			var out := PackedFloat32Array()
			for i: int in range(from, to):
				out.append(i * 0.5)
			return out
		var whole: PackedFloat32Array = work.call(0, rows)
		same = same and RowBands.floats(rows, work) == whole
	check.call(same, "줄 묶음: 나눠 계산해 이어 붙이면 한 번에 계산한 것과 같다 (1 ~ 289줄)")


## 실제 맵 둘(숲 · 눈길)의 높이 · 법선을 한 묶음으로 푼 것과 비교한다. 법선은 묶음 경계에서 이웃 칸이 빠지면 달라진다
func _terrain(check: Callable) -> void:
	for id: String in ["forest_1", "pass_5"]:
		var layout := GameDB.layout_for_stage(id)
		var ground := GroundMesh.new(layout)
		var extent := MapView.extent_of(layout)
		var rect := Rect2(-extent, extent * 2.0)
		ground.sample(rect, MapView.GROUND_CELL)
		var data: Dictionary = ground._samples[rect]
		var nx: int = data["nx"]
		var nz: int = data["nz"]
		var heights := ground._height_rows(0, nz + 1, rect, nx, nz)
		var normals := GroundMesh._normal_rows(0, nz + 1, rect, nx, nz, heights)
		check.call(data["heights"] == heights and data["normals"] == normals and heights.size() == (nx + 1) * (nz + 1),
				"바닥 계산 %s: 여러 코어로 나눈 높이 · 법선이 한 번에 푼 것과 똑같다 (%d × %d)" % [id, nx + 1, nz + 1])


## 목록에서 빠지면 들어가는 도중 화면이 멈춘 채 읽는다 (마법사 · 검사의 몸 시트가 그랬다)
func _hero_art(check: Callable) -> void:
	var missing: PackedStringArray = []
	for hero: String in GameDB.classes:
		var cache := Artwork.new()
		cache._portrait(hero)
		var sheets := cache._queue.filter(func(p: String) -> bool: return ResourceLoader.exists(p) and p.begins_with(HeroLook.SPRITE_DIR + HeroLook.body_id(hero) + "/"))
		var body := str(((SpriteVisual.frames_of(HeroLook.body_id(hero))["frames"] as SpriteFrames).get_frame_texture(&"run", 0) as AtlasTexture).atlas.resource_path)
		if not sheets.has(body):
			missing.append(hero)
	check.call(missing.is_empty(), "로딩 화면: 모든 용사의 달리기 시트를 미리 읽는다 %s" % ", ".join(missing))


## 다른 스크립트를 부르는 줄이 엔진 함수를 부르는 줄보다 몇 배 느린지로 본다 (컴퓨터 속도와 상관없게). ScriptKind 가 빠지면 80배쯤이다
func _script_kind(check: Callable) -> void:
	var kind := ScriptKind.new()
	check.call(kind._get_resource_type("res://game/app/lobby.gd") == "GDScript" and kind._get_resource_type("res://scenes/lobby.tscn") == ""
			and not kind._recognize_path("res://game/app/lobby.gd", &""), "스크립트 종류: .gd 만 답하고 읽기는 엔진에 맡긴다")
	var plain := _compile_usec("	set_meta(&\"a\", get_meta(&\"x\", 0))\n")
	var calls := _compile_usec("	set_meta(&\"a\", GameDB.bal(\"x\", 0))\n")
	check.call(calls < plain * SLOW_RATIO, "스크립트 읽기: 다른 스크립트를 부르는 줄도 빨리 읽힌다 (엔진 함수의 %.1f배, 상한 %d배)" % [calls / plain, int(SLOW_RATIO)])


func _compile_usec(line: String) -> float:
	var best := INF
	for i: int in 3:
		var script := GDScript.new()
		script.source_code = "extends Node\nfunc f() -> void:\n" + line.repeat(LINES)
		var t := Time.get_ticks_usec()
		script.reload()
		best = minf(best, float(Time.get_ticks_usec() - t))
	return maxf(best, 1.0)


func _waits_for_battle(check: Callable) -> void:
	var calls := [0]
	var cache := Artwork.new()
	var ready := ResourceLoader.has_cached(Routes.BATTLE)
	cache.when_ready(func() -> void: calls[0] += 1)
	var early: int = calls[0]
	var scene := load(Routes.BATTLE)
	cache.pump()
	cache.pump()
	check.call(early == (1 if ready else 0) and calls[0] == 1 and scene != null, "로딩 화면: 전투 준비는 전투 장면이 다 읽힌 뒤에 한 번만 한다")
