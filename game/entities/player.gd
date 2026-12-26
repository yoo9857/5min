## 꼬마 용사. 이동은 PlayerInput, 공격은 자동. HeroRig는 몸·얼굴·무기 세트가 없으면 전신 초상을 쓴다.
## 능력치는 stats 딕셔너리 하나에 모아 두고 성장 카드가 이걸 고친다.
class_name Player
extends Node3D

const TAG := "Player"
const SHOT_RANGE_SCALE := 1.2
const ATTACK_FX := preload("res://game/entities/hero_attack.gd")
const SPRITE_HEIGHT := 2.8
const DOWNED_TINT := Color(0.35, 0.35, 0.35)
## 피격 중에도 뒤의 적이 비치지 않게 색만 바꾼다.
const HIT_TINT := Color(1.82, 0.62, 0.47)

## 공격을 한 번 시작할 때마다 (자동 스킬의 "공격 N번마다" — SkillRunner)
signal attacked

var class_id: String = ""
var stats: Dictionary = {}
## 광폭 같은 잠깐의 공격 속도 배율 (공격 간격에 곱한다, 1 = 없음). 능력치에 섞지 않아 끝나면 정확히 원래대로 돌아간다
## (예전엔 능력치에 곱했다 나눠서, 0.08 초 하한에 걸리면 끝난 뒤 원래보다 느려졌다)
var attack_speed_mul := 1.0
## 손에 든(보이는) 무기의 종류 (weapon_types.csv id) — 공격 소리 atk_<종류>
var weapon_type: String = ""
var hp: float = 1.0
var hit_radius: float = 0.5
var downed := false
var _bounds := Rect2(-10, -10, 20, 20)
var _invuln_sec := 0.4
var _invuln := 0.0
var _hurt_feedback := 0.0
var _attack_cd := 0.0
## 타격 프레임을 기다리는 공격: 퍼짐 각(라디안)들 + 노린 몬스터 + 노린 방향(몬스터가 사라졌을 때)
var _pending_shots: Array[float] = []
var _pending_target: Monster
var _pending_dir := Vector3.FORWARD
var _pending_age := 0.0
## 기본 공격 콤보 (balance hero_attack): 지금 기다리는 공격이 몇 번째 타인지 · 다음 타 · 마지막 공격 뒤 지난 시간
var _pending_step := 0
var _combo := 0
var _combo_idle := 0.0
var _combo_cfg: Dictionary = {}
var _projectile_pool: ObjectPool
var _attack_fx: ATTACK_FX
var _shape := 0
var _light := Color.WHITE
var _input: PlayerInput
var _mesh: MeshInstance3D
var _sprite: HeroRig
var _color := Color.WHITE
var _layout: MapLayout


## bounds: 이동 가능 범위 (x, z). weapon_id: 손에 든 무기 ("" = 그 직업의 기본 무기) — 겉모습만, 능력치는 SkillRunner.equip
func setup(p_class_id: String, def: Dictionary, projectile_pool: ObjectPool, bounds: Rect2, invuln_sec: float, weapon_id: String = "", layout: MapLayout = null) -> void:
	_layout = layout if layout != null else GameDB.map_layout
	class_id = p_class_id
	var atk: Dictionary = def.get("attack", {})
	stats = {
		"max_hp": float(def.get("max_hp", 100)),
		"move_speed": float(def.get("move_speed", 5)),
		"damage": float(atk.get("damage", 10)),
		"attack_interval": float(atk.get("interval", 1)),
		"attack_range": float(atk.get("range", 5)),
		"projectile_speed": float(atk.get("projectile_speed", 10)),
		"projectile_count": float(atk.get("projectile_count", 1)),
		"pierce": float(atk.get("pierce", 0)),
		"crit_chance": 0.0, "guard": 0.0, "skill_rate": 1.0,
	}
	hp = stats["max_hp"]
	_projectile_pool = projectile_pool
	_bounds = bounds
	_invuln_sec = invuln_sec
	_combo_cfg = GameDB.bal("hero_attack", {})
	_color = Visuals.parse_color(def.get("color"), Color.CORNFLOWER_BLUE)
	_sprite = HeroRig.create(p_class_id, weapon_id, height())
	var shown: Dictionary = _sprite.look.get("weapon", {}) if _sprite != null else GameDB.weapons.get(GameDB.starter_weapon(p_class_id), {})
	weapon_type = str(shown.get("type", ""))
	_shape = ATTACK_FX.shape_for(weapon_type, class_id)
	_light = ATTACK_FX.tint(_shape, _sprite.muzzle_color() if _sprite != null else Color.WHITE, class_id)
	if _sprite != null:
		_sprite.swing_light = _light
	if _projectile_pool != null:
		_attack_fx = ATTACK_FX.new()
		_attack_fx.setup(self)
	if _sprite != null:
		add_child(_sprite)
		var aura := AuraLight.attach(_sprite, Aura.step("character", p_class_id), Profile.worn_weapon(p_class_id), Aura.strike())
		if aura != null and aura.pool() != null:
			add_child(aura.pool())
		var wings := WingLight.attach(_sprite, HeroWings.worn())
		if wings != null:
			add_child(wings.pool(HeroWings.worn()))
	else:
		_mesh = Visuals.capsule(hit_radius, 1.4, _color)
		add_child(_mesh)
	add_child(Visuals.blob_shadow(1.1, 0.55))
	_input = PlayerInput.new()
	add_child(_input)
	add_to_group("players")
	Events.hero_spawned.emit(class_id)
	Events.player_hp_changed.emit(hp, stats["max_hp"])


## 이동 입력을 외부 함수로 대체 (Phase 2 네트워크 입력, 자동 검증용 자동 조종). 빈 Callable 이면 원래 입력.
func set_move_driver(driver: Callable) -> void:
	_input.driver = driver


func is_targetable() -> bool:
	return not downed


## 성장 카드 적용. 지원하지 않는 능력치·연산이면 false.
func apply_modifier(stat: String, op: String, value: float) -> bool:
	if not stats.has(stat):
		GameLog.error(TAG, "알 수 없는 능력치 '%s'" % stat)
		return false
	var before: float = stats[stat]
	match op:
		"add": stats[stat] = before + value
		"mul": stats[stat] = before * value
		_:
			GameLog.error(TAG, "알 수 없는 연산 '%s'" % op)
			return false
	stats["attack_interval"] = maxf(0.08, stats["attack_interval"])
	stats["projectile_count"] = clampf(stats["projectile_count"], 1, 8)
	stats["move_speed"] = clampf(stats["move_speed"], 1, 15)
	stats["crit_chance"] = clampf(stats["crit_chance"], 0.0, 0.75)
	stats["guard"] = clampf(stats["guard"], 0.0, 0.6)
	stats["skill_rate"] = clampf(stats["skill_rate"], 0.5, 3.0)
	if stat == "max_hp" and stats[stat] > before:
		hp += stats[stat] - before
	hp = minf(hp, stats["max_hp"])
	Events.player_hp_changed.emit(hp, stats["max_hp"])
	return true


## 실제 공격 간격 (초) = 능력치 × 광폭 배율, 0.08 초보다 빠를 수 없다
func attack_interval() -> float:
	return maxf(0.08, float(stats["attack_interval"]) * attack_speed_mul)


## 회복 (회복 타워 등). 쓰러진 용사는 회복하지 않는다.
func heal(amount: float) -> void:
	if downed or amount <= 0.0 or is_nan(amount):
		return
	hp = minf(stats["max_hp"], hp + amount)
	Events.player_hp_changed.emit(hp, stats["max_hp"])


func take_damage(amount: float, source: Node = null) -> void:
	if downed or _invuln > 0.0 or amount <= 0.0 or is_nan(amount):
		return
	var loss := minf(hp, amount * (1.0 - float(stats["guard"])))
	hp -= loss
	var push := global_position - (source as Node3D).global_position if source is Node3D else Vector3.ZERO
	push.y = 0.0
	_invuln = _invuln_sec
	_hurt_feedback = 0.28
	if _sprite != null and hp > 0.0:
		_sprite.cast_fx.recoil(_sprite, push.normalized())
		_sprite.set_tint(HIT_TINT)
		_sprite.flinch()
	Events.player_hurt.emit(self, loss, push)
	Events.player_hp_changed.emit(hp, stats["max_hp"])
	if hp <= 0.0:
		downed = true
		_pending_shots.clear()
		if _sprite != null:
			_sprite.set_base_anim(&"idle")
		_tint(DOWNED_TINT)
		Events.player_downed.emit(self)


## 타격 이벤트를 기다리는 중에는 손의 궤도를 교체하지 않는다.
func cast_prepare(hue: Color, lead: float, aim: Vector2) -> void:
	if _sprite == null:
		return
	if _pending_shots.is_empty() and (_attack_cd > lead + 0.08 or _attack_cd <= 0.0):
		_sprite.cast_fx.gesture(_sprite, aim)
	_sprite.cast_fx.light(_sprite, hue, lead)


func cast_origin() -> Vector3:
	if _sprite != null and _sprite.has_weapon():
		return _sprite.muzzle_global()
	return global_position + Vector3.UP * 1.25


func cast_release(hue: Color, id: String) -> void:
	if _sprite != null:
		_sprite.cast_fx.light(_sprite, hue, 0.0, id in ["earth_slam", "meteor", "whirl", "void_burst"])


func _process(delta: float) -> void:
	if _attack_fx != null and _attack_fx.visible_instance_count > 0:
		_attack_fx.tick(delta)


func _physics_process(delta: float) -> void:
	if downed:
		return
	_invuln = maxf(0.0, _invuln - delta)
	_hurt_feedback = maxf(0.0, _hurt_feedback - delta)
	_move(delta)
	_auto_attack(delta)
	if _sprite != null:
		var heat := smoothstep(0.04, 0.22, _hurt_feedback)
		var blink := 0.18 * (1.0 - cos(TAU * _invuln / 0.14))
		_sprite.set_tint(Color.WHITE.lerp(HIT_TINT, maxf(heat, blink)))
	else:
		Visuals.set_color(_mesh, _color.lerp(Color.WHITE, 0.6) if _invuln > 0.0 else _color)


func _move(delta: float) -> void:
	var v := _input.get_move_vector()
	if v == Vector2.ZERO:
		if _sprite != null:
			_sprite.set_base_anim(&"idle")
		return
	var speed: float = stats["move_speed"]
	var pos: Vector3 = global_position + Vector3(v.x, 0.0, v.y) * speed * delta
	var end := _bounds.end
	var flat := Vector2(clampf(pos.x, _bounds.position.x, end.x), clampf(pos.z, _bounds.position.y, end.y))
	if _layout.court != null:
		flat = _layout.court.walk(Vector2(global_position.x, global_position.z), flat)
	if _sprite != null:
		var moved := flat - Vector2(global_position.x, global_position.z)
		_sprite.face_dir(moved.normalized())
		_sprite.set_base_anim(&"idle" if moved.is_zero_approx() else &"run", moved.length() / maxf(delta, 0.00001))
	global_position = Vector3(flat.x, _layout.height_at(flat), flat.y)


## 자동 공격: 공격이 시작되면 쏠 방향을 정해 두고, 그림에 타격 프레임이 있으면 그 순간(HeroRig.take_hit)에 쏜다.
## 연속 공격에서 물리 틱 미만의 잔여 시간만 이월한다. 빈 사거리에는 공격을 비축하지 않는다.
## 타격 전에 다음 공격이 오거나 공격 간격만큼 지나도 못 쐈으면 바로 쏜다 (공격이 사라지지 않게).
func _auto_attack(delta: float) -> void:
	if _attack_cd > 0.0:
		_attack_cd -= delta
	_combo_idle += delta
	if not _pending_shots.is_empty():
		_pending_age += delta
		if (_sprite != null and _sprite.take_hit()) or _pending_age >= attack_interval():
			_fire_pending()
	if _attack_cd > 0.000001:
		return
	var target := _nearest_monster(stats["attack_range"])
	if target == null:
		_attack_cd = 0.0
		return
	_fire_pending()
	var interval := attack_interval()
	_attack_cd = interval + _attack_cd if _attack_cd < 0.0 and _attack_cd > -interval else interval
	if _combo_idle > float(_combo_cfg.get("reset_sec", 1.4)) + attack_interval():
		_combo = 0
	_combo_idle = 0.0
	_pending_step = _combo
	_combo = (_combo + 1) % combo_steps()
	attacked.emit()
	var base_dir := target.global_position - global_position
	var count := int(stats["projectile_count"])
	_pending_shots.append(0.0)
	for i: int in range(1, count):
		var side := 1.0 if (i + _pending_step) % 2 == 0 else -1.0
		_pending_shots.append(side * ceilf(i * 0.5) * 0.25)
	_pending_target = target
	_pending_dir = base_dir
	_pending_age = 0.0
	if _sprite != null:
		_sprite.attack(attack_interval(), Vector2(base_dir.x, base_dir.z))
		if _sprite.has_hit_event() and not _sprite.take_hit():
			return
	_fire_pending()


## 준비 중 타워가 표적을 처치했으면 같은 타격 프레임에 사거리 안의 다른 적을 겨눈다.
func _fire_pending() -> void:
	if _pending_shots.is_empty():
		return
	var base_dir := _pending_dir
	var reach := float(stats["attack_range"])
	var travel := reach * SHOT_RANGE_SCALE
	if not is_instance_valid(_pending_target) or not _pending_target.is_alive() \
			or MapLayout.ground_distance_squared(global_position, _pending_target.global_position) > travel * travel:
		_pending_target = _nearest_monster(reach)
	if _pending_target != null:
		base_dir = _pending_target.global_position - global_position
	var spreads := _pending_shots.duplicate()
	_pending_shots.clear()
	var others := _other_targets(_pending_target, reach, spreads.size() - 1)
	var volley := {}
	Events.hero_attacked.emit(weapon_type, global_position)
	_pending_target = null
	if _sprite != null and _sprite.swings_whole():
		var step_to := Vector3(base_dir.x, 0.0, base_dir.z).normalized()
		Events.hero_stomped.emit(global_position + step_to * float(GameDB.bal("equip.stomp_reach", 0.4)), step_to, is_finisher(_pending_step))
	if is_finisher(_pending_step):
		_announce_finisher(base_dir)
	for i: int in spreads.size():
		var dir := base_dir.rotated(Vector3.UP, spreads[i])
		if i > 0 and i <= others.size():
			dir = others[i - 1].global_position - global_position
		_fire(dir, true, "", _pending_step, volley)


## 둘째 탄부터 겨눌 적: 첫 표적을 뺀 사거리 안의 적을 가까운 순으로 count 명까지 (모자라면 남는 탄은 부채꼴로 나간다)
func _other_targets(first: Monster, reach: float, count: int) -> Array[Monster]:
	var out: Array[Monster] = []
	if count > 0:
		out = Foes.ranked(get_tree(), global_position, reach, false, first)
	return out.slice(0, count)


## 마무리 일격: 몸이 무기 빛으로 번쩍이며 내지르고, 무기 끝에서 표적까지 뻗는 연출을 알린다 (그림만, 판정은 탄이 한다)
func _announce_finisher(aim: Vector3) -> void:
	var from := global_position + Vector3.UP * Projectile.BALL_Y
	if _sprite != null:
		_sprite.cast_fx.light(_sprite, _light, 0.0)
		if _sprite.fires_from_tip():
			from = _sprite.muzzle_global(true)
	aim.y = 0.0
	var reach := minf(aim.length() + 0.8, float(stats["attack_range"]) * 1.2)
	if reach <= 0.05:
		return
	var melee := _shape in [ATTACK_FX.Shape.SWORD, ATTACK_FX.Shape.AXE, ATTACK_FX.Shape.SPEAR, ATTACK_FX.Shape.HAMMER, ATTACK_FX.Shape.DAGGER]
	var to := global_position + aim.normalized() * reach + (from - global_position) * Vector3(0.0, 1.0, 0.0)
	Events.hero_finisher_fired.emit(from, to, reach / maxf(0.1, float(stats["projectile_speed"])), _light, melee)


## 콤보 한 바퀴의 타 수 (1 이면 콤보 없음)
func combo_steps() -> int:
	return maxi(1, int(_combo_cfg.get("steps", 1)))


## 콤보의 마지막 타 = 마무리 일격
func is_finisher(step: int) -> bool:
	return combo_steps() > 1 and step == combo_steps() - 1


## step = 콤보의 몇 번째 타 (그림만 다르다: 홀수 타는 반대쪽으로 베고, 마지막 타는 크게)
## volley = 같은 발사의 탄들이 함께 쓰는 맞힌 적 목록 (한 발사에 한 적은 한 번만 맞는다)
func _fire(dir: Vector3, at_hit := false, skill_id := "", step := 0, volley := {}) -> void:
	if _projectile_pool == null:
		return
	var p := _projectile_pool.acquire() as Projectile
	if p == null:
		return
	var offset := Vector3.ZERO
	var shape := _shape
	var color := _light
	var form := Vector2.ONE
	var power := 1.0
	if not skill_id.is_empty():
		shape = ATTACK_FX.Shape.STAR if skill_id == "star_rain" else ATTACK_FX.Shape.RING
		color = ATTACK_FX.LIGHT[shape]
	elif is_finisher(step):
		form.x = float(_combo_cfg.get("finisher_scale", 1.0))
		power = float(_combo_cfg.get("finisher_push", 1.0))
	elif step % 2 == 1:
		form.y = -1.0
	if _sprite != null and _sprite.fires_from_tip():
		offset = _sprite.muzzle_global(at_hit) - (global_position + Vector3(0.0, Projectile.BALL_Y, 0.0))
	p.launch(global_position, dir, stats["projectile_speed"], stats["damage"],
			stats["attack_range"] * SHOT_RANGE_SCALE, int(stats["pierce"]), offset, color, shape, _attack_fx, form, power)
	p.crit_chance = float(stats["crit_chance"])
	p.element = Affinity.skill_element(skill_id)
	p.strike = Affinity.hero_strike(class_id) if skill_id.is_empty() else ""
	p.share_hits(volley)


## 리허설 (전투 시작, RehearsalStage): 용사 탄 그림을 at 에서 한 발 — 피해 0 이라 맞아도 아무 일 없다 (처음 쏠 때의 셰이더 준비를 미리)
func rehearse_shot(at: Vector3) -> void:
	var p := _projectile_pool.acquire() as Projectile if _projectile_pool != null else null
	if p != null:
		p.launch(at, Vector3.FORWARD, stats["projectile_speed"], 0.0, 1.0, 0, Vector3.ZERO, _light, _shape, _attack_fx)


## 둘레로 고르게 count 발 (스킬 volley)
func fire_ring(count: int, skill_id := "") -> void:
	var volley := {}
	for i: int in maxi(1, count):
		fire_shot(TAU * i / maxi(1, count), skill_id, volley)


## 둘레 사격의 한 발 (각도는 라디안, 앞 = 0). SkillRunner 가 한 발씩 돌려 쏠 때 쓴다
func fire_shot(angle: float, skill_id := "", volley := {}) -> void:
	_fire(Vector3.FORWARD.rotated(Vector3.UP, angle), false, skill_id, 0, volley)


func _nearest_monster(max_range: float) -> Monster:
	return Foes.nearest(get_tree(), global_position, max_range)


## 용사 그림 높이 (월드 단위). balance visual.hero_height — 머리 위 체력 막대도 이걸 따른다.
static func height() -> float:
	return float(GameDB.bal("visual.hero_height", SPRITE_HEIGHT))


## 머리 위 체력 막대 자리 (월드). 그림이 있으면 화면을 향한 그림의 꼭대기 위, 없으면(도형) 키만큼 위
func head_bar_point(gap: float) -> Vector3:
	if _sprite != null:
		return _sprite.top_global(gap)
	return global_position + Vector3.UP * (height() + gap)


func _tint(color: Color) -> void:
	if _sprite != null:
		_sprite.set_tint(color)
	else:
		Visuals.set_color(_mesh, color)
