## 「신의 축복」 창이 열리는 연출: 어둠 속의 용사에게 하늘에서 빛기둥이 내려와 닿고(struck), 거기서 튄 불씨가 칸마다 날아가 하나씩 켠다(lit).
## 입력을 막지 않는다. 무대를 누르면 끝까지 건너뛴다. 이 노드 = 앞쪽의 불씨와 깃털빛, shaft = 용사 뒤의 빛기둥 (radiance_dawn.gdshader)
extends Control

signal struck
signal lit(index: int)

const GLOW := preload("res://art/gacha/spark_dot.png")
const SPARK := preload("res://art/gacha/spark_star.png")
const FALL_AT := 0.10
const HIT := 0.46
const OPEN_SEC := 0.34
const FADE_SEC := 1.5
## 불씨: 닿고 나서 첫 불씨까지 · 다음 칸까지 · 날아가는 시간
const LAUNCH := 0.08
const APART := 0.13
const FLY := 0.36
const LAST := 3.4
const TAIL := 10
const MOTES := 30
const WARM := Color("ffb04e")
const PALE := Color("ffe9b8")

var shaft := ColorRect.new()
var _mat := ShaderMaterial.new()
var _foot := Vector2.ZERO
var _chest := Vector2.ZERO
var _goals: Array[Vector2] = []
var _age := LAST
var _hit := false
var _lit := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var mix := ShaderMaterial.new()
	mix.shader = preload("res://game/ui/light_mix.gdshader")
	material = mix
	_mat.shader = preload("res://game/ui/radiance_dawn.gdshader")
	shaft.material = _mat
	shaft.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shaft.hide()


func _ready() -> void:
	set_process(false)


func start() -> void:
	_age = 0.0
	_hit = false
	_lit = 0
	show()
	shaft.show()
	_paint()
	set_process(true)


## 무대의 배치: 발밑 · 가슴 · 칸들의 가운데 (배치가 바뀔 때마다)
func aim(foot: Vector2, chest: Vector2, goals: Array[Vector2]) -> void:
	_foot = foot
	_chest = chest
	_goals = goals


func is_dark() -> bool:
	return is_processing() and not _hit


## 어두운 동안의 용사 색: 그림자 → 닿는 순간 하얗게 → 제 색
func tint() -> Color:
	if not is_processing():
		return Color.WHITE
	if not _hit:
		return Color(0.13, 0.12, 0.22).lerp(Color(0.30, 0.23, 0.24), smoothstep(FALL_AT, HIT, _age))
	return Color(1.0, 1.0, 1.0).lerp(Color(1.75, 1.55, 1.2), pow(1.0 - clampf((_age - HIT) / 0.45, 0.0, 1.0), 2.0) * Calm.light())


## 남은 차례를 한꺼번에 끝낸다: 창이 닫히거나 무대를 누르면
func finish() -> void:
	if not is_processing():
		return
	_age = maxf(_age, _landing(_goals.size()))
	_tell()


func stop() -> void:
	finish()
	set_process(false)
	hide()
	shaft.hide()


func _landing(i: int) -> float:
	return HIT + LAUNCH + APART * i + FLY


func _process(delta: float) -> void:
	_age += minf(delta, 0.05)
	_tell()
	if _age >= LAST:
		stop()
		return
	_paint()
	queue_redraw()


func _tell() -> void:
	if not _hit and _age >= HIT:
		_hit = true
		struck.emit()
	while _hit and _lit < _goals.size() and _age >= _landing(_lit):
		_lit += 1
		lit.emit(_lit - 1)


func _paint() -> void:
	var since := _age - HIT
	var glare := Calm.light()
	var spread := 1.0 - pow(1.0 - clampf(since / OPEN_SEC, 0.0, 1.0), 3.0)
	_mat.set_shader_parameter("clock", _age)
	_mat.set_shader_parameter("dawn_area", size)
	_mat.set_shader_parameter("dawn_foot", _foot)
	_mat.set_shader_parameter("dawn_fall", pow(clampf((_age - FALL_AT) / (HIT - FALL_AT), 0.0, 1.0), 1.8))
	_mat.set_shader_parameter("dawn_open", spread)
	_mat.set_shader_parameter("dawn_force", smoothstep(FALL_AT * 0.5, FALL_AT * 1.6, _age) * pow(1.0 - clampf(since / FADE_SEC, 0.0, 1.0), 1.7) * lerpf(0.55, 1.0, glare))
	_mat.set_shader_parameter("dawn_hit", pow(1.0 - clampf(since / 0.42, 0.0, 1.0), 2.0) * glare if since >= 0.0 else 0.0)


## 더해지는 빛 (곱해 둔 투명도라 알파 0 = 더하기)
func _light(tex: Texture2D, at: Vector2, wide: float, tone: Color, power: float) -> void:
	draw_texture_rect(tex, Rect2(at - Vector2.ONE * wide * 0.5, Vector2.ONE * wide), false, Color(tone.r * power, tone.g * power, tone.b * power, 0.0))


func _draw() -> void:
	_draw_motes(_age - HIT)
	for i: int in _goals.size():
		var t := (_age - _landing(i)) / FLY + 1.0
		if t > 0.0 and t < 1.0:
			_draw_seed(i, t)


## 용사에게서 칸으로: 크게 휘어 오르며 꼬리를 끈다
func _draw_seed(i: int, t: float) -> void:
	for j: int in range(TAIL, -1, -1):
		var back := maxf(0.0, t - j * 0.032)
		var share := 1.0 - float(j) / (TAIL + 1)
		_light(GLOW, _seed_at(i, back), lerpf(16.0, 58.0, share), WARM.lerp(PALE, share * share), 0.75 * share * share)
	_light(SPARK, _seed_at(i, t), 74.0, PALE, 0.9)


func _seed_at(i: int, t: float) -> Vector2:
	var goal := _goals[i]
	var k := t * t * (3.0 - 2.0 * t)
	var side := signf(goal.x - _chest.x)
	return _chest.bezier_interpolate(_chest + Vector2(side * 30.0, -150.0), goal + Vector2(-side * 90.0, -70.0), goal, k)


## 닿은 자리에서 솟았다가 천천히 내려오는 빛가루
func _draw_motes(since: float) -> void:
	if since < 0.0:
		return
	for i: int in MOTES:
		var own := fmod(i * 0.618034, 1.0)
		var other := fmod(i * 0.754877 + 0.3, 1.0)
		var life := since / lerpf(1.5, LAST - HIT, other)
		if life >= 1.0:
			continue
		var rise := 1.0 - pow(1.0 - minf(1.0, since / 0.7), 3.0)
		var at := _foot + Vector2((own - 0.5) * 470.0 * rise + 13.0 * sin(since * 1.9 + i), -(60.0 + 300.0 * other) * rise + 46.0 * since * since * 0.5)
		var star := i % 4 == 0
		var fade := (1.0 - life) * minf(1.0, since * 8.0) * (0.70 + 0.30 * sin(since * 9.0 + i * 1.9))
		_light(SPARK if star else GLOW, at, 40.0 if star else 13.0 + 9.0 * own, PALE if star else WARM, fade)
