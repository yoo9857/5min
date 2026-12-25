## 그래픽 칩 시간 나눠 재기 (개발용, 기기에서): 디버그 빌드에서만, 사용자 인자 `--perf-lab[=기다릴 초]` 가 있거나
## user://perf_lab.txt (내용 = 기다릴 초, 읽으면 지운다 → 한 판만) 가 있으면 전투에 붙는다.
## 기다린 뒤 전투를 멈추고(그리기는 계속), 무리(주인 클래스 / 셰이더)마다 · 바닥 셰이더의 부분마다 · 환경 효과 · 화면 겹 · 3D 해상도마다
## 켬 → 끔 → 켬 을 재서, 끈 동안 줄어든 그래픽 칩 ms 를 GameLog("PerfLab") 한 줄씩 남기고 전투를 다시 돌린다.
## 폰: adb shell "run-as <패키지> sh -c 'echo 20 > files/perf_lab.txt'" → 전투 시작 → adb logcat -s godot
## PC: tools/verify/gpu_breakdown 이 몬스터를 채운 전투에 이것을 붙인다. 숫자를 읽는 법은 docs/PERFORMANCE.md.
class_name PerfLab
extends Node

signal finished(report: Dictionary)

const TAG := "PerfLab"
const ARG := "--perf-lab"
const TRIGGER_FILE := "user://perf_lab.txt"
## 여기에 .gdshader 를 넣어 두면(adb push → run-as cp) 그 파일들만 바닥 셰이더 자리에 번갈아 끼워 잰다 → APK 를 다시 만들지 않고,
## 같은 판 같은 온도에서 셰이더 안들을 비교한다 (saved_ms 가 양수 = 그 안이 지금 셰이더보다 그만큼 빠름)
const VARIANT_DIR := "user://perf_lab/"
const HIDE_LAYER := 1 << 19
const GROUND_SHADER := "ground.gdshader"
const PROP_SHADER := "prop_billboard.gdshader"
const COMPILE_SETTLE := 5

## 한 번 재는 프레임 수 · 바꾼 뒤 버리는 프레임 수. 셰이더를 바꾸는 단계(바닥 사본 · 안개)는 새 파이프라인 준비가
## 끝날 때까지 COMPILE_SETTLE 배로 오래 버린다 (안 그러면 준비 중인 느린 프레임이 섞여 값이 음수로 나온다)
var frames := 30
var settle := 12
var start_after_sec := 30.0
var pause_tree := true
var ground_variants := true

## 잴 전투 (붙이는 쪽이 add_child 전에 넣는다)
var battle: Node
var _vp: RID
var _cam: Camera3D
var _steps: Array[Dictionary] = []
var _step := -1
var _stage := 0
var _count := 0
var _sum := 0.0
var _on_before := 0.0
var _off := 0.0
var _started_ms := 0
var _paused_by_lab := false
var _report: Dictionary = {}
var _rows: Array[Dictionary] = []


## 디버그 빌드에서 `--perf-lab` 인자나 user://perf_lab.txt 가 있을 때만 붙인다 (출시 빌드 · 테스트에서는 아무 일도 하지 않음)
static func attach_if_asked(host: Node) -> void:
	if not OS.is_debug_build():
		return
	var wait := _asked_wait()
	if wait < 0.0:
		return
	var lab := PerfLab.new()
	lab.battle = host
	lab.start_after_sec = wait
	host.add_child(lab)


## 기다릴 초 (요청이 없으면 -1). 파일은 읽고 지워 다음 판부터는 평소대로 돈다
static func _asked_wait() -> float:
	for a: String in OS.get_cmdline_user_args():
		if a == ARG:
			return 30.0
		if a.begins_with(ARG + "="):
			return maxf(0.0, a.get_slice("=", 1).to_float())
	if FileAccess.file_exists(TRIGGER_FILE):
		var wait := maxf(0.0, FileAccess.get_file_as_string(TRIGGER_FILE).strip_edges().to_float())
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TRIGGER_FILE))
		return wait
	return -1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_vp = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_vp, true)
	_started_ms = Time.get_ticks_msec()
	GameLog.info(TAG, "%.0f초 뒤 시작 (%d프레임씩, 버림 %d)" % [start_after_sec, frames, settle])


## 기다림은 실제 시간으로 (전투 2배속의 영향 없이)
func _process(_delta: float) -> void:
	if _step < 0:
		if Time.get_ticks_msec() - _started_ms >= int(start_after_sec * 1000.0):
			_begin()
		return
	if _step >= _steps.size():
		return
	var step: Dictionary = _steps[_step]
	_count += 1
	match _stage:
		0, 2, 4:
			if _count >= settle * (COMPILE_SETTLE if bool(step.get("compiles", false)) else 1):
				_stage += 1
				_count = 0
				_sum = 0.0
		1, 3, 5:
			_sum += RenderingServer.viewport_get_measured_render_time_gpu(_vp)
			if _count >= frames:
				var avg := _sum / float(frames)
				_count = 0
				if _stage == 1:
					_on_before = avg
					(step["set"] as Callable).call(false)
				elif _stage == 3:
					_off = avg
					(step["set"] as Callable).call(true)
				else:
					_record(str(step["key"]), int(step["count"]), (_on_before + avg) * 0.5, _off)
					_step += 1
					_stage = -1
				_stage += 1


func _begin() -> void:
	if pause_tree:
		get_tree().paused = true
		_paused_by_lab = true
	_cam = get_viewport().get_camera_3d()
	if _cam != null:
		_cam.cull_mask &= ~HIDE_LAYER
	var size := get_window().size
	_report = { "model": OS.get_model_name(), "gpu": RenderingServer.get_video_adapter_name(), "window": [size.x, size.y],
			"scale_3d": get_viewport().scaling_3d_scale, "draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			"monsters": get_tree().get_nodes_in_group("monsters").size() }
	GameLog.info(TAG, "start " + JSON.stringify(_report))
	_steps = _build_steps()
	_step = 0
	_stage = 0
	_count = 0


func _build_steps() -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	var groups := _collect()
	var files := _variant_steps(groups)
	if not files.is_empty():
		return files
	for key: String in groups:
		var nodes: Array = groups[key]
		steps.append({ "key": key, "count": nodes.size(), "set": func(on: bool) -> void: _show(nodes, on) })
	if ground_variants:
		steps.append_array(_ground_steps(groups))
	var env := _environment()
	if env != null:
		steps.append({ "key": "env:glow", "count": 1, "set": func(on: bool) -> void: env.glow_enabled = on })
		steps.append({ "key": "env:fog", "count": 1, "compiles": true, "set": func(on: bool) -> void: env.fog_enabled = on })
		steps.append({ "key": "env:adjustment", "count": 1, "set": func(on: bool) -> void: env.adjustment_enabled = on })
	for layer: CanvasLayer in _canvas_layers():
		steps.append({ "key": "canvas:layer %d" % layer.layer, "count": 1, "set": func(on: bool) -> void: layer.visible = on })
	var vp := get_viewport()
	var msaa := vp.msaa_3d
	var aa := vp.screen_space_aa
	var flip_msaa := Viewport.MSAA_DISABLED if msaa != Viewport.MSAA_DISABLED else Viewport.MSAA_2X
	steps.append({ "key": "msaa %d -> %d (saved < 0 = the flipped state is heavier)" % [msaa, flip_msaa], "count": 1, "compiles": true,
			"set": func(on: bool) -> void: vp.msaa_3d = msaa if on else flip_msaa })
	var flip_aa := Viewport.SCREEN_SPACE_AA_DISABLED if aa != Viewport.SCREEN_SPACE_AA_DISABLED else Viewport.SCREEN_SPACE_AA_FXAA
	steps.append({ "key": "screen aa %d -> %d (fxaa = 1)" % [aa, flip_aa], "count": 1, "compiles": true,
			"set": func(on: bool) -> void: vp.screen_space_aa = aa if on else flip_aa })
	var scale := vp.scaling_3d_scale
	for s: float in [0.75, 0.5]:
		steps.append({ "key": "3d scale %.2f" % s, "count": 1, "set": func(on: bool) -> void: vp.scaling_3d_scale = scale if on else s })
	if _cam != null:
		var mask := _cam.cull_mask
		steps.append({ "key": "3d:everything", "count": 1, "set": func(on: bool) -> void: _cam.cull_mask = mask if on else 0 })
	return steps


## VARIANT_DIR 의 셰이더 파일마다 끼워 보는 단계 (파일이 없으면 빈 목록): prop_ 로 시작하는 파일은 나무 · 풀 소품 재질에, 나머지는 바닥 재질에
func _variant_steps(groups: Dictionary) -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	if not DirAccess.dir_exists_absolute(VARIANT_DIR):
		return steps
	var ground := _ground_mats(groups)
	var props := _mats_of(groups, PROP_SHADER)
	var names := DirAccess.get_files_at(VARIANT_DIR)
	names.sort()
	for file_name: String in names:
		var mats := props if file_name.begins_with("prop_") else ground
		if not file_name.ends_with(".gdshader") or mats.is_empty():
			continue
		var variant := Shader.new()
		variant.code = FileAccess.get_file_as_string(VARIANT_DIR + file_name)
		steps.append({ "key": "file: " + file_name, "count": mats.size(), "compiles": true, "set": func(on: bool) -> void: _swap(mats, variant, on) })
	return steps


func _mats_of(groups: Dictionary, shader_file: String) -> Array[ShaderMaterial]:
	var mats: Array[ShaderMaterial] = []
	for key: String in groups:
		if not key.ends_with(shader_file):
			continue
		for gi: GeometryInstance3D in groups[key]:
			var m := _material(gi) as ShaderMaterial
			if m != null and not mats.has(m):
				mats.append(m)
	return mats


func _ground_mats(groups: Dictionary) -> Array[ShaderMaterial]:
	return _mats_of(groups, GROUND_SHADER)


## 바닥 셰이더의 부분을 하나씩 빼거나 싸게 바꾼 사본으로 갈아 끼운다 (파일은 그대로). 바꿀 글자가 없으면 그 사본은 건너뛴다
func _ground_steps(groups: Dictionary) -> Array[Dictionary]:
	var mats := _ground_mats(groups)
	if mats.is_empty():
		return []
	var original := GroundMesh.shader(PackedStringArray())
	var edits := {
		"ground: scene light off": [["ALBEDO = c * scene_light(n, normalize(CAMERA_POSITION_WORLD - world_pos));", "ALBEDO = c;"]],
		"ground: notile one sample": [["vec3 cb = LINEAR4(textureGrad(s, uv + offb, gx, gy)).rgb;", "vec3 cb = ca;"]],
		"ground: no decals": [["if (has_decals) {", "if (false) {"]],
		"ground: no stamps": [["uniform int stamp_count = 0;", "const int stamp_count = 0;"]],
		"ground: no noise": [["float noise(vec2 p) {", "float noise(vec2 p) {\n\treturn 0.5;"]],
		"ground: no outcrop": [["float day) {\n\tvec2 q", "float day) {\n\treturn turf;\n\tvec2 q"]],
		"ground: no canopy": [["float gaps = branches * 0.54", "float gaps = 0.5 + 0.0 * branches * 0.54"]],
		"ground: no splat (flat colour)": [["uniform bool has_splat = false;", "const bool has_splat = false;"]],
	}
	var steps: Array[Dictionary] = []
	for key: String in edits:
		var code := original.code
		var found := true
		for pair: Array in edits[key]:
			found = found and code.contains(str(pair[0]))
			code = code.replace(str(pair[0]), str(pair[1]))
		if not found:
			GameLog.warn(TAG, "%s: 바꿀 글자를 못 찾아 건너뜀" % key)
			continue
		var variant := Shader.new()
		variant.code = code
		steps.append({ "key": key, "count": mats.size(), "compiles": true, "set": func(on: bool) -> void: _swap(mats, variant, on) })
	return steps


## 바닥 재질들에 시험 셰이더를 끼우거나(on = false) 각자 원래 셰이더로 돌린다 (조각마다 사본이 달라 하나로 돌리면 안 된다)
func _swap(mats: Array[ShaderMaterial], variant: Shader, on: bool) -> void:
	for m: ShaderMaterial in mats:
		if not m.has_meta(&"perf_lab_shader"):
			m.set_meta(&"perf_lab_shader", m.shader)
		m.shader = m.get_meta(&"perf_lab_shader") if on else variant


func _record(key: String, count: int, on_ms: float, off_ms: float) -> void:
	var saved := on_ms - off_ms
	var row := { "key": key, "count": count, "on_ms": snappedf(on_ms, 0.01), "saved_ms": snappedf(saved, 0.01),
			"share": snappedf(100.0 * saved / maxf(on_ms, 0.001), 0.1) }
	_rows.append(row)
	GameLog.info(TAG, "%7.2f ms  %5.1f%%  x%-3d %s  (on %.2f)" % [saved, float(row["share"]), count, key, on_ms])
	if _step == _steps.size() - 1:
		_finish()


func _finish() -> void:
	_rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["saved_ms"]) > float(b["saved_ms"]))
	_report["rows"] = _rows
	GameLog.info(TAG, "done " + JSON.stringify(_report))
	_resume()
	finished.emit(_report)


## 재는 동안 전투를 나가도(로비로 · 다시 하기) 멈춤이 다음 화면까지 남지 않게
func _exit_tree() -> void:
	_resume()


func _resume() -> void:
	if _paused_by_lab and is_inside_tree():
		get_tree().paused = false
	_paused_by_lab = false


## 그려지는 것을 "주인 클래스 / 셰이더(또는 재질 종류)" 로 묶는다. 주인 = 위로 가장 가까운 class_name 있는 노드
func _collect() -> Dictionary:
	var groups := {}
	_walk(battle, battle.get_class(), groups)
	return groups


func _walk(node: Node, owner_name: String, groups: Dictionary) -> void:
	var s := node.get_script() as Script
	if s != null and s.get_global_name() != &"" and node != battle:
		owner_name = str(s.get_global_name())
	if node is GeometryInstance3D and (node as GeometryInstance3D).is_visible_in_tree():
		var key := "%s / %s" % [owner_name, _material_name(node as GeometryInstance3D)]
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(node)
	for child: Node in node.get_children():
		_walk(child, owner_name, groups)


func _material(gi: GeometryInstance3D) -> Material:
	if gi.material_override != null:
		return gi.material_override
	if gi is MeshInstance3D:
		var mi := gi as MeshInstance3D
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			return mi.get_active_material(0)
	if gi is MultiMeshInstance3D:
		var mm := (gi as MultiMeshInstance3D).multimesh
		if mm != null and mm.mesh != null and mm.mesh.get_surface_count() > 0:
			return mm.mesh.surface_get_material(0)
	return null


func _material_name(gi: GeometryInstance3D) -> String:
	var mat := _material(gi)
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
		var shader := (mat as ShaderMaterial).shader
		return (shader.resource_path if shader.resource_path != "" else str(shader.get_meta(&"source", "code"))).get_file()
	if mat != null:
		return mat.get_class()
	return gi.get_class()


func _show(nodes: Array, on: bool) -> void:
	for n: Variant in nodes:
		if not is_instance_valid(n):
			continue
		var gi := n as GeometryInstance3D
		if on:
			gi.layers = int(gi.get_meta(&"perf_lab_layers", gi.layers))
		else:
			if not gi.has_meta(&"perf_lab_layers"):
				gi.set_meta(&"perf_lab_layers", gi.layers)
			gi.layers = HIDE_LAYER


func _environment() -> Environment:
	for n: Node in battle.find_children("*", "WorldEnvironment", true, false):
		return (n as WorldEnvironment).environment
	return null


func _canvas_layers() -> Array[CanvasLayer]:
	var out: Array[CanvasLayer] = []
	for n: Node in battle.find_children("*", "CanvasLayer", true, false):
		if (n as CanvasLayer).visible:
			out.append(n as CanvasLayer)
	return out
