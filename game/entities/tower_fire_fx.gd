## 기본 타워 5종(캐논 · 화살 · 레이저 · 얼음 · 회복)의 통합 다이나믹 발포 연출 모듈.
## 발포 전 단전 흡기 오라 + 본체 하단→상단 팽창·광휘 파동(tower_body.gdshader) → 발포 순간 전신 기울기·탄성 반동
## → 타워별 "슈웅!" 발사(포물선 포탄+손그림 폭발 / 고속 발리스타 화살 / 마력 와류 / 육각 서리 파동 / 에메랄드 치유 파동)를 구동한다.
class_name TowerFireFx
extends Node3D

const BODY_SHADER := preload("res://game/entities/tower_body.gdshader")
const BLAST_SHADER := preload("res://game/entities/tower_blast.gdshader")
const BOOM_DIR := "res://art/sprites/fx_cannon_boom/"
const BOOM_FRAME_COUNT := 4
const MUZZLE_SEC := 0.22
const CANNON_FLIGHT_SEC := 0.16
const ARROW_FLIGHT_SEC := 0.095
const FLASH_SEC := 0.14
const EXPLOSION_SEC := 0.54
const SCORCH_SEC := 0.64
const PULSE_SEC := 0.46
const TRAIL_COUNT := 4
const TRAIL_SEC := 0.19
const BEAM_HOLD_SEC := 0.26

const PROFILES := {
	"cannon": {
		"charge_sec": 0.28, "recoil_sec": 0.48, "muzzle_side": 0.25, "muzzle_up": 0.50,
		"core_up": 0.25, "energy": Color(1.0, 0.54, 0.16), "flash": Color(1.0, 0.90, 0.66),
		"surge_amp": 0.15, "lean_kick": 0.24, "kick_x": 0.22, "hop_y": 0.16, "sfx": "cannon_fire",
	},
	"arrow": {
		"charge_sec": 0.13, "recoil_sec": 0.24, "muzzle_side": 0.24, "muzzle_up": 0.58,
		"core_up": 0.32, "energy": Color(1.0, 0.82, 0.34), "flash": Color(1.0, 0.96, 0.78),
		"surge_amp": 0.10, "lean_kick": 0.15, "kick_x": 0.10, "hop_y": 0.08, "sfx": "arrow_whoosh",
	},
	"laser": {
		"charge_sec": 0.0, "recoil_sec": 0.20, "muzzle_side": 0.0, "muzzle_up": 0.86,
		"core_up": 0.30, "energy": Color(1.0, 0.36, 0.86), "flash": Color(1.0, 0.82, 0.96),
		"surge_amp": 0.09, "lean_kick": 0.06, "kick_x": 0.0, "hop_y": 0.04, "sfx": "",
	},
	"ice": {
		"charge_sec": 0.18, "recoil_sec": 0.34, "muzzle_side": 0.0, "muzzle_up": 0.80,
		"core_up": 0.28, "energy": Color(0.46, 0.88, 1.0), "flash": Color(0.86, 0.98, 1.0),
		"surge_amp": 0.13, "lean_kick": 0.0, "kick_x": 0.0, "hop_y": 0.12, "sfx": "ice_pulse",
	},
	"heal": {
		"charge_sec": 0.32, "recoil_sec": 0.44, "muzzle_side": 0.0, "muzzle_up": 0.56,
		"core_up": 0.24, "energy": Color(0.36, 1.0, 0.62), "flash": Color(0.85, 1.0, 0.82),
		"surge_amp": 0.13, "lean_kick": 0.0, "kick_x": 0.0, "hop_y": 0.10, "sfx": "heal_chime",
	},
}

static var _boom_frames: Array[Texture2D] = []
static var _boom_loaded := false

var _kind := "cannon"
var _prof: Dictionary = PROFILES["cannon"]
var _top := 3.0
var _pull := 0.9
var _sprite: SpriteVisual
var _body_mat: ShaderMaterial
var _last_tex: Texture2D
var _facing := 1.0
var _recoil_t := 1.0
var _recoil_sec := 0.48
var _charge_t := 0.0
var _wave_t := 0.0
var _beam_t := 0.0
var _beam_ramp := 0.0
var _gather_mi: MeshInstance3D
var _pulse_mi: MeshInstance3D
var _pulse_t := 1.0
var _slots: Array[Dictionary] = []
var _muzzle_sparks: CPUParticles3D
var _muzzle_smoke: CPUParticles3D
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


func setup(kind: String, sprite: SpriteVisual, tower_height: float, billboard_pull: float) -> void:
	_kind = kind if PROFILES.has(kind) else "cannon"
	_prof = PROFILES[_kind]
	_recoil_sec = float(_prof["recoil_sec"])
	_recoil_t = _recoil_sec
	_sprite = sprite
	_top = tower_height
	_pull = billboard_pull
	_rng.randomize()
	if _kind == "cannon":
		_load_boom_frames()
	_attach_body_shader()
	var e_col: Color = _prof["energy"]
	var f_col: Color = _prof["flash"]
	_gather_mi = _make_quad(5, 4, e_col)
	if _kind in ["ice", "heal"]:
		_pulse_mi = _make_ground_ring(7, e_col)
		(_pulse_mi.material_override as ShaderMaterial).set_shader_parameter("seed", 0.1 if _kind == "ice" else 0.85)
	if _kind == "cannon":
		_muzzle_sparks = _make_sparks(12, 0.26, 6.2, 10.5, 0.095, 4.2, Color(1.0, 0.92, 0.42), Color(1.0, 0.36, 0.06), -9.5)
		_muzzle_smoke = _make_smoke(6, 0.58, 1.2, 2.2, 0.18, Color(0.95, 0.91, 0.84, 0.82), Color(0.58, 0.55, 0.52, 0.55))
		_impact_sparks = _make_sparks(18, 0.42, 4.8, 9.2, 0.115, 2.8, Color(1.0, 0.94, 0.48), Color(0.96, 0.26, 0.05), -9.5)
	elif _kind == "arrow":
		_muzzle_sparks = _make_sparks(7, 0.18, 5.2, 8.8, 0.07, 4.5, f_col, e_col, -4.0)
		_impact_sparks = _make_sparks(10, 0.24, 3.6, 7.2, 0.085, 3.5, f_col, e_col, -8.0)
	elif _kind == "ice":
		_muzzle_sparks = _make_sparks(14, 0.40, 3.6, 6.8, 0.11, 2.6, f_col, e_col, -5.5)
	elif _kind == "heal":
		_muzzle_sparks = _make_sparks(12, 0.58, 1.4, 3.0, 0.10, 1.4, Color(1.0, 0.96, 0.65), e_col, 3.4)
	elif _kind == "laser":
		_muzzle_sparks = _make_sparks(6, 0.22, 2.2, 4.6, 0.075, 3.0, f_col, e_col, 1.5)
	for p: CPUParticles3D in [_muzzle_sparks, _muzzle_smoke, _impact_sparks]:
		if p != null:
			p.top_level = true
			add_child(p)


func _attach_body_shader() -> void:
	if _sprite == null:
		return
	_body_mat = ShaderMaterial.new()
	_body_mat.shader = BODY_SHADER
	_body_mat.set_shader_parameter("grade", _sprite.grade)
	_body_mat.set_shader_parameter("energy_color", _prof["energy"])
	_body_mat.set_shader_parameter("flash_color", _prof["flash"])
	_sprite.material_override = _body_mat
	_sync_sprite_tex()


func _sync_sprite_tex() -> void:
	if _sprite == null or _body_mat == null or _sprite.sprite_frames == null:
		return
	var anim := _sprite.animation
	if not _sprite.sprite_frames.has_animation(anim):
		return
	var count := _sprite.sprite_frames.get_frame_count(anim)
	if count <= 0:
		return
	var tex := _sprite.sprite_frames.get_frame_texture(anim, clampi(_sprite.frame, 0, count - 1))
	if tex != null and tex != _last_tex:
		_last_tex = tex
		_body_mat.set_shader_parameter("sprite_tex", tex)


func charge_sec() -> float:
	return float(_prof["charge_sec"])


func uses_custom_shot() -> bool:
	return _kind in ["cannon", "arrow"]


func uses_custom_pulse() -> bool:
	return _kind in ["ice", "heal"]


func muzzle_height_ratio() -> float:
	return float(_prof["muzzle_up"])


func ensure_slots(want: int) -> void:
	if not uses_custom_shot():
		return
	var e_col: Color = _prof["energy"]
	var muzzle_mode := 0 if _kind == "cannon" else 8
	var shell_mode := 1 if _kind == "cannon" else 6
	while _slots.size() < want:
		var times := PackedFloat32Array()
		times.resize(TRAIL_COUNT)
		times.fill(-1.0)
		var slot: Dictionary = {
			"active": false,
			"t": 0.0,
			"from": Vector3.ZERO,
			"to": Vector3.ZERO,
			"ground": Vector3.ZERO,
			"arc_h": 1.6,
			"splash": 1.6,
			"crit": false,
			"detonated": false,
			"trail_step": 0,
			"muzzle": _make_quad(muzzle_mode, 4, e_col),
			"shell": _make_quad(shell_mode, 5, e_col),
			"flash": _make_quad(2, 5, e_col),
			"boom": _make_boom_sprite() if _kind == "cannon" else null,
			"scorch": _make_ground_ring(3, e_col) if _kind == "cannon" else null,
			"trails": _make_trails(e_col) if _kind == "cannon" else [],
			"trail_t": times,
		}
		_slots.append(slot)


## 발포 직전 단전 흡기 · 상승 파동 (ratio = 0..1)
func set_charge(ratio: float) -> void:
	_charge_t = clampf(ratio, 0.0, 1.0)


func is_recoiling() -> bool:
	return _recoil_t < _recoil_sec


func active_shots() -> int:
	var n := 0
	for slot: Dictionary in _slots:
		if bool(slot["active"]):
			n += 1
	return n


## 투사체 발사(캐논 · 화살)
func fire(slot_index: int, target_pos: Vector3, target_height: float, splash: float, crit: bool, primary: bool) -> void:
	ensure_slots(slot_index + 1)
	var dir_x := target_pos.x - global_position.x
	if primary:
		if absf(dir_x) > 0.05:
			_facing = -1.0 if dir_x < 0.0 else 1.0
		_recoil_t = 0.0
		_charge_t = 0.0
		_play_sfx()
	if not uses_custom_shot():
		return
	var muzzle_pos := _muzzle_world()
	var impact_pos := target_pos + Vector3.UP * target_height
	var dist := Vector2(impact_pos.x - muzzle_pos.x, impact_pos.z - muzzle_pos.z).length()
	var arc_h := clampf(dist * 0.40, 1.05, 2.35) if _kind == "cannon" else clampf(dist * 0.09, 0.14, 0.45)
	var slot: Dictionary = _slots[slot_index]
	slot["active"] = true
	slot["t"] = 0.0
	slot["from"] = muzzle_pos
	slot["to"] = impact_pos
	slot["ground"] = target_pos + Vector3.UP * 0.06
	slot["arc_h"] = arc_h
	slot["splash"] = maxf(1.2, splash)
	slot["crit"] = crit
	slot["detonated"] = false
	slot["trail_step"] = 0
	var seed_val := _rng.randf()
	var launch_vel := _arc_velocity(muzzle_pos, impact_pos, arc_h, 0.0)
	var launch_ang := _screen_angle(launch_vel)

	var muzzle_mi: MeshInstance3D = slot["muzzle"]
	var m_mat := muzzle_mi.material_override as ShaderMaterial
	m_mat.set_shader_parameter("progress", 0.0)
	m_mat.set_shader_parameter("angle", launch_ang)
	m_mat.set_shader_parameter("seed", seed_val)
	m_mat.set_shader_parameter("critical", crit)
	var m_scale := (1.72 if crit else 1.48) if _kind == "cannon" else (1.36 if crit else 1.12)
	muzzle_mi.global_position = muzzle_pos
	muzzle_mi.scale = Vector3(m_scale, m_scale, 1.0)
	muzzle_mi.visible = true

	var shell_mi: MeshInstance3D = slot["shell"]
	var s_mat := shell_mi.material_override as ShaderMaterial
	s_mat.set_shader_parameter("progress", 0.0)
	s_mat.set_shader_parameter("angle", launch_ang)
	s_mat.set_shader_parameter("seed", seed_val)
	s_mat.set_shader_parameter("critical", crit)
	var s_scale := (1.24 if crit else 1.06) if _kind == "cannon" else (1.58 if crit else 1.32)
	shell_mi.global_position = muzzle_pos
	shell_mi.scale = Vector3(s_scale, s_scale, 1.0)
	shell_mi.visible = true

	var fl_mi: MeshInstance3D = slot["flash"]
	fl_mi.visible = false
	var fl_mat := fl_mi.material_override as ShaderMaterial
	fl_mat.set_shader_parameter("seed", seed_val)
	fl_mat.set_shader_parameter("critical", crit)

	var boom_sp: Variant = slot["boom"]
	if boom_sp is Sprite3D:
		(boom_sp as Sprite3D).visible = false
	var sc_mi: Variant = slot["scorch"]
	if sc_mi is MeshInstance3D:
		var sc_mesh := sc_mi as MeshInstance3D
		sc_mesh.visible = false
		var sc_mat := sc_mesh.material_override as ShaderMaterial
		sc_mat.set_shader_parameter("seed", seed_val)
		sc_mat.set_shader_parameter("critical", crit)

	var trails: Array = slot["trails"]
	var t_times: PackedFloat32Array = slot["trail_t"]
	for i: int in trails.size():
		(trails[i] as MeshInstance3D).visible = false
		t_times[i] = -1.0

	if primary:
		var fire_dir := (impact_pos - muzzle_pos).normalized()
		if fire_dir.length_squared() < 0.001:
			fire_dir = Vector3(_facing, 0.25, 0.0).normalized()
		var p_pos := _pull_forward(muzzle_pos, _pull * 0.7)
		if _muzzle_sparks != null:
			_muzzle_sparks.global_position = p_pos
			_muzzle_sparks.direction = (fire_dir + Vector3.UP * 0.22).normalized()
			_muzzle_sparks.restart()
		if _muzzle_smoke != null:
			_muzzle_smoke.global_position = p_pos
			_muzzle_smoke.direction = (fire_dir * 0.65 + Vector3.UP * 0.72).normalized()
			_muzzle_smoke.restart()


## 레이저 연속 조사 틱마다 호출: 단전→수정 마력 파동과 수정 와류를 유지·증폭한다.
func pulse_beam(beam_hits: int) -> void:
	_beam_t = BEAM_HOLD_SEC
	_beam_ramp = clampf(float(beam_hits) / 6.0, 0.0, 1.0)
	_recoil_t = minf(_recoil_t, _recoil_sec * 0.35)
	if _muzzle_sparks != null and not _muzzle_sparks.emitting:
		_muzzle_sparks.global_position = _pull_forward(_muzzle_world(), _pull * 0.7)
		_muzzle_sparks.direction = Vector3.UP
		_muzzle_sparks.restart()


## 광역 파동 발동(얼음 서리 · 회복 성광): 탑이 위로 탄성 있게 솟구치며 속성 파동과 파티클을 퍼뜨린다.
func fire_pulse(radius: float) -> void:
	_recoil_t = 0.0
	_charge_t = 0.0
	_pulse_t = 0.0
	_play_sfx()
	if _pulse_mi != null:
		_pulse_mi.global_position = global_position + Vector3.UP * 0.06
		_pulse_mi.scale = Vector3(radius, 1.0, radius)
		(_pulse_mi.material_override as ShaderMaterial).set_shader_parameter("progress", 0.0)
		_pulse_mi.visible = true
	if _muzzle_sparks != null:
		_muzzle_sparks.global_position = _pull_forward(_muzzle_world(), _pull * 0.7)
		_muzzle_sparks.direction = Vector3.UP
		_muzzle_sparks.restart()


func _play_sfx() -> void:
	match _kind:
		"cannon":
			Sfx.play("cannon_fire")
		"arrow":
			Sfx.play("arrow_whoosh")
		"ice":
			Sfx.play("ice_pulse")
		"heal":
			Sfx.play("heal_chime")


func _process(delta: float) -> void:
	_wave_t += delta
	_sync_sprite_tex()
	_update_body(delta)
	_update_pulse(delta)
	_update_shots(delta)


func _update_body(delta: float) -> void:
	if _sprite == null:
		return
	var sx := 1.0
	var sy := 1.0
	var lean := 0.0
	var kick_x := 0.0
	var hop_y := 0.0
	var surge_pos := 0.2
	var surge_amp := 0.0
	var surge_glow := 0.0
	var flash := 0.0
	var show_gather := false
	var gather_prog := 0.0
	var gather_h := float(_prof["core_up"])
	var gather_scale := 1.25

	var base_amp := float(_prof["surge_amp"])
	var max_lean := float(_prof["lean_kick"])
	var max_kick := float(_prof["kick_x"])
	var max_hop := float(_prof["hop_y"])

	if _kind == "laser" and _beam_t > 0.0:
		_beam_t = maxf(0.0, _beam_t - delta)
		var k := smoothstep(0.0, 0.12, _beam_t)
		var cycle := fract_f(_wave_t * (3.2 + 1.4 * _beam_ramp))
		surge_pos = lerpf(0.08, 0.92, cycle)
		surge_amp = base_amp * (0.75 + 0.65 * _beam_ramp) * k
		surge_glow = (0.68 + 0.45 * _beam_ramp) * k
		var throb := sin(_wave_t * 36.0) * 0.025 * (0.5 + 0.5 * _beam_ramp)
		sx = 1.0 - 0.04 * k + throb
		sy = 1.0 + (0.06 + 0.05 * _beam_ramp) * k - throb
		flash = 0.22 * (0.5 + 0.5 * sin(_wave_t * 42.0)) * k
		show_gather = true
		gather_prog = cycle
		gather_h = float(_prof["muzzle_up"])
		gather_scale = 0.95 + 0.48 * _beam_ramp
	elif _recoil_t < _recoil_sec:
		_recoil_t = minf(_recoil_sec, _recoil_t + delta)
		var u := _recoil_t / maxf(0.01, _recoil_sec)
		surge_pos = lerpf(0.58, 0.96, minf(1.0, u / 0.24))
		surge_amp = base_amp * (1.0 - smoothstep(0.0, 0.34, u)) * 1.15
		surge_glow = (1.0 - smoothstep(0.0, 0.36, u)) * 1.15
		flash = 1.0 - smoothstep(0.0, 0.22, u)
		if _kind in ["ice", "heal"]:
			if u < 0.22:
				var k := smoothstep(0.0, 1.0, u / 0.22)
				sx = lerpf(1.10, 0.86, k)
				sy = lerpf(0.89, 1.18, k)
				hop_y = max_hop * k
			elif u < 0.58:
				var k := smoothstep(0.0, 1.0, (u - 0.22) / 0.36)
				sx = lerpf(0.86, 1.07, k)
				sy = lerpf(1.18, 0.93, k)
				hop_y = max_hop * (1.0 - k)
			else:
				var k := smoothstep(0.0, 1.0, (u - 0.58) / 0.42)
				sx = lerpf(1.07, 1.0, k)
				sy = lerpf(0.93, 1.0, k)
		else:
			if u < 0.14:
				var k := smoothstep(0.0, 1.0, u / 0.14)
				sx = lerpf(1.10, 1.24 if _kind == "cannon" else 1.14, k)
				sy = lerpf(0.90, 0.75 if _kind == "cannon" else 0.87, k)
				lean = -_facing * max_lean * k
				kick_x = -_facing * max_kick * k
				hop_y = -0.04 * k
			elif u < 0.44:
				var k := smoothstep(0.0, 1.0, (u - 0.14) / 0.30)
				sx = lerpf(1.24 if _kind == "cannon" else 1.14, 0.89, k)
				sy = lerpf(0.75 if _kind == "cannon" else 0.87, 1.14, k)
				lean = lerpf(-_facing * max_lean, _facing * max_lean * 0.35, k)
				kick_x = lerpf(-_facing * max_kick, _facing * max_kick * 0.22, k)
				hop_y = sin(PI * k) * max_hop
			elif u < 0.74:
				var k := smoothstep(0.0, 1.0, (u - 0.44) / 0.30)
				sx = lerpf(0.89, 1.06, k)
				sy = lerpf(1.14, 0.94, k)
				lean = lerpf(_facing * max_lean * 0.35, 0.0, k)
				kick_x = lerpf(_facing * max_kick * 0.22, 0.0, k)
			else:
				var k := smoothstep(0.0, 1.0, (u - 0.74) / 0.26)
				sx = lerpf(1.06, 1.0, k)
				sy = lerpf(0.94, 1.0, k)
		if _recoil_t >= _recoil_sec:
			sx = 1.0
			sy = 1.0
			lean = 0.0
			kick_x = 0.0
			hop_y = 0.0
			surge_amp = 0.0
			surge_glow = 0.0
			flash = 0.0
	elif _charge_t > 0.0:
		var c := _charge_t
		var ease_c := c * c
		var whip_up := smoothstep(0.72, 1.0, c)
		sx = lerpf(1.0, 1.13, ease_c) - 0.10 * whip_up
		sy = lerpf(1.0, 0.85, ease_c) + 0.14 * whip_up
		lean = _facing * (-0.07 * ease_c + 0.15 * whip_up) if max_lean > 0.0 else 0.0
		kick_x = sin(_wave_t * 95.0) * 0.032 * ease_c
		surge_pos = lerpf(0.10, 0.68, smoothstep(0.0, 1.0, c))
		surge_amp = base_amp * (0.45 + 0.75 * c)
		surge_glow = 0.32 + 0.78 * ease_c
		show_gather = true
		gather_prog = c
		gather_h = lerpf(float(_prof["core_up"]), float(_prof["muzzle_up"]), smoothstep(0.52, 1.0, c))
		gather_scale = lerpf(1.55, 1.05, c)

	_sprite.scale = Vector3(sx, sy, 1.0)
	if _body_mat != null:
		_body_mat.set_shader_parameter("surge_pos", surge_pos)
		_body_mat.set_shader_parameter("surge_amp", surge_amp)
		_body_mat.set_shader_parameter("surge_glow", surge_glow)
		_body_mat.set_shader_parameter("lean", lean)
		_body_mat.set_shader_parameter("kick_x", kick_x)
		_body_mat.set_shader_parameter("hop_y", hop_y)
		_body_mat.set_shader_parameter("flash", flash)

	if _gather_mi != null:
		_gather_mi.visible = show_gather
		if show_gather:
			_gather_mi.global_position = _point_on_tower(0.0, gather_h)
			_gather_mi.scale = Vector3(gather_scale, gather_scale, 1.0)
			var g_mat := _gather_mi.material_override as ShaderMaterial
			g_mat.set_shader_parameter("progress", gather_prog)
			g_mat.set_shader_parameter("seed", 0.25)


func _update_pulse(delta: float) -> void:
	if _pulse_mi == null or not _pulse_mi.visible:
		return
	_pulse_t += delta
	if _pulse_t >= PULSE_SEC:
		_pulse_mi.visible = false
	else:
		(_pulse_mi.material_override as ShaderMaterial).set_shader_parameter("progress", _pulse_t / PULSE_SEC)


func _update_shots(delta: float) -> void:
	if _slots.is_empty():
		return
	var flight_sec := CANNON_FLIGHT_SEC if _kind == "cannon" else ARROW_FLIGHT_SEC
	var post_total := maxf(EXPLOSION_SEC, SCORCH_SEC) if _kind == "cannon" else FLASH_SEC
	var total_sec := flight_sec + post_total
	for slot: Dictionary in _slots:
		if not bool(slot["active"]):
			continue
		var t := float(slot["t"]) + delta
		slot["t"] = t
		var muzzle_mi: MeshInstance3D = slot["muzzle"]
		var m_dur := MUZZLE_SEC if _kind == "cannon" else 0.16
		if t < m_dur:
			(muzzle_mi.material_override as ShaderMaterial).set_shader_parameter("progress", t / m_dur)
		else:
			muzzle_mi.visible = false

		var shell_mi: MeshInstance3D = slot["shell"]
		var from_p: Vector3 = slot["from"]
		var to_p: Vector3 = slot["to"]
		var arc_h := float(slot["arc_h"])
		if t < flight_sec:
			var f := t / flight_sec
			var pos := _arc_pos(from_p, to_p, arc_h, f)
			var vel := _arc_velocity(from_p, to_p, arc_h, f)
			shell_mi.global_position = pos
			var s_mat := shell_mi.material_override as ShaderMaterial
			s_mat.set_shader_parameter("progress", f)
			s_mat.set_shader_parameter("angle", _screen_angle(vel))
			var trails: Array = slot["trails"]
			if not trails.is_empty():
				var step := int(slot["trail_step"])
				var next_f := float(step + 1) / float(TRAIL_COUNT + 1)
				if step < TRAIL_COUNT and f >= next_f:
					var tr_mi: MeshInstance3D = trails[step]
					tr_mi.global_position = pos
					var tr_scale := 0.44 + 0.09 * float(step)
					tr_mi.scale = Vector3(tr_scale, tr_scale, 1.0)
					(tr_mi.material_override as ShaderMaterial).set_shader_parameter("progress", 0.0)
					tr_mi.visible = true
					var t_times: PackedFloat32Array = slot["trail_t"]
					t_times[step] = 0.0
					slot["trail_step"] = step + 1
		else:
			shell_mi.visible = false
			if not bool(slot["detonated"]):
				slot["detonated"] = true
				_detonate(slot)
			var post := t - flight_sec
			var fl_mi: MeshInstance3D = slot["flash"]
			if post < FLASH_SEC:
				(fl_mi.material_override as ShaderMaterial).set_shader_parameter("progress", post / FLASH_SEC)
			else:
				fl_mi.visible = false
			if slot["boom"] is Sprite3D:
				_update_boom_sprite(slot, post)
			if slot["scorch"] is MeshInstance3D:
				var sc_mi: MeshInstance3D = slot["scorch"]
				if post < SCORCH_SEC:
					(sc_mi.material_override as ShaderMaterial).set_shader_parameter("progress", post / SCORCH_SEC)
				else:
					sc_mi.visible = false

		var trails_arr: Array = slot["trails"]
		var times_arr: PackedFloat32Array = slot["trail_t"]
		for i: int in trails_arr.size():
			if times_arr[i] < 0.0:
				continue
			times_arr[i] += delta
			var tr_mi: MeshInstance3D = trails_arr[i]
			if times_arr[i] >= TRAIL_SEC:
				tr_mi.visible = false
				times_arr[i] = -1.0
			else:
				var k := times_arr[i] / TRAIL_SEC
				tr_mi.global_position.y += delta * 1.15
				(tr_mi.material_override as ShaderMaterial).set_shader_parameter("progress", k)

		if t >= total_sec:
			slot["active"] = false
			muzzle_mi.visible = false
			shell_mi.visible = false
			(slot["flash"] as MeshInstance3D).visible = false
			if slot["boom"] is Sprite3D:
				(slot["boom"] as Sprite3D).visible = false
			if slot["scorch"] is MeshInstance3D:
				(slot["scorch"] as MeshInstance3D).visible = false


func _detonate(slot: Dictionary) -> void:
	var to_p: Vector3 = slot["to"]
	var ground_p: Vector3 = slot["ground"]
	var splash := float(slot["splash"])
	var crit := bool(slot["crit"])

	var fl_mi: MeshInstance3D = slot["flash"]
	var fl_size := (maxf(2.4, splash * 1.75) if _kind == "cannon" else 1.25) * (1.26 if crit else 1.0)
	fl_mi.global_position = to_p + Vector3.UP * (0.25 if _kind == "cannon" else 0.08)
	fl_mi.scale = Vector3(fl_size, fl_size, 1.0)
	(fl_mi.material_override as ShaderMaterial).set_shader_parameter("progress", 0.0)
	fl_mi.visible = true

	if slot["boom"] is Sprite3D:
		var boom_sp: Sprite3D = slot["boom"]
		var frames := _load_boom_frames()
		if not frames.is_empty():
			var world_span := maxf(2.7, splash * 1.95) * (1.22 if crit else 1.0)
			boom_sp.pixel_size = world_span / float(maxi(1, frames[0].get_height()))
			boom_sp.flip_h = _rng.randf() < 0.5
			boom_sp.texture = frames[0]
			boom_sp.modulate = Color(1.08, 1.04, 0.96, 1.0) if crit else Color.WHITE
			boom_sp.global_position = _pull_forward(to_p + Vector3.UP * 0.35, _pull + 0.35)
			boom_sp.scale = Vector3.ONE * 0.74
			boom_sp.visible = true

	if slot["scorch"] is MeshInstance3D:
		var sc_mi: MeshInstance3D = slot["scorch"]
		var sc_rad := splash * (1.28 if crit else 1.15)
		sc_mi.global_position = ground_p
		sc_mi.scale = Vector3(sc_rad, 1.0, sc_rad)
		(sc_mi.material_override as ShaderMaterial).set_shader_parameter("progress", 0.0)
		sc_mi.visible = true

	if _impact_sparks != null:
		_impact_sparks.global_position = _pull_forward(to_p + Vector3.UP * 0.2, _pull * 0.7)
		_impact_sparks.restart()


func _update_boom_sprite(slot: Dictionary, post: float) -> void:
	var boom_sp: Sprite3D = slot["boom"]
	var frames := _load_boom_frames()
	if frames.is_empty() or post >= EXPLOSION_SEC:
		boom_sp.visible = false
		return
	var to_p: Vector3 = slot["to"]
	var crit := bool(slot["crit"])
	var f_idx := 0
	var sc := 1.0
	var lift := 0.35
	var alpha := 1.0
	if post < 0.085:
		f_idx = 0
		sc = lerpf(0.72, 1.10, smoothstep(0.0, 1.0, post / 0.085))
	elif post < 0.22:
		f_idx = 1
		var k := smoothstep(0.0, 1.0, (post - 0.085) / 0.135)
		sc = lerpf(1.06, 1.24, k)
		lift = lerpf(0.35, 0.48, k)
	elif post < 0.39:
		f_idx = 2
		var k := smoothstep(0.0, 1.0, (post - 0.22) / 0.17)
		sc = lerpf(1.16, 1.28, k)
		lift = lerpf(0.55, 0.85, k)
	else:
		f_idx = 3
		var k := smoothstep(0.0, 1.0, (post - 0.39) / maxf(0.05, EXPLOSION_SEC - 0.39))
		sc = lerpf(1.20, 1.45, k)
		lift = lerpf(0.65, 0.95, k)
		alpha = 1.0 - smoothstep(0.18, 1.0, k)
	boom_sp.texture = frames[mini(f_idx, frames.size() - 1)]
	boom_sp.scale = Vector3.ONE * sc
	boom_sp.global_position = _pull_forward(to_p + Vector3.UP * lift, _pull + 0.35)
	boom_sp.modulate = Color(1.12, 1.04, 0.92, alpha) if crit else Color(1.0, 1.0, 1.0, alpha)
	boom_sp.visible = alpha > 0.01


func _point_on_tower(side_ratio: float, up_ratio: float) -> Vector3:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return global_position + Vector3(_facing * _top * side_ratio, _top * up_ratio, 0.0)
	var b := cam.global_basis
	return global_position + b.x * (_facing * _top * side_ratio) + b.y * (_top * up_ratio)


func _muzzle_world() -> Vector3:
	return _point_on_tower(float(_prof["muzzle_side"]), float(_prof["muzzle_up"]))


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


static func fract_f(x: float) -> float:
	return x - floorf(x)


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
	mat.shader = BLAST_SHADER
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
	var mesh := PrismMesh.new()
	mesh.size = Vector3(0.65, 1.85, 0.55) * size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mesh.material = mat
	p.mesh = mesh
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	ramp.colors = PackedColorArray([c_start, c_end, Color(c_end.r, c_end.g, c_end.b, 0.0)])
	p.color_ramp = ramp
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _make_smoke(count: int, life: float, v_min: float, v_max: float, radius: float, c_start: Color, c_end: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = count
	p.lifetime = life
	p.direction = Vector3.UP
	p.spread = 50.0
	p.initial_velocity_min = v_min
	p.initial_velocity_max = v_max
	p.gravity = Vector3(0.0, 2.5, 0.0)
	p.damping_min = 2.0
	p.damping_max = 3.4
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.35))
	curve.add_point(Vector2(0.35, 0.92))
	curve.add_point(Vector2(1.0, 1.32))
	p.scale_amount_curve = curve
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mesh.material = mat
	p.mesh = mesh
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.35, 0.72, 1.0])
	ramp.colors = PackedColorArray([c_start, c_end, Color(c_end.r, c_end.g, c_end.b, 0.52), Color(c_end.r, c_end.g, c_end.b, 0.0)])
	p.color_ramp = ramp
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
