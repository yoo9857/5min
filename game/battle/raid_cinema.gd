## 잿불룡 등장: 일식 앞을 나는 실루엣 → 화면을 덮는 급강하 → 착지(한 컷 정지) → 포효와 이름 → 전투 구도.
## 큰 순간은 0.44초 박 위에 놓였다 (data/config/balance.json boss.intro). 소리는 같은 시간표로 섞어 둔 한 줄(art/audio/raid)을 처음에 한 번 튼다.
## 비행은 화면에 그리는 실루엣(RaidEntryFx), 착지부터는 전장에 선 용의 등장 컷(RaidDragon.stage)과 흙먼지(RaidDust)다.
## 재도전은 비행 없이 어둠에서 바로 착지한다. 전투 시간과 조작은 복귀가 끝나면 시작한다. 그림을 굽는 방법은 tools/art/dragon_entry.py.
class_name RaidCinema
extends Node

signal finished
signal landed(at: Vector3)

enum Beat { FLIGHT, LAND, ROAR, RETURN, DONE }

const SKIP_RETURN_SEC := 0.4
const TRACKS := ["res://art/audio/raid/intro.ogg", "res://art/audio/raid/intro_short.ogg"]
## 일식의 방향 (raid_dusk.gdshader) 과 그것을 올려다보는 자리
const SUN := Vector3(0.0, 0.164, -1.0)
const SKY_EYE := Vector3(0.0, 5.65, 4.7)
## 컷이 바뀌는 순서 (boss.intro.cuts 의 시각). rest 는 ready 그림을 다시 쓴다.
const ORDER := ["dive", "brake", "mid", "down", "impact", "fold_half", "fold_shut", "half", "rise", "slam", "ready",
	"r_inhale", "r_start", "r_peak", "r_end", "rest"]
## 컷마다의 몸 기울기 (rad)
const LEAN := { "dive": -0.06, "brake": 0.055, "mid": -0.045, "down": 0.035, "impact": -0.03, "fold_half": -0.015,
	"half": 0.028, "rise": -0.035, "slam": 0.025 }
## 접지의 흰 한 컷이 보이는 길이 (60분의 2초)
const FLASH_SEC := 0.034

var beat := Beat.FLIGHT
## 장면이 시작된 뒤 흐른 시간
var clock := 0.0
var _host: Battle
var _keeper: RaidKeeper
var _dragon: RaidDragon
var _cam: Camera3D
var _cfg: Dictionary
var _cuts: Dictionary
var _curtain := RaidCurtain.new()
var _dust := RaidDust.new()
var _sky := ShaderMaterial.new()
var _voice: AudioStreamPlayer
var _perch := Vector3.ZERO
var _home := Transform3D.IDENTITY
var _home_fov := 52.0
var _land_at := 0.0
var _brief := false
var _running := false
var _struck := false
var _flashed := false
var _time := 0.0
var _left := Transform3D.IDENTITY
var _left_fov := 52.0
var _return_sec := 0.0
var _skipping := false


func setup(host: Battle, keeper: RaidKeeper, cfg: Dictionary, brief: bool) -> void:
	_host = host
	_keeper = keeper
	_dragon = keeper.dragon
	_cam = host._cam
	_cfg = cfg
	_cuts = cfg.cuts
	_perch = keeper.position
	_brief = brief
	_land_at = float(cfg.short_land_sec) if brief else float(cfg.land_sec)
	_home = _cam.global_transform
	_home_fov = _cam.fov
	_return_sec = float(cfg.return_sec)
	_sky.shader = preload("res://game/battle/raid_dusk.gdshader")
	_sky.set_shader_parameter("lattice", NoiseLattice.texture())
	var sky := MeshInstance3D.new()
	var canvas := QuadMesh.new()
	canvas.size = Vector2.ONE * 2.0
	sky.mesh = canvas
	sky.material_override = _sky
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky.extra_cull_margin = 100.0
	add_child(sky)
	var paws := Vector2(RaidDragon.IMPACT_CLAW * _stretch("impact", 0.0, true).x,
			RaidDragon.READY_CLAW * _stretch("ready", 0.0, false).x) * float(cfg.dragon_px)
	add_child(_dust)
	var metrics := _dragon.cel_metrics()
	_dust.setup(_cuts, metrics.x / float(cfg.dragon_px), paws, metrics.y / cos(deg_to_rad(float(cfg.view_pitch))))
	_dust.global_position = _perch
	add_child(_curtain)
	_curtain.skip_requested.connect(skip.bind(false))
	_curtain.fx.plan(_cuts, paws)
	if not brief:
		_curtain.fx.load_flight()
	_dragon.prepare()
	if Sfx.music != null:
		Sfx.music.hold(true)
	_frame(0.0)


func _exit_tree() -> void:
	if Sfx.music != null:
		Sfx.music.hold(false)


## 지금 장면을 끝내고 곧장 전투 구도로 돌아간다. 처음 잠깐은 누른 손가락을 놓는 동작과 구분한다.
func skip(force := false) -> void:
	if force and beat == Beat.RETURN:
		_return_sec = minf(_return_sec, _time + SKIP_RETURN_SEC)
	if beat >= Beat.RETURN or (not force and clock < float(_cfg.skip_guard_sec)):
		return
	_skipping = true
	_return_sec = SKIP_RETURN_SEC
	_enter(Beat.RETURN)


## delta 는 실제 시간 (전투 배속과 무관). 화면 전환의 페이드가 걷힌 뒤에 시계와 소리가 함께 출발한다:
## 출발하는 프레임의 delta(장면을 읽느라 길어진 프레임)는 세지 않고, 그 뒤로는 끊긴 만큼 그림이 따라간다.
func advance(delta: float) -> void:
	if beat == Beat.DONE:
		return
	if not _running and not _skipping:
		if not Router.busy:
			_running = true
			_play()
		_frame(0.0)
		return
	clock += delta
	_time += delta
	_sky.set_shader_parameter("seconds", clock)
	if beat == Beat.RETURN:
		if _voice != null and _skipping:
			_voice.volume_db = lerpf(0.0, -40.0, minf(1.0, _time / _return_sec))
		if _time >= _return_sec:
			_finish()
			return
	else:
		var scene := _scene()
		var hold := float(_cfg.hold_sec)
		if scene >= float(_cuts.impact) + hold and not _struck:
			_struck = true
			landed.emit(_perch)
		if scene >= float(_cfg.end_sec) + hold:
			_enter(Beat.RETURN)
		elif scene - hold >= float(_cuts.r_start):
			beat = Beat.ROAR
		elif clock >= _land_at:
			beat = Beat.LAND
	_frame(delta)


## 착지 장면 안의 시간 (접지의 정지를 포함한다). lead_sec 보다 작으면 아직 비행 중이다.
func _scene() -> float:
	return float(_cfg.lead_sec) + clock - _land_at


func _play() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_voice = AudioStreamPlayer.new()
	_voice.stream = load(TRACKS[1 if _brief else 0]) as AudioStream
	_voice.bus = &"Master"
	_host.add_child(_voice)
	_voice.finished.connect(_voice.queue_free)
	var direct := AudioServer.get_driver_name() == "Dummy" or "--write-movie" in OS.get_cmdline_args()
	_voice.play(0.0 if direct else clampf(AudioServer.get_time_to_next_mix() + AudioServer.get_output_latency(), 0.0, 0.2))


func _enter(next: Beat) -> void:
	if next == Beat.RETURN:
		_left = _cam.global_transform
		_left_fov = _cam.fov
	beat = next
	_time = 0.0


func _finish() -> void:
	_cam.global_transform = _home
	_cam.fov = _home_fov
	beat = Beat.DONE
	_dragon.visible = true
	_keeper.entry_shadow(0.0)
	_dragon.unstage()
	if _voice != null and _skipping:
		_voice.stop()
		_voice.queue_free()
	_curtain.queue_free()
	if Sfx.music != null:
		Sfx.music.hold(false)
	finished.emit()


func _frame(delta: float) -> void:
	var screen := get_viewport().get_visible_rect().size
	var grown := screen.x / RaidEntryFx.DESIGN.x
	var scene := _scene()
	var hit := float(_cuts.impact)
	var hold := float(_cfg.hold_sec)
	var landing := clock >= _land_at and not _skipping
	var frozen := landing and scene >= hit and scene < hit + hold
	var td := scene if scene < hit else maxf(hit, scene - hold)
	var roar := 0.0
	if landing:
		roar = smoothstep(float(_cuts.r_start), float(_cuts.r_start) + 0.10, td) * (1.0 - smoothstep(float(_cuts.r_end) - 0.05, float(_cuts.r_end) + 0.2, td))
	var flash := frozen and not Calm.on() and (scene - hit < FLASH_SEC or not _flashed)
	_pose(td, landing, frozen, flash)
	_dragon.advance(0.0 if frozen else delta)
	var scale := grown
	var open := 1.0
	if _skipping:
		_cam.global_transform = _home
		_cam.fov = _home_fov
		open = 1.0 - smoothstep(0.0, _return_sec, _time)
	elif beat == Beat.RETURN:
		open = 1.0 - _go_home()
	elif landing:
		scale = _ground_view(screen, scene, td, roar)
	else:
		_sky_view()
	_sky.set_shader_parameter("omen", _omen(roar))
	_dust.show_at(td if landing else -1.0)
	var fx := _curtain.fx
	fx.unit = scale
	fx.fly(clock if clock < _land_at and not _skipping and not _brief else -1.0)
	if landing:
		fx.drop_flight()
	fx.seconds = td if landing else -1.0
	fx.ground = _cam.unproject_position(_perch)
	fx.mouth = _cam.unproject_position(_dragon.mouth_point())
	fx.breath = roar * open
	fx.wind = 0.0
	if landing and beat != Beat.RETURN:
		fx.wind = smoothstep(float(_cuts.dive) - 0.10, float(_cuts.dive), td) * (1.0 - smoothstep(float(_cuts.brake), float(_cuts.brake) + 0.10, td))
		_strike(fx, scene, td, frozen, flash)
	else:
		fx.strike(0.0, 1.0, 0.0, 0.0)
	if flash:
		_flashed = true
	fx.refresh()
	var named := td - float(_cuts.r_peak) - 0.10 if landing else -1.0
	_curtain.bars = minf(open, smoothstep(0.0, 0.5, clock + (1.0 if _brief else 0.0)))
	_curtain.title = open * clampf(named / 0.08, 0.0, 1.0)
	_curtain.punch = 1.0 + 0.45 * pow(1.0 - clampf(named / 0.14, 0.0, 1.0), 3.0) - (0.03 * exp(-(named - 0.14) * 14.0) if named > 0.14 else 0.0)
	_curtain.curtain_fade = _veil(open)
	_curtain.hint = not _skipping and clock >= float(_cfg.skip_guard_sec)
	_curtain.clock = clock
	_curtain.refresh()


## 화면을 덮는 어둠: 처음에 걷히고, 덮쳐 오는 배에 다 가려졌다가, 착지 장면에서 다시 걷힌다.
func _veil(open: float) -> float:
	if _skipping:
		return open
	if clock >= _land_at:
		return 1.0 - minf(1.0, (clock - _land_at) / 0.1)
	if _brief:
		return 1.0
	var black := float(_cfg.black_sec)
	return maxf(1.0 - smoothstep(0.0, 0.15, clock), smoothstep(black - 0.10, black, clock))


## 일식의 테두리가 두 번 떨고(전조), 포효할 때 다시 달아오른다.
func _omen(roar: float) -> float:
	var glow := 0.3 * roar * (0.8 + 0.2 * sin(clock * 40.0))
	if not _brief:
		for at: float in [0.05, 0.26]:
			glow += 0.9 * exp(-pow((clock - at) / 0.07, 2.0))
	return glow


## 등장 컷과 그 모양을 정한다: 급강하 → 제동(떠 있는 듯 느려짐) → 뚝 떨어져 접지 → 웅크림 → 일어섬 → 포효.
func _pose(td: float, landing: bool, frozen: bool, flash: bool) -> void:
	if _skipping or beat == Beat.RETURN:
		_dragon.visible = true
		_keeper.entry_shadow(0.0)
		_dragon.stage("ready", 1.0, 1.0, 0.0, Vector2.ZERO, 0.0, 0.0)
		return
	_dragon.visible = landing and td >= float(_cuts.dive)
	if not _dragon.visible:
		_keeper.entry_shadow(INF)
		return
	var cut := "dive"
	for key: String in ORDER:
		if td >= float(_cuts[key]):
			cut = key
	var age := td - float(_cuts[cut])
	var dive := float(_cuts.dive)
	var brake := float(_cuts.brake)
	var hit := float(_cuts.impact)
	var shape := _stretch(cut, age, frozen) * lerpf(0.93, 1.0, smoothstep(dive, hit, td))
	var lean := float(LEAN.get(cut, 0.0)) + 0.05 * (1.0 - smoothstep(dive, brake + 0.12, td))
	if cut == "ready":
		lean += 0.025 * exp(-age * 7.0) * cos(age * 20.0)
	var height := _height(td)
	_keeper.entry_shadow(height)
	var slide := Vector2(46.0 * (1.0 - smoothstep(dive, float(_cuts.down), td)), -height) / float(_cfg.dragon_px)
	var shade := lerpf(0.74, 1.0, smoothstep(brake, hit, td))
	_dragon.stage("ready" if cut == "rest" else cut, shape.x, shape.y, lean, slide, 1.0 if flash else 0.0, 1.0 - pow(shade, 2.2))


## 발 기준점의 땅 위 높이 (시안 px).
func _height(td: float) -> float:
	var dive := float(_cuts.dive)
	var brake := float(_cuts.brake)
	var down := float(_cuts.down)
	var hit := float(_cuts.impact)
	if td < brake:
		return lerpf(1250.0, 470.0, (td - dive) / (brake - dive))
	if td < down:
		return 470.0 - 330.0 * (1.0 - pow(1.0 - (td - brake) / (down - brake), 2.0))
	if td < hit:
		return 140.0 * (1.0 - pow((td - down) / (hit - down), 2.0))
	return 0.0


## 컷마다의 늘어남 · 찌그러짐 (가로, 세로). 접지의 정지 동안은 가장 눌린 모양으로 멈춘다.
func _stretch(cut: String, age: float, frozen: bool) -> Vector2:
	match cut:
		"dive":
			return Vector2(0.94, 1.10)
		"brake":
			return _spring(age, 0.10, -0.09, 13.0, 28.0)
		"mid", "down":
			return Vector2(0.97, 1.05)
		"impact":
			return Vector2(1.13, 0.80) if frozen else _spring(age, 0.13, -0.20, 8.5, 21.0)
		"fold_half":
			return _spring(age, 0.03, -0.04, 12.0, 24.0)
		"fold_shut":
			return Vector2(1.0 + 0.035 * smoothstep(0.0, 0.3, age), 1.0 - 0.055 * smoothstep(0.0, 0.3, age))
		"half":
			return _spring(age, -0.03, 0.05, 12.0, 26.0)
		"rise":
			return _spring(age, -0.06, 0.10, 9.0, 24.0)
		"slam":
			return Vector2(1.03, 0.97)
		"r_inhale":
			return Vector2(1.0 - 0.02 * smoothstep(0.0, 0.32, age), 1.0 + 0.045 * smoothstep(0.0, 0.32, age))
		"r_start":
			return _spring(age, 0.09, -0.07, 10.0, 26.0)
		"r_peak":
			return Vector2(1.03 + 0.008 * sin(age * 40.0), 0.985)
		"r_end":
			return _spring(age, -0.03, 0.03, 10.0, 20.0)
		"rest":
			return _spring(age, 0.03, -0.04, 9.0, 22.0)
	return _spring(age, 0.06, -0.09, 9.0, 25.0)


func _spring(age: float, wide: float, tall: float, damp: float, rate: float) -> Vector2:
	var swing := exp(-age * damp) * cos(age * rate)
	return Vector2(1.0 + wide * swing, 1.0 + tall * swing)


## 비행: 일식을 화면 가운데에 두고 천천히 다가간다.
func _sky_view() -> void:
	var zoom := 1.0 + 0.06 * smoothstep(0.0, float(_cfg.turn_sec), clock)
	var tilt := Basis(Vector3.RIGHT, -0.027 * (zoom - 1.0) / 0.06)
	_cam.global_transform = Transform3D(Basis.looking_at(SUN, Vector3.UP) * tilt, SKY_EYE)
	_cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(float(_cfg.sky_fov)) * 0.5) / zoom))


## 착지: 용의 발이 화면의 정한 자리에 정한 크기로 오도록 카메라를 놓는다. 세로가 짧은 화면에서는 높이에 맞춰 줄여 같은 구도를 지킨다.
## 천천히 다가가고, 접지에서 한 번 튕기고, 접지 · 앞발 · 포효에만 흔들린다. 돌려주는 값은 시안 1px 의 화면 px.
func _ground_view(screen: Vector2, scene: float, td: float, roar: float) -> float:
	var fit := minf(screen.x / RaidEntryFx.DESIGN.x, screen.y / RaidEntryFx.DESIGN.y)
	var hit := float(_cuts.impact)
	var hold := float(_cfg.hold_sec)
	var zoom := 1.035 + 0.02 * minf(1.0, td / 3.3) + 0.075 * roar
	if td >= hit:
		zoom += 0.035 * exp(-(td - hit) * 5.5)
	var jolt := Vector2(0, -26.0 * roar)
	var rel := scene - hit - hold
	if rel >= 0.0:
		var kick := exp(-rel * 8.7)
		jolt += Vector2(5.2 * sin(rel * 43.0), 27.0 * sin(rel * 34.0) + 4.5 * sin(rel * 60.0)) * kick
	var paw := td - float(_cuts.ready)
	if paw >= 0.0:
		jolt += 10.0 * exp(-paw * 11.0) * Vector2(0.23 * sin(paw * 46.0), sin(paw * 41.0))
	var wings := td - float(_cuts.rise)
	if wings >= 0.0:
		jolt.y -= 8.0 * exp(-wings * 10.0) * sin(wings * 24.0)
	if roar > 0.0:
		var shout := td - float(_cuts.r_start)
		var amp := (3.0 + 10.0 * exp(-shout * 8.0)) * roar
		jolt += amp * Vector2(sin(shout * 45.0), 0.9 * sin(shout * 56.0))
	var fov := float(_cfg.view_fov)
	var focal := screen.x * 0.5 / tan(deg_to_rad(fov) * 0.5)
	var centre := screen * 0.5
	var foot := Vector2(float(_cfg.foot[0]), float(_cfg.foot[1])) / RaidEntryFx.DESIGN * screen
	var spot := centre + (foot - centre - jolt * fit) * zoom
	var metrics := _dragon.cel_metrics()
	var depth := metrics.x * focal / (float(_cfg.dragon_px) * fit * zoom) + metrics.y
	var facing := Basis(Vector3.RIGHT, -deg_to_rad(float(_cfg.view_pitch)))
	var offset := Vector3((spot.x - centre.x) * depth / focal, -(spot.y - centre.y) * depth / focal, -depth)
	_cam.global_transform = Transform3D(facing, _perch - facing * offset)
	_cam.fov = fov
	return fit * zoom


## 전투 구도로 물러난다. 돌려주는 값은 진행 (0 → 1).
func _go_home() -> float:
	var back := smoothstep(0.0, 1.0, _time / maxf(_return_sec, 0.01))
	var home_point := _home.origin + _home.basis.z * (_home.affine_inverse() * _perch).z
	var left_point := _left.origin + _left.basis.z * (_left.affine_inverse() * _perch).z
	var focus := left_point.lerp(home_point, back)
	var position := _left.origin.lerp(_home.origin, back)
	_cam.global_transform = Transform3D(Basis.looking_at(focus - position, Vector3.UP), position)
	_cam.fov = lerpf(_left_fov, _home_fov, back)
	return back


## 접지의 한 컷: 흰 용과 방사선만 남는 짧은 순간, 그 뒤 정지가 풀릴 때와 포효의 첫 순간의 번쩍임.
func _strike(fx: RaidEntryFx, scene: float, td: float, frozen: bool, flash: bool) -> void:
	var hit := float(_cuts.impact)
	var rel := scene - hit - float(_cfg.hold_sec)
	var shout := td - float(_cuts.r_start)
	if flash:
		fx.strike(1.0, 1.0, 0.95, 0.0)
	elif frozen:
		fx.strike(0.0, 0.82, 0.55 * (1.0 - clampf((scene - hit - FLASH_SEC) / (float(_cfg.hold_sec) - FLASH_SEC), 0.0, 1.0)), 0.0)
	elif rel >= 0.0 and rel < 0.12:
		fx.strike(0.0, 1.0, 0.0, 0.28 * (1.0 - rel / 0.12))
	elif shout >= 0.0 and shout < 0.16:
		fx.strike(0.0, 1.0, 0.0, 0.20 * (1.0 - shout / 0.16))
	else:
		fx.strike(0.0, 1.0, 0.0, 0.0)
