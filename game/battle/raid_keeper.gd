## 기존 공격 경로에서만 피해를 받는 고정 표적. 닫혀 있는 동안 투사체를 흡수하지 않는다.
## 몸은 RaidDragon 이고, 회차 시계(RaidTimeline)의 시각을 몸짓 · 역린의 빛 · 숨으로 옮긴다. 등장 장면 동안(staged)은 RaidCinema 가 몸을 움직인다.
class_name RaidKeeper
extends Monster

const HUES: Array[Color] = [Color("3dffd9"), Color("ffd447"), Color("ff7b33")]
const HERALD_SEC := 1.5
## 예고와 판정은 회차 시계에 고정한다. 준비 중 목을 당겼다가 마지막에 짧게 분사한다.
const BREATH_LEAD := 0.36
const BREATH_TAIL := 0.34
const RETURN_HIT := 0.68
const SWEEP_LEAD := 0.39
const SWEEP_TRAVEL := 1.12
const SWEEP_TAIL := 1.49
const CROSS_LEAD := 0.34
const CROSS_TAIL := 0.32
const BRACE_LEAD := 0.41
const TURN_LEAD := 0.19
const METEOR_FLIGHT := 0.55
const CLAW_LEAD := 0.24
const FLINCH_SEC := 0.7
const SHADOW_ALPHA := 0.70
var cycle: RaidTimeline
var dragon: RaidDragon
var staged := false
var _flinch := 0.0
var _state := ""
var _stone := Vector3.ZERO
var _shadow_height := 0.0


func setup(layout: MapLayout, clock: RaidTimeline, loc: Vector2, world: Node3D) -> void:
	_layout = layout
	cycle = clock
	monster_id = str(clock.cfg.id)
	raid_priority = true
	max_hp = clock.total
	hp = max_hp
	hit_radius = float(GameDB.get_monster("golem_boss").radius)
	visual_height = float(clock.cfg.height)
	position = Vector3(loc.x, layout.height_at(loc), loc.y)
	var core: Vector2 = layout.nodes[layout.core_node]
	_stone = Vector3(core.x, layout.height_at(core) + 1.2, core.y)
	_shadow = Visuals.blob_shadow(visual_height * 1.43, 2.35, SHADOW_ALPHA)
	add_child(_shadow)
	dragon = RaidDragon.new()
	world.add_child(dragon)
	dragon.settle(position)
	dragon.tone(HUES[0])
	Events.boss_spawned.emit("golem_boss")


## 내려오는 동안은 넓고 옅게, 접지할 때만 지면의 발 그림자와 포개진다.
func entry_shadow(height_px: float) -> void:
	if _shadow_height == height_px:
		return
	_shadow_height = height_px
	var airborne := smoothstep(0.0, 910.0, height_px)
	var mat := _shadow.get_active_material(0) as StandardMaterial3D
	mat.albedo_color = Color(0, 0, 0, SHADOW_ALPHA * (1.0 - airborne))
	_shadow.scale = Vector3(1.0 + 0.44 * airborne, 1.0, 1.0 + 0.85 * airborne)


func strike() -> void:
	_flash = HIT_FLASH_SEC


## 숨이 날아가 닿는 자리: 확정한 발판들, 하나도 없거나 모자라면 수호석.
func breath_targets() -> Array[Vector3]:
	var marks: Array[Vector3] = []
	for side: int in cycle.locked:
		marks.append(_floor(cycle.pads[side]))
	if cycle.locked.size() < cycle.required():
		marks.append(_stone)
	return marks


## 마법진의 눈과 첫 착탄점을 한 곳으로 고정한다.
func sweep_origin() -> Vector2:
	return Vector2(position.x + (-3.85 if cycle.first == 0 else 3.85), position.z + 5.45)


## 입이 먼저 회전하고, 이미 뿜은 불은 한 박자 늦게 같은 호를 지나간다.
func sweep_target(lead := 0.0) -> Vector3:
	var age := cycle.time - float(cycle.cfg.sweep_sec) + lead
	var fan := smoothstep(0.0, SWEEP_TRAVEL, age)
	var side := -1.0 if cycle.first == 0 else 1.0
	return _floor(sweep_origin() + Vector2(side * 5.4 * fan, (2.2 - 4.6 * fan) * fan))


func sync() -> void:
	hp = cycle.hp
	_alive = cycle.open()
	if _alive != is_in_group(Foes.GROUP):
		if _alive:
			add_to_group(Foes.GROUP)
			Foes.changed()
		else:
			_leave_field()
	_shadow.visible = dragon.visible
	if not staged:
		_act()


func _floor(p: Vector2) -> Vector3:
	return Vector3(p.x, _layout.height_at(p), p.y)


func _act() -> void:
	var c := cycle.cfg
	var t := cycle.time
	var fade := float(c.fade_sec)
	var sweep := float(c.sweep_sec)
	var echo := float(c.echo_sec)
	var lock := float(c.lock_sec)
	var state := "perch"
	var heart := 0.0
	var mouth := 0.0
	var gaze := Vector3.INF
	var side := -1.0 if cycle.first == 0 else 1.0
	var turn := 0.0
	var brace := -INF
	var attack_mark := cycle.salvo.current
	if cycle.hp <= 0.0:
		state = "calm"
		heart = 0.35
	elif _flinch > 0.0:
		state = "crack" if _flinch > FLINCH_SEC * 0.45 else "stagger"
		turn = -side * sin(_flinch * TAU / FLINCH_SEC) * 0.64
		heart = 0.30 + 1.4 * _flinch / FLINCH_SEC
	elif cycle.broken:
		state = "calm" if t < float(c.cycle_sec) - 0.78 else "coil"
		turn = side * (0.43 + 0.09 * sin(t * 1.72))
		heart = 0.2
	elif cycle.open() and t >= echo + RETURN_HIT and t < echo + RETURN_HIT + 0.54:
		state = "stagger"
		turn = -side * 0.63
		heart = 1.0
	elif attack_mark != null and (t < lock or t >= echo):
		var wind := attack_mark.charge(t)
		var release := t - attack_mark.at
		var recoil := 1.0 - smoothstep(0.04, 0.58, release)
		heart = 1.0 if cycle.open() else 0.16 * wind
		mouth = smoothstep(0.15, 0.96, wind) * recoil
		if attack_mark.kind == "rake":
			var arm := "swipeL" if attack_mark.axis.y < 0.0 else "swipeR"
			state = "stalk" if wind < 0.29 else arm + "_up"
			if release >= -0.075:
				state = arm + "_down" if release < 0.42 else "recover"
			turn = signf(attack_mark.axis.y) * (0.68 - 1.48 * smoothstep(-CLAW_LEAD, 0.17, release)) * recoil
			mouth *= 0.24
		elif attack_mark.kind in ["nova", "ring"]:
			if attack_mark.kind == "nova":
				brace = release + 0.36
				state = "recover" if wind < 0.17 else "inhale"
				if release > -0.36:
					state = "recover" if release < -0.11 else "coil_fan"
			else:
				state = "coil" if wind < 0.38 else "recover"
				if release > -0.26:
					state = "herald"
			turn = side * 0.23 * sin(PI * wind)
		elif attack_mark.kind == "meteor":
			var spit := release + METEOR_FLIGHT
			brace = spit - 0.23
			state = "stalk" if wind < 0.11 else ("inhale" if spit < 0.23 else "recover")
			if spit > 0.57:
				state = "expose" if cycle.open() else "stalk"
			mouth = smoothstep(-0.56, 0.0, spit) * (1.0 - smoothstep(0.04, 0.38, spit))
			turn = clampf(attack_mark.origin.x * 0.13, -0.75, 0.75)
		else:
			gaze = _floor(attack_mark.origin)
			brace = release + CROSS_LEAD + BRACE_LEAD
			state = "inhale" if brace < 0.0 else "recover"
			if release >= -CROSS_LEAD - TURN_LEAD and release < CROSS_TAIL:
				state = "torrent" if absf(gaze.x) < 1.55 else "sweep"
	elif cycle.phase > 1 and t >= fade and t < sweep + SWEEP_TAIL + 0.27:
		brace = t - sweep + SWEEP_LEAD + BRACE_LEAD
		state = _windup(t - fade, t - sweep + SWEEP_LEAD, "sweep")
		if t >= sweep + SWEEP_TAIL:
			state = "recover"
		mouth = smoothstep(fade+0.3, sweep - SWEEP_LEAD, t) * (1.0 - smoothstep(sweep + SWEEP_TRAVEL, sweep + SWEEP_TAIL, t))
		gaze = sweep_target(0.16)
		heart = 0.45 if cycle.open() else 0.0
	elif t >= lock and t < echo + RETURN_HIT:
		var targets := breath_targets()
		var pose := "breath" if targets.size() == 1 and targets[0] != _stone else "torrent"
		brace = t - echo + BREATH_LEAD + BRACE_LEAD
		state = _windup(t - lock, t - echo + BREATH_LEAD, pose)
		if t >= echo + BREATH_TAIL:
			state = "recover"
		mouth = smoothstep(lock + 0.43, echo - BREATH_LEAD, t) * (1.0 - smoothstep(echo, echo + BREATH_TAIL, t))
		heart = 0.65 * smoothstep(lock, echo - BREATH_LEAD, t) * (1.0 - smoothstep(echo - BREATH_LEAD, echo, t))
		if cycle.open():
			heart = smoothstep(echo, echo + RETURN_HIT, t)
		gaze = targets[0] if pose == "breath" else _stone
	elif cycle.open():
		if t < fade:
			state = "expose"
			turn = 0.38 * sin((t - echo - 1.6) * 1.77) * side
		else:
			turn = 0.23 * side
		heart = 1.0 if t < fade else 0.45
	elif t >= echo:
		state = "stalk" if t < echo + 1.3 else "perch"
		mouth = 1.0 - smoothstep(echo, echo + 0.5, t)
		turn = 0.32 * sin(t * 1.66)
	elif t < HERALD_SEC:
		state = "herald"
		mouth = 0.7 * (1.0 - smoothstep(HERALD_SEC - 0.5, HERALD_SEC, t))
		turn = side * smoothstep(0.3, HERALD_SEC, t) * 0.48
	else:
		var pad := cycle.target()
		if pad == -1 and not cycle.locked.is_empty():
			pad = cycle.locked[-1]
		var pace := sin((t - float(c.activate_sec)) * 1.48)
		turn = (0.5 + 0.18 * pace) * (-1.0 if pad == 0 else 1.0)
		if pace > 0.35:
			state = "stalk"
	if state != _state:
		dragon.act(state)
		if state == "herald" and cycle.index > 1 and t < HERALD_SEC and attack_mark == null:
			Sfx.play("raid_roar", dragon.global_position)
		elif state in ["breath", "torrent"] and t >= lock and t < echo:
			Sfx.play("raid_breath", dragon.global_position)
		_state = state
	dragon.heart = heart
	dragon.brace = smoothstep(-0.43, 0.0, brace) if state == "inhale" else 0.0
	dragon.mouth = mouth
	dragon.calm = 1.0 if cycle.hp <= 0.0 else 0.0
	dragon.tone(HUES[clampi(cycle.phase - 1, 0, HUES.size() - 1)])
	if is_finite(gaze.x):
		dragon.watch(gaze)
	else:
		dragon.look = turn


## 낮은 자세에서 바로 발사 컷으로 건너뛰지 않고 펼친 어깨와 열린 턱을 한 박자씩 거친다.
func _windup(since: float, release: float, firing: String) -> String:
	if since < 0.46:
		return "coil"
	if since < 0.62:
		return "recover"
	if release < -BRACE_LEAD:
		return "inhale"
	if release < -TURN_LEAD:
		return "recover"
	return firing


func impact_point() -> Vector3:
	return dragon.heart_point()


func take_damage(amount: float, source: Node = null, crit := false,
		hue := Color.TRANSPARENT, center := Vector3.INF, impact := 1.0, _nature := &"", _edge := 1.0) -> void:
	var dealt := cycle.hit(amount)
	if dealt <= 0.0:
		return
	hp = cycle.hp
	Events.monster_hit.emit(global_position, dealt, crit, 1.0)
	_react_to_hit(source, crit, hue, center, impact)
	if source is Projectile:
		dragon.recoil_from_hit(source._dir, source.power)
	elif source is Player:
		dragon.recoil_from_hit(global_position - source.global_position, maxf(0.6, impact))
	_flash = HIT_FLASH_SEC
	if cycle.broken:
		_flinch = FLINCH_SEC
		sync()
		Sfx.play("raid_shell", global_position)


func apply_slow(_ratio: float, _sec: float) -> void:
	pass


func react_frost(_center: Vector3, _hue: Color) -> void:
	pass


func _physics_process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta)
	_flinch = maxf(0.0, _flinch - delta)
	dragon.hit = _flash / HIT_FLASH_SEC
	if not staged:
		dragon.advance(delta)
