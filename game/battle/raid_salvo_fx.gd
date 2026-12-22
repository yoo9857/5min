## 전장 바닥에 예고와 잔열 한 겹을, 그 위에 떨어지는 불씨와 발톱을 한 묶음으로 그린다.
extends Node2D

const Salvo := preload("res://game/battle/raid_salvo.gd")
const GLINT := preload("res://art/gacha/spark_star.png")
const GLOW := preload("res://art/gacha/spark_dot.png")
const CROWN_STEPS := 24
const UPDRAFTS := 44
const CAPACITY := UPDRAFTS + 24
var _ground := MeshInstance3D.new()
var _heat := ShaderMaterial.new()
var _fire := MultiMeshInstance2D.new()
var _embers := preload("res://game/battle/raid_embers.gd").new()
var _arc := preload("res://game/battle/raid_fire_arc.gd").new()
var _flare := ShaderMaterial.new()
var _batch := MultiMesh.new()
var _count := 0
var _battle: Battle
var _cam: Camera3D
var _cycle: RaidTimeline
var _mark: Salvo.Strike
var _sec := 0.0
var _scale := 1.0
var _release := Vector3.INF
var _arc_start := Vector3.INF
var _arc_end := Vector3.INF


func setup(host: Battle, cycle: RaidTimeline, floor_mesh: Mesh, volume: ImageTexture3D) -> void:
	_battle = host
	_cam = host._cam
	_cycle = cycle
	_heat.shader = preload("res://game/battle/raid_salvo.gdshader")
	_heat.render_priority = 2
	_heat.set_shader_parameter("lattice", NoiseLattice.texture())
	_heat.set_shader_parameter("sigil", RaidArena.SIGIL)
	_heat.set_shader_parameter("flow_field", volume)
	_ground.mesh = floor_mesh
	_ground.material_override = _heat
	_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host._world.add_child(_ground)
	_flare.shader = preload("res://game/battle/raid_flames.gdshader")
	_flare.set_shader_parameter("lattice", NoiseLattice.texture())
	_flare.set_shader_parameter("flow_field", volume)
	_batch.transform_format = MultiMesh.TRANSFORM_2D
	_batch.use_custom_data = true
	_batch.mesh = QuadMesh.new()
	_batch.instance_count = CAPACITY
	_batch.visible_instance_count = 0
	_fire.multimesh = _batch
	_fire.material = _flare
	_fire.show_behind_parent = true
	add_child(_fire)
	visibility_changed.connect(_hide_ground)


func _hide_ground() -> void:
	if not is_visible_in_tree():
		_ground.hide()


func refresh(staged: bool, warm: bool) -> void:
	var s := _cycle.salvo.current if not staged else null
	_ground.visible = s != null or warm
	_count = 0
	if _embers.clear():
		queue_redraw()
	if s != _mark:
		_mark = s
		_release = Vector3.INF
		_arc_start = Vector3.INF
		_arc_end = Vector3.INF
		queue_redraw()
		if s != null:
			_heat.set_shader_parameter("center", s.origin)
			_heat.set_shader_parameter("axis", s.axis)
			_heat.set_shader_parameter("pattern", s.shape)
			_heat.set_shader_parameter("width", s.width)
			_heat.set_shader_parameter("spacing", s.spacing)
	var impact := _cycle.time - float(_cycle.cfg.echo_sec)
	var swipe := _cycle.time - float(_cycle.cfg.sweep_sec)
	var landing := not staged and impact >= 0.0 and impact < 0.78
	var sweeping := not staged and _cycle.phase > 1 and not _cycle.broken and swipe >= 0.0 and swipe < RaidArena.BURN_SEC
	if s != null or landing or sweeping:
		_scale = clampf(get_viewport_rect().size.x / 720.0, 0.65, 2.0)
		_flare.set_shader_parameter("clock", _cycle.elapsed)
		var viewport := get_viewport_rect().size
		var feet := _cam.unproject_position(_battle._players[0].global_position)
		_flare.set_shader_parameter("hero", (feet - Vector2.DOWN * 43.0 * _scale) / viewport)
		_flare.set_shader_parameter("protect", viewport / (Vector2(34.0, 55.0) * _scale))
	if s != null:
		_sec = _cycle.time - s.at
		_heat.set_shader_parameter("age", _sec)
		_heat.set_shader_parameter("charge", s.charge(_cycle.time))
		_heat.set_shader_parameter("clock", _cycle.elapsed)
		_heat.set_shader_parameter("strength", smoothstep(0.0, 0.1, s.lead + _sec))
		match s.shape:
			Salvo.Shape.METEOR:
				_meteors(s)
			Salvo.Shape.RAKE, Salvo.Shape.CROSS:
				_slashes(s)
			_:
				_crown(s)
		queue_redraw()
	elif landing:
		for point: Vector3 in _battle.raid.keeper.breath_targets():
			_splash(_cam.unproject_position(point), impact / 0.78, 1.0)
		for side: int in _cycle.locked:
			_pad_fan(side,impact)
		queue_redraw()
	elif sweeping:
		_sweep(swipe)
		queue_redraw()
	elif warm:
		_heat.set_shader_parameter("strength", 0.0)
		_add(1, Vector2.ONE, Vector2.ONE, 0.0, 0.0, 0.0, 0.0)
	_batch.visible_instance_count = _count


func _add(kind: int, at: Vector2, span: Vector2, angle: float, k: float, seed: float, power: float) -> void:
	var side := Vector2.from_angle(angle)
	_batch.set_instance_transform_2d(_count, Transform2D(side * span.x, Vector2(-side.y, side.x) * span.y, at))
	_batch.set_instance_custom_data(_count, Color(kind, k, seed, power))
	_count += 1


func _project(p: Vector2) -> Vector2:
	return _cam.unproject_position(Vector3(p.x, _battle._layout.height_at(p) + 0.08, p.y))


## 불길이 지나간 자리에 잠깐씩 불꽃이 선다. 타격 순간과 같은 궤도를 과거 시각에 다시 투영한다.
func _sweep(age: float) -> void:
	var keeper := _battle.raid.keeper
	var sign_x := -1.0 if _cycle.first == 0 else 1.0
	_updrafts(keeper.sweep_origin(), sign_x, age / RaidArena.BURN_SEC)
	if age >= RaidKeeper.SWEEP_TAIL:
		return
	var decay := smoothstep(RaidKeeper.SWEEP_TRAVEL, RaidKeeper.SWEEP_TAIL, age)
	var head := _cam.unproject_position(keeper.sweep_target())
	var life := age / RaidKeeper.SWEEP_TAIL
	if age < 0.78:
		_splash(_cam.unproject_position(keeper.sweep_target(-age)),age/0.78,1.0)
	for i: int in 9:
		var born := RaidKeeper.SWEEP_TRAVEL * i / 9.0
		var k := (age-born)/0.64
		if k < 0.0 or k >= 1.0:
			continue
		var place := _cam.unproject_position(keeper.sweep_target(born-age))
		var size := Vector2(151.0,160.0+34.0*cos(i*2.4)) * _scale
		var rise := 1.0-pow(1.0-k,2.0)
		var at := place + Vector2(sign_x*(8.0+13.0*rise),-27.0-36.0*rise)*_scale
		_add(1,at,size,sign_x*(0.75-0.65*rise),k*0.83,i*0.36,sin(PI*k)*(1.0-decay))
	var energy := (1.0-decay)*smoothstep(0.0,0.08,age)
	for i: int in 3:
		var angle := (i-1)*1.15+sign_x*0.28
		var span := Vector2(144,126+24.0*sin(life*14.0+i))*_scale
		_add(1,head-Vector2.DOWN.rotated(angle)*span.y*0.35,span,angle,0.12+life*0.26,0.17+i*0.4,energy)


## 바닥의 열파가 각 지점을 통과하면 잔불이 일어선다. 좌우 모두 안전선 안에서 폭을 제한한다.
func _updrafts(origin: Vector2, side: float, age: float) -> void:
	var gap := _cycle.sweep_gap()
	var bounds := _battle._layout.move_bounds()
	var far := bounds.end.x
	var depth := minf(bounds.end.y, origin.y + 12.0)
	for i: int in UPDRAFTS:
		var seed := fposmod(0.618034*i+0.29,1.0)
		var x := lerpf(gap+0.95, far-0.48, seed)
		var p := Vector2(x*side, lerpf(origin.y-3.75,depth,(i+0.5)/UPDRAFTS))
		var d := origin.distance_to(p)
		var arrival := d*(RaidArena.WAVE_DELAY.x+RaidArena.WAVE_DELAY.y*d)
		var k := (age-arrival-0.012) / (0.36+0.24*fposmod(i*0.384,1.0))
		if k <= 0.0 or k >= 1.0:
			continue
		var jet := sin(PI*sqrt(k))
		var rise := smoothstep(0.02,0.73,k)
		var height := (96.0+81.0*fposmod(i*0.847,1.0))*(0.45+0.60*jet)
		var spread := minf(133.0+37.0*rise,(x-gap)*68.0)
		var aim := clampf((p.x-origin.x)*0.11,-0.61,0.61)*(1.0-rise)+0.10*sin(7.0*k+i)
		var foot := _project(p)
		var size := Vector2(spread,height)*_scale
		var lift := Vector2.UP.rotated(aim)*size.y*(0.30+0.14*rise)
		var strength := (1.0-smoothstep(0.67,0.96,age))*jet
		_add(1,foot+lift,size,aim,0.20+0.64*k,seed,0.66*strength)
		_embers.spray(foot,k,3,seed*31.0,_scale*0.53,Vector2(aim*88.0,-52.0))


## 판정이 있는 종판에서만 외곽에 불이 붙는다. 되울림이 올라오는 가운데 통로는 비워 둔다.
func _pad_fan(side: int, age: float) -> void:
	var center := _cycle.pads[side]
	var radius := _cycle.blast_radius()
	for i: int in 13:
		var seed := fposmod(0.618034*i+0.31*side,1.0)
		var ray := Vector2.from_angle(TAU*(i+0.24*seed)/13.0)
		var k := (age-0.105-0.116*seed)/(0.39+0.15*fposmod(i*0.722,1.0))
		if k <= 0.0 or k >= 1.0:
			continue
		var spot := center+ray*radius*(0.62+0.17*seed)
		if _cycle.locked.size() == 2 and absf(spot.x) < 0.93:
			continue
		var foot := _project(spot)
		var weight := 0.72+0.28*ray.y
		var roll := sin(PI*sqrt(k))
		var reach := Vector2(94.0+37.0*seed, (90.0+66.0*seed)*(0.46+0.59*roll))*_scale
		var lean := ray.x*(0.72-0.61*k)
		var drift := ray*(k-0.44)*41.0*_scale
		var lift := Vector2.UP.rotated(lean)*reach.y*(0.27+0.13*k)
		_add(1,foot+lift+drift,reach,lean,0.11+0.71*k,seed,roll*weight)
		_embers.spray(foot,k,4,seed*19.7,_scale*0.54,ray*60.0)


## 첫 분출은 지면을 따라 좌우로 흐르고, 한 박자 늦게 가벼운 불혀가 위로 말려 오른다.
func _splash(foot: Vector2, age: float, weight: float) -> void:
	var unit := _scale * weight
	for side: int in [-1,1]:
		var smoke := smoothstep(0.03,0.48,age)
		var drift := Vector2(side * (29.0+94.0*smoke), 6.0-106.0*age)
		var spread := Vector2(151, 191) * (0.68+0.55*smoke)
		_add(3, foot + drift * unit, spread * unit, side*0.31, age, side*0.31, smoke)
	for i: int in 10:
		var side := -1.0 if i % 2 == 0 else 1.0
		var seed := fposmod(i * 0.618, 1.0)
		var roll := i >= 4
		var delay := 0.10 + 0.16 * seed if roll else 0.015 * i
		var life := clampf((age - delay) / (0.68 if roll else 0.54), 0.0, 1.0)
		if life <= 0.0 or life >= 1.0:
			continue
		var fan := 1.0 - pow(1.0 - life, 3.0)
		var at := foot + Vector2(side * (6.0 + fan * (43.0 + 55.0 * seed)), 13.0 - 24.0 * seed) * unit
		var angle := side * ((0.29 + seed * 0.35) * (1.0 - life) if roll else 1.23 - 0.41 * life)
		var height := (98.0 + 60.0 * seed) * sin(PI * sqrt(life)) * unit
		var span := Vector2((90.0 + 38.0 * seed) * unit, height)
		_add(1, at - Vector2.DOWN.rotated(angle) * height * 0.41, span, angle, life, seed, 1.0-smoothstep(0.14,0.86,life))


## 낙진은 수직에 가깝게 낙하하고, 입에서 발사한 불덩이는 정점을 돌아 표식으로 내려간다.
func _flight_point(k: float, foot: Vector2, rain: bool) -> Vector2:
	if rain:
		return foot-Vector2.DOWN.rotated(-0.22)*(525.0*_scale*(1.0-k*k))
	return _arc.sample(k)


func _flight_velocity(k: float, foot: Vector2, rain: bool) -> Vector2:
	var a := maxf(0.0,k-0.018)
	var b := minf(1.0,k+0.018)
	return (_flight_point(b,foot,rain)-_flight_point(a,foot,rain))/(b-a)


## 지나온 호를 따라 불꽃을 남긴다. 가장 높은 지점에서도 꼬리가 머리와 함께 돌아서지 않는다.
func _wake(k: float, seed: float, force: float) -> void:
	for j: int in range(7,0,-1):
		var lag := 0.030*j
		if k <= lag:
			continue
		var life := lag/0.24
		var p := _arc.sample(k-lag)
		var heading := (_arc.sample(k-lag+0.025)-p).normalized()
		var scale_px := _scale*(0.44+0.56*smoothstep(0.0,0.58,k-lag))
		var span := Vector2(93.0,132.0)*scale_px*(1.0-0.53*life)
		var at := p-heading*span.y*0.21-Vector2.DOWN*life*life*15.0*_scale
		var weight := (1.0-life)*smoothstep(0.0,0.09,k-lag)*force
		_add(1,at,span,heading.angle()-PI*0.5,life,seed+0.38*j,weight*0.81)


func _comet(foot: Vector2, k: float, seed: float, rain: bool, weight: float) -> void:
	var p := _flight_point(k,foot,rain)
	var velocity := _flight_velocity(k,foot,rain)
	var direction := velocity.normalized()
	var stretch := smoothstep(0.0,1160.0,velocity.length()/_scale)
	var length_px := 174.0+177.0*stretch
	var width_px := 144.0+23.0*stretch
	var force := smoothstep(0.0,0.063,k)*(1.0-smoothstep(0.0,0.065,_sec))
	if not rain:
		_wake(k,seed,force)
		var wake := p-_arc.sample(k-0.12)
		direction = velocity.normalized().lerp(wake.normalized(),0.72).normalized()
		length_px = 165.0+clampf(wake.length()/_scale*1.46,0.0,157.0)
		width_px = 106.0+24.0*stretch
	var size := Vector2(width_px,length_px)*weight*_scale*(0.54+0.46*smoothstep(0.0,0.67,k))
	_add(0,p-direction*size.y*0.34,size,direction.angle()-PI*0.5,k,seed,force)
	for j: int in 14:
		var trail := fposmod(0.618*j+seed,1.0)
		var born := floorf(k*5.0-trail)
		var t := (born+trail)*0.2
		if t <= 0.0 or t >= 1.0:
			continue
		var life := (k-t)*5.0
		var initial := _flight_point(t,foot,rain)
		var vel := _flight_velocity(t,foot,rain)*0.067
		var spread := Vector2.from_angle(2.4*j+born)*weight*_scale*(19.0+47.0*trail)
		var shift := (vel+spread)*(1.0-exp(-2.4*life))
		var tang := (vel+spread-shift)*3.0+Vector2.DOWN*82.0*life*_scale
		var pos := initial+shift+Vector2.DOWN*41.0*life*life*_scale
		var flicker := smoothstep(0.0,0.11,life)*(1.0-smoothstep(0.45,1.0,life))
		var clear := smoothstep(0.16,0.33,pos.distance_to(p)/size.x)
		_embers.spark(pos,tang/_scale,_scale,life,flicker*force*clear,trail)


func _meteors(s: Salvo.Strike) -> void:
	var rain := s.kind == "cinder"
	var flight := 0.79 if rain else RaidKeeper.METEOR_FLIGHT
	if _sec < -flight:
		return
	if not rain and not is_finite(_release.x):
		_release = _battle.raid.keeper.dragon.mouth_point()
	var factor := 0.74 if rain else 1.0
	for lane: int in range(-1, 2):
		if lane != 0 and s.spacing == 0.0:
			continue
		var target := s.origin + s.axis * (lane * s.spacing)
		var foot := _project(target)
		var seed := 0.53 + lane * 0.39
		_embers.spray(foot,_sec/Salvo.TAIL,28 if s.spacing > 0.0 else 43,seed*43.0,_scale*factor)
		if _sec < 0.065:
			var k := clampf(1.0 + _sec / flight, 0.0, 1.0)
			if not rain:
				var side := -1.0 if target.x < _release.x else 1.0
				_arc.aim(_cam.unproject_position(_release),foot,lane,_scale,side,s.spacing > 0.0)
			_comet(foot,k,seed,rain,factor)
		if _sec < 0.0:
			continue
		var age := _sec / Salvo.TAIL
		for j: int in range(-2, 3):
			var reach := sqrt(age)
			var size := Vector2(125.0, 188.0 - 34.0 * absf(j)) * _scale * factor
			size.y *= 0.48 + 0.62 * sin(PI * sqrt(age))
			var at := foot + Vector2(j * 43.0 * reach, 13.0 - 18.0 * reach) * factor * _scale
			var angle := 0.43 * j
			_add(1, at - Vector2.DOWN.rotated(angle) * size.y * 0.41, size, angle, age, seed+j, 1.0-smoothstep(0.21, 0.91, age))


func _slashes(s: Salvo.Strike) -> void:
	if s.shape == Salvo.Shape.RAKE and _sec < 0.18:
		var claw := _battle.raid.keeper.dragon.claw_point()
		if _sec < -0.08:
			_arc_start = claw
		else:
			_arc_end = claw
	if _sec < -0.07 or _sec > 0.60:
		return
	var perpendicular := Vector2(-s.axis.y, s.axis.x)
	var cross := s.shape == Salvo.Shape.CROSS
	for i: int in (2 if cross else 3):
		var axis := s.axis if cross and i == 1 else perpendicular
		var point := s.origin if cross else s.origin + s.axis * ((i - 1) * s.spacing)
		var extent := _battle._layout.move_bounds().grow(-0.12)
		var a := _project(_edge(point, -axis, extent))
		var b := _project(_edge(point, axis, extent))
		var k := clampf(_sec / 0.55 if cross else (_sec + 0.07 - 0.021 * i) / 0.46, 0.0, 1.0)
		if k > 0.0 and k < 1.0:
			var fade := 1.0-smoothstep(0.18, 0.93, k)
			if cross:
				var middle := _project(point)
				for end: Vector2 in [a,b]:
					var length_px := middle.distance_to(end)
					_add(2,(middle+end)*0.5,Vector2(142.0*_scale,length_px),(end-middle).angle()-PI*0.5,k,i*0.41,fade)
			else:
				_add(2,(a+b)*0.5,Vector2(91.0*_scale,a.distance_to(b)),(b-a).angle()-PI*0.5,k,i*0.41,fade)
		for j: int in (9 if cross else 5):
			var shift := (j-4.0)*2.55 if cross else (j-2.0)*2.8
			var delay := absf(shift)*0.011 if cross else 0.018*j
			var time := clampf((_sec-delay)/0.48,0.0,1.0)
			if time <= 0.0 or time >= 1.0:
				continue
			var site := point + axis * shift
			if not extent.has_point(site):
				continue
			var at := _project(site)
			_embers.spray(at,time,6,3.57*i+7.88*j,_scale*0.61)
			var height := (68.0 if not cross else 144.0) * _scale * (0.44 + 0.61 * sin(PI * sqrt(time)))
			var tilt := axis.x*signf(shift)*0.50 if cross else 0.18
			var jet := Vector2.UP.rotated(tilt)*height*0.37
			_add(1,at+jet,Vector2((116.0 if cross else 86.0)*_scale,height),tilt,time,i+j*0.51,(1.0-time)*smoothstep(0.0,0.09,time))


## 화면 위 용이나 바위 너머까지 칼날이 뻗지 않도록 실제 공격 가능한 바닥의 끝에서 거둔다.
func _edge(point: Vector2, axis: Vector2, bounds: Rect2) -> Vector2:
	var far := 12.0
	for j: int in 2:
		if absf(axis[j]) > 0.001:
			var end := bounds.end[j] if axis[j] > 0.0 else bounds.position[j]
			far = minf(far, (end-point[j])/axis[j])
	return point + axis * maxf(far, 0.0)


func _crown(s: Salvo.Strike) -> void:
	if _sec < 0.0:
		return
	var k := minf(1.0, _sec / Salvo.TAIL)
	var inward := s.shape == Salvo.Shape.RING
	var reach := 1.0 - pow(1.0 - k, 3.0)
	var radius := lerpf(s.spacing if inward else 0.4, s.width, reach)
	for i: int in CROWN_STEPS:
		var direction := Vector2.from_angle(TAU * i / CROWN_STEPS)
		if direction.y < -0.18:
			continue
		var at := _project(s.origin + direction * radius)
		var born := fposmod(i*0.38196,1.0)*0.39
		var front := 1.0-pow(1.0-born,3.0)
		var root := lerpf(s.spacing if inward else 0.4, s.width, front)
		var anchor := _project(s.origin+direction*root)
		_embers.spray(anchor,(k-born)/(1.0-born),5,i*9.315,_scale*0.75,direction*(-64.0 if inward else 64.0))
		var height := (150.0 + 39.0*sin(i*43.5)) * _scale * (0.34 + 0.65 * sin(PI*sqrt(k)))
		var span := Vector2(112.0*_scale, height)
		var lean := direction.x * (-0.46 if inward else 0.46)
		_add(1, at - Vector2.DOWN.rotated(lean) * height * 0.38, span, lean, k, i*0.271, 0.9*(1.0-smoothstep(0.3, 0.95, k)))


func _draw() -> void:
	_embers.paint(self,_scale)
	if _mark == null:
		return
	if _mark.shape == Salvo.Shape.RAKE:
		_claws()
	var origin := _project(_mark.origin)
	if _sec < 0.0:
		var feet := _battle._players[0].global_position
		if _mark.contains(Vector2(feet.x, feet.z)):
			_alarm(_cam.unproject_position(feet))
		return
	if _mark.shape == Salvo.Shape.RING:
		origin = _cam.unproject_position(_battle.raid.keeper.dragon.heart_point())
	var k := clampf(_sec / Salvo.TAIL, 0.0, 1.0)
	var fade := 1.0 - k
	var flare := 1.0 - smoothstep(0.0, 0.35, k)
	var span := Vector2(242, 162) * _scale * (1.0 + 0.69 * k)
	draw_texture_rect(GLOW, Rect2(origin-span*0.5, span), false, Color(1.0, 0.51, 0.08, fade))
	span = Vector2(190, 144) * _scale * flare
	draw_texture_rect(GLINT, Rect2(origin-span*0.5, span), false, Color(1.0, 0.99, 0.74, flare))


## 치켜든 발톱에서 내리친 자리까지 휘어진 궤적을 그린다. 회피 판정은 바닥 표식 세 줄에서만 일어난다.
func _claws() -> void:
	if not _arc_start.is_finite() or _sec > 0.30:
		return
	var start := _cam.unproject_position(_arc_start)
	var lit := smoothstep(-0.79,-0.14,_sec) * (1.0 - smoothstep(-0.08,0.08,_sec))
	var span := Vector2(81,81) * _scale * lit
	draw_texture_rect(GLOW, Rect2(start-span*0.5,span), false, Color(1.0,0.38,0.06,lit))
	draw_texture_rect(GLINT, Rect2(start-span*0.29,span*0.58), false, Color(1,0.96,0.65,lit))
	if not _arc_end.is_finite():
		return
	var side := signf(_mark.axis.y)
	var end := _cam.unproject_position(_arc_end)
	var move := start.distance_to(end)
	if move < 9.0:
		return
	var bend := (start+end)*0.5 + Vector2(side * 0.34, -0.09)*move
	var fade := 1.0 - smoothstep(0.03,0.30,_sec)
	if fade < 0.05 or move * fade < 12.0:
		return
	for i: int in range(-1,2):
		var rim := PackedVector2Array()
		var edge := PackedVector2Array()
		var hot := PackedColorArray()
		for sample: int in 17:
			var step := sample/16.0
			var u := lerpf(1.0-fade,1.0,step)
			var p := start.lerp(bend,u).lerp(bend.lerp(end,u),u)
			var tangent := (bend-start).lerp(end-bend,u).normalized()
			var tip := p + tangent.orthogonal() * (i * (13.0 + 18.0*u)) * _scale
			var reach := sin(PI*step) * smoothstep(0.0,0.46,step)
			var half := tangent.orthogonal() * (0.1 + 9.0*reach) * _scale * fade
			rim.append(tip + half)
			rim.insert(0, tip - half)
			edge.append(tip + half*0.51)
			edge.insert(0, tip - half*0.16)
			hot.append(Color(1.0,0.4+0.5*u,0.12,u*fade))
			hot.insert(0, Color(1.0,0.12,0.015,reach*fade*0.62))
		draw_polygon(rim, hot)
		draw_colored_polygon(edge, Color(1,0.96,0.71,fade))


## 타워나 수관이 경계선을 가려도 발 중심이 위험하면 양쪽에 표식이 남는다.
func _alarm(at: Vector2) -> void:
	var progress := _mark.charge(_cycle.time)
	var pulse := sin(_cycle.time * 12.0)
	var reach := (49.0 + pulse * 2.8 - 6.0 * progress) * _scale
	for side: int in [-1, 1]:
		var tip := at + Vector2(side * reach, -7)
		var wedge := PackedVector2Array([tip + Vector2(side * 10, -10), tip, tip + Vector2(side * 10, 10)])
		draw_polyline(wedge, Color("4e0b1b"), 8.0*_scale, true)
		draw_polyline(wedge, Color("ff6130").lerp(Color("fff199"),progress), 4.0*_scale, true)
