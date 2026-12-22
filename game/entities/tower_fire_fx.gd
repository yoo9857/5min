## 기본 타워 발동 연출. 건물은 고정하고 상단 장치, 투사체, 지면 효과를 서로 다른 시간으로 구동한다.
class_name TowerFireFx
extends Node3D

const GROUND := preload("res://game/entities/tower_ground.gd")
const BODY_SHADER := preload("res://game/entities/tower_body.gdshader")
## 용사 투시: 아래 그리기 → 덮개 (몸통 본 그리기의 next_pass 사슬, tower_body.gdshaderinc 맨 위): _set_body 가 세 재질에 같은 값을 넣는다
const UNDER_SHADER := preload("res://game/entities/tower_body_under.gdshader")
const VEIL_SHADER := preload("res://game/entities/tower_body_veil.gdshader")
const BLAST_SHADER := preload("res://game/entities/tower_blast.gdshader")
const PULSE_SHADER := preload("res://game/entities/tower_pulse.gdshader")
const BOOM_DIR := "res://art/sprites/fx_cannon_boom/"
const BOOM_FRAME_COUNT := 4
const EXPLOSION_SEC := 0.42
const SCORCH_SEC := 0.58
const FLASH_SEC := 0.115
const BEAM_HOLD_SEC := 0.205
const TRAIL_COUNT := 3
const TRAIL_SEC := 0.17
const MARK_LIMIT := 5
const ART_HEIGHT := 448.0
const PROFILES := {
	"arrow": {"index": 0, "charge": 0.14, "settle": 0.175, "flight": 0.082, "socket": Vector2(115, 232),
			"energy": Color("ffca67"), "flash": Color("fff4c2")},
	"cannon": {"index": 1, "charge": 0.26, "settle": 0.35, "flight": 0.145, "socket": Vector2(87, 276),
			"energy": Color("ff992d"), "flash": Color("ffedb1")},
	"laser": {"index": 2, "charge": 0.0, "settle": 0.16, "socket": Vector2(6, 391),
			"energy": Color("ff68c5"), "flash": Color("ffdeed")},
	"ice": {"index": 3, "charge": 0.17, "settle": 0.29, "pulse": 0.42, "socket": Vector2(6, 343),
			"energy": Color("78d5ff"), "flash": Color("e0fbff")},
	"heal": {"index": 4, "charge": 0.30, "settle": 0.49, "pulse": 0.72, "socket": Vector2(15, 168),
			"energy": Color("66efa0"), "flash": Color("fff2a2")},
}

static var _boom_frames: Array[Texture2D] = []
static var _boom_loaded := false

var _kind := "cannon"
var _prof: Dictionary
var _top := 3.0
var _pull := 0.9
var _sprite: SpriteVisual
var _body_mat: ShaderMaterial
var _under_mat: ShaderMaterial
var _veil_mat: ShaderMaterial
var _facing := 1.0
var _charge_t := 0.0
var _body_dirty := true
var _recoil_t := 0.0
var _recoil_sec := 0.0
var _wave_t := 0.0
var _beam_t := 0.0
var _beam_ramp := 0.0
var _lift_px := 0.0
var _reveal_time := 0.0
var _reveal_alpha := 0.0
var _reveal_at := Vector2.ZERO
var _reveal_goal := Vector2.ZERO
var _pulse_mi: MeshInstance3D
var _pulse_t := 0.0
var _pulse_radius := 0.0
var _marks: Array[MeshInstance3D] = []
var _marked: Array[Node3D] = []
var _mark_mat: ShaderMaterial
var _layout: MapLayout
var _slots: Array[Dictionary] = []
var _muzzle_sparks: CPUParticles3D
var _impact_sparks: CPUParticles3D
var _rng := RandomNumberGenerator.new()


static func _load_boom_frames() -> Array[Texture2D]:
	if not _boom_loaded:
		_boom_loaded = true
		for i: int in BOOM_FRAME_COUNT:
			var path := "%sframe_%02d.png" % [BOOM_DIR, i]
			if ResourceLoader.exists(path):
				var tex := load(path) as Texture2D
				if tex != null:
					_boom_frames.append(tex)
	return _boom_frames


func setup(kind: String, sprite: SpriteVisual, tower_height: float, billboard_pull: float, layout: MapLayout = null, canopy := Vector4.ZERO) -> void:
	_kind = kind if PROFILES.has(kind) else "cannon"
	_prof = PROFILES[_kind]
	_layout = layout
	_recoil_sec = float(_prof["settle"])
	_recoil_t = _recoil_sec
	_sprite = sprite
	_top = tower_height
	_pull = billboard_pull
	_rng.randomize()
	_wave_t = _rng.randf_range(0.0, TAU)
	var energy: Color = _prof["energy"]
	var flash: Color = _prof["flash"]
	_body_mat = ShaderMaterial.new()
	_body_mat.shader = BODY_SHADER
	_under_mat = ShaderMaterial.new()
	_under_mat.shader = UNDER_SHADER
	var behind_tree := canopy.w > 0.0
	_body_mat.render_priority = Visuals.REAR_TOWER_PRIORITY if behind_tree else 0
	_under_mat.render_priority = Visuals.REAR_TOWER_PRIORITY if behind_tree else Visuals.HERO_UNDER_PRIORITY
	_veil_mat = ShaderMaterial.new()
	_veil_mat.shader = VEIL_SHADER
	if behind_tree:
		_veil_mat.set_shader_parameter("canopy", canopy)
	_veil_mat.render_priority = Visuals.HERO_VEIL_PRIORITY - 1 if behind_tree else Visuals.HERO_VEIL_PRIORITY
	_under_mat.next_pass = _veil_mat
	_body_mat.next_pass = _under_mat
	_set_body("grade", sprite.grade)
	_set_body("energy_color", energy)
	_set_body("kind", _prof["index"])
	_set_body("height", _top)
	_set_body("sprite_tex", sprite.sprite_frames.get_frame_texture(&"idle", 0))
	sprite.material_override = _body_mat
	if uses_custom_pulse():
		_pulse_mi = _make_ground_ring(7, energy)
		(_pulse_mi.material_override as ShaderMaterial).set_shader_parameter("frost", _kind == "ice")
	match _kind:
		"cannon":
			_load_boom_frames()
			_muzzle_sparks = _make_sparks(9, 0.24, 3.8, 7.2, 0.076, 4.2, flash, energy, -8.5)
			_impact_sparks = _make_sparks(13, 0.34, 3.8, 6.4, 0.088, 2.8, flash, energy, -10.5)
		"arrow":
			_impact_sparks = _make_sparks(6, 0.18, 3.6, 6.4, 0.072, 3.5, flash, energy, -7.0)
		"ice":
			_muzzle_sparks = _make_sparks(12, 0.42, 2.6, 4.8, 0.10, 2.6, flash, energy, -6.0)
		"heal":
			_muzzle_sparks = _make_sparks(10, 0.71, 1.0, 2.0, 0.095, 1.3, flash, energy, 1.65)
	for p: CPUParticles3D in [_muzzle_sparks, _impact_sparks]:
		if p != null:
			p.top_level = true
			add_child(p)


func charge_sec() -> float:
	return float(_prof["charge"])


func flight_sec() -> float:
	return float(_prof.get("flight", 0.0))


func uses_custom_shot() -> bool:
	return _kind in ["cannon", "arrow"]


func uses_custom_pulse() -> bool:
	return _kind in ["ice", "heal"]


func socket() -> Vector2:
	var anchor: Vector2 = _prof["socket"]
	if _kind == "arrow" and _facing < 0.0:
		anchor.x = 22.0 + (anchor.x + 22.0) / 1.35
	return Vector2(anchor.x * _facing, anchor.y + _lift_px) * (_top / ART_HEIGHT)


func ensure_slots(want: int) -> void:
	if not uses_custom_shot():
		return
	var color: Color = _prof["energy"]
	var cannon := _kind == "cannon"
	while _slots.size() < want:
		var muzzle := _make_quad(0 if cannon else 8, 4, color)
		if cannon:
			var mat := muzzle.material_override as ShaderMaterial
			mat.set_shader_parameter("flame", _sprite.sprite_frames.get_frame_texture(&"attack", 0))
			mat.set_shader_parameter("smoke", _sprite.sprite_frames.get_frame_texture(&"attack", 2))
		var slot := {
			"active": false, "waiting": false, "detonated": false, "target": null,
			"muzzle": muzzle, "shell": _make_quad(1 if cannon else 6, 5, color),
			"flash": _make_quad(2, 5, color), "boom": _make_boom_sprite() if cannon else null,
			"scorch": _make_ground_ring(3, color) if cannon else null,
			"trails": _make_trails(color) if cannon else [],
		}
		_slots.append(slot)


func set_charge(ratio: float) -> void:
	var next := clampf(ratio, 0.0, 1.0)
	if next != _charge_t:
		_body_dirty = true
		_charge_t = next


func is_recoiling() -> bool:
	return _recoil_t < _recoil_sec


func active_shots() -> int:
	var n := 0
	for slot: Dictionary in _slots:
		if slot["active"]:
			n += 1
	return n


func approaching(i: int) -> bool:
	return i < _slots.size() and bool(_slots[i]["waiting"])


## 비행 중 적 순서가 바뀌면 같은 적을 향하던 궤적을 이어 쓴다. 먼 대상으로 순간 이동하지 않는다.
func match_target(i: int, target: Monster) -> void:
	if not approaching(i):
		return
	for j: int in range(i, _slots.size()):
		if approaching(j) and is_instance_valid(_slots[j]["target"]) and _slots[j]["target"] == target:
			var previous := _slots[i]
			_slots[i] = _slots[j]
			_slots[j] = previous
			break
	if target.global_position.distance_squared_to(_slots[i]["ground"]) > 0.36:
		_clear(_slots[i])


## 피해 계산 직전까지의 비행은 연출만 담당한다. 실제 적중은 Tower가 고른 대상과 시점으로 확정한다.
func launch(i: int, target: Monster, height: float, remaining: float) -> void:
	_begin(i, target.global_position, height, maxf(remaining, 0.01))
	_slots[i]["target"] = target
	_slots[i]["waiting"] = true


func cancel_pending() -> void:
	for slot: Dictionary in _slots:
		if slot["waiting"]:
			_clear(slot)


func _begin(i: int, at: Vector3, target_height: float, duration: float) -> void:
	ensure_slots(i + 1)
	if i == 0:
		_facing = -1.0 if _sprite.flip_h else 1.0
		_recoil_t = 0.0
		_charge_t = 0.0
		_play_sfx()
	var slot: Dictionary = _slots[i]
	_clear(slot)
	var cannon := _kind == "cannon"
	var src := _muzzle_world()
	var dst := at + _up() * target_height
	var distance := src.distance_to(dst)
	var arc := clampf(distance * 0.17, 0.12, 1.08) if cannon else 0.028 * distance
	slot["active"] = true
	slot["detonated"] = false
	slot["t"] = 0.0
	slot["from"] = src
	slot["to"] = dst
	slot["ground"] = at
	slot["height"] = target_height
	slot["arc_h"] = arc
	slot["flight"] = duration
	var angle := _screen_angle(_arc_velocity(src, dst, arc, 0.0))
	var muzzle: MeshInstance3D = slot["muzzle"]
	var shell: MeshInstance3D = slot["shell"]
	var seed_value := _rng.randf()
	for mesh: MeshInstance3D in [muzzle, shell]:
		var mat := mesh.material_override as ShaderMaterial
		mat.set_shader_parameter("progress", 0.0)
		mat.set_shader_parameter("angle", angle)
		mat.set_shader_parameter("seed", seed_value)
		mesh.global_position = src
	muzzle.visible = i == 0
	muzzle.scale = Vector3.ONE * (2.55 if cannon else 0.90)
	shell.scale = Vector3.ONE * (0.93 if cannon else 1.26)
	shell.visible = true
	if i == 0 and _muzzle_sparks != null:
		_muzzle_sparks.global_position = _pull_forward(src, _pull + 0.12)
		_muzzle_sparks.direction = (dst - src + Vector3.UP * 1.2).normalized()
		_muzzle_sparks.restart()


func fire(i: int, at: Vector3, target_height: float, splash: float, crit: bool) -> void:
	if not approaching(i):
		_begin(i, at, target_height, flight_sec() * 0.60)
	var slot: Dictionary = _slots[i]
	slot["ground"] = at
	slot["to"] = at + _up() * target_height
	slot["splash"] = splash
	slot["crit"] = crit
	slot["target"] = null
	if slot["waiting"]:
		slot["waiting"] = false
		slot["t"] = slot["flight"]
		_impact(slot)


func pulse_beam(beam_hits: int) -> void:
	_beam_t = BEAM_HOLD_SEC
	_beam_ramp = clampf(float(beam_hits) / 8.0, 0.0, 1.0)
	_recoil_t = 0.0


func reveal(center: Vector2) -> void:
	if _reveal_alpha == 0.0:
		_reveal_at = center
	_reveal_goal = center
	_reveal_time = BEAM_HOLD_SEC


func _update_reveal(delta: float) -> void:
	if _reveal_time <= 0.0 and _reveal_alpha <= 0.0:
		return
	_reveal_time = maxf(0.0, _reveal_time - delta)
	var visible_now := _reveal_time > 0.0
	_reveal_alpha = move_toward(_reveal_alpha, 1.0 if visible_now else 0.0, delta * (20.0 if visible_now else 7.0))
	_reveal_at = _reveal_at.lerp(_reveal_goal, 1.0 - exp(-delta * 26.0))
	_set_body("reveal", Vector3(_reveal_at.x, _reveal_at.y, _reveal_alpha))


func fire_pulse(radius: float) -> void:
	_reset_marks()
	_recoil_t = 0.0
	_charge_t = 0.0
	_pulse_t = 0.0
	_play_sfx()
	if _pulse_mi != null:
		if not is_equal_approx(_pulse_radius, radius):
			_pulse_mi.mesh = GROUND.surface(global_position, _layout, radius)
			_pulse_radius = radius
		_pulse_mi.global_position = global_position + Vector3.UP * 0.06
		_pulse_mi.scale = Vector3(radius, 1.0, radius)
		(_pulse_mi.material_override as ShaderMaterial).set_shader_parameter("progress", 0.0)
		_pulse_mi.visible = true
	if _muzzle_sparks != null:
		_muzzle_sparks.global_position = _pull_forward(_muzzle_world(), _pull + 0.10)
		_muzzle_sparks.restart()


## 서리와 잎은 발밑만 따라간다. 한 파동의 작은 효과들은 같은 재질과 시계를 쓴다.
func mark_target(target: Node3D) -> void:
	var i := _marked.size()
	if i >= MARK_LIMIT:
		return
	if _mark_mat == null:
		_mark_mat = ShaderMaterial.new()
		_mark_mat.shader = PULSE_SHADER
		_mark_mat.set_shader_parameter("frost", _kind == "ice")
		_mark_mat.set_shader_parameter("on_target", true)
		_mark_mat.set_shader_parameter("pull", _pull + 0.13)
		_mark_mat.set_shader_parameter("tint", _prof["energy"])
		_mark_mat.render_priority = 3
	if i >= _marks.size():
		var mi := MeshInstance3D.new()
		mi.mesh = QuadMesh.new()
		mi.top_level = true
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = _mark_mat
		mi.extra_cull_margin = 1.5
		add_child(mi)
		_marks.append(mi)
	_marked.append(target)
	_marks[i].global_position = target.global_position
	_marks[i].visible = true
	_mark_mat.set_shader_parameter("progress", 0.0)


func _reset_marks() -> void:
	for mi: MeshInstance3D in _marks:
		mi.visible = false
	_marked.clear()


func _play_sfx() -> void:
	match _kind:
		"cannon":
			Sfx.play("cannon_fire", global_position)
		"arrow":
			Sfx.play("arrow_whoosh", global_position)
		"ice":
			Sfx.play("ice_pulse", global_position)
		"heal":
			Sfx.play("heal_chime", global_position)
		"laser":
			Sfx.play("laser_beam", global_position)


func _process(delta: float) -> void:
	_wave_t = fmod(_wave_t + delta, TAU * 30.0)
	_update_reveal(delta)
	_update_body(delta)
	_update_pulse(delta)
	_update_shots(delta)


func _update_body(delta: float) -> void:
	var active := is_recoiling()
	if not active and not _body_dirty and uses_custom_shot() and _facing == (-1.0 if _sprite.flip_h else 1.0):
		return
	_body_dirty = false
	_recoil_t = minf(_recoil_sec, _recoil_t + delta)
	_beam_t = maxf(0.0, _beam_t - delta)
	_facing = -1.0 if _sprite.flip_h and uses_custom_shot() else 1.0
	var u := _recoil_t / _recoil_sec
	var recoil := smoothstep(0.0, 0.14, u) * (1.0 - smoothstep(0.14, 0.86, u)) - sin(PI * smoothstep(0.54, 1.0, u)) * 0.065
	var flash := 1.0 - smoothstep(0.02, 0.36, u)
	var charge := smoothstep(0.0, 1.0, _charge_t)
	var glow := maxf(charge, 1.0 - smoothstep(0.08, 1.0, u))
	if _kind == "laser":
		glow = smoothstep(0.0, 0.09, _beam_t) * (0.54 + 0.46 * _beam_ramp)
		_lift_px = sin(_wave_t * 3.0) * 1.7 + glow * 3.0
	elif _kind == "ice":
		_lift_px = 7.0 * recoil - 3.0 * charge
	elif _kind == "arrow":
		_set_body("reload", 1.0 - smoothstep(0.51, 0.98, u))
	_set_body("facing", _facing)
	_set_body("charge", charge)
	_set_body("recoil", recoil)
	_set_body("flash", flash)
	_set_body("glow", glow)
	_set_body("clock_sec", _wave_t)
	_set_body("lift_px", _lift_px)


func _update_pulse(delta: float) -> void:
	if _pulse_mi == null or not _pulse_mi.visible:
		return
	_pulse_t += delta
	var duration := float(_prof["pulse"])
	if _pulse_t >= duration:
		_pulse_mi.visible = false
		_reset_marks()
	else:
		(_pulse_mi.material_override as ShaderMaterial).set_shader_parameter("progress", _pulse_t / duration)
		if not _marked.is_empty():
			_mark_mat.set_shader_parameter("progress", _pulse_t / duration)
			for i: int in _marked.size():
				var node := _marked[i]
				if not is_instance_valid(node) or (node is Monster and not node.is_alive()):
					_marks[i].visible = false
				elif _marks[i].visible and _marks[i].global_position.distance_squared_to(node.global_position) < 1.0:
					_marks[i].global_position = node.global_position
				else:
					_marks[i].visible = false


func _clear(slot: Dictionary) -> void:
	slot["active"] = false
	slot["waiting"] = false
	slot["target"] = null
	for key: String in ["muzzle", "shell", "flash", "boom", "scorch"]:
		if slot[key] != null:
			slot[key].visible = false
	for trail: MeshInstance3D in slot["trails"]:
		trail.visible = false


func _update_shots(delta: float) -> void:
	for slot: Dictionary in _slots:
		if not slot["active"]:
			continue
		var flight := float(slot["flight"])
		var t := float(slot["t"]) + delta
		slot["t"] = t
		var muzzle: MeshInstance3D = slot["muzzle"]
		if muzzle.visible:
			_progress(muzzle, t / (0.255 if _kind == "cannon" else 0.102))
		if slot["waiting"]:
			var target: Monster = slot["target"] as Monster if is_instance_valid(slot["target"]) else null
			if target != null and target.is_alive() and target.global_position.distance_squared_to(slot["ground"]) < 1.0:
				slot["ground"] = target.global_position
				slot["to"] = target.global_position + _up() * float(slot["height"])
		if slot["waiting"] or t < flight:
			var f := minf(t / flight, 0.985)
			var shell: MeshInstance3D = slot["shell"]
			var vel := _arc_velocity(slot["from"], slot["to"], slot["arc_h"], f)
			shell.global_position = _arc_pos(slot["from"], slot["to"], slot["arc_h"], f)
			(shell.material_override as ShaderMaterial).set_shader_parameter("angle", _screen_angle(vel))
			_progress(shell, f)
		else:
			if not slot["detonated"]:
				_impact(slot)
			var post := t - flight
			_progress(slot["flash"], post / FLASH_SEC)
			if slot["boom"] != null:
				_update_boom_sprite(slot, post)
				_progress(slot["scorch"], post / SCORCH_SEC)
			if post >= (SCORCH_SEC if _kind == "cannon" else FLASH_SEC):
				_clear(slot)
				continue
		_update_trail(slot, t, flight)


func _update_trail(slot: Dictionary, t: float, flight: float) -> void:
	var trails: Array = slot["trails"]
	for j: int in trails.size():
		var along := float(j + 1) / (TRAIL_COUNT + 1)
		var age := (t - flight * along) / TRAIL_SEC
		var puff: MeshInstance3D = trails[j]
		if age < 0.0 or age >= 1.0:
			puff.visible = false
			continue
		puff.visible = true
		puff.global_position = _arc_pos(slot["from"], slot["to"], slot["arc_h"], along) + Vector3.UP * (age * 0.18)
		puff.scale = Vector3.ONE * (0.32 + 0.07 * j)
		_progress(puff, age)


func _progress(mesh: MeshInstance3D, k: float) -> void:
	mesh.visible = k < 1.0
	if mesh.visible:
		(mesh.material_override as ShaderMaterial).set_shader_parameter("progress", k)


func _impact(slot: Dictionary) -> void:
	slot["detonated"] = true
	slot["shell"].visible = false
	var at: Vector3 = slot["to"]
	var crit := bool(slot["crit"])
	var splash := maxf(0.65, slot["splash"])
	var flash: MeshInstance3D = slot["flash"]
	flash.global_position = at
	flash.scale = Vector3.ONE * (1.12 if _kind == "cannon" else 0.81) * (1.28 if crit else 1.0)
	(flash.material_override as ShaderMaterial).set_shader_parameter("seed", _rng.randf())
	_progress(flash, 0.0)
	if slot["boom"] != null:
		var boom: Sprite3D = slot["boom"]
		boom.pixel_size = (1.35 * splash / float(maxi(1, _boom_frames[0].get_height()))) if not _boom_frames.is_empty() else 0.001
		boom.flip_h = _rng.randf() < 0.5
		var scorch: MeshInstance3D = slot["scorch"]
		scorch.global_position = slot["ground"] + Vector3.UP * 0.055
		scorch.scale = Vector3(splash, 1.0, splash)
		(scorch.material_override as ShaderMaterial).set_shader_parameter("seed", _rng.randf())
		_progress(scorch, 0.0)
		_update_boom_sprite(slot, 0.0)
	if _impact_sparks != null:
		_impact_sparks.global_position = _pull_forward(at, _pull + 0.18)
		_impact_sparks.restart()


func _update_boom_sprite(slot: Dictionary, post: float) -> void:
	var boom: Sprite3D = slot["boom"]
	if _boom_frames.is_empty() or post >= EXPLOSION_SEC:
		boom.visible = false
		return
	var k := post / EXPLOSION_SEC
	var frame := 0 if k < 0.13 else (1 if k < 0.39 else (2 if k < 0.67 else 3))
	var amplitude := 1.14 if slot["crit"] else 1.0
	var size := 0.54 + 0.49 * (1.0 - pow(1.0 - k, 7.0)) + k * 0.21
	boom.texture = _boom_frames[mini(frame, _boom_frames.size() - 1)]
	boom.scale = Vector3.ONE * size * amplitude
	boom.global_position = _pull_forward(slot["to"] + Vector3.UP * (0.08 + 0.62 * k), _pull + 0.28)
	boom.modulate = Color(1.0, 0.97, 0.89, 1.0 - smoothstep(0.11, 1.0, k))
	boom.visible = true


func _up() -> Vector3:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam.global_basis.y if cam != null else Vector3.UP


func _muzzle_world() -> Vector3:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var anchor := socket()
	var right := cam.global_basis.x if cam != null else Vector3.RIGHT
	return global_position + right * anchor.x + _up() * anchor.y


func _pull_forward(world_pos: Vector3, amount: float) -> Vector3:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return world_pos
	return world_pos + (cam.global_position - world_pos).normalized() * amount


func _screen_angle(world_vel: Vector3) -> float:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return atan2(world_vel.y, world_vel.x)
	var v := cam.global_basis.inverse() * world_vel
	if Vector2(v.x, v.y).length_squared() < 0.0001:
		return 0.0 if _facing >= 0.0 else PI
	return atan2(v.y, v.x)


static func _arc_pos(from_p: Vector3, to_p: Vector3, arc_h: float, f: float) -> Vector3:
	var p := from_p.lerp(to_p, f)
	p.y += 4.0 * arc_h * f * (1.0 - f)
	return p


static func _arc_velocity(from_p: Vector3, to_p: Vector3, arc_h: float, f: float) -> Vector3:
	var v := to_p - from_p
	v.y += 4.0 * arc_h * (1.0 - 2.0 * f)
	return v


func _make_quad(mode_id: int, priority: int, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = QuadMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = BLAST_SHADER
	mat.set_shader_parameter("mode", mode_id)
	mat.set_shader_parameter("pull", _pull + 0.18)
	mat.set_shader_parameter("tint", color)
	mat.render_priority = priority
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	mi.visible = false
	add_child(mi)
	return mi


func _make_boom_sprite() -> Sprite3D:
	var s := Sprite3D.new()
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.shaded = false
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.render_priority = 6
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.top_level = true
	s.visible = false
	add_child(s)
	return s


func _make_ground_ring(mode_id: int, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = PlaneMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = PULSE_SHADER if mode_id == 7 else BLAST_SHADER
	if mode_id != 7:
		mat.set_shader_parameter("mode", mode_id)
	mat.set_shader_parameter("tint", color)
	mat.render_priority = -1
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	mi.visible = false
	add_child(mi)
	return mi


func _make_trails(color: Color) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for i: int in TRAIL_COUNT:
		var mi := _make_quad(4, 4, color)
		(mi.material_override as ShaderMaterial).set_shader_parameter("seed", float(i) * 0.23 + 0.17)
		out.append(mi)
	return out


func _make_sparks(count: int, life: float, v_min: float, v_max: float, size: float, damp: float, c_start: Color, c_end: Color, grav_y: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.96
	p.amount = count
	p.lifetime = life
	p.direction = Vector3.UP
	p.spread = 52.0
	p.initial_velocity_min = v_min
	p.initial_velocity_max = v_max
	p.damping_min = damp * 0.7
	p.damping_max = damp
	p.gravity = Vector3(0.0, grav_y, 0.0)
	p.scale_amount_min = 0.45
	p.scale_amount_max = 1.0
	p.angular_velocity_min = -420.0
	p.angular_velocity_max = 420.0
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.84, 1.90) * size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = Visuals.shadow_texture()
	mesh.material = mat
	p.mesh = mesh
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	ramp.colors = PackedColorArray([c_start, c_end, Color(c_end.r, c_end.g, c_end.b, 0.0)])
	p.color_ramp = ramp
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## 몸통 그림 값 하나를 본 그리기와 용사 투시 창(next_pass)에 같이 넣는다
func _set_body(param: StringName, value: Variant) -> void:
	_body_mat.set_shader_parameter(param, value)
	_under_mat.set_shader_parameter(param, value)
	_veil_mat.set_shader_parameter(param, value)
