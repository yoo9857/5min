## 화면 전환 중에는 전장 조립을 한 단계씩 실행한다. 단독 전투는 같은 단계를 즉시 마친다.
extends RefCounted

enum Step { HUD, FLOOR, SCENERY, CROSSINGS, EFFECTS, SKILLS, PLASMA, CIRCLE, GUARDIAN, SURFACE, CONNECT, ADMISSION, POOLS, PLAYER,
	WAVES, KEEPER, SANCTUM, BELL, ARENA, PATTERNS, INTRO, DECK, TOWERS, CONTROLS, REHEARSE, SETTLE, SHOW, ACTIVE, DONE }

const Slices := preload("res://core/slices.gd")
const Scout := preload("res://game/battle/scout_view.gd")
const SKY_COLOR := Color(0.62, 0.78, 0.74)
const AMBIENT_COLOR := Color(0.72, 0.82, 0.95)
const AMBIENT_ENERGY := 0.55
const SUN_COLOR := Color(1.0, 0.93, 0.8)
const SUN_ENERGY := 1.15
const VIGNETTE_SHADER := "res://game/battle/vignette.gdshader"

var staged := false
## 이번에 한 일이 없다: 다른 스레드나 서버의 답을 기다리는 중
var waiting := false
var _dressing := preload("res://game/battle/field_scenery.gd").new()
var _deck: Array = []
var _tower := 0
var _admission_since := 0
var _step := Step.HUD
var _stage: RehearsalStage
var _scout: Scout
var _plan: MapLayout
var _asked := 0
var _opened := 0
var _spent := {}
var _worst := {}
var _sampled: GroundMesh
var _planes: Array[Image] = []
var _view: MapView
var sun: DirectionalLight3D
var env: Environment


## 바닥 계산은 화면 밖 스레드로 돌려준다. 무한 모드(스테이지 없음)의 기본 맵도 — 빼면 바닥을 까는 순간 로딩 화면이 0.6초 멈춘다
func prepare(host: Battle) -> Callable:
	staged = true
	Slices.start(true)
	_dressing.threaded = true
	_asked = Time.get_ticks_usec()
	if host.raid != null:
		host._layout = GameDB.layout_for_raid(true)
		if host._layout == null:
			return Callable()
		_sampled = GroundMesh.new(host._layout)
		return _sample.bind(true,RaidArena.needs_flow())
	host._layout = GameDB.layout_for_endless(true) if host.endless() else GameDB.layout_for_stage(host.stage_id,true)
	_plan = host._layout
	_sampled = GroundMesh.new(host._layout)
	_sampled.deferred = true
	return _sample.bind(false,RaidArena.needs_flow())


func _sample(raid: bool, need_flow: bool) -> void:
	if raid:
		_sampled.sample_arena()
	else:
		_sampled.sample_field()
		_sampled.fenced = MapView.fence(_plan)
		if _plan.court != null:
			_plan.court.sketch()
	if need_flow:
		_planes = RaidArena.flow_planes()


func completion() -> float:
	var portion := 0.
	if _step == Step.SCENERY:
		portion = float(_dressing.step)/float(_dressing.Step.DONE)
	elif _step == Step.TOWERS:
		portion = float(_tower)/maxi(1,_deck.size())
	return (float(_step)+portion)/float(Step.DONE)


func awaiting_receipt() -> bool:
	return _step == Step.ADMISSION and Time.get_ticks_msec()-_admission_since>400


func admitted() -> bool:
	if _step != Step.ADMISSION:
		return false
	_step = Step.POOLS
	return true


## 한 단계를 하고, 재는 빌드에서는 단계마다 메인 스레드를 붙든 시간을 남긴다 (길면 그동안 로딩 화면이 멈춘다)
func advance(host: Battle) -> bool:
	var step := _step
	var began := Time.get_ticks_usec()
	if is_instance_valid(SpikeLog.current):
		SpikeLog.current.note("load_" + str(Step.keys()[step]))
	if _opened == 0:
		_opened = began
	var before := completion()
	var sliced := Slices.step()
	var done := not sliced and _advance(host)
	waiting = not sliced and not done and completion() <= before
	if done:
		Slices.start(false)
	var ms := (Time.get_ticks_usec() - began) / 1000.0
	_spent[step] = float(_spent.get(step, 0.0)) + ms
	_worst[step] = maxf(float(_worst.get(step, 0.0)), ms)
	if done and staged and SpikeLog.on():
		var lines := PackedStringArray()
		for each: int in _spent:
			lines.append("%s %.0f/%.0f" % [Step.keys()[each], _worst[each], _spent[each]])
		GameLog.info(SpikeLog.TAG, "entry sample %dms, build %dms, step worst/total ms: %s" % [(_opened - _asked) / 1000, (Time.get_ticks_usec() - _opened) / 1000, ", ".join(lines)])
	return done


func _advance(host: Battle) -> bool:
	match _step:
		Step.HUD:
			host._load_hud()
			_step = Step.FLOOR
		Step.FLOOR:
			if not host._brief_raid():
				_step = Step.DONE
				return true
			if staged and DisplayServer.get_name() != "headless":
				_scout = Scout.new(host.get_viewport())
				host.add_child(_scout)
			_floor(host)
			_step = Step.SCENERY
		Step.SCENERY:
			if host.raid != null:
				host.raid.ground.build_lava()
				_step = Step.CROSSINGS
			elif _dressing.advance(_view):
				_step = Step.EFFECTS
		Step.CROSSINGS:
			host.raid.ground.build_crossings()
			_step = Step.EFFECTS
		Step.EFFECTS:
			RaidArena.install_flow(_planes)
			_planes.clear()
			_effects(host)
			_step = Step.SKILLS if staged else Step.CIRCLE
		Step.SKILLS:
			host._fx.skill_fx.prepare_layers(host._fx)
			_step = Step.PLASMA
		Step.PLASMA:
			host._fx.prepare_scenes()
			_step = Step.CIRCLE
		Step.CIRCLE:
			_circle(host)
			_step = Step.GUARDIAN
		Step.GUARDIAN:
			host._circle.prepare_guardian(host._layout)
			_step = Step.SURFACE
		Step.SURFACE:
			if _view._ground.deferred:
				if not _view._ground.assembled() or _view._ground.tinting():
					return false
				if not _view._ground.commit_one(_view):
					return false
			_view = null
			sun = null
			env = null
			_step = Step.CONNECT
		Step.CONNECT:
			var routed := GameDB.classes.has(str(host._route_params.get("class_id","")))
			_step = Step.ADMISSION if staged and routed else Step.DONE
			_admission_since = Time.get_ticks_msec()
			host._connect_stage()
		Step.ADMISSION:
			if host.state == Battle.State.ENDED or (not Backend.busy() and awaiting_receipt()):
				_step = Step.DONE
		Step.POOLS:
			host._load_pools()
			_step = Step.PLAYER
		Step.PLAYER:
			host._load_player()
			_step = Step.WAVES
		Step.WAVES:
			host._load_waves()
			_step = Step.KEEPER if host.raid!=null else Step.DECK
		Step.KEEPER:
			host.raid.load_keeper()
			_step = Step.SANCTUM
		Step.SANCTUM:
			host.raid.load_sanctum()
			_step = Step.BELL
		Step.BELL:
			host.raid.hang_bell()
			_step = Step.ARENA
		Step.ARENA:
			host.raid.load_arena()
			_step = Step.PATTERNS
		Step.PATTERNS:
			host.raid.load_patterns()
			_step = Step.INTRO
		Step.INTRO:
			host.raid.begin_intro()
			_step = Step.DECK
		Step.DECK:
			_deck = host._prepare_deck()
			_step = Step.TOWERS
		Step.TOWERS:
			if _tower<_deck.size():
				host.warm_tower_art([_deck[_tower]])
				_tower += 1
			if _tower>=_deck.size():
				_deck.clear()
				_step = Step.CONTROLS
		Step.CONTROLS:
			host._show_deck()
			HudUpgradeSheet.keep_pictures()
			_stage = RehearsalStage.plan(host)
			_step = Step.REHEARSE if _stage != null else Step.ACTIVE
		Step.REHEARSE:
			if not _stage.step():
				_step = Step.SETTLE
		Step.SETTLE:
			if _scout == null or _scout.settled():
				if _scout != null:
					_scout.free()
					_scout = null
				_stage.unveil()
				_step = Step.SHOW
		Step.SHOW:
			if not is_instance_valid(_stage) or _stage.over():
				_step = Step.ACTIVE
		Step.ACTIVE:
			host._activate()
			_step = Step.DONE
	return _step == Step.DONE


func _floor(host: Battle) -> void:
	host._world = Node3D.new()
	host._world.name = "World"
	host.add_child(host._world)

	if host.raid == null and host._layout == null:
		host._layout = GameDB.layout_for_endless() if host.endless() else GameDB.layout_for_stage(host.stage_id)
	host._cam_follow = float(GameDB.bal("march.camera_follow", 4.0))
	_view = MapView.new() if host.raid == null else host.raid.ground
	host._cam_offset = _view.camera_offset(host._cam_offset)
	host._cam = Camera3D.new()
	host._world.add_child(host._cam)
	var cam := host._cam
	var viewport := host.get_viewport()
	var base := host._cam_offset
	var fit := func() -> void:
		var zoom := ScreenMode.fit_camera(cam, Battle.CAMERA_FOV, host.raid != null)
		host._cam_offset = base * zoom
		if env != null:
			env.fog_depth_begin = float(GameDB.bal("camera.fog_begin", 26.0)) * zoom
			env.fog_depth_end = float(GameDB.bal("camera.fog_end", 75.0)) * zoom
	fit.call()
	viewport.size_changed.connect(fit)
	cam.tree_exiting.connect(func() -> void: viewport.size_changed.disconnect(fit), CONNECT_ONE_SHOT)
	cam.position = host._cam_offset
	var scaler := RenderScale.new()
	host.add_child(scaler)
	host._setup_hero_reveal()
	host._cam.look_at(Vector3(0, 0.5, 0))

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_color = host._layout.tone("sun", SUN_COLOR)
	sun.light_energy = float(host._layout.lighting.get("power", SUN_ENERGY))
	host._world.add_child(sun)
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = host._layout.tone("sky", SKY_COLOR)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = host._layout.tone("shade", AMBIENT_COLOR)
	env.ambient_light_energy = AMBIENT_ENERGY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.2
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = env.background_color
	env.fog_depth_begin = float(GameDB.bal("camera.fog_begin", 26.0)) * host._cam_offset.length() / base.length()
	env.fog_depth_end = float(GameDB.bal("camera.fog_end", 75.0)) * host._cam_offset.length() / base.length()
	env.fog_density = 0.85
	env.glow_enabled = not RenderScale.light
	env.glow_intensity = 0.35
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.06
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	host._world.add_child(world_env)
	var ground := _view
	var air := env
	scaler.lightened.connect(func() -> void:
		ground.lighten()
		air.glow_enabled = false)
	_share_scene_light()

	host._world.add_child(_view)
	_view.build_floor(host._layout,_sampled)
	_sampled = null


func _effects(host: Battle) -> void:
	var air := preload("res://game/battle/field_air.gd").new()
	host._world.add_child(air)
	air.setup(host._layout)
	host._fx = BattleFx.new()
	host._fx.staged = staged
	host._fx.stage_id = host.stage_id
	host._fx.use_ground(host._layout)
	Sfx.stage_id = host.stage_id
	host._world.add_child(host._fx)
	var shade_layer := CanvasLayer.new()
	shade_layer.layer = -1
	host.add_child(shade_layer)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shade_mat := ShaderMaterial.new()
	shade_mat.shader = load(VIGNETTE_SHADER) as Shader
	shade_mat.set_shader_parameter("strength", float(GameDB.bal("camera.vignette", 0.35)))
	shade_mat.set_shader_parameter("light", sun.light_color)
	shade_mat.set_shader_parameter("shaft", float(host._layout.lighting.get("shaft", 0.0)))
	shade_mat.set_shader_parameter("tone", env.background_color.darkened(0.85))
	shade.material = shade_mat
	host.shade = shade_mat
	shade_layer.add_child(shade)


func _circle(host: Battle) -> void:
	host._circle = MagicCircle.new()
	host._world.add_child(host._circle)
	host._circle.prepare_seal(float(GameDB.bal("circle.max_hp", 1000.0)), float(GameDB.bal("circle.hit_radius", 1.6)),
			float(GameDB.bal("circle.danger_ratio", 0.3)), host._layout)


## 조명을 셰이더 안에서 하는 재질(바닥 ground.gdshader 의 scene_*)이 Godot 조명과 같은 해 방향 · 빛 · 주변광을 받는다 (선형 색 × 세기)
func _share_scene_light() -> void:
	var light := sun.light_color.srgb_to_linear() * sun.light_energy
	var ambient := env.ambient_light_color.srgb_to_linear() * env.ambient_light_energy
	RenderingServer.global_shader_parameter_set(&"scene_sun_dir", sun.transform.basis.z.normalized())
	RenderingServer.global_shader_parameter_set(&"scene_sun_light", Vector3(light.r, light.g, light.b))
	RenderingServer.global_shader_parameter_set(&"scene_ambient", Vector3(ambient.r, ambient.g, ambient.b))
