## 실물 발판과 쓸어내기 예고는 지형을 따르고, 이동·이탈 표식은 같은 중심점을 화면으로 투영해 용사 뒤에 묻히지 않게 한다.
## 용의 숨 · 되돌아가는 울림 · 착지 지점의 섬광도 여기서 그린다 (판정은 RaidTimeline, 몸짓은 RaidKeeper).
class_name RaidArena
extends Node2D

const PAD := preload("res://game/battle/raid_pad.gdshader")
const SWEEP := preload("res://game/battle/raid_sweep.gdshader")
const STREAM := preload("res://game/battle/raid_stream.gdshader")
const GLYPH := preload("res://art/gacha/circle_outer.png")
const SIGIL := preload("res://art/raid/impact_sigil.svg")
const SPARK := preload("res://art/gacha/spark_star.png")
const GLOW := preload("res://art/gacha/spark_dot.png")
const TONES := [Color("86f4ff"), Color("ffdd76")]
const INK := Color("0e1c35")
const EMBER := Color("ff8a2e")
const STEPS := 16
const SWEEP_STEPS := 48
const BURN_SEC := RaidKeeper.SWEEP_TAIL + 0.42
## 바닥의 발화와 솟아오르는 불씨가 같은 거리별 도착 시각을 쓴다.
const WAVE_DELAY := Vector2(0.027,0.0015)
const IMPACT_SEC := 0.97
const QUAKE_SEC := 0.86
const FLOW_SIZE := 48
const RIM_PAD := 0.22
static var _field: ImageTexture3D
var _host: Battle
var _cycle: RaidTimeline
var _cfg: Dictionary
var _keeper: RaidKeeper
var _mats: Array[ShaderMaterial] = []
var _at: Array[Vector3] = []
var _sites := PackedVector2Array()
var _sweep_mat := ShaderMaterial.new()
var _sweep_mesh: MeshInstance3D
var _salvo := preload("res://game/battle/raid_salvo_fx.gd").new()
var _jets: Array[ColorRect] = []
var _air := preload("res://game/battle/raid_embers.gd").new()
var _ignition := 0.0
var _quake := 0.0
var _warm := 3
var _quake_at := Vector3.ZERO


func setup(host: Battle, cycle: RaidTimeline, keeper: RaidKeeper) -> void:
	prepare_pads(host,cycle,keeper)
	prepare_sweep()


func prepare_pads(host: Battle, cycle: RaidTimeline, keeper: RaidKeeper) -> void:
	_host = host
	_cycle = cycle
	_cfg = cycle.cfg
	_keeper = keeper
	flow_field()
	_sites = MapLayout.points(_cfg.sites)
	visibility_changed.connect(_clear_marks_if_hidden)
	for side: int in 2:
		_at.append(_floor(cycle.pads[side]))
		_make_pad(side)
		var jet := ColorRect.new()
		var mat := ShaderMaterial.new()
		mat.shader = STREAM
		mat.set_shader_parameter("lattice", NoiseLattice.texture())
		mat.set_shader_parameter("flow_field", _field)
		jet.material = mat
		jet.size = Vector2.ONE
		jet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		jet.show_behind_parent = true
		add_child(jet)
		_jets.append(jet)


func prepare_sweep() -> void:
	_make_sweep()
	add_child(_salvo)
	_salvo.setup(_host, _cycle, _sweep_mesh.mesh, _field)
	refresh()


## 불길 · 기체 효과가 함께 읽는 난류 격자. 처음 한 번 만들어 붙들어 둔다 (용사 기술의 SkillPlasma 도 같은 것을 쓴다)
static func flow_field() -> ImageTexture3D:
	if _field == null:
		install_flow(flow_planes())
	return _field


## 압력과 난류를 읽을 공통 3차원 격자. 시간축으로 잘라 쓰는 프레임이 아니라 불길이 통과할 공간이다.
static func needs_flow() -> bool:
	return _field == null


static func flow_planes() -> Array[Image]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 731947
	var planes: Array[Image] = []
	var layer := PackedByteArray()
	layer.resize(FLOW_SIZE * FLOW_SIZE * 4)
	for z: int in FLOW_SIZE:
		for i: int in range(0, layer.size(), 4):
			layer.encode_u32(i, rng.randi())
		planes.append(Image.create_from_data(FLOW_SIZE, FLOW_SIZE, false, Image.FORMAT_RGBA8, layer))
	return planes


static func install_flow(planes: Array[Image]) -> void:
	if _field!=null or planes.is_empty():
		return
	var volume := ImageTexture3D.new()
	var err := volume.create(Image.FORMAT_RGBA8, FLOW_SIZE, FLOW_SIZE, FLOW_SIZE, false, planes)
	if err != OK:
		GameLog.error("Raid", "Flow field: %s" % error_string(err))
	_field = volume


## 전장의 발판은 월드 소속이라 이 노드를 숨길 때도 바닥 연출을 함께 거둔다.
func _clear_marks_if_hidden() -> void:
	if not visible:
		for mat: ShaderMaterial in _mats:
			for effect: String in ["focus", "charge", "danger", "impact"]:
				mat.set_shader_parameter(effect, 0.0)
		if is_instance_valid(_sweep_mesh):
			_sweep_mesh.hide()


## 전장 충격파의 출발점.
func quake(at: Vector3) -> void:
	_quake_at = at


func set_quake(remaining: float) -> void:
	_quake = remaining


func _make_sweep() -> void:
	_sweep_mat.shader = SWEEP
	_sweep_mat.render_priority = 1
	_sweep_mat.set_shader_parameter("gap", _cycle.sweep_gap())
	_sweep_mat.set_shader_parameter("flow_field", _field)
	_sweep_mat.set_shader_parameter("sigil", SIGIL)
	var source := Vector2(_keeper.position.x, _keeper.position.z)
	_sweep_mat.set_shader_parameter("source", source)
	var bounds := _host._layout.move_bounds()
	_sweep_mat.set_shader_parameter("terrain_extent", bounds.size * 0.5)
	_sweep_mat.set_shader_parameter("wave_delay", WAVE_DELAY)
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_material(_sweep_mat)
	for y: int in SWEEP_STEPS + 1:
		for x: int in SWEEP_STEPS + 1:
			var p := bounds.position + bounds.size * Vector2(x, y) / float(SWEEP_STEPS)
			mesh.add_vertex(_floor(p) + Vector3.UP * 0.05)
			if x > 0 and y > 0:
				var k := y * (SWEEP_STEPS + 1) + x
				for index: int in [k - SWEEP_STEPS - 2, k - 1, k, k, k - SWEEP_STEPS - 1, k - SWEEP_STEPS - 2]:
					mesh.add_index(index)
	_sweep_mesh = MeshInstance3D.new()
	_sweep_mesh.mesh = mesh.commit()
	_sweep_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_host._world.add_child(_sweep_mesh)


func _floor(p: Vector2) -> Vector3:
	return Vector3(p.x, _host._layout.height_at(p) + 0.045, p.y)


func _make_pad(side: int) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = PAD
	mat.set_shader_parameter("glyph", GLYPH)
	mat.set_shader_parameter("sigil", SIGIL)
	mat.set_shader_parameter("tone", TONES[side])
	mat.set_shader_parameter("moon", side == 0)
	mat.set_shader_parameter("radius", float(_cfg.pad_radius))
	mat.set_shader_parameter("blast", _cycle.blast_radius())
	mat.set_shader_parameter("other", _cycle.pads[1 - side] - _cycle.pads[side])
	mat.set_shader_parameter("flow_field", _field)
	_mats.append(mat)
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_material(mat)
	var span := float(_cfg.blast_radii.max()) + RIM_PAD
	mat.set_shader_parameter("extent", span)
	for y: int in STEPS + 1:
		for x: int in STEPS + 1:
			var uv := Vector2(x, y) / float(STEPS)
			mesh.set_uv(uv)
			mesh.add_vertex(_floor(_cycle.pads[side] + (2.0 * uv - Vector2.ONE) * span))
			if x > 0 and y > 0:
				var k := y * (STEPS + 1) + x
				for index: int in [k - STEPS - 2, k - 1, k, k, k - STEPS - 1, k - STEPS - 2]:
					mesh.add_index(index)
	var pad := MeshInstance3D.new()
	pad.mesh = mesh.commit()
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_host._world.add_child(pad)


func refresh() -> void:
	if not visible:
		return
	var t := _cycle.time
	var impact := t - float(_cfg.echo_sec)
	for i: int in 2:
		var active := _cycle.target() == i and not _keeper.staged
		var mat := _mats[i]
		var locked := i in _cycle.locked
		mat.set_shader_parameter("blast", _cycle.blast_radius())
		mat.set_shader_parameter("twin", _cycle.locked.size() == 2)
		var danger := clampf(inverse_lerp(float(_cfg.lock_sec), float(_cfg.echo_sec), t), 0.0001, 1.0)
		mat.set_shader_parameter("clock", _cycle.elapsed)
		mat.set_shader_parameter("focus", 1.0 if active else 0.0)
		mat.set_shader_parameter("charge", _cycle.hold / float(_cfg.hold_sec) if active else 0.0)
		mat.set_shader_parameter("danger", danger if locked and impact < 0.0 and t >= float(_cfg.lock_sec) else 0.0)
		mat.set_shader_parameter("impact", 1.0 - impact / IMPACT_SEC if locked and impact >= 0.0 and impact < IMPACT_SEC else 0.0)
	var fade := float(_cfg.fade_sec)
	var hit := float(_cfg.sweep_sec)
	var sweeping := _cycle.phase > 1 and not _cycle.broken and not _keeper.staged and t >= fade and t < hit + BURN_SEC
	_sweep_mesh.visible = sweeping or _warm > 0
	_salvo.refresh(_keeper.staged, _warm > 0)
	_streams(impact, sweeping, t - hit)
	_warm = maxi(0, _warm - 1)
	if sweeping:
		_sweep_mat.set_shader_parameter("gap", _cycle.sweep_gap())
		_sweep_mat.set_shader_parameter("strike", _keeper.sweep_origin())
		_sweep_mat.set_shader_parameter("side", -1.0 if _cycle.first == 0 else 1.0)
		_sweep_mat.set_shader_parameter("warn", smoothstep(fade, fade + 0.5, t) * (1.0 - smoothstep(hit, hit + 0.25, t)))
		_sweep_mat.set_shader_parameter("charge", clampf(inverse_lerp(fade, hit, t), 0.0, 1.0))
		_sweep_mat.set_shader_parameter("burn", 1.0 - (t - hit) / BURN_SEC if t >= hit else 0.0)
		_sweep_mat.set_shader_parameter("clock", _cycle.elapsed)
		if t >= hit:
			var tip := _keeper.sweep_target()
			var trail := _keeper.sweep_target(-0.34)
			_sweep_mat.set_shader_parameter("sweep_wake", Vector4(tip.x, tip.z, trail.x, trail.z))
	queue_redraw()


func _draw() -> void:
	if _cycle == null or not is_instance_valid(_keeper):
		return
	var t := _cycle.time
	var camera := _host._cam
	if _quake > 0.0:
		_contact_light(camera)
	if _keeper.staged:
		return
	var hero := camera.unproject_position(_host._players[0].global_position)
	var heart := camera.unproject_position(_keeper.dragon.heart_point())
	var echo := float(_cfg.echo_sec)
	var merged := _cycle.locked.size() == 2 and _cycle.blast_radius() * 2.0 > _cycle.pads[0].distance_to(_cycle.pads[1])
	if merged and t >= float(_cfg.lock_sec) and t < echo:
		_double_exit(camera)
	for i: int in 2:
		var point := camera.unproject_position(_at[i])
		if i in _cycle.locked:
			if not merged and t < echo - 0.4 and _cycle.salvo.current == null:
				_exit(point, i)
		elif t < float(_cfg.lock_sec) and (i == _cycle.target() or _cycle.phase == 3):
			_target(point, hero, i)
	_cast(camera, heart, t - echo)
	if _cycle.open():
		var span := 36.0 + 6.0 * sin(t * 8.0)
		_sprite(SPARK, heart, span, Color("fffad6"))
	if _cycle.echoes > 0 and (_cycle.broken or (t >= echo and t < echo + 4.0)):
		for p: Vector2 in _sites:
			if _host._builder.can_place(p) == TowerBuilder.Result.OK:
				var point := camera.unproject_position(_floor(p))
				draw_arc(point, 15, 0, TAU, 24, Color("ffe098ba"), 2.0, true)
				_cross(point)


## 입과 가슴의 뼈를 매번 다시 투영한다. 한 판을 놓친 경우 남은 숨 한 줄기는 수호석으로 향한다.
func _streams(impact: float, sweeping: bool, swipe: float) -> void:
	var count := 0
	_air.clear()
	_ignition = 0.0
	var camera := _host._cam
	if not _keeper.staged and impact >= -RaidKeeper.BREATH_LEAD and impact < RaidKeeper.BREATH_TAIL:
		var mouth := camera.unproject_position(_keeper.dragon.mouth_point())
		var targets := _keeper.breath_targets()
		for mark: Vector3 in targets:
			_exhale(count, mouth, camera.unproject_position(mark), impact, RaidKeeper.BREATH_LEAD, RaidKeeper.BREATH_TAIL, 0.96 if targets.size() == 1 else 0.82)
			count += 1
	elif _cycle.reflected and impact >= RaidKeeper.BREATH_TAIL and impact < IMPACT_SEC:
		var heart := camera.unproject_position(_keeper.dragon.heart_point())
		var rebound := clampf(inverse_lerp(RaidKeeper.BREATH_TAIL, RaidKeeper.RETURN_HIT, impact), 0.0, 1.0)
		for side: int in _cycle.locked:
			_stream(count, camera.unproject_position(_at[side]), heart, TONES[side],
					smoothstep(0.0, 1.0, rebound), smoothstep(0.54, IMPACT_SEC, impact), 0.96, true)
			count += 1
	elif sweeping and swipe >= -RaidKeeper.SWEEP_LEAD and swipe < RaidKeeper.SWEEP_TAIL:
		var mouth := camera.unproject_position(_keeper.dragon.mouth_point())
		var end := camera.unproject_position(_keeper.sweep_target())
		var advance := clampf(1.0 + swipe / RaidKeeper.SWEEP_LEAD, 0.0, 1.0)
		var cool := smoothstep(RaidKeeper.SWEEP_TRAVEL, RaidKeeper.SWEEP_TAIL, swipe)
		var width := (0.72 + 0.47 * smoothstep(0.0,0.52,advance)) * (1.0 - 0.40 * cool)
		var front := _jet_front(advance)
		var lead := camera.unproject_position(_keeper.sweep_target(0.15)) - end
		_stream(0, mouth, end, EMBER, front, 0.0, width, false, 1.0-cool, lead, smoothstep(0.0,0.11,swipe), 1.0+swipe/RaidKeeper.SWEEP_LEAD)
		count = 1
	elif _cycle.salvo.current != null and _cycle.salvo.current.kind == "cross":
		var strike := _cycle.salvo.current
		var age := _cycle.time - strike.at
		if age >= -RaidKeeper.CROSS_LEAD and age < RaidKeeper.CROSS_TAIL:
			var mouth := camera.unproject_position(_keeper.dragon.mouth_point())
			var end := camera.unproject_position(_floor(strike.origin))
			_exhale(0, mouth, end, age, RaidKeeper.CROSS_LEAD, RaidKeeper.CROSS_TAIL, 0.80)
			count = 1
	for i: int in _jets.size():
		_jets[i].visible = i < count or _warm > 0


## 처음부터 압력을 받아 출발한다. 끝까지 속도가 남아 있어 닿기 직전 공중에 머물지 않는다.
static func _jet_front(k: float) -> float:
	return k * (1.22 - 0.22*k)


## 입에 붙은 채로 전진하고, 타격 뒤에는 폭과 발광이 함께 줄어든다.
func _exhale(index: int, mouth: Vector2, end: Vector2, age: float, lead: float, decay: float, width: float) -> void:
	var k := clampf(1.0 + age / lead, 0.0, 1.0)
	var front := _jet_front(k)
	var cool := smoothstep(decay * 0.30, decay, age)
	var pressure := (0.72 + 0.28 * smoothstep(0.0, 0.43, k)) * (1.0 - 0.38 * cool)
	_stream(index, mouth, end, EMBER, front, 0.0, pressure * width, false, 1.0 - cool, Vector2.ZERO, smoothstep(0.0,0.09,age), 1.0+age/lead)


## 입은 현재 프레임에 보이는 컷의 입 자리를, 앞머리는 실제 발판까지의 비율을 따른다.
func _stream(index: int, from: Vector2, to: Vector2, hue: Color, front: float, tail: float, width: float, returning := false, pressure := 1.0, lead := Vector2.ZERO, contact := 0.0, flight := 0.0) -> void:
	var jet := _jets[index]
	var mat := jet.material as ShaderMaterial
	var axis := to - from
	var scale_px := clampf(get_viewport_rect().size.x / 720.0, 0.75, 2.0)
	var thickness := (148.0 if returning else 428.0) * scale_px * width
	var direction := axis.normalized()
	var viewport := get_viewport_rect().size
	var feet := _host._cam.unproject_position(_host._players[0].global_position)
	mat.set_shader_parameter("guard", viewport / (Vector2(34, 54) * scale_px))
	mat.set_shader_parameter("hero", (feet - Vector2.DOWN * 42 * scale_px) / viewport)
	mat.set_shader_parameter("aspect", clampf(axis.length() / (154.0 * scale_px), 0.66, 3.0))
	mat.set_shader_parameter("rise_dir", Vector2(-direction.y, -direction.x))
	mat.set_shader_parameter("source_angle", index * 3.73 + floorf(_cycle.elapsed / float(_cfg.cycle_sec)) * 1.27)
	mat.set_shader_parameter("power", pressure * smoothstep(0.0, 0.13 if returning else 0.074, front-tail))
	mat.set_shader_parameter("flight", flight)
	mat.set_shader_parameter("contact", contact)
	jet.rotation = axis.angle()
	jet.size = Vector2(maxf(1.0, axis.length() * (front - tail)), thickness)
	jet.position = from + axis * tail - Vector2.DOWN.rotated(jet.rotation) * thickness * 0.5
	mat.set_shader_parameter("hue", hue)
	var curve := direction.x - clampf(lead.dot(direction.orthogonal()) / (thickness * 0.36), -0.94, 0.94)
	if not returning and front > 0.0:
		_ignition = smoothstep(0.0,0.06,flight)*(1.0-smoothstep(0.06,0.37,flight))
		_shear(from,axis,thickness,curve,flight,front,pressure,index)
	mat.set_shader_parameter("bend", curve)
	mat.set_shader_parameter("returning", returning)
	mat.set_shader_parameter("span", Vector2(tail, front))
	mat.set_shader_parameter("clock", _cycle.elapsed)


## 바깥쪽에서 떨어져 나오는 불티가 매번 입 → 날아가는 머리 방향으로 흘러 속도를 보여 준다.
func _shear(origin: Vector2, axis: Vector2, width: float, bend: float, flight: float, front: float, strength: float, jet: int) -> void:
	var normal := Vector2(-axis.y,axis.x).normalized()
	var scale_px := clampf(get_viewport_rect().size.x/720.0,0.75,2.0)
	for i: int in 22:
		var seed := fposmod(i*0.618034+jet*0.29,1.0)
		var born := fposmod(i*0.2653+jet*0.16,0.85)
		var k := fposmod(flight-born,0.85)*(1.23+0.44*seed)
		if flight <= born or k >= minf(1.0,front):
			continue
		var side := -1.0 if i%2 == 0 else 1.0
		var spread := side*(0.16+0.19*seed)
		var offset := width*(k*spread-bend*0.148*k*(1.0-k))
		var p := origin+axis*k+normal*offset-Vector2.DOWN*24.0*k*k*scale_px
		var v := axis+normal*width*(spread-bend*0.148*(1.0-2.0*k))-Vector2.DOWN*48.0*k*scale_px
		var light := smoothstep(0.05,0.29,k)*(1.0-smoothstep(0.65,1.0,k))*smoothstep(0.0,0.13,front-k)
		_air.spark(p,v*(1.32/scale_px),scale_px,k,light*strength,seed)


func _cast(camera: Camera3D, heart: Vector2, impact: float) -> void:
	var t := _cycle.time
	var swipe := t - float(_cfg.sweep_sec)
	var sweeping := _cycle.phase > 1 and not _cycle.broken and t >= float(_cfg.fade_sec) and swipe < RaidKeeper.SWEEP_TAIL
	var hazard := _cycle.salvo.current
	_air.paint(self,clampf(get_viewport_rect().size.x/720.0,0.75,2.0))
	if hazard != null and hazard.kind == "meteor":
		var spit := t-hazard.at+RaidKeeper.METEOR_FLIGHT
		_ignition = smoothstep(-0.045,0.01,spit)*(1.0-smoothstep(0.01,0.15,spit))
	var casting := hazard != null or (t >= float(_cfg.lock_sec) and impact < RaidKeeper.BREATH_TAIL) or sweeping
	if casting and not _cycle.broken and _keeper.dragon.mouth > 0.03:
		if hazard == null or hazard.kind != "rake":
			_inhale(camera.unproject_position(_keeper.dragon.mouth_point()), _keeper.dragon.mouth)
	if impact >= 0.0 and impact < IMPACT_SEC:
		for mark: Vector3 in _keeper.breath_targets():
			_burst(camera.unproject_position(mark), EMBER, impact / IMPACT_SEC, 1.0)
	if sweeping and swipe >= 0.0:
		var origin := _keeper.sweep_target(-swipe)
		if swipe < IMPACT_SEC:
			_burst(camera.unproject_position(origin), EMBER, swipe / IMPACT_SEC, 1.06)
		_hissing_coals(camera, swipe)
	if _cycle.reflected and impact >= RaidKeeper.RETURN_HIT and impact < RaidKeeper.RETURN_HIT + IMPACT_SEC:
		_burst(heart, TONES[_cycle.first], (impact - RaidKeeper.RETURN_HIT) / IMPACT_SEC, 0.8)


## 불티는 각자 불길을 떠난 순간의 발사 위치를 유지한다.
func _hissing_coals(camera: Camera3D, age: float) -> void:
	var unit := clampf(get_viewport_rect().size.x / 720.0, 0.65, 2.0)
	var side := -1.0 if _cycle.first == 0 else 1.0
	var tips := PackedVector2Array()
	var colors := PackedColorArray()
	for i: int in 48:
		var birth := RaidKeeper.SWEEP_TRAVEL * (i + 0.5) / 48.0
		var seed := fposmod(i * 0.618034, 1.0)
		var life := (age - birth) / (0.28 + seed * 0.44)
		if life <= 0.0 or life >= 1.0:
			continue
		var start := camera.unproject_position(_keeper.sweep_target(birth - age))
		var speed := Vector2(side * (48.0 + 112.0 * cos(i * 8.72)), -58.0 - 146.0 * seed)
		var drift := 1.0 - exp(-2.8 * life)
		var at := start + unit * (speed * drift + Vector2.DOWN * 111.0 * life * life)
		var tangent := speed * (2.8 * (1.0 - drift)) + Vector2.DOWN * 222.0 * life
		tips.append(at)
		tips.append(at - tangent.limit_length(420.0) * 0.025 * unit)
		var light := sin(PI * sqrt(life)) * (1.0 - smoothstep(RaidKeeper.SWEEP_TRAVEL, RaidKeeper.SWEEP_TAIL, age))
		colors.append(Color(Color("fff7ae").lerp(Color("ff4812"), life), light))
	if not tips.is_empty():
		draw_multiline_colors(tips, colors, 1.6 * unit, true)


func _inhale(at: Vector2, strength: float) -> void:
	var t := _cycle.time
	var pulse := strength * (0.93 + 0.07 * sin(t * 22.0))
	var unit := clampf(get_viewport_rect().size.x / 720.0, 0.65, 2.0)
	_sprite(GLOW, at, 122.0 * pulse * unit, Color(EMBER,0.74))
	if _ignition > 0.0:
		_sprite(GLOW,at,149.0*unit,Color(1.0,0.63,0.16,0.65*_ignition))
		_sprite(SPARK,at,76.0*unit,Color(1.0,0.91,0.59,0.77*_ignition))
	if _jets[0].visible:
		_sprite(GLOW, at, 49.0 * unit * pulse, Color(1.0,0.93,0.64,0.88))
		return
	var wisps := PackedVector2Array()
	var colors := PackedColorArray()
	for i: int in 21:
		var sk := fposmod(i * 0.618, 1.0)
		var k := fposmod(t * (1.08 + 0.72 * sk) + i * 0.413, 1.0)
		var axis := Vector2.from_angle(i * 2.4 + k*k * 2.15)
		var point := at + axis * (8.0 + (91.0 + 35.0 * sk) * (1.0 - k)) * unit
		wisps.append(point)
		wisps.append(point + axis.rotated(-k * 1.1) * (4.0 + 16.0 * sk) * unit)
		colors.append(Color(1.0, 0.67 + 0.31 * k, 0.18 + 0.40 * k, strength * sin(k * PI)))
	draw_multiline_colors(wisps, colors, 3.3 * unit, true)
	_sprite(SPARK, at, 44.0 * pulse * unit, Color("fff2bb"))


## 길게 튄 불티가 다시 떨어지는 동안 판 위의 불고리는 바깥으로 퍼진다.
func _burst(at: Vector2, hue: Color, k: float, scale_factor: float) -> void:
	var fade := 1.0 - k
	var reach := scale_factor * clampf(get_viewport_rect().size.x/720.0,0.65,2.0)
	var bright := hue.lerp(Color.WHITE, 0.68)
	_sprite(GLOW, at, (190.0 + sqrt(k)*130.0) * reach, Color(hue, fade))
	_sprite(SPARK, at, 80.0 * fade * reach, Color(bright, 0.52*fade*fade))
	var tips := PackedVector2Array()
	var colors := PackedColorArray()
	for i: int in 36:
		var seed := fposmod(i*0.618,1.0)
		var age := (k - 0.14*seed) / (0.42 + fposmod(i*0.37,0.44))
		if age < 0.0 or age >= 1.0:
			continue
		var v := Vector2.from_angle(2.4*i+seed*0.41) * (64.0+105.0*seed)
		v.y = v.y*0.47 - 123.0
		var travel := (1.0-exp(-age*3.4))
		var speed := v*3.4*exp(-age*3.4)+Vector2.DOWN*290.0*age
		var shard := at + (v*travel+Vector2.DOWN*145.0*age*age)*reach
		tips.append(shard)
		tips.append(shard-speed.normalized()*(2.0+minf(12.0,speed.length()*0.026))*reach)
		colors.append(Color(bright.lerp(hue,age), sin(sqrt(age)*PI)*smoothstep(0.0,0.13,age)))
	if not tips.is_empty():
		draw_multiline(tips, Color(hue, fade*0.26*smoothstep(0.0,0.13,k)), 2.5*reach,true)
		draw_multiline_colors(tips, colors, 1.55*reach,true)


## 바닥에 비친 짧은 빛만. 재는 RaidDust, 돌과 불티는 RaidEntryFx 에서 한 번만 그린다.
func _contact_light(camera: Camera3D) -> void:
	var age := (1.0 - _quake) * QUAKE_SEC
	if age >= 0.18:
		return
	var stance := _keeper.dragon.footprint()
	var foot := _quake_at + _quake_at.direction_to(camera.global_position) * stance.y
	var flash := 1.0 - smoothstep(0.0, 0.18, age)
	for side: float in [-1.0, 1.0]:
		var claw := foot + camera.global_basis.x * (side * stance.x)
		var base := camera.unproject_position(claw)
		var unit := base.distance_to(camera.unproject_position(claw + Vector3.RIGHT))
		var spread := Vector2(4.5 + age * 8.0, 1.04) * unit
		draw_texture_rect(GLOW, Rect2(base - spread * 0.5, spread), false, Color(1.0, 0.45, 0.075, flash))
		_sprite(SPARK, base, unit * 1.25, Color(1.0, 0.85, 0.37, flash * flash))


func _cross(p: Vector2) -> void:
	for axis: Vector2 in [Vector2.UP, Vector2.RIGHT]:
		draw_line(p - axis * 7, p + axis * 7, Color("fff2b7"), 3.0, true)


func _target(at: Vector2, hero: Vector2, side: int) -> void:
	var active := side == _cycle.target()
	var pulse := 0.5 + 0.5 * sin(_cycle.time * 5.0)
	var hue: Color = TONES[side]
	if not active:
		hue = hue.darkened(0.36)
	var outward := Vector2.LEFT if side == 0 else Vector2.RIGHT
	var center := at + outward * (104.0 + (pulse * 6.0 if active else 0.0))
	center.x = clampf(center.x, 27.0, get_viewport_rect().size.x - 27.0)
	if active:
		var guide: bool = _cycle.index == 1 or _cycle.rounds.size() >= 2 and not _cycle.rounds[-1].success and not _cycle.rounds[-2].success
		if guide and _cycle.salvo.current == null and at.distance_to(hero) > 90.0:
			var direction := hero.direction_to(at)
			for n: int in range(1, clampi(int((hero.distance_to(at) - 28.0) / 36.0), 1, 12)):
				var mark := hero + direction * (n * 36.0 + pulse * 6.0)
				_arrow(mark, direction, hue, 7.0)
		_sprite(GLOW, center, 92, hue)
		_arrow(center - outward * 37, -outward, hue, 12)
	draw_circle(center, 22.0, INK, true, -1, true)
	draw_arc(center, 18.0, 0, TAU, 40, hue, 2.5, true)
	if _cycle.phase == 3:
		draw_string(ThemeDB.fallback_font, center + Vector2(-16, 9), "1" if side == _cycle.first else "2", HORIZONTAL_ALIGNMENT_CENTER, 32, 25, hue)
	elif side == 0:
		draw_circle(center, 11.0, hue, true, -1.0, true)
		draw_circle(center + Vector2(4, -4), 9.0, INK, true, -1.0, true)
		_sprite(SPARK, center + Vector2(6, -5), 18.0, hue)
	else:
		draw_circle(center, 6.7, hue, true, -1.0, true)
		for i: int in 8:
			var ray := Vector2.from_angle(i * PI * 0.25)
			draw_line(center + ray * 8.5, center + ray * 13.0, hue, 2.5, true)
	if _cycle.hold > 0.0 and active:
		draw_arc(center, 23.0, -PI * 0.5, TAU * _cycle.hold / float(_cfg.hold_sec) - PI * 0.5, 40, Color.WHITE, 5, true)


func _exit(at: Vector2, side: int) -> void:
	var cam := _host._cam
	var radial := _cycle.blast_radius()
	var goal := _cycle.pads[_cycle.target()] if _cycle.target() >= 0 else Vector2(_keeper.position.x, _keeper.position.z)
	var path := _cycle.pads[side].direction_to(goal)
	var edge := cam.unproject_position(_floor(_cycle.pads[side] + path * radial))
	var dir := at.direction_to(edge)
	var ahead := fmod(_cycle.time * 1.7, 1.0) * 15.0
	for i: int in 2:
		_arrow(edge + dir * (ahead - i * 19.0), dir, Color("fff4bc"), 14.0)


## 두 위험 원의 교점에서 바깥쪽을 가리킨다. 안쪽의 짧은 틈으로 잘못 유도하지 않는다.
func _double_exit(camera: Camera3D) -> void:
	var center := (_cycle.pads[0] + _cycle.pads[1]) * 0.5
	var normal := _cycle.pads[0].direction_to(_cycle.pads[1]).orthogonal()
	var reach := sqrt(maxf(0.0, _cycle.blast_radius() ** 2 - center.distance_squared_to(_cycle.pads[0])))
	var point := _host._players[0].global_position
	var feet := Vector2(point.x, point.z)
	if not _cycle.blast_hits(feet):
		return
	var sign_y := 1.0 if (feet-center).dot(normal) > 0.0 else -1.0
	var edge := camera.unproject_position(_floor(center + normal * sign_y * reach))
	var toward := camera.unproject_position(_floor(center)).direction_to(edge)
	for i: int in 2:
		_arrow(edge + toward * (8.0 + fmod(_cycle.time * 28.0, 17.0) + i * 18.0), toward, Color("93ffe3"), 12.0)


func _arrow(at: Vector2, dir: Vector2, tone: Color, span: float) -> void:
	var base := at - dir * span * 0.76
	var line := PackedVector2Array([base - dir.orthogonal() * span, at, base + dir.orthogonal() * span])
	draw_polyline(line, INK, 10.0, true)
	draw_polyline(line, tone, 5.0, true)


func _sprite(tex: Texture2D, at: Vector2, span: float, tone: Color) -> void:
	draw_texture_rect(tex, Rect2(at - Vector2.ONE * span * 0.5, Vector2.ONE * span), false, tone)
