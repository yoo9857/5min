## 잿불룡 단독 측정. 실제 렌더러가 필요하다.
## godot --path . --disable-vsync --resolution 720x1280 res://tools/verify/dragon_perf.tscn -- before
extends Node

const SAMPLES := 180
const WARMUP := 48
const STEP := 1.0 / 60.0
const POSES := ["perch", "coil", "inhale", "breath", "stagger", "expose"]

var _dragon := RaidDragon.new()
var _dir: String


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("dragon_perf needs a rendering device")
		get_tree().quit(1)
		return
	var args := OS.get_cmdline_user_args()
	var tag := args[0].validate_filename() if args.size() else "latest"
	_dir = "res://evidence/boss/dragon_perf_%s/" % tag
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var vp := get_viewport()
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	var cam := Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 52.0
	cam.position = Vector3(0, 11, 19)
	add_child(cam)
	cam.look_at(Vector3.UP * 4.2)
	add_child(_dragon)
	# 첫 셰이더 준비와 GPU 클록이 올라가는 구간은 따로 버린다.
	_dragon.settle(Vector3.ZERO)
	_dragon.act("perch", true)
	for i: int in 360:
		_dragon.advance(STEP)
		await get_tree().process_frame
	var report := {
		"renderer": RenderingServer.get_current_rendering_method(),
		"gpu": RenderingServer.get_video_adapter_name(), "cpu": OS.get_processor_name(),
		"resolution": str(vp.get_texture().get_size()), "samples_per_pose": SAMPLES,
	}
	for pose: String in POSES:
		report[pose] = await _sample(pose)
		if report[pose].draw_calls <= 0:
			push_error("Missing dragon draw calls in " + pose)
			get_tree().quit(1)
			return
		vp.get_texture().get_image().save_png(_dir + pose + ".png")
	report["textures_bytes"] = _textures()
	var error := JsonIO.write(_dir + "summary.json", report, false)
	if not error.is_empty():
		push_error(error)
		get_tree().quit(1)
		return
	print("dragon_perf ", ProjectSettings.globalize_path(_dir), "\n", JSON.stringify(report, "  "))
	get_tree().quit()


func _sample(pose: String) -> Dictionary:
	var vp := get_viewport()
	_dragon.settle(Vector3.ZERO)
	_dragon.mouth = 1.0 if pose == "breath" else 0.0
	_dragon.heart = 1.0 if pose in ["inhale", "stagger"] else 0.0
	_dragon.act(pose, true)
	var cpu := PackedFloat64Array()
	var gpu := PackedFloat64Array()
	var frames := PackedFloat64Array()
	for i: int in WARMUP + SAMPLES:
		_dragon.look = 0.5 * sin(i * STEP * 2.0)
		var start := Time.get_ticks_usec()
		_dragon.advance(STEP)
		var elapsed := Time.get_ticks_usec() - start
		await get_tree().process_frame
		if i >= WARMUP:
			cpu.append(elapsed)
			frames.append((Time.get_ticks_usec() - start) * 0.001)
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid()))
	return {
		"advance_us": _stats(cpu), "frame_ms": _stats(frames), "viewport_gpu_ms": _stats(gpu),
		"draw_calls": vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"primitives": vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
	}


static func _stats(values: PackedFloat64Array) -> Dictionary:
	values.sort()
	return {"p50": values[values.size() / 2], "p95": values[floori(values.size() * 0.95)]}


## 셰이더가 실제로 받는 고유 텍스처의 압축 데이터(밉맵 포함). 측정이 끝난 뒤에만 읽는다.
func _textures() -> Dictionary:
	var textures := {}
	for child: Node in _dragon.get_children():
		if child is MeshInstance3D and child.material_override is ShaderMaterial:
			var mat := child.material_override as ShaderMaterial
			for uniform: Dictionary in mat.shader.get_shader_uniform_list():
				var value: Variant = mat.get_shader_parameter(uniform.name)
				if value is Texture2D:
					var texture := value as Texture2D
					textures[texture.resource_path] = texture.get_image().get_data_size()
	return textures
