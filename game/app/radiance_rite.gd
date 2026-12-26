## 「신의 축복」을 한 단계 올리는 의식. 방이 어두워지고, 쓴 만큼의 용의 비늘이 날아올라 둘레를 돌다가 하나씩 스며들고(struck), 숨을 멈춘 뒤 터진다(bloomed).
## 단계마다 다르다 (PLAN). 몸 오로라 = 불의 고리 → 천장까지 솟는 불기둥과 황금 불사조 → 잿불룡이 뿜은 불을 두 줄기로 감고 터짐.
## 타격 축복 = 하늘 창에서 쏟아지는 불숨 → 문장의 네 끝에서 솟아 한 점에 모였다 내리꽂히는 불줄기 → 하늘에 나타난 황금 사자의 불숨과 빛기둥.
## 끝나면 새 단계의 이름이 뜨고(radiance_crown) 불씨가 단계 판에 도장을 찍는다(landed). 불은 radiance_blaze, 연기는 radiance_smoke, 빛줄기는 radiance_threads, 그림은 radiance_omen, 어둠과 빛은 radiance_rite.gdshader.
## 이 노드 = 용사의 앞, behind = 용사의 뒤 (AuraSheet 가 사이에 용사를 둔다). 입력을 막지 않고 규칙도 바꾸지 않는다 (재화는 이미 빠졌다)
extends Control

signal struck(share: float)
signal bloomed
signal landed

const Light := preload("res://game/ui/radiance_rite.gdshader")
const Beast := preload("res://game/app/radiance_beast.gd")
const Warp := preload("res://game/ui/radiance_warp.gdshader")
const Blaze := preload("res://game/app/radiance_blaze.gd")
const Omen := preload("res://game/app/radiance_omen.gd")
const Smoke := preload("res://game/app/radiance_smoke.gd")
const Threads := preload("res://game/app/radiance_threads.gd")
const Crown := preload("res://game/app/radiance_crown.gd")
const SCALE := preload("res://art/ui/icons/scale.png")
const GLOW := preload("res://art/gacha/spark_dot.png")
const SPARK := preload("res://art/gacha/spark_star.png")
## 단계마다: 모으는 초 · 숨을 멈추는 초 · 터진 뒤의 초 · 다가가는 만큼 · 방의 어둠 · 흔들림 · 떠오르는 만큼(키) · 불티의 수 · 이름이 뜨는 때 · 터진 순간 멎는 몫
const PLAN: Array[Dictionary] = [
	{ "gather": 1.15, "hush": 0.16, "after": 2.3, "zoom": 1.08, "dim": 0.52, "shake": 7.0, "lift": 0.03, "sparks": 34, "name": 0.34, "stop": 0.55 },
	{ "gather": 1.75, "hush": 0.24, "after": 3.5, "zoom": 1.15, "dim": 0.68, "shake": 14.0, "lift": 0.10, "sparks": 64, "name": 1.18, "stop": 0.32 },
	{ "gather": 2.80, "hush": 0.36, "after": 3.8, "zoom": 1.25, "dim": 0.88, "shake": 24.0, "lift": 0.20, "sparks": 104, "name": 1.05, "stop": 0.18 }]
const FLY := 0.50
const TILT := 0.30
## 문장의 네 끝 (문장 반지름의 배수: 여기서 불줄기가 솟는다) · 맺힌 불덩이가 떨어지는 초
const TIPS: Array[Vector2] = [Vector2(-0.70, 0.0), Vector2(0.0, 0.70), Vector2(0.70, 0.0), Vector2(0.0, -0.70)]
const SEAL := 1.42
const DROP_SEC := 0.13
const BIRD_SEC := 1.55
## 터진 순간 시간이 느려지는 동안 (의식의 초)
const STOP_SEC := 0.045
## 이름이 뜬 뒤 불씨가 떠나는 때 · 날아가는 초
const SEED_AT := 0.61
const SEED_SEC := 0.48
const FIRE := [Color("f07a30"), Color("f28f34"), Color("ee6a22")]
const HOLY := Color("ffd98a")

var behind := Control.new()
var holy := false
var step := 1
var _gloom := ColorRect.new()
var _front := ColorRect.new()
var _beast := Beast.new()
var _blaze := Blaze.new()
var _smoke := Smoke.new()
var _threads := Threads.new()
## 불을 뿜는 입: 자리 (px) 와 이글거리는 세기 (z)
var _muzzle := Vector3.ZERO
var _warp := ColorRect.new()
var _sign := Crown.new()
var _plan: Dictionary = PLAN[0]
var _from := Vector2.ZERO
var _foot := Vector2.ZERO
var _mark := Vector2.ZERO
var _unit := 280.0
var _goal := Vector2.ZERO
var _count := 0
var _age := 0.0
var _landed := 0
var _told := 0
var _bloomed := false
var _sealed := false
var _jolt := 0.0
## 창이 열린 뒤 보이지 않게 그려 보는 장면의 수 (rehearse)
var _dry := 0
## 두 불줄기의 머리 (x · y = 자리, z = 깊이)
var _tips := PackedVector3Array()


func _init() -> void:
	for part: Control in [self, behind, _gloom, _front, _beast, _warp]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		part.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for part: Control in [self, behind]:
		part.material = ShaderMaterial.new()
		(part.material as ShaderMaterial).shader = preload("res://game/ui/light_mix.gdshader")
	for pair: Array in [[_gloom, 1.0], [_front, -1.0]]:
		var mat := ShaderMaterial.new()
		mat.shader = Light
		mat.set_shader_parameter("rite_way", pair[1])
		(pair[0] as ColorRect).material = mat
	for part: Control in [_gloom, _beast, _smoke.behind, _blaze.behind]:
		part.show_behind_parent = true
		behind.add_child(part)
	for part: Control in [_smoke.front, _blaze.front, _front]:
		part.show_behind_parent = true
		add_child(part)
	_warp.material = ShaderMaterial.new()
	(_warp.material as ShaderMaterial).shader = Warp
	add_child(_warp)
	add_child(_sign)
	behind.draw.connect(_draw_behind)


func _ready() -> void:
	_rest()


## 무대의 배치 (이 노드 안의 자리): 발밑 · 용사의 키 · 슬라임의 발밑 · 이름이 뜨는 칸
func aim(foot: Vector2, unit: float, target: Vector2, crown: Rect2) -> void:
	_foot = foot
	_unit = maxf(1.0, unit)
	_mark = (target - foot) / _unit * Vector2(1.0, -1.0)
	_sign.position = crown.position
	_sign.size = crown.size


## from = 비늘이 떠나는 자리, goal = 도장이 찍히는 자리, title = 새 단계의 이름
func start(p_step: int, p_holy: bool, from: Vector2, goal: Vector2, count: int, title: String) -> void:
	step = clampi(p_step, 1, PLAN.size())
	holy = p_holy
	_plan = PLAN[step - 1]
	_from = from
	_goal = goal
	_count = maxi(1, count)
	_blaze.dress(step, holy)
	_smoke.dress(_tone())
	_sign.wear(step, holy, title, _tone())
	_dry = 0
	_tips.clear()
	_age = 0.0
	_landed = 0
	_told = 0
	_jolt = 0.0
	_bloomed = false
	_sealed = false
	_beast.visible = _dragon()
	if _dragon():
		_beast.wake()
	for part: Control in [self, behind]:
		part.show()
	set_process(true)
	_paint()


func is_playing() -> bool:
	return is_processing() and _dry == 0


## 터진 불이 걷히고 있다 (새 단계의 모습이 드러날 때)
func is_over() -> bool:
	return is_playing() and _since() > 0.55


## 터지는 순간으로, 이미 터졌으면 끝으로 건너뛴다 (무대를 누르면)
func skip() -> void:
	if not is_playing():
		return
	if not _bloomed:
		_age = maxf(_age, _peak())
		_landed = _count
	else:
		_seal()
		_age = maxf(_age, _peak() + float(_plan["after"]) - 0.35)


func stop() -> void:
	_rest()


func _rest() -> void:
	set_process(false)
	_dry = 0
	for part: Control in [self, behind]:
		part.hide()


func _dragon() -> bool:
	return step >= 3 and not holy


func _peak() -> float:
	return float(_plan["gather"]) + float(_plan["hush"])


## 모은 몫 0 ~ 1
func _gather() -> float:
	return clampf(_age / float(_plan["gather"]), 0.0, 1.0)


func _hush() -> float:
	return 0.0 if _bloomed else clampf((_age - float(_plan["gather"])) / float(_plan["hush"]), 0.0, 1.0)


## 터진 뒤의 초 (아직이면 -1)
func _since() -> float:
	return _age - _peak() if _bloomed else -1.0


## 불씨가 월계관을 떠나는 때 (터진 뒤의 초)
func _due() -> float:
	return float(_plan["name"]) + SEED_AT


func _leave() -> float:
	return 1.0 - smoothstep(float(_plan["after"]) - 0.7, float(_plan["after"]), _since()) if _bloomed else 1.0


## 화면이 다가간 만큼 (1 = 그대로): 모으는 동안 천천히, 숨을 멈출 때 바짝, 터지면 튕겨 나온다
func zoom() -> float:
	if not is_playing():
		return 1.0
	var full := float(_plan["zoom"]) - 1.0
	if _bloomed:
		return 1.0 + full * exp(-_since() * 3.4) * cos(minf(_since() * 5.0, PI * 0.5)) * _leave()
	return 1.0 + full * (0.72 * smoothstep(0.0, 1.0, _gather()) + 0.28 * _hush())


## 용사가 가운데로 오도록 화면이 미끄러진 몫
func pan() -> float:
	if not is_playing():
		return 0.0
	return smoothstep(0.0, 0.5, _gather()) * (1.0 - smoothstep(0.55, 1.05, _since()) if _bloomed else 1.0)


## 판과 카드가 물러난 몫: 도장을 찍기 전에 돌아온다
func aside() -> float:
	if not is_playing():
		return 0.0
	return smoothstep(0.10, 0.42, _age) * (1.0 - smoothstep(_due() - 0.35, _due() + 0.05, _since()) if _bloomed else 1.0)


## 이름이 떠 있는 만큼
func named() -> float:
	return _sign.seen() if is_playing() and _bloomed else 0.0


## 용사가 떠오른 높이 (키의 배수)
func lift() -> float:
	if not is_playing() or holy:
		return 0.0
	var high := float(_plan["lift"])
	if _bloomed:
		return high * maxf(0.0, 1.0 - pow(_since() / 0.42, 2.0))
	return high * smoothstep(0.25, 1.0, _gather()) + 0.010 * sin(_age * 7.0) * _gather() * float(step > 1)


## 슬라임이 겁먹은 만큼 (타격 축복을 모으는 동안)
func dread() -> float:
	return maxf(0.01, smoothstep(0.30, 1.0, _gather())) if is_playing() and holy and not _bloomed else 0.0


func shake() -> Vector2:
	if not is_playing():
		return Vector2.ZERO
	var rumble := pow(_gather(), 3.0) * (1.0 - _hush()) * 0.13 if not _bloomed else 0.0
	return Vector2(sin(_age * 97.0) + sin(_age * 61.0), cos(_age * 83.0) + sin(_age * 71.0)) * 0.5 * float(_plan["shake"]) * (rumble + _jolt * _jolt) * Calm.shake()


## 불이 방을 비추는 세기 (0 = 불이 없다). 기둥 · 벽 · 용사가 이만큼 물든다: 불만 밝고 방이 그대로면 오려 붙인 그림처럼 보인다
func blaze() -> float:
	if not is_playing():
		return 0.0
	if not _bloomed:
		return (0.30 + 0.10 * step if holy else 0.40 + 0.20 * step) * smoothstep(0.28, 1.0, _gather()) * (1.0 - 0.75 * _hush())
	return (0.60 + 0.25 * step if holy else 0.75 + 0.30 * step) * exp(-maxf(0.0, _since() - (0.30 if holy else [0.15, 0.55, 0.45][step - 1])) * 1.7)


## 용사를 치받는 바람의 세기 (0 ~ 1.3)
func gust() -> float:
	if not is_playing():
		return 0.002 if is_processing() else 0.0
	var share := 0.55 if holy else 0.75 + 0.18 * step
	if _bloomed:
		return share * exp(-maxf(0.0, _since() - 0.35) * 1.3) * _leave()
	return share * 0.60 * smoothstep(0.25, 1.0, _gather()) * (1.0 - 0.85 * _hush())


func tone() -> Color:
	return Color("f5bc62") if holy else _tone()


## 용사의 색: 어둠 속에서 불빛만 받다가 숨을 멈추면 검은 윤곽이 되고, 터지면 달아올랐다 식는다
func tint() -> Color:
	if not is_playing():
		return Color.WHITE
	var dark := float(_plan["dim"])
	if _bloomed:
		return Color.WHITE.lerp(Color(1.9, 1.62, 1.22), exp(-_since() * 5.5) * (0.35 if holy else 0.8) * Calm.light()) * Color.WHITE.lerp(Color(1.10, 0.96, 0.78), minf(1.0, blaze()))
	var fed := Color(0.98, 0.93, 0.86) if holy else Color(1.0, 0.86, 0.72).lerp(Color(1.22, 1.02, 0.80), _gather() * _gather())
	return Color.WHITE.lerp(fed, minf(1.0, _age * 3.0)).lerp(Color(0.16, 0.10, 0.15), _hush() * dark)


## 창을 열 때 보이지 않게 몇 장면 그려 본다: 처음 올리는 순간에 그래픽 칩이 새 셰이더를 준비하느라 불이 빠지거나 멈칫하지 않게
func rehearse() -> void:
	if is_processing():
		return
	_dry = 12
	_age = 0.0
	_bloomed = false
	for part: Control in [self, behind]:
		part.show()
	set_process(true)


func _process(delta: float) -> void:
	if _dry > 0:
		_dry -= 1
		_paint()
		_blaze.warm()
		_smoke.warm()
		_warp.show()
		_beast.rehearse(_dry == 11)
		if _dry == 0:
			_rest()
		return
	_age += delta * (float(_plan["stop"]) if _bloomed and _since() < STOP_SEC else 1.0)
	_jolt = maxf(0.0, _jolt - delta * 2.6)
	while _landed < _count and _age >= _absorbed(_landed):
		_landed += 1
		_jolt = maxf(_jolt, 0.22)
		struck.emit(float(_landed) / _count)
	_beat()
	if not _bloomed and _age >= _peak():
		_bloomed = true
		_jolt = 1.0
		_cry(true)
		bloomed.emit()
	if _bloomed and _since() >= _due() + SEED_SEC:
		_seal()
	if _bloomed and _since() >= float(_plan["after"]):
		_rest()
		return
	_paint()


func _seal() -> void:
	if not _sealed:
		_sealed = true
		landed.emit()


## 모으는 동안의 박자: [모은 몫, 할 일]
func _beat() -> void:
	var beats: Array[float] = [0.0]
	if holy and step == 2:
		beats.append_array([0.52, 0.66, 0.80, 0.94])
	elif step == 3:
		beats.append_array([0.10, 0.44, 0.72])
	while _told < beats.size() and _gather() >= beats[_told] and not _bloomed:
		_cry(false)
		_told += 1


func _cry(open: bool) -> void:
	if open:
		Sfx.play("gacha_legend" if step == 3 else "gacha_rare" if step == 2 else "gacha_burst")
		if holy:
			Sfx.play("land_holy_light")
			if step == 3:
				Sfx.play("land_lightning")
		else:
			Sfx.play("land_meteor" if step == 3 else "land_fireball" if step == 2 else "burst_fire")
	elif _told == 0:
		Sfx.play("gacha_charge" if step == 2 else "gacha_rise")
	elif holy and step == 2:
		_jolt = maxf(_jolt, 0.55)
		Sfx.play("gacha_beat")
	elif holy:
		Sfx.play(["raid_bell_low", "raid_bell_high", "gacha_tense"][_told - 1])
	else:
		_jolt = maxf(_jolt, 0.5 if _told != 2 else 0.0)
		Sfx.play(["raid_roar", "gacha_tense", "raid_breath"][_told - 1])


## 비늘 i 가 떠나는 때 · 스며드는 때
func _launch(i: int) -> float:
	return float(_plan["gather"]) * 0.26 * i / maxf(1.0, _count - 1.0)


func _absorbed(i: int) -> float:
	return float(_plan["gather"]) * lerpf(0.70, 0.98, float(i + 1) / _count)


## 비늘이 스며드는 자리: 몸은 가슴, 타격은 슬라임의 머리 위
func _core() -> Vector2:
	return _at(_mark + Vector2(0.0, 1.30)) if holy else _at(Vector2(0.0, 0.46 + lift()))


## 발밑에서 잰 자리(키의 배수, 위가 +y) → 이 노드 안의 자리
func _at(p: Vector2) -> Vector2:
	return _foot + Vector2(p.x, -p.y) * _unit


## 비늘의 자리 (x · y) 와 깊이 (z: 앞이 +)
func _orbit(i: int, age: float) -> Vector3:
	var ring := i % 2 if _count > 6 else 0
	var born := _launch(i)
	var spin := (1.5 * age + 1.9 * age * age / float(_plan["gather"])) * (1.0 if ring == 0 else -1.0)
	var turn := TAU * i / _count + spin
	var fall := clampf((age - (_absorbed(i) - 0.30)) / 0.30, 0.0, 1.0)
	var wide := lerpf(0.86 if ring == 0 else 0.66, 0.0, fall * fall) * _unit
	var core := _core()
	var high := lerpf(0.10 if ring == 0 else -0.24, 0.0, fall) * _unit
	var seat := core + Vector2(cos(turn) * wide, sin(turn) * wide * TILT + high)
	var t := clampf((age - born) / FLY, 0.0, 1.0)
	if t < 1.0:
		var k := t * t * (3.0 - 2.0 * t)
		seat = _from.bezier_interpolate(_from + Vector2(-0.30 * _unit, -0.75 * _unit), seat + Vector2(0.5 * _unit, -0.35 * _unit), seat, k)
	return Vector3(seat.x, seat.y, sin(turn) if t >= 1.0 else 1.0)


## 어둠 속에서 눈이 먼저 켜지고, 몸을 일으켜 날개를 펴고, 덮치듯 머리를 내밀어 불을 뿜는다. 세로 화면은 머리 위가 좁다 → 뿔이 잘리지 않게 작고 낮게 선다
func _paint_beast() -> void:
	var g := _gather()
	var gone := smoothstep(0.04, 0.42, _since())
	var roar := smoothstep(0.42, 0.50, g) * (1.0 - smoothstep(0.72, 0.84, g))
	var lunge := exp(-pow((g - 0.53) * 8.0, 2.0)) + 0.8 * exp(-maxf(0.0, _since()) * 5.0) * float(_bloomed)
	var room := _foot.y / _unit
	var high := minf(1.78, room - 0.34)
	_beast.pose(_at(Vector2(0.0, lerpf(high - 0.50, high, smoothstep(0.10, 0.46, g)) + 0.10 * gone)), 4.5 * clampf(room / 2.28, 0.6, 1.0) * _unit, _age, smoothstep(0.03, 0.12, g) * (1.0 - gone),
			smoothstep(0.14, 0.42, g) * (1.0 - gone), smoothstep(0.16, 0.58, g), lunge * clampf((high - 1.2) * 2.0, 0.2, 1.0), roar, minf(1.15, 0.10 * g + 0.75 * roar + 0.55 * blaze()))
	_beast.visible = _since() < 0.42


func _paint() -> void:
	for part: Control in [behind, _gloom, _front, _beast, _warp]:
		part.position = Vector2.ZERO
		part.size = size
	if _dragon():
		_paint_beast()
	var g := _gather()
	var since := _since()
	var quiet := 1.0 - _hush()
	var values := { "clock": _age, "grade": float(step), "rite_area": size, "rite_foot": _foot, "rite_unit": _unit, "rite_mark": _mark, "rite_holy": float(holy), "rite_tone": Color("eaa23a") if holy else _tone(),
		"rite_dim": float(_plan["dim"]) * (smoothstep(0.0, 0.32, _age) * lerpf(1.0, 1.12, _hush()) if not _bloomed else 0.36 * exp(-since * 1.1) * _leave()) * (1.0 - 0.30 * minf(1.0, blaze())),
		"rite_pool": (0.22 + 0.40 * g) * g * quiet if not _bloomed else 0.85 * exp(-since * 1.3),
		"rite_flash": exp(-since * (15.0 if holy else 9.0)) * (0.55 + 0.20 * step) * Calm.light() if _bloomed else 0.0,
		"rite_wave": Vector2(_wave_wide(since), minf(1.0, 1.7 * exp(-since * 1.9)) * (0.75 if holy else 1.0)) if _bloomed else Vector2(0.62 + 0.05 * step, 0.0 if holy else 0.55 * smoothstep(0.28, 1.0, g) * lerpf(0.5, 1.0, quiet)),
		"rite_beams": _beams(g, since), "rite_column": _column(since) }
	for plate: ColorRect in [_gloom, _front]:
		for key: String in values:
			(plate.material as ShaderMaterial).set_shader_parameter(key, values[key])
	_blaze.begin()
	_muzzle.z = 0.0
	if _bloomed:
		_erupt(since)
	elif not holy:
		_kindle(g, quiet)
	elif step == 2:
		_gush(g)
	if holy:
		_pour()
	_blaze.finish()
	_fume(g, since)
	behind.queue_redraw()
	_sign.play(since - float(_plan["name"]) if _bloomed else -1.0, _leave())
	_bend(g, since)
	queue_redraw()


## 공기가 휘는 것: 불을 모으는 동안의 아지랑이와 터진 순간의 충격파. 할 일이 없으면 화면을 베끼지 않는다
func _bend(g: float, since: float) -> void:
	var heat := 0.0 if holy or step == 1 else (0.75 * smoothstep(0.45, 1.0, g) * (1.0 - _hush()) if not _bloomed else exp(-since * 1.6))
	_warp.visible = heat > 0.02 or (_bloomed and since < 1.5)
	if not _warp.visible:
		return
	var mat := _warp.material as ShaderMaterial
	for pair: Array in [["clock", _age], ["warp_area", size], ["warp_unit", _unit], ["warp_heart", _core() if not holy else _at(_mark + Vector2(0.0, 0.15))],
			["warp_since", since if _bloomed else 9.0], ["warp_heat", heat * Calm.shake()], ["warp_power", [0.45, 0.62, 1.0][step - 1] * Calm.shake()]]:
		mat.set_shader_parameter(pair[0], pair[1])


## 모으는 동안: 발밑의 불이 차오르고 숨을 멈추면 꺼질 듯 낮아진다. 3단계는 용이 뿜은 불이 두 줄기로 몸을 감고 오른다
func _kindle(g: float, quiet: float) -> void:
	var grown := smoothstep(0.28, 1.0, g)
	var fed := smoothstep(0.55, 0.70, g) if step == 3 else 0.0
	var wide := (0.62 + 0.05 * step) * _unit
	var cold := 0.42 * (1.0 - grown) + 0.16 * (1.0 - quiet)
	_blaze.whirl(_foot, wide, (0.34 + 0.05 * step) * lerpf(0.55, 1.0, grown) * _unit, 2 + step, 2.3, -_age * (2.8 + 2.6 * g), 0.16 * _unit * grown, _age, 1.04, cold + 0.30 * (1.0 - smoothstep(0.0, 0.35, grown)))
	if fed > 0.0:
		_blaze.band(Blaze.WALL, _foot, wide * 1.12, 1.25 * fed * lerpf(0.5, 1.0, quiet) * _unit, _age, 0.95, 0.5 * (1.0 - fed) + 0.2 * (1.0 - quiet), 2, 3.0 * _unit, 0.26, 1.0)
	if step == 3:
		_breathe(_beast.mouth(), _foot, 1.75, -1.0, smoothstep(0.44, 0.55, g), smoothstep(0.70, 0.84, g), 0.4 * smoothstep(0.72, 0.84, g))
		_coil(lerpf(-0.10, 1.62, smoothstep(0.58, 1.0, g)), lerpf(0.42, 0.66, quiet), -_age * 4.2, 0.55 * (1.0 - smoothstep(0.58, 0.68, g)))


## 터진 뒤: 불이 왕관처럼 벌어지며 솟고 바닥에는 불의 물결이 퍼진다. 1단계 = 허리까지 솟는 고리, 2단계 = 천장까지 솟는 불기둥, 3단계 = 불기둥이 폭발하며 감고 있던 두 줄기를 흩뿌린다
func _erupt(since: float) -> void:
	var up := 1.0 - pow(1.0 - minf(1.0, since / 0.15), 3.0)
	var spent := smoothstep(0.25, 1.0, since * 0.95)
	if holy:
		_smite(since)
	else:
		var far: float = [1.15, 1.75, 2.35][step - 1] * _unit
		_blaze.spill(_foot, far * lerpf(0.10, 0.80, smoothstep(0.10, 0.85, since)), far * (0.12 + 0.95 * (1.0 - exp(-since * 5.0))), 0.20 * _unit, _age, 0.96, spent * 0.97, 1)
		var hold: float = [0.18, 0.62, 0.42][step - 1]
		var cold := smoothstep(hold, hold + 0.75, since) * 0.97
		var wide := (0.62 + 0.06 * step + since * (0.12 if step < 3 else 0.42)) * _unit
		var tall: float = [1.05, 1.25, 1.60][step - 1] * _unit * up
		_blaze.band(Blaze.WALL, _foot, wide, tall, _age, 1.02, cold, 5, (2.3 + 0.4 * step) * _unit, 0.12 + 0.55 * exp(-since * 5.0), 0.42)
		_blaze.band(Blaze.WALL, _foot, wide * 0.80, tall * 1.25, _age, 0.90, cold + 0.04, 6, (2.6 + 0.4 * step) * _unit, 0.04, 0.60)
		if step >= 2:
			var high := up * (4.8 + 0.4 * since) * _unit
			var part := 1.15 * smoothstep(0.06, 0.26, since)
			_blaze.band(Blaze.COLUMN, _foot, 1.05 * _unit, high, _age, 0.74, cold, 7, 6.5 * _unit, 0.03, part, _age * 0.10, 0.22)
			_blaze.band(Blaze.COLUMN, _foot, 0.72 * _unit, high, _age, 0.92, cold + 0.03, 8, 5.2 * _unit, 0.03, part, _age * 0.16, 0.30)
		if step == 3:
			_coil(1.75 + since * 4.6, 0.52 + since * 0.95, -_age * 5.0, smoothstep(0.20, 0.75, since) * 0.9)


func _wave_wide(since: float) -> float:
	return 0.4 + (1.0 - exp(-maxf(0.0, since) * 2.1)) * [1.4, 2.7, 4.3][step - 1]


## 불이 끝나는 자리는 연기로 풀린다: 바닥을 훑은 물결 · 꺼지는 불기둥 · 숨을 다 뱉은 입가
func _fume(g: float, since: float) -> void:
	_smoke.begin()
	if _bloomed:
		var hub := _at(_mark) if holy else _foot
		var late: float = [0.20, 0.42, 0.50][step - 1]
		_smoke.ring(hub, _unit, [1.0, 1.55, 2.1][step - 1], since - [0.14, 0.34, 0.34][step - 1], 8 + 3 * step, 0.62)
		_smoke.plume(hub, _unit, since - late, 4 + 2 * step, [0.7, 2.2, 2.2][step - 1], 0.34, 0.95, 0.50, false)
	if step == 3:
		var from := _lion_mouth() if holy else _beast.mouth()
		_smoke.plume(from, _unit, since - 0.62 if holy else _age - 0.74 * float(_plan["gather"]) if g > 0.0 and since < 0.3 else -1.0, 8, 0.0, 0.55, 0.34, 0.42, holy, 0.24)
	_smoke.finish()


## 불숨 (잿불룡 · 황금 사자 · 하늘): 자세한 것은 radiance_blaze.breath
func _breathe(mouth: Vector2, goal: Vector2, wide: float, near: float, reach: float, left := 0.0, cold := 0.0) -> void:
	_muzzle = Vector3(mouth.x, mouth.y, smoothstep(0.0, 0.25, reach) * (1.0 - smoothstep(0.0, 0.45, left)))
	_blaze.breath(mouth, goal, _unit, wide, near, reach, left, _age, 0.86 if holy else 0.98, cold)


## 타격 축복 2단계: 문장의 네 끝에서 차례로 솟은 불줄기가 휘어져 하늘의 한 점으로 모인다 (터지는 순간 그 점에서 한꺼번에 내리꽂힌다)
func _gush(g: float) -> void:
	var core := _core()
	var spent := smoothstep(-DROP_SEC, 0.0, _age - _peak())
	for i: int in TIPS.size():
		var due := smoothstep(0.0, 1.0, (g - 0.40 - 0.11 * i) / 0.22)
		if due <= 0.0 or spent >= 1.0:
			continue
		var tip := _at(_mark + TIPS[i] * Vector2(1.0, TILT) * SEAL)
		var path := PackedVector3Array()
		for j: int in 29:
			var k := lerpf(spent, due, j / 28.0)
			var spot := tip.bezier_interpolate(tip + Vector2(TIPS[i].x * 0.75, -0.95) * _unit, core + Vector2(TIPS[i].x * 1.15, -0.10) * _unit, core, k)
			path.append(Vector3(spot.x + 0.030 * _unit * sin(k * 10.0 - _age * 13.0 + i) * sin(PI * k), spot.y, 1.0 if TIPS[i].y <= 0.0 else -1.0))
		_blaze.rope(path, 0.30 * _unit * (1.0 - 0.7 * spent), 0.10 * _unit, _age, 4 + i, 1.05, 0.02 + 0.9 * smoothstep(0.35, 0.90, spent), Vector2(spent, due))


## 타격 축복의 불이 쏟아진다: 1단계 = 하늘 창에서, 2단계 = 네 줄기가 모인 점에서, 3단계 = 사자의 입에서. 터지기 직전에 떠나 터지는 순간 땅에 닿는다
func _pour() -> void:
	var late := _age - _peak()
	var hold: float = [0.14, 0.20, 0.52][step - 1]
	var reach := smoothstep(-DROP_SEC, 0.0, late)
	var left := smoothstep(hold, hold + 0.22, late)
	var mouth := _lion_mouth() if step == 3 else _core() if step == 2 else _at(Vector2(_mark.x, _foot.y / _unit + 0.15))
	_breathe(mouth, _at(_mark), [0.62, 0.86, 1.10][step - 1], 1.0, reach, left, 0.35 * left)


## 내리친 신성한 불이 땅을 때리고 바깥으로 번진다. 2단계는 땅의 십자를 따라 네 갈래로
func _smite(since: float) -> void:
	var hub := _at(_mark)
	var up := 1.0 - pow(1.0 - minf(1.0, since / 0.14), 3.0)
	var run := 1.0 - exp(-since * 6.0)
	var hold: float = [0.08, 0.16, 0.46][step - 1]
	var cold := smoothstep(hold, hold + 0.62, since) * 0.97
	var far: float = [0.95, 1.55, 1.95][step - 1] * _unit
	_blaze.spill(hub, far * lerpf(0.10, 0.80, smoothstep(hold, hold + 0.70, since)), far * (0.12 + 0.95 * run), 0.18 * _unit, _age, 0.92, cold, 2, 4 if step == 2 else 0)
	_blaze.band(Blaze.WALL, hub, (0.30 + 0.11 * step + 0.25 * since) * _unit, [0.95, 1.25, 1.35][step - 1] * _unit * up, _age, 0.86, cold, 5, (2.0 + 0.4 * step) * _unit, 0.22 + 0.4 * exp(-since * 5.0), 0.30)


## 하늘의 사자: 콧등의 자리 (px) 와 그림의 너비 (z). 세로 화면은 머리 위가 좁아 작고 낮게 뜬다
func _lion_seat() -> Vector3:
	var room := _foot.y / _unit
	var fit := clampf(room / 2.28, 0.7, 1.0)
	var spot := _at(Vector2(_mark.x, room - 0.74 * fit + 0.10 * (1.0 - smoothstep(0.10, 0.60, _gather())) - 0.07 * _roar()))
	return Vector3(spot.x, spot.y, 2.15 * fit * _unit)


func _lion_mouth() -> Vector2:
	var seat := _lion_seat()
	return Vector2(seat.x, seat.y) + Omen.LION_MOUTH * seat.z


## 사자의 포효: 한 번 으르렁거리고, 숨을 들이켰다가, 터지는 순간 크게 벌린다
func _roar() -> float:
	if _bloomed:
		return minf(1.0, 0.25 + _since() * 16.0) * (1.0 - 0.6 * smoothstep(0.55, 0.95, _since()))
	return 0.75 * smoothstep(0.50, 0.62, _gather()) * (1.0 - smoothstep(0.78, 0.96, _gather())) + 0.10 * _gather()


## 몸을 감아 오르는 두 줄기의 불. head = 머리의 높이, wide = 감는 반지름 (키의 배수)
func _coil(head: float, wide: float, spin: float, cold: float) -> void:
	var tips := _blaze.coil(_foot - Vector2(0.0, lift() * 0.5 * _unit), _unit, head, maxf(-0.04, head - 2.05), wide, spin, _age, cold)
	_tips = tips if not _bloomed and cold < 0.3 else PackedVector3Array()


func _beams(g: float, since: float) -> Vector3:
	var top := _foot.y / _unit * 0.94
	if not holy or step == 2 or _bloomed:
		return Vector3(1.0, 0.0, top)
	return Vector3(smoothstep(0.10, 0.50, g), smoothstep(0.04, 0.20, g) * (1.0 - smoothstep(0.34, 0.58, g) if step == 3 else 0.75 * (1.0 - 0.8 * _hush())), top)


func _column(since: float) -> Vector3:
	if not holy or not _bloomed:
		return Vector3.ZERO
	var top := _foot.y / _unit + 0.4
	if step == 3:
		return Vector3(0.34 * exp(-maxf(0.0, since - 1.1) * 1.4), 0.85 * smoothstep(0.62, 0.95, since) * exp(-maxf(0.0, since - 1.05) * 2.0), -0.6)
	var hold: float = [0.10, 0.25][step - 1]
	var gone := maxf(0.0, since - hold)
	var wide: float = [0.085, 0.16][step - 1]
	return Vector3(wide * (0.55 + 0.45 * minf(1.0, since / 0.12)) * exp(-gone * 2.6), exp(-gone * 2.9), lerpf(top, -0.6, minf(1.0, since / 0.06)))


func _tone() -> Color:
	return HOLY if holy else FIRE[step - 1]


func _draw_behind() -> void:
	_draw_radiance()
	if holy and step >= 2:
		var glow := 0.80 + 0.20 * sin(_age * 9.0) if not _bloomed else 0.25 + 1.5 * exp(-_since() * 2.2)
		Omen.seal(behind, _at(_mark), _unit * SEAL, _unit, smoothstep(0.06, 0.50, _gather()), glow,
				1.0 - 0.5 * _hush() if not _bloomed else 1.0 - smoothstep(0.9, 1.9, _since()))
	if holy and step == 3 and _since() < 1.2:
		var seat := _lion_seat()
		var g := _gather()
		Omen.lion(behind, Vector2(seat.x, seat.y), seat.z, _age, smoothstep(0.06, 0.14, g), smoothstep(0.16, 0.56, g), _roar(), smoothstep(0.62, 1.15, _since()))
	_draw_scales(behind, false)


## 문장의 네 끝이 달아오르고, 불줄기가 모이는 점이 해처럼 부풀어 오른다
func _draw_tips() -> void:
	if step != 2 or _since() > 0.24:
		return
	var g := _gather()
	for i: int in TIPS.size():
		var lit := smoothstep(0.0, 0.5, (g - 0.40 - 0.11 * i) / 0.22) * (1.0 - _hush() * 0.5)
		Omen.light(behind, GLOW, _at(_mark + TIPS[i] * Vector2(1.0, TILT) * SEAL), Vector2(0.95, 0.42) * _unit, _tone(), 1.1 * lit)
	var fed := smoothstep(0.55, 1.0, g)
	Omen.light(behind, GLOW, _core(), Vector2.ONE * _unit * (0.7 + 0.8 * fed + 0.25 * _hush()), Color("ffae44"), 0.9 * fed)
	Omen.light(behind, GLOW, _core(), Vector2.ONE * _unit * (0.30 + 0.40 * fed), Color("fff2cc"), 1.2 * fed)


## 불에서 번지는 빛: 불만 밝고 둘레가 어두우면 오려 붙인 그림처럼 보인다
func _draw_radiance() -> void:
	if holy:
		_draw_tips()
		return
	var g := _gather()
	var since := _since()
	var power := 0.34 * smoothstep(0.30, 1.0, g) * (1.0 - 0.7 * _hush()) if not _bloomed else exp(-maxf(0.0, since - [0.15, 0.55, 0.4][step - 1]) * 2.6)
	var tall: float = [1.4, 4.6, 4.6][step - 1] if _bloomed else 1.2
	var throb := 0.92 + 0.08 * sin(_age * 17.0) * sin(_age * 7.3)
	Omen.light(behind, GLOW, _at(Vector2(0.0, tall * 0.36)), Vector2(2.6 + 0.7 * step, tall * 1.5) * _unit, _tone(), (0.62 if step == 1 or not _bloomed else 0.08) * power * throb)
	Omen.light(behind, GLOW, _foot, Vector2(4.2, 1.5) * (0.7 + 0.2 * step) * _unit, _tone(), (0.55 if step == 1 or not _bloomed else 0.20) * power * throb)


## 불숨이 나오는 입 안의 이글거림: 터지기 전에 차오르고, 불이 떠나면 잦아든다
func _draw_muzzle() -> void:
	var power := _muzzle.z
	var at := Vector2(_muzzle.x, _muzzle.y)
	if step == 3 and power <= 0.0 and not _bloomed:
		at = _lion_mouth() if holy else _beast.mouth()
		power = 0.55 * (smoothstep(0.80, 1.0, _gather()) if holy else smoothstep(0.34, 0.45, _gather()) * (1.0 - smoothstep(0.45, 0.60, _gather())))
	Omen.maw(self, at, _unit, _tone(), power, _age)


func _draw() -> void:
	_threads.begin()
	_draw_scales(self, true)
	_draw_muzzle()
	if not _bloomed:
		_draw_intake()
		for tip: Vector3 in _tips:
			Omen.light(self, GLOW, Vector2(tip.x, tip.y), Vector2.ONE * _unit * 0.62, FIRE[2], 0.8)
			Omen.light(self, SPARK, Vector2(tip.x, tip.y), Vector2.ONE * _unit * 0.42, Color("fff0c0"), 0.9, _age * 3.0)
	if _bloomed:
		_draw_sparks()
		_draw_embers()
		if step == 2 and not holy:
			Omen.phoenix(self, _at(Vector2(0.0, 0.60)), _unit, _since() - 0.12, BIRD_SEC)
		_draw_seed()
	_threads.paint(self)


## 비늘과 꼬리. near = 용사의 앞을 지나는 것
func _draw_scales(on: Control, near: bool) -> void:
	if _bloomed:
		return
	for i: int in _count:
		if _age <= _launch(i) or _age >= _absorbed(i):
			continue
		var seat := _orbit(i, _age)
		if (seat.z >= 0.0) != near:
			continue
		var at := Vector2(seat.x, seat.y)
		var close := 1.0 + 0.22 * seat.z
		var hot := clampf((_age - (_absorbed(i) - 0.30)) / 0.30, 0.0, 1.0)
		for j: int in range(1, 9):
			var past := _orbit(i, maxf(_launch(i), _age - j * 0.020))
			Omen.light(on, GLOW, Vector2(past.x, past.y), Vector2.ONE * _unit * (0.17 - j * 0.013) * close, _tone(), 0.34 * (1.0 - j / 9.0))
		Omen.light(on, GLOW, at, Vector2.ONE * _unit * lerpf(0.30, 0.52, hot) * close, _tone(), 0.55 + 0.45 * hot)
		var side := _unit * lerpf(0.165, 0.05, hot * hot) * close
		var flip := cos(_age * 9.0 + i * 1.3)
		on.draw_set_transform(at, 0.35 * sin(_age * 6.0 + i), Vector2(signf(flip) * maxf(0.28, absf(flip)), 1.0))
		on.draw_texture_rect(SCALE, Rect2(-Vector2.ONE * side * 0.5, Vector2.ONE * side), false, Color.WHITE * (1.0 - 0.7 * hot))
		on.draw_set_transform(Vector2.ZERO)


## 방의 촛불에서 빛이 빨려 든다: 가까울수록 빨라지고 길게 늘어난다
func _draw_intake() -> void:
	var core := _core()
	var force := smoothstep(0.18, 0.7, _gather()) * (1.0 - _hush())
	if force <= 0.0:
		return
	_threads.gather(core, _unit, _age, 16 + 12 * step, _tone(), force)
	Omen.light(self, GLOW, core, Vector2.ONE * _unit * (0.34 + 0.40 * _gather()) * (1.0 + 0.06 * sin(_age * 21.0)), _tone(), 0.75 * force)
	Omen.light(self, SPARK, core, Vector2.ONE * _unit * (0.20 + 0.42 * _gather()), Color.WHITE, 0.6 * force, _age * 0.7)


## 터지는 순간: 굵은 빛줄기가 휘어 뻗고 불티가 꼬리를 끌며 흩어진다
func _draw_sparks() -> void:
	var since := _since()
	var hub := _at(_mark + Vector2(0.0, 0.15)) if holy else _at(Vector2(0.0, 0.5))
	_threads.fan(hub, _unit, since, 7 + 3 * step, 1.3 + 0.55 * step, _tone(), 1.5 * Calm.light())
	_threads.scatter(hub, _unit, since, int(_plan["sparks"]), step, _tone())


## 불이 꺼진 뒤의 여운: 달아오른 바닥에서 불티가 흔들리며 천천히 떠오르고, 오르면서 붉게 식는다
func _draw_embers() -> void:
	var since := _since()
	var hub := _at(_mark) if holy else _foot
	for i: int in 16 + 10 * step:
		var own := fmod(i * 0.618034, 1.0)
		var two := fmod(i * 0.754877 + 0.4, 1.0)
		var life := (since - 0.20 - 0.9 * own) / lerpf(1.3, 2.3, two)
		if life <= 0.0 or life >= 1.0:
			continue
		var way := Vector2.from_angle(i * 2.39996) * sqrt(two) * (0.9 + 0.35 * step) * _unit
		var at := hub + Vector2(way.x + 0.09 * _unit * sin(since * 2.6 + i * 1.7) * life, way.y * TILT - _unit * (0.35 + 0.95 * own) * life * (1.4 - 0.4 * life))
		var glow := smoothstep(0.0, 0.10, life) * (1.0 - life) * (0.65 + 0.35 * sin(since * 11.0 + i * 2.3)) * _leave()
		var thick := _unit * lerpf(0.022, 0.048, two) * (1.0 - 0.4 * life)
		Omen.light(self, GLOW, at, Vector2.ONE * thick * 2.6, _tone().lerp(Color("c23a12"), life), 0.55 * glow)
		Omen.light(self, GLOW, at, Vector2.ONE * thick, Color("fff0c4").lerp(_tone(), life), 1.6 * glow)


## 월계관에서 떨어져 나온 불씨가 단계 판으로 날아간다
func _draw_seed() -> void:
	var fly := (_since() - _due()) / SEED_SEC
	if fly > 0.0 and fly < 1.0:
		for j: int in range(10, -1, -1):
			var share := 1.0 - j / 11.0
			Omen.light(self, GLOW, _seed_at(maxf(0.0, fly - j * 0.030)), Vector2.ONE * _unit * lerpf(0.06, 0.26, share), _tone(), 0.8 * share * share)
		Omen.light(self, SPARK, _seed_at(fly), Vector2.ONE * _unit * 0.34, Color.WHITE, 0.95, fly * 5.0)


func _seed_at(t: float) -> Vector2:
	var from := _sign.position + _sign.crest().get_center()
	var k := t * t * (3.0 - 2.0 * t)
	return from.bezier_interpolate(from + Vector2((_goal.x - from.x) * 0.25, -0.55 * _unit), _goal + Vector2((from.x - _goal.x) * 0.25, -0.35 * _unit), _goal, k)
