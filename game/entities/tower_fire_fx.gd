## 기본 타워 발동 연출. 건물은 고정하고 상단 장치와 투사체를 서로 다른 시간으로 구동한다.
## 여기서는 그려진 것(포구의 불꽃 · 포탄 · 화살)만 띄우고, 불길 · 폭발 · 서리밭 · 물빛은 Events 로 알려 TowerFx(game/battle/tower_fx.gd)가 그린다.
class_name TowerFireFx
extends Node3D

const BODY_SHADER := preload("res://game/entities/tower_body.gdshader")
## 용사 투시: 아래 그리기 → 덮개 (몸통 본 그리기의 next_pass 사슬, tower_body.gdshaderinc 맨 위): _set_body 가 세 재질에 같은 값을 넣는다
const UNDER_SHADER := preload("res://game/entities/tower_body_under.gdshader")
const VEIL_SHADER := preload("res://game/entities/tower_body_veil.gdshader")
const BLAST_SHADER := preload("res://game/entities/tower_blast.gdshader")
## 포구의 불꽃과 연기가 흩어지는 초
const PLUME_SEC := 0.255
## 화살이 맞은 자리에 꽂혀 떠는 초
const STUCK_SEC := 0.24
const BEAM_HOLD_SEC := 0.205
const MARK_LIMIT := 5
const ART_HEIGHT := 448.0
const PROFILES := {
	"arrow": {"index": 0, "charge": 0.14, "settle": 0.175, "flight": 0.082, "socket": Vector2(115, 232),
			"energy": Color("ffca67")},
	"cannon": {"index": 1, "charge": 0.26, "settle": 0.35, "flight": 0.145, "socket": Vector2(87, 276),
			"energy": Color("ff992d")},
	"laser": {"index": 2, "charge": 0.0, "settle": 0.16, "socket": Vector2(6, 391),
			"energy": Color("ff68c5")},
	"ice": {"index": 3, "charge": 0.17, "settle": 0.29, "socket": Vector2(6, 343),
			"energy": Color("78d5ff")},
	"heal": {"index": 4, "charge": 0.30, "settle": 0.49, "socket": Vector2(15, 168),
			"energy": Color("66efa0")},
}

var _kind := "cannon"
var _prof: Dictionary
var _top := 3.0
var _pull := 0.9
var _sprite: SpriteVisual
var _body_mat: ShaderMaterial
var _under_mat: ShaderMaterial
var _veil_mat: ShaderMaterial
## 지금 넣어 둔 그림 값
var _body_now: Dictionary[StringName, Variant] = {}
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
## 이번 숨결이 닿은 유닛 (얼음 = 발이 언 마물, 회복 = 체력이 찬 용사 · 마법진)
var _marked: Array[Node3D] = []
var _slots: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func setup(kind: String, sprite: SpriteVisual, tower_height: float, billboard_pull: float, canopy := Vector4.ZERO) -> void:
	_kind = kind if PROFILES.has(kind) else "cannon"
	_prof = PROFILES[_kind]
	_recoil_sec = float(_prof["settle"])
	_recoil_t = _recoil_sec
	_sprite = sprite
	_top = tower_height
	_pull = billboard_pull
	_rng.randomize()
	_wave_t = _rng.randf_range(0.0, TAU)
	var energy: Color = _prof["energy"]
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


func charge_sec() -> float:
	return float(_prof["charge"])


func flight_sec() -> float:
	return float(_prof.get("flight", 0.0))


func uses_custom_shot() -> bool:
	return _kind in ["cannon", "arrow"]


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
		var plume: MeshInstance3D = null
		if cannon:
			plume = _make_quad(0, 4, color)
			var mat := plume.material_override as ShaderMaterial
			mat.set_shader_parameter("flame", _sprite.sprite_frames.get_frame_texture(&"attack", 0))
			mat.set_shader_parameter("smoke", _sprite.sprite_frames.get_frame_texture(&"attack", 2))
		_slots.append({ "active": false, "waiting": false, "detonated": false, "target": null, "in": null, "splash": 0.0, "crit": false, "angle": 0.0, "muzzle": plume, "shell": _make_quad(1 if cannon else 6, 5, color) })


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
	_begin(i, target.global_position, height, maxf(remaining, 0.01), target)
	_slots[i]["target"] = target
	_slots[i]["waiting"] = true


func cancel_pending() -> void:
	for slot: Dictionary in _slots:
		if slot["waiting"]:
			_clear(slot)


func _begin(i: int, at: Vector3, target_height: float, duration: float, target: Monster = null) -> void:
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
	var shell: MeshInstance3D = slot["shell"]
	var plume: MeshInstance3D = slot["muzzle"]
	for mesh: MeshInstance3D in [plume, shell]:
		if mesh == null:
			continue
		var mat := mesh.material_override as ShaderMaterial
		mat.set_shader_parameter("progress", 0.0)
		mat.set_shader_parameter("angle", angle)
		mat.set_shader_parameter("stuck", 0.0)
		mesh.global_position = src
	if plume != null:
		plume.visible = i == 0
		plume.scale = Vector3.ONE * 2.55
	shell.scale = Vector3.ONE * (0.93 if cannon else 1.26)
	shell.visible = true
	Events.tower_fired.emit(_kind, "", muzzle(), at, target, target_height, duration)


func fire(i: int, at: Vector3, target_height: float, splash: float, crit: bool) -> void:
	if not approaching(i):
		_begin(i, at, target_height, flight_sec() * 0.60)
	var slot: Dictionary = _slots[i]
	slot["ground"] = at
	slot["to"] = at + _up() * target_height
	slot["splash"] = splash
	slot["crit"] = crit
	slot["in"] = slot["target"]
	slot["target"] = null
	if slot["waiting"]:
		slot["waiting"] = false
		slot["t"] = slot["flight"]
		_impact(slot)


func pulse_beam(beam_hits: int) -> void:
	_beam_t = BEAM_HOLD_SEC
	_beam_ramp = clampf(beam_hits / TowerCraft.HEAT_HITS, 0.0, 1.0)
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


## 둘레로 숨결을 내보낸다. 땅과 안개는 TowerFx 가 그린다
func fire_pulse(radius: float) -> void:
	_marked.clear()
	_recoil_t = 0.0
	_charge_t = 0.0
	_play_sfx()
	Events.tower_breathed.emit(get_instance_id(), _kind, muzzle(), global_position, radius)


## 숨결이 닿은 유닛 (한 번에 MARK_LIMIT 까지)
func mark_target(target: Node3D) -> void:
	if _marked.size() >= MARK_LIMIT:
		return
	_marked.append(target)
	Events.tower_touched.emit(_kind, muzzle(), target)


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


func _clear(slot: Dictionary) -> void:
	slot["active"] = false
	slot["waiting"] = false
	slot["target"] = null
	for key: String in ["muzzle", "shell"]:
		if slot[key] != null:
			slot[key].visible = false


func _update_shots(delta: float) -> void:
	for slot: Dictionary in _slots:
		if not slot["active"]:
			continue
		var flight := float(slot["flight"])
		var t := float(slot["t"]) + delta
		slot["t"] = t
		var plume: MeshInstance3D = slot["muzzle"]
		if plume != null and plume.visible:
			_progress(plume, t / PLUME_SEC)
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
			if post >= (PLUME_SEC if _kind == "cannon" else STUCK_SEC):
				_clear(slot)
			elif _kind == "arrow":
				_quiver(slot, post / STUCK_SEC)


## 꽂힌 화살: 살촉이 몸에 묻힌 채 떨다가 사라진다. 맞은 마물을 따라간다
func _quiver(slot: Dictionary, k: float) -> void:
	var shell: MeshInstance3D = slot["shell"]
	var stuck: Variant = slot["in"]
	if is_instance_valid(stuck) and (stuck as Monster).is_alive():
		slot["to"] = (stuck as Monster).global_position + _up() * float(slot["height"])
	shell.global_position = slot["to"]
	var mat := shell.material_override as ShaderMaterial
	mat.set_shader_parameter("stuck", maxf(0.01, k))
	mat.set_shader_parameter("angle", float(slot["angle"]) + 0.13 * sin(k * 34.0) * (1.0 - k) * (1.0 - k))


func _progress(mesh: MeshInstance3D, k: float) -> void:
	mesh.visible = k < 1.0
	if mesh.visible:
		(mesh.material_override as ShaderMaterial).set_shader_parameter("progress", k)


func _impact(slot: Dictionary) -> void:
	slot["detonated"] = true
	slot["shell"].visible = _kind == "arrow"
	slot["angle"] = _screen_angle(_arc_velocity(slot["from"], slot["to"], slot["arc_h"], 1.0))
	Events.tower_struck.emit(_kind, "", slot["from"], slot["ground"], float(slot["height"]), float(slot["splash"]), bool(slot["crit"]))


func _up() -> Vector3:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam.global_basis.y if cam != null else Vector3.UP


func _muzzle_world() -> Vector3:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var anchor := socket()
	var right := cam.global_basis.x if cam != null else Vector3.RIGHT
	return global_position + right * anchor.x + _up() * anchor.y


## 포구가 있는 자리 (그림이 카메라 쪽으로 당겨진 만큼 같이 당긴다)
func muzzle() -> Vector3:
	var src := _muzzle_world()
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return src + (cam.global_position - src).normalized() * _pull if cam != null else src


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


## 몸통 그림 값 하나를 본 그리기와 용사 투시 창(next_pass)에 같이 넣는다. 그대로인 값은 다시 넣지 않는다 (쉬는 타워도 프레임마다 스무 번 넘게 넣었다)
func _set_body(param: StringName, value: Variant) -> void:
	if _body_now.get(param) == value:
		return
	_body_now[param] = value
	_body_mat.set_shader_parameter(param, value)
	_under_mat.set_shader_parameter(param, value)
	_veil_mat.set_shader_parameter(param, value)
