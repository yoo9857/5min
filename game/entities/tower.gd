## 방어 타워. 능력치는 UpgradeSystem.tower_stats(기본값 + 보급 카드)로 받고, 카드를 고를 때마다 apply_stats 로 갱신된다.
## 공격 방식(stats.attack, towers.csv): single 가장 가까운 적 / splash 맞은 적 주변 범위 피해 / beam 같은 적을 계속 쏘면
## ramp 씩 피해 증가(최대 beam_max_mult 배) / slow 범위 안 적 둔화 / heal 범위 안 용사·마법진 회복.
## damage 가 있으면 사거리 안 가장 가까운 몬스터 + 연쇄(extra_targets) 만큼 다음 가까운 몬스터를 친다.
## 폭발(splash): 맞은 적 주변 splash 칸 안의 다른 적에게 splash_ratio 만큼. 치명(crit_chance): crit_mult 배 피해.
## slow_ratio 가 있으면 사거리 안 전부를 느리게 한다. 룬 수만큼 타워 위에 룬 구슬이 돈다.
class_name Tower
extends Node3D

const RUNE_COLOR := Color(0.75, 0.45, 1.0)
const COVERAGE_SEC := 1.15
const RUNE_ORBIT := 0.6
## 타워 그림이 없을 때의 캡슐 높이 기준 (그림이 있으면 visual.tower_height)
const RUNE_HEIGHT := 2.1
const SPRITE_PREFIX := "tower_"
const RUNE_SPIN := 1.6
const HIT_SEC := 0.12
const BURST_SEC := 0.25
const SHOT_FX := preload("res://game/entities/tower_shot.gdshader")
const GROUND := preload("res://game/entities/tower_ground.gd")
const SHOT_FROM_RATIO := 0.78
const HIT_HEIGHT_RATIO := 0.46
const HEAL_PULSE_SEC := 0.4

var tower_id: String = ""
var stats: Dictionary = {}
var _cd: float = 0.0
var _scan_left := 0.0
var _color := Color.ORANGE
var _aura: BuildGhost
var _coverage_left := 0.0
var _comparing := false
var _hits: Array[MeshInstance3D] = []
var _hit_t: float = 0.0
var _bursts: Array[MeshInstance3D] = []
var _burst_t: float = 0.0
var _runes: Array[MeshInstance3D] = []
var _rune_pivot: Node3D
var _rng := RandomNumberGenerator.new()
var _beam_target: Monster
var _beam_hits := 0
var _pull := 0.0
## 타워 꼭대기 높이 (룬 구슬·레이저가 나가는 곳)
var _top := RUNE_HEIGHT
## 조립형 히어로 타워면 부품 그림 (무기가 8방향으로 몬스터를 본다)
var _craft: TowerArt
## 기본 타워 그림 (attack 애니메이션이 있으면 발포할 때 재생)
var _sprite: SpriteVisual
## 기본 타워의 장치 동작 · 투사체 · 지면 연출
var _fire_fx: TowerFireFx


func setup(def: Dictionary, p_stats: Dictionary, layout: MapLayout = null, canopy := Vector4.ZERO) -> void:
	var behind_tree := canopy.w > 0.0
	tower_id = def.get("id", "")
	add_to_group("towers")
	_color = Visuals.parse_color(def.get("color"), Color.ORANGE)
	var height := float(GameDB.bal("visual.tower_height", RUNE_HEIGHT))
	var art: Node3D = null
	if def.get("parts") is Dictionary and TowerArt.total_height(def["parts"]) > 0.0:
		height = float(GameDB.bal("visual.hero_tower_height", height))
		_craft = TowerArt.new()
		add_child(_craft)
		_craft.pull = float(GameDB.bal("visual.billboard_pull", 0.0))
		_craft.build(def["parts"], height, behind_tree)
		_craft.play_build()
		art = _craft
	if art == null:
		_sprite = SpriteVisual.create(SPRITE_PREFIX + tower_id, height)
		art = _sprite
		if _sprite != null:
			add_child(_sprite)
	var shadow_order := Visuals.REAR_TOWER_PRIORITY - 1 if behind_tree else -1
	if _sprite != null:
		add_child(GROUND.shadow(tower_id, height, position, layout, shadow_order))
	elif art != null:
		add_child(Visuals.blob_shadow(1.4, 0.7, 0.45, shadow_order))
	else:
		add_child(Visuals.capsule(0.45, 1.8, _color))
		height = RUNE_HEIGHT
	_top = height
	_rune_pivot = Node3D.new()
	_rune_pivot.position.y = height
	add_child(_rune_pivot)
	_rng.randomize()
	_pull = float(GameDB.bal("visual.billboard_pull", 0.0))
	if _craft == null and _sprite != null:
		_fire_fx = TowerFireFx.new()
		add_child(_fire_fx)
		_fire_fx.setup(_fx_kind(p_stats), _sprite, _top, _pull, layout, canopy)
	if layout != null:
		_aura = BuildGhost.new()
		add_child(_aura)
		_aura.setup(0.0, layout)
		_aura.coverage_color(_color)
		_aura.show_at(global_position, true, false)
	apply_stats(p_stats)



## 처음 지을 때의 멈칫을 미리 치른다: 멈춘(DISABLED) 타워 하나를 holder 아래에 진짜로 지어 setup · apply_stats 가 만드는 것
## (그림 읽기 · 부품 조립 · 지면 그림자 · 발포 연출 · 불꽃 파편 · 탄 · 타격 셰이더)을 한 번 만들게 하고, 타워 무리에서는 바로 뺀다.
## 이 PC 에서 첫 화살 타워 74ms · 캐논 44ms · 특별 타워 16ms 가 두 번째부터는 1~2ms 다. 움직이지도 공격하지도 않는다.
## holder 는 전투 내내 남겨야 한다 — 지우면 재질 셰이더도 함께 버려진다 (Battle.warm_tower_art, docs/PERFORMANCE.md).
static func warm(def: Dictionary, p_stats: Dictionary, holder: Node3D, layout: MapLayout) -> void:
	var probe := Tower.new()
	probe.process_mode = Node.PROCESS_MODE_DISABLED
	holder.add_child(probe)
	probe.setup(def, p_stats, layout)
	probe.remove_from_group("towers")

## 리허설 (전투 시작, 화면에 안 보이는 RehearsalStage 에서): 발사 · 맞힘 · 폭발 · 파동 · 표식 그림을 한 번씩 띄운다.
## 폰은 그림이 처음 그려지는 순간 셰이더를 준비하느라 50~250ms 멈추므로 그 준비를 전투 시작으로 옮긴다.
## 적을 건드리지 않는 그림 함수만 불러 피해 · 이벤트가 없다 (소리는 리허설 동안 꺼진다). target = 표식을 달 빈 노드
func rehearse(at: Vector3, target: Node3D) -> void:
	var attack := str(stats.get("attack", ""))
	var splash := float(stats.get("splash", 0.0))
	_fire_sprite()
	if _fire_fx != null:
		_fire_fx.set_charge(1.0)
		if _fire_fx.uses_custom_pulse():
			_fire_fx.fire_pulse(float(stats.get("range", 4.0)))
			_fire_fx.mark_target(target)
		if _fire_fx.uses_custom_shot():
			_fire_fx.fire(0, at, 0.5, splash, true)
		if attack == "beam":
			_fire_fx.pulse_beam(1)
	if _fire_fx == null or not _fire_fx.uses_custom_shot():
		if float(stats.get("damage", 0.0)) > 0.0 and not _hits.is_empty():
			_show_hit(0, at, 0.5, true)
		if not _bursts.is_empty():
			_show_burst(0, at, maxf(splash, 1.0))


## 보급 카드를 고를 때마다 battle 이 새 능력치로 다시 부른다 (사거리 원·룬 구슬·타격 표시 수도 따라 바뀜).
func apply_stats(p_stats: Dictionary) -> void:
	stats = p_stats
	var r := float(stats.get("range", 4.0))
	if _aura != null and not is_equal_approx(_aura.range_shown, r):
		_aura.show_range(r)
		_coverage_left = COVERAGE_SEC
	var count := 1 + int(stats.get("extra_targets", 0))
	if _fire_fx != null and _fire_fx.uses_custom_shot():
		_fire_fx.ensure_slots(count)
		if float(stats.get("splash", 0.0)) > 0.0 and tower_id != "cannon":
			_resize_pool(_bursts, count, true)
	else:
		if float(stats.get("damage", 0.0)) > 0.0:
			_resize_pool(_hits, count, false)
		if float(stats.get("splash", 0.0)) > 0.0:
			_resize_pool(_bursts, count, true)
		elif str(stats.get("attack", "")) in ["heal", "slow"] and not (_fire_fx != null and _fire_fx.uses_custom_pulse()):
			_resize_pool(_bursts, 1, true)
	while _runes.size() < int(stats.get("runes", 0)):
		var orb := Visuals.sphere(0.16, RUNE_COLOR)
		_rune_pivot.add_child(orb)
		_runes.append(orb)
	for i: int in _runes.size():
		var a := TAU * i / _runes.size()
		_runes[i].position = Vector3(cos(a), 0.0, sin(a)) * RUNE_ORBIT


## 피격 섬광과 궤적은 한 장에 그린다. 폭발과 회복은 중심이 빈 고리만 지면에 남긴다.
func _resize_pool(pool: Array[MeshInstance3D], want: int, ring: bool) -> void:
	while pool.size() < want:
		var mi := MeshInstance3D.new()
		var mat := ShaderMaterial.new()
		mat.shader = SHOT_FX
		mat.set_shader_parameter("tint", _color)
		mat.set_shader_parameter("ring", ring)
		if ring:
			mi.mesh = PlaneMesh.new()
		else:
			mi.mesh = QuadMesh.new()
			mi.extra_cull_margin = UpgradeSystem.RANGE_LIMIT.y + _top
			mat.render_priority = 3
			mat.set_shader_parameter("pull", _pull)
			mat.set_shader_parameter("beam", pool.is_empty() and stats.get("attack") == "beam")
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.top_level = true
		mi.visible = false
		add_child(mi)
		pool.append(mi)


func _fade(pool: Array[MeshInstance3D], fraction: float) -> void:
	for mi: MeshInstance3D in pool:
		if mi.visible:
			mi.visible = fraction > 0.0
			(mi.material_override as ShaderMaterial).set_shader_parameter("life", maxf(0.0, fraction))


## 평소에는 전장을 비워 두고 타워 선택·설치 직후·사거리 강화 때에만 경계를 비교한다.
func show_coverage(enabled: bool) -> void:
	_comparing = enabled
	if _aura != null:
		_aura.visible = enabled or _coverage_left > 0.0
		_aura.transparency = 0.0


func _physics_process(delta: float) -> void:
	if _coverage_left > 0.0:
		_coverage_left = maxf(0.0, _coverage_left - delta)
		if not _comparing:
			_aura.transparency = 1.0 - smoothstep(0.0, 0.38, _coverage_left)
			_aura.visible = _coverage_left > 0.0
	if _hit_t > 0.0:
		_hit_t -= delta
		_fade(_hits, _hit_t / _hit_duration())
		_follow_beam()
	if _burst_t > 0.0:
		_burst_t -= delta
		_fade(_bursts, _burst_t / _pulse_sec())
	_rune_pivot.rotation.y += RUNE_SPIN * delta
	if _scan_left > 0.0:
		_scan_left -= delta
		if _scan_left > 0.0:
			return
	var interval := float(stats["interval"])
	if _cd > 0.0:
		_cd -= delta
		if _cd > 0.000001:
			_update_charge()
			return
	if _fire_fx != null:
		_fire_fx.set_charge(0.0)
	_cd = interval + _cd if _cd < 0.0 and _cd > -interval else interval
	if str(stats.get("attack", "")) == "heal":
		_heal_allies()
		return
	var in_range := _monsters_in_range()
	if in_range.is_empty():
		_cd = 0.0
		_scan_left = UpgradeSystem.MIN_INTERVAL
		_beam_target = null
		_beam_hits = 0
		if _fire_fx != null:
			_fire_fx.cancel_pending()
		return
	var slow := float(stats.get("slow_ratio", 0.0))
	if slow > 0.0:
		for m: Monster in in_range:
			m.apply_slow(slow, float(stats.get("slow_sec", 0.0)))
		if stats.get("attack") == "slow" and float(stats.get("damage", 0.0)) <= 0.0:
			_fire_sprite()
			if _fire_fx != null and _fire_fx.uses_custom_pulse():
				_fire_fx.fire_pulse(float(stats.get("range", 4.0)))
				for i: int in mini(in_range.size(), TowerFireFx.MARK_LIMIT):
					_fire_fx.mark_target(in_range[i])
			else:
				_show_burst(0, global_position, float(stats.get("range", 4.0)))
	if float(stats.get("damage", 0.0)) > 0.0:
		_attack(in_range)
	if _fire_fx != null:
		_fire_fx.cancel_pending()


## 가까운 순서로 1 + 연쇄 수만큼 친다. 이미 죽은 적(폭발로 먼저 쓰러진 적)은 건너뛴다.
func _attack(in_range: Array[Monster]) -> void:
	var limit := 1 + int(stats.get("extra_targets", 0))
	var splash := float(stats.get("splash", 0.0))
	var splashed: Dictionary[Monster, bool] = {}
	if _hit_t > 0.0:
		_fade(_hits, 0.0)
	if _burst_t > 0.0 and splash > 0.0:
		_fade(_bursts, 0.0)
	var slot := 0
	for target: Monster in in_range:
		if slot >= limit:
			break
		if not target.is_alive():
			continue
		var i := slot
		slot += 1
		if _fire_fx != null and _fire_fx.uses_custom_shot():
			_fire_fx.match_target(i, target)
		var crit := _rng.randf() < float(stats.get("crit_chance", 0.0))
		var dmg := float(stats["damage"]) * (float(stats.get("crit_mult", 1.0)) if crit else 1.0)
		var splash_damage := dmg * float(stats.get("splash_ratio", 0.5))
		if i == 0:
			if _craft != null:
				_craft.aim(target.global_position - global_position)
				_craft.fire()
			elif _sprite != null and not _fire_fx.approaching(i):
				_sprite.face(target.global_position.x - global_position.x)
				_fire_sprite()
		if i == 0 and str(stats.get("attack", "")) == "beam":
			dmg *= _beam_mult(target)
			if _fire_fx != null:
				_fire_fx.pulse_beam(_beam_hits)
				_reveal_beam_target(target)
		var at := target.global_position
		var height := target.visual_height * HIT_HEIGHT_RATIO
		target.take_damage(dmg, self, crit)
		if target == _beam_target and not target.is_alive():
			_beam_target = null
			_beam_hits = 0
		if _fire_fx != null and _fire_fx.uses_custom_shot():
			_fire_fx.fire(i, at, height, splash, crit)
		else:
			_show_hit(i, at, height, crit)
		if splash > 0.0:
			for m: Monster in monsters_near(at, splash, target):
				if limit > 1:
					if splashed.has(m):
						continue
					splashed[m] = true
				m.take_damage(splash_damage, self)
			if tower_id != "cannon" or _fire_fx == null:
				_show_burst(i, at, splash)


## 레이저: 같은 적을 계속 쏘면 한 번에 ramp 씩 세지고(최대 beam_max_mult 배), 대상이 바뀌면 처음부터
func _beam_mult(target: Monster) -> float:
	if target == _beam_target:
		_beam_hits += 1
	else:
		_beam_target = target
		_beam_hits = 0
	return minf(1.0 + float(stats.get("ramp", 0.0)) * _beam_hits, float(stats.get("beam_max_mult", 3.0)))


func beam_hits() -> int:
	return _beam_hits


## 회복: 사거리 안 용사와 마법진을 heal 만큼 (가득 찬 대상은 그대로)
func _heal_allies() -> void:
	var amount := float(stats.get("heal", 0.0))
	if amount <= 0.0:
		return
	var r2 := pow(float(stats.get("range", 4.0)), 2)
	var pulsing := _fire_fx != null and _fire_fx.uses_custom_pulse()
	if pulsing:
		_fire_fx.fire_pulse(float(stats.get("range", 4.0)))
	for group: String in ["players", "circle"]:
		for node: Node in get_tree().get_nodes_in_group(group):
			var target := node as Node3D
			if target != null and target.has_method("heal") and _flat_dist2(target.global_position) <= r2:
				var hero := target as Player
				var before := hero.hp if hero != null else 0.0
				target.call("heal", amount)
				if pulsing and hero != null and hero.hp > before:
					_fire_fx.mark_target(hero)
	_fire_sprite()
	if not pulsing:
		_show_burst(0, global_position, float(stats.get("range", 4.0)))


func _fx_kind(p_stats: Dictionary) -> String:
	if TowerFireFx.PROFILES.has(tower_id):
		return tower_id
	match str(p_stats.get("attack", "")):
		"splash":
			return "cannon"
		"beam":
			return "laser"
		"slow":
			return "ice"
		"heal":
			return "heal"
		_:
			return "arrow"


func _fire_sprite() -> void:
	if _sprite == null:
		return
	var anim_sec := _sprite.anim_length(&"attack")
	if anim_sec <= 0.0:
		return
	var cap := maxf(0.12, float(stats.get("interval", 1.0)) * 0.95)
	_sprite.play_once(&"attack", minf(anim_sec, cap))


func _update_charge() -> void:
	if _fire_fx == null or _fire_fx.approaching(0):
		return
	var flight := _fire_fx.flight_sec()
	if _fire_fx.is_recoiling() and _cd > flight:
		return
	var window := _fire_fx.charge_sec() + flight
	if window <= 0.0 or _cd > window:
		_fire_fx.set_charge(0.0)
		return
	if str(stats.get("attack", "")) == "heal":
		_fire_fx.set_charge(1.0 - _cd / window)
		return
	var in_range := _monsters_in_range()
	if in_range.is_empty():
		_fire_fx.set_charge(0.0)
		return
	if _sprite != null and _fire_fx.uses_custom_shot():
		_sprite.face(in_range[0].global_position.x - global_position.x)
		if _cd <= flight and float(stats.get("damage", 0.0)) > 0.0:
			_fire_sprite()
			for i: int in mini(in_range.size(), 1 + int(stats.get("extra_targets", 0))):
				_fire_fx.launch(i, in_range[i], in_range[i].visual_height * HIT_HEIGHT_RATIO, _cd)
			return
	_fire_fx.set_charge(1.0 - (_cd - flight) / (window - flight))


func _flat_dist2(p: Vector3) -> float:
	return MapLayout.ground_distance_squared(global_position, p)


func _show_hit(i: int, at: Vector3, height: float, crit: bool) -> void:
	var mat := _hits[i].material_override as ShaderMaterial
	var anchor := _fire_fx.socket() if _fire_fx != null else Vector2(0, _top * SHOT_FROM_RATIO)
	mat.set_shader_parameter("origin", global_position)
	mat.set_shader_parameter("socket_x", anchor.x)
	mat.set_shader_parameter("heights", Vector2(anchor.y, height))
	mat.set_shader_parameter("critical", crit)
	mat.set_shader_parameter("life", 1.0)
	_hits[i].global_position = at
	_hits[i].visible = true
	_hit_t = _hit_duration()
	_follow_beam()


func _hit_duration() -> float:
	return HIT_SEC + 0.055 if tower_id == "laser" else HIT_SEC


## 광선이 앞의 아군 건물을 때리는 듯 보이지 않게, 가려진 표적 바로 앞만 잠시 연하게 그린다.
func _reveal_beam_target(target: Monster) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_visible_in_tree():
		return
	var view := cam.global_transform.affine_inverse()
	var hit := view * target.global_position
	if hit.z >= -_pull - 0.1:
		return
	hit -= hit.normalized() * _pull
	hit.y += target.visual_height * HIT_HEIGHT_RATIO
	for node: Node in get_tree().get_nodes_in_group("towers"):
		var tower := node as Tower
		if tower == null or tower == self or tower._fire_fx == null:
			continue
		var foot := view * tower.global_position
		if foot.z >= -_pull - 0.1:
			continue
		foot -= foot.normalized() * tower._pull
		if foot.z <= hit.z:
			continue
		var at_depth := hit * (foot.z / hit.z) - foot
		if absf(at_depth.x) < tower._top * 0.33 and at_depth.y > 0.0 and at_depth.y < tower._top:
			tower._fire_fx.reveal(Vector2(at_depth.x, at_depth.y) / tower._top)


func _follow_beam() -> void:
	if tower_id != "laser" or _fire_fx == null or _hits.is_empty() or not _hits[0].visible or not is_instance_valid(_beam_target):
		return
	var mat := _hits[0].material_override as ShaderMaterial
	mat.set_shader_parameter("heat", clampf(float(_beam_hits) / 8.0, 0.0, 1.0))
	if not _beam_target.is_alive() or _hits[0].global_position.distance_squared_to(_beam_target.global_position) >= 1.0:
		return
	_hits[0].global_position = _beam_target.global_position
	mat.set_shader_parameter("heights", Vector2(_fire_fx.socket().y, _beam_target.visual_height * HIT_HEIGHT_RATIO))


func _pulse_sec() -> float:
	return HEAL_PULSE_SEC if stats.get("attack") == "heal" else BURST_SEC


func _show_burst(i: int, at: Vector3, radius: float) -> void:
	(_bursts[i].material_override as ShaderMaterial).set_shader_parameter("life", 1.0)
	_bursts[i].global_position = at + Vector3.UP * 0.05
	_bursts[i].scale = Vector3(radius, 1.0, radius)
	_bursts[i].visible = true
	_burst_t = _pulse_sec()


func monsters_near(at: Vector3, radius: float, except: Monster) -> Array[Monster]:
	var out: Array[Monster] = []
	var r2 := radius * radius
	for node: Node in get_tree().get_nodes_in_group("monsters"):
		var m := node as Monster
		if m != null and m != except and m.is_alive() and MapLayout.ground_distance_squared(at, m.global_position) <= r2:
			out.append(m)
	return out


## 기본 단일 표적은 한 번의 순회로 고른다. 연쇄나 감속이 있을 때만 사거리 전체를 정렬한다.
func _monsters_in_range() -> Array[Monster]:
	var out: Array[Monster] = []
	var r := float(stats.get("range", 4.0))
	var r2 := r * r
	var single := int(stats.get("extra_targets", 0)) == 0 and float(stats.get("slow_ratio", 0.0)) <= 0.0
	var best: Monster
	var nearest := INF
	var beam_d := INF
	for node: Node in get_tree().get_nodes_in_group("monsters"):
		var m := node as Monster
		if m == null or not m.is_alive():
			continue
		var d := _flat_dist2(m.global_position)
		if d > r2:
			continue
		if m == _beam_target:
			beam_d = d
		if not single:
			out.append(m)
		elif best == null or (m.raid_priority and not best.raid_priority) \
				or (m.raid_priority == best.raid_priority and d < nearest):
			best = m
			nearest = d
	if best != null:
		out.append(best)
	elif out.size() > 1:
		out.sort_custom(func(a: Monster, b: Monster) -> bool:
			if a.raid_priority != b.raid_priority:
				return a.raid_priority
			return _flat_dist2(a.global_position) < _flat_dist2(b.global_position))
	if beam_d < INF and out[0] != _beam_target and _beam_target.raid_priority == out[0].raid_priority:
		var keep := sqrt(_flat_dist2(out[0].global_position)) + float(stats.get("beam_hold_gap", 0.0))
		if beam_d <= keep * keep:
			if single:
				out[0] = _beam_target
				return out
			out.erase(_beam_target)
			out.push_front(_beam_target)
	return out
