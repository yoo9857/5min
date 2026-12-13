## 전투용 HeroRig 12명의 방향 전환·달리기·역방향 공격과 복귀를 같은 시간축에서 확인한다.
## godot --path . --fixed-fps 24 res://tools/verify/hero_motion_shots.tscn
## evidence/hero_motion_<시각>/에 연속 PNG와 summary.json 저장. -- --probe는 구도 확인용 일부만 별도 저장한다.
extends Node

const SIZE := Vector2i(2304, 1080)
const CLASSES := ["swordsman", "knight", "berserker", "lancer", "paladin", "assassin",
		"mage", "priest", "warlock", "frost_witch", "druid", "pyromancer"]
const DIRECTIONS := ["down_right", "down", "down_left", "left", "up_left", "up", "up_right", "right"]
const FPS := 24
const IDLE_STEPS := 5
const RUN_STEPS := 15
const SECTOR_STEPS := 29
const ATTACK_SEC := 0.40
const END_STEPS := 16
const OPENING := 8 * IDLE_STEPS
const CLOSING := OPENING + 8 * SECTOR_STEPS
const FRAMES := CLOSING + END_STEPS
const SCALE_PX := 100.0
const HERO_PX := 200.0
const GOLD := Color("ffda88")
const AQUA := Color("8aefe1")
const BASE := Color("183c44")
const BACKDROP := """
shader_type canvas_item;
render_mode unshaded;
void fragment(){
	vec2 p = UV * vec2(2304., 1080.);
	vec2 slot = mod(p - vec2(232., 468.) + vec2(184., 222.), vec2(368., 444.)) - vec2(184., 222.);
	float stage = smoothstep(142., 174., p.y) * (1. - smoothstep(999., 1060., p.y));
	vec3 c = mix(vec3(.025,.067,.106), vec3(.046,.176,.197), 1. - length(UV - .5));
	float sky = 1. - smoothstep(.1,.68,length((UV - vec2(.39,.28))*vec2(1.1,.88)));
	c += vec3(.012,.045,.035) * sky;
	c += stage * vec3(.040,.139,.126) * exp(-dot(slot, slot) / 19600.);
	c += stage * vec3(.057,.155,.119) * exp(-dot(slot*vec2(1.,3.6), slot*vec2(1.,3.6)) / 14800.);
	c *= .93 + .07 * smoothstep(0., .16, min(UV.x, 1. - UV.x));
	COLOR = vec4(c,1.);
}
"""

var _dir := ""
var _canvas: SubViewport
var _scene: SubViewport
var _font: Font
var _dial: Node2D
var _motion := "idle"
var _direction := Vector2.ONE.normalized()
var _rigs: Dictionary = {}
var _samples: Dictionary = {}
var _bounds: Dictionary = {}
var _issues: Array[String] = []


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		GameLog.error("Verify", "용사 촬영은 화면이 필요합니다.")
		get_tree().quit(1)
		return
	var before := GameLog.error_count
	var probe := "--probe" in OS.get_cmdline_user_args()
	var stamp := Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	_dir = "res://evidence/hero_motion_%s%s/" % ["probe_" if probe else "", stamp]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_build()
	var count := 0
	var length := OPENING + SECTOR_STEPS if probe else FRAMES
	for step: int in length:
		await get_tree().process_frame
		var sector := _drive(step)
		await RenderingServer.frame_post_draw
		_observe(step, sector)
		if probe and step not in [0, 15, 40, 46, 55, 59, 67]:
			continue
		_measure(step)
		var img := _canvas.get_texture().get_image()
		if img == null or img.get_size() != SIZE or img.save_png(_dir + "%04d.png" % step) != OK:
			_issues.append("PNG 저장 실패 %d" % step)
			break
		count += 1
	if not probe:
		_check()
	var result := { "fps": FPS, "frames": count, "size": [SIZE.x, SIZE.y], "classes": CLASSES, "probe": probe,
			"directions": DIRECTIONS, "samples": _samples, "bounds": _bounds, "issues": _issues, "errors_logged": GameLog.error_count - before }
	var err := JsonIO.write(_dir + "summary.json", result, false)
	if err != "":
		GameLog.error("Verify", err)
	GameLog.info("Verify", "용사 동작 %s (PNG %d장, 문제 %d건)" % [ProjectSettings.globalize_path(_dir), count, _issues.size()])
	_canvas.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if err == "" and result["errors_logged"] == 0 and _issues.is_empty() else 1)


func _build() -> void:
	_font = UiTheme.font_for("ko")
	_canvas = SubViewport.new()
	_canvas.size = SIZE
	_canvas.disable_3d = true
	_canvas.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_canvas)
	var background := ColorRect.new()
	background.size = Vector2(SIZE)
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = BACKDROP
	background.material = mat
	_canvas.add_child(background)
	var floor_art := Node2D.new()
	floor_art.draw.connect(_floor.bind(floor_art))
	_canvas.add_child(floor_art)
	_scene = SubViewport.new()
	_scene.size = SIZE
	_scene.own_world_3d = true
	_scene.transparent_bg = true
	_scene.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_canvas.add_child(_scene)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = SIZE.y / SCALE_PX
	camera.position.z = 15.0
	_scene.add_child(camera)
	camera.make_current()
	for i: int in CLASSES.size():
		var id: String = CLASSES[i]
		var rig := HeroRig.create(id, HeroLook.worn(id, ""), HERO_PX / SCALE_PX)
		if rig == null:
			_issues.append(id + ": 전투용 그림 누락")
			continue
		var feet := (_foot(i) - Vector2(SIZE) * 0.5) / SCALE_PX
		var anchor := Node3D.new()
		anchor.position = Vector3(feet.x, -feet.y, 0.0)
		_scene.add_child(anchor)
		rig.pull = 0.0
		anchor.add_child(rig)
		_rigs[id] = rig
		_samples[id] = {}
		_bounds[id] = { "min_height_px": SIZE.y, "max_height_px": 0, "clearance_px": SIZE.y, "closest_step": -1 }
	var layer := TextureRect.new()
	layer.texture = _scene.get_texture()
	layer.size = Vector2(SIZE)
	_canvas.add_child(layer)
	_dial = Node2D.new()
	_dial.draw.connect(_header)
	_canvas.add_child(_dial)


func _foot(i: int) -> Vector2:
	return Vector2(232 + 368 * (i % 6), 468 if i < 6 else 912)


func _floor(art: Node2D) -> void:
	for y: float in [144.0, 1035.0]:
		art.draw_line(Vector2(58, y), Vector2(SIZE.x - 58, y), Color("86d6c452"), 1.5, true)
		for x: float in [55.0, SIZE.x - 55.0]:
			art.draw_set_transform(Vector2(x, y), PI * 0.25)
			art.draw_rect(Rect2(-4, -4, 8, 8), GOLD)
		art.draw_set_transform(Vector2.ZERO)
	for i: int in CLASSES.size():
		var feet := _foot(i)
		var def := GameDB.get_class_def(CLASSES[i])
		var accent := Color.from_string(str(def["color"]), AQUA).lerp(Color.WHITE, 0.25)
		art.draw_set_transform(feet)
		for radius: int in [140, 128]:
			var oval := PackedVector2Array()
			for j: int in 97:
				var angle := TAU * (j % 96) / 96.0
				oval.append(Vector2(cos(angle), sin(angle) * 0.23) * radius)
			if radius == 140:
				art.draw_colored_polygon(oval.slice(0, 96), Color(accent, 0.08))
			art.draw_polyline(oval, Color(accent, 0.42 if radius == 140 else 0.24), 1.3, true)
		art.draw_texture_rect(Visuals.shadow_texture(), Rect2(-108, -24, 216, 48), false, Color("011116df"))
		art.draw_string(_font, Vector2(-150, 81), str(def["name"]), HORIZONTAL_ALIGNMENT_CENTER, 300, 38, Color("fff6d8"))
		art.draw_set_transform(Vector2.ZERO)


func _header() -> void:
	_dial.draw_texture_rect(preload("res://art/ui/icons/character.png"), Rect2(62, 26, 88, 96), false)
	_dial.draw_string(_font, Vector2(175, 94), "용사 12인의 전투 동작", HORIZONTAL_ALIGNMENT_LEFT, -1, 54, Color("fff4cd"))
	var motion := _motion
	for rig: HeroRig in _rigs.values():
		if String(rig._body.animation).begins_with("attack"):
			motion = "attack"
			break
	var current := GOLD if motion == "attack" else AQUA
	var x := SIZE.x - 800.0
	for key: String in ["idle", "run", "attack"]:
		var width := 248.0 if key == "attack" else 158.0
		var label := "반대 방향 공격" if key == "attack" else ("달리기" if key == "run" else "대기")
		if motion == key:
			_dial.draw_rect(Rect2(x, 44, width, 64), BASE)
			_dial.draw_line(Vector2(x, 106), Vector2(x + width, 106), current, 3)
		_dial.draw_string(_font, Vector2(x, 89), label, HORIZONTAL_ALIGNMENT_CENTER, width, 34, current if motion == key else Color("93b9bc"))
		x += width + 8.0
	var origin := Vector2(SIZE.x - 120, 75)
	_dial.draw_circle(origin, 47, Color("588c91"), false, 1.5, true)
	for i: int in 8:
		_dial.draw_circle(origin + Vector2.RIGHT.rotated(i * PI / 4.0) * 47, 3.0, AQUA, true, -1, true)
	_dial.draw_set_transform(origin, (-_direction if motion == "attack" else _direction).angle())
	_dial.draw_line(Vector2(-26, 0), Vector2(20, 0), current, 6, true)
	_dial.draw_colored_polygon(PackedVector2Array([Vector2(34, 0), Vector2(9, -15), Vector2(9, 15)]), current)


## 처음에 대기 자세를 한 바퀴 보여 준다. 각 방향에서 한 주기 이상 달린 뒤 이동을 유지한 채 반대로 공격한다.
func _drive(step: int) -> int:
	var idle := step < OPENING or step >= CLOSING
	var sector := floori(float(step) / IDLE_STEPS) if step < OPENING else floori(float(step - OPENING) / SECTOR_STEPS) % 8
	var local := (step - OPENING) % SECTOR_STEPS
	var movement := Vector2.RIGHT.rotated((sector + 1) * PI / 4.0)
	for rig: HeroRig in _rigs.values():
		rig.face_dir(movement)
		rig.set_base_anim(&"idle" if idle else &"run")
		if not idle and local == RUN_STEPS:
			rig.attack(ATTACK_SEC, -movement)
	_motion = "idle" if idle else "run"
	_direction = movement
	_dial.queue_redraw()
	return sector


func _observe(step: int, sector: int) -> void:
	for id: String in _rigs:
		var rig: HeroRig = _rigs[id]
		var sprite := rig._body
		var motion := String(sprite.animation).get_slice("_", 0)
		var record: Dictionary = _samples[id]
		var key := motion + "_" + str(DIRECTIONS[(sector + 4) % 8 if motion == "attack" else sector])
		if not record.has(key):
			record[key] = { "anim": String(sprite.animation), "flip": sprite.flip_h, "frames": [], "hits": [], "returned": false }
		var sample: Dictionary = record[key]
		if sprite.frame not in sample["frames"]:
			sample["frames"].append(sprite.frame)
		if rig.take_hit():
			sample["hits"].append({ "step": step, "frame": sprite.frame })
		if motion == "run" and (step - OPENING) % SECTOR_STEPS > RUN_STEPS:
			sample["returned"] = true


## 바닥·명패가 합성되기 전 3D 층만 읽는다. 모든 프레임의 실루엣이 자기 칸 안에 있는지 검사한다.
func _measure(step: int) -> void:
	var image := _scene.get_texture().get_image()
	for i: int in CLASSES.size():
		var id: String = CLASSES[i]
		if not _bounds.has(id):
			continue
		var tile := Rect2i(Vector2i(_foot(i)) - Vector2i(184, 324), Vector2i(368, 370))
		var ink := image.get_region(tile).get_used_rect()
		var stats: Dictionary = _bounds[id]
		stats["min_height_px"] = mini(int(stats["min_height_px"]), ink.size.y)
		stats["max_height_px"] = maxi(int(stats["max_height_px"]), ink.size.y)
		var margin := mini(mini(ink.position.x, ink.position.y), mini(tile.size.x - ink.end.x, tile.size.y - ink.end.y))
		if margin < int(stats["clearance_px"]):
			stats["clearance_px"] = margin
			stats["closest_step"] = step


func _check() -> void:
	for id: String in _samples:
		var bounds: Dictionary = _bounds[id]
		if int(bounds["clearance_px"]) <= 0 or int(bounds["min_height_px"]) < 140:
			_issues.append(id + ": 화면 크기 또는 칸 경계 확인 필요")
		var record: Dictionary = _samples[id]
		for i: int in DIRECTIONS.size():
			var motion_dir := Vector2.RIGHT.rotated((i + 1) * PI / 4.0)
			for motion: String in ["idle", "run", "attack"]:
				var key := motion + "_" + str(DIRECTIONS[i])
				var sample: Dictionary = record.get(key, {})
				if sample.is_empty():
					_issues.append(id + ": 동작 누락 " + key)
					continue
				var expect := HeroRig.dir_anims(StringName(motion), motion_dir)
				if sample["anim"] != expect["anim"] or sample["flip"]:
					_issues.append(id + ": 방향 불일치 " + key)
				var frames: Array = sample["frames"]
				if motion == "run" and (frames.size() != 8 or not sample["returned"]):
					_issues.append(id + ": 달리기 프레임 또는 공격 후 복귀 누락 " + key)
				if motion == "attack":
					var hits: Array = sample["hits"]
					if frames.size() < 3 or hits.size() != 1 or int(hits[0]["frame"]) <= 0 or int(hits[0]["frame"]) >= int(frames.max()):
						_issues.append(id + ": 공격 프레임 또는 중간 타격 누락 " + key)
