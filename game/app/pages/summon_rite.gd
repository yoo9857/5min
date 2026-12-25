## 별의 봉인: 쇠사슬 세 줄이 별 결정을 묶고 있고, 끊길 때마다 별이 깨어나며 빛깔이 오른다.
## 전설이면 마지막 사슬 뒤에 불이 모두 꺼지고 심장만 뛰다가, 어둠이 유리처럼 금이 가고 깨지며 금빛이 쏟아진다.
## 시각은 모두 SummonPlan 의 것이고, 사슬의 흔들림만 물리로 움직인다 (건너뛰면 그 자리에서 끊어진다).
extends Control

const Light := preload("res://game/app/pages/summon_light.gd")
const Chain := preload("res://game/app/pages/summon_chain.gd")
const Shatter := preload("res://game/app/pages/summon_shatter.gd")
const STAR := preload("res://art/gacha/star_poses.png")
const CRYSTAL := preload("res://game/app/pages/summon_star.gdshader")
const RING := preload("res://art/gacha/shock_ring.png")
## 고리 그림에서 빛나는 줄이 있는 반지름
const RING_EDGE := 0.86
const RADIUS := 182.0
const STAR_SIZE := 330.0
const POSES := 16.0
const PALE := Color(0.55, 0.83, 1.0)
const HOT := Color(1.0, 0.97, 0.85)
const WAIT_BEAT := 1.15
const CHIPS := 16
## 터진 뒤 유리 조각이 다 날아갈 때까지
const AFTER_SEC := 0.9

var plan: SummonPlan
var _cfg: Dictionary
var _circle := Control.new()
## 별 뒤의 두 줄(0 · 1)과 앞을 가로지르는 줄(2). 앞줄부터 끊긴다
var _chains: Array[Chain] = []
var _star := MeshInstance2D.new()
var _crystal := ShaderMaterial.new()
var _pane := Control.new()
var _circle_light: Light
var _pane_light: Light
var _glass := Shatter.new("pane", 909)
var _center := Vector2.ZERO
var _width := 720.0
var _t := -1.0
var _waited := 0.0
var _clock := 0.0
var _fade := 0.0


func _init(cfg: Dictionary) -> void:
	_cfg = cfg
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_circle_light = Light.new(_circle, cfg)
	_pane_light = Light.new(_pane, cfg)
	for layer: Control in [_circle, _pane]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_circle.draw.connect(_draw_circle)
	_pane.draw.connect(_draw_pane)
	add_child(_circle)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_star.mesh = quad
	_crystal.shader = CRYSTAL
	_crystal.set_shader_parameter("poses", STAR)
	_star.material = _crystal
	for i: int in 3:
		_chains.append(Chain.new(i))
		if i == 2:
			add_child(_star)
		add_child(_chains[i])
	add_child(_pane)


func _n(key: String) -> float:
	return float(_cfg.get(key, 0.0))


## 새 뽑기: 사슬을 다시 건다
func bind(to: SummonPlan) -> void:
	plan = to
	_t = -1.0


func fit(view: Vector2, center: Vector2, width: float) -> void:
	size = view
	_circle.size = view
	_pane.size = view
	_center = center
	_width = width
	var side := minf(view.x * 0.5 + 34.0, width * 0.76)
	var top := view.y * 0.13
	var low := center.y + (center.y - top) * 0.74
	var hooks := [PackedVector2Array([Vector2(center.x - side, top), Vector2(center.x + side, low)]),
			PackedVector2Array([Vector2(center.x + side, top), Vector2(center.x - side, low)]),
			PackedVector2Array([Vector2(center.x - side, center.y - 58.0), Vector2(center.x + side, center.y + 34.0)])]
	for i: int in 3:
		_chains[i].string(hooks[i], center)


## 지금 별의 빛깔. 결과보다 높은 빛은 나오지 않는다
func tint(t: float) -> Color:
	var color := PALE
	for i: int in plan.strikes.size():
		var tone: Color = TowerPage.RARITY_COLORS[plan.tiers[i]] if plan.tiers[i] != "common" else PALE.lerp(TowerPage.RARITY_COLORS["common"], 0.6)
		color = color.lerp(tone, smoothstep(0.0, 0.14, t - plan.strikes[i]))
	if plan.hush_at >= 0.0:
		var from := plan.burst_at - _n("crack_sec")
		color = color.lerp(TowerPage.RARITY_COLORS["legend"], smoothstep(from, from + 0.1, t))
	return color


## 깨어난 정도 0..1
func power(t: float) -> float:
	var sum := 0.0
	for at: float in plan.strikes:
		sum += smoothstep(0.0, 0.3, t - at)
	return sum / plan.strikes.size()


## 암전 0..1
func gloom(t: float) -> float:
	if plan.hush_at < 0.0:
		return 0.0
	return smoothstep(0.0, 0.11, t - plan.hush_at) * (1.0 - smoothstep(-0.03, 0.02, t - plan.burst_at))


func pulse(t: float, waited: float) -> float:
	return plan.pulse(t) if t > 0.0 else SummonPlan.thump(fposmod(waited, WAIT_BEAT))


## 끊어지기 직전의 떨림 0..1 (누르지 않고 기다릴 때 보인다)
func _strain(i: int, t: float) -> float:
	var left := plan.strikes[2 - i] - t
	return smoothstep(0.4, 0.05, left) if left > 0.0 and t > 0.0 else 0.0


## delta = 멈칫을 뺀 시간. 층마다 지금 모습을 맞춘다
func advance(delta: float, t: float, waited: float, clock: float, fade: float) -> void:
	_t = t
	_waited = waited
	_clock = clock
	_fade = fade
	var after := t - plan.burst_at
	visible = after < AFTER_SEC
	if not visible:
		return
	var beat := pulse(t, waited)
	var wake := power(t)
	var dark := gloom(t)
	var color := tint(t)
	var gone := smoothstep(0.0, 0.2, after)
	var split := smoothstep(plan.burst_at - _n("crack_sec"), plan.burst_at, t) if plan.hush_at >= 0.0 else 0.0
	for i: int in 3:
		var chain := _chains[i]
		var strain := _strain(i, t)
		if t >= plan.strikes[2 - i] and not chain.is_broken():
			chain.snap()
		chain.advance(delta, -9.0 * beat + 20.0 * strain, strain)
		chain.paint(_center, color, (0.35 + 1.5 * wake) * (1.0 - 0.75 * dark) + 1.6 * beat, dark * 0.985, strain, fade * (1.0 - gone) * (1.0 - split))
	var squeeze := smoothstep(plan.burst_at - 0.3, plan.burst_at - 0.02, t) * (1.0 - split)
	var near := smoothstep(plan.hush_at + 0.1, plan.burst_at - 0.1, t) if plan.hush_at >= 0.0 else 0.0
	var span := STAR_SIZE * (0.92 + 0.16 * wake + (0.06 + 0.08 * near) * beat + 0.5 * near * near) * (1.0 - 0.45 * squeeze)
	_star.position = _center + Vector2(0.0, 5.0 * sin(clock * 1.7))
	_star.scale = Vector2.ONE * span
	_star.modulate.a = fade * (1.0 - smoothstep(0.0, 0.08, after))
	_crystal.set_shader_parameter("pose", fposmod(clock * (1.6 + 5.0 * wake * wake), POSES))
	_crystal.set_shader_parameter("tint", color)
	_crystal.set_shader_parameter("wake", wake * (1.0 - 0.93 * dark))
	_crystal.set_shader_parameter("beat", beat)
	_crystal.set_shader_parameter("dim", dark)
	_circle.queue_redraw()
	_pane.queue_redraw()


## 별 뒤의 마법진 · 빛살 · 기둥
func _draw_circle() -> void:
	if plan == null:
		return
	var lit := _fade * (1.0 - gloom(_t)) * (1.0 - smoothstep(0.0, _n("burst_sec"), _t - plan.burst_at))
	if lit <= 0.0:
		return
	var wake := power(_t)
	var beat := pulse(_t, _waited)
	var color := tint(_t)
	var turn := _clock * 0.5 + wake * wake * 4.2
	_circle_light.rays(_center, turn * 0.45, _width * (0.58 + wake * 0.62), Color(color, (0.26 + 0.6 * wake) * lit))
	_circle_light.column(_center, 90.0 + 190.0 * wake, Color(color, 0.42 * wake * lit))
	SummonCircle.draw(_circle, _center, RADIUS * (0.98 + 0.04 * beat + 0.24 * wake), turn, Color(color.lightened(0.15), lit), beat)
	_circle_light.glow(_center, 420.0 + 120.0 * beat, Color(0.02, 0.02, 0.07, 0.75 * lit * (1.0 - 0.7 * wake)))


## 별에서 떨어지는 결정 조각과, 깨지는 어둠
func _draw_pane() -> void:
	if plan == null:
		return
	for i: int in plan.strikes.size():
		_draw_chips(i, _t - plan.strikes[i])
	if plan.hush_at < 0.0:
		return
	var split := smoothstep(plan.burst_at - _n("crack_sec"), plan.burst_at, _t)
	var after := _t - plan.burst_at
	if split <= 0.0 or after > AFTER_SEC:
		return
	var gold: Color = TowerPage.RARITY_COLORS["legend"]
	var reach := size.length() * 0.5
	if after < 0.0:
		_pane.draw_rect(Rect2(Vector2.ZERO, size), gold.darkened(0.55 - 0.35 * split))
		_pane_light.glow(_center, reach * (1.2 + 1.6 * split), gold)
		_pane_light.glow(_center, reach * (0.5 + 1.3 * split), HOT)
	_glass.glass(_pane, _center, reach, split, after, gold, 1.0)


func _draw_chips(turn: int, age: float) -> void:
	if age < 0.0 or age > 0.8:
		return
	var color := tint(plan.strikes[turn] + 0.2)
	for k: int in CHIPS:
		var u := fposmod((k + turn * 5) * 0.618034, 1.0)
		var way := Vector2.from_angle(TAU * (k + 0.6 * u) / CHIPS)
		var at := _center + way * (46.0 + (420.0 + 620.0 * u) * (1.0 - exp(-2.4 * age)) * 0.62) + Vector2.DOWN * 720.0 * age * age
		var spin := age * (7.0 + 13.0 * u) * (1.0 if k % 2 == 0 else -1.0) + u * TAU
		var long := (9.0 + 21.0 * u) * (1.0 - smoothstep(0.45, 0.8, age))
		if long < 2.0:
			continue
		var axis := Vector2.from_angle(spin) * long
		var side := axis.orthogonal() * (0.16 + 0.3 * absf(cos(age * 15.0 + k)))
		var gleam := pow(0.5 + 0.5 * sin(age * 23.0 + k * 2.1), 3.0)
		_pane.draw_colored_polygon(PackedVector2Array([at - axis, at + side, at + axis]), color.lerp(HOT, 0.35 + 0.6 * gleam))
		_pane.draw_colored_polygon(PackedVector2Array([at - axis, at + axis, at - side]), color.darkened(0.45 - 0.3 * gleam))


## 더하는 빛 (겹칠수록 밝아지는 층에 부르는 쪽이 그린다)
func shine(c: Control, light: Light) -> void:
	var t := _t
	var after := t - plan.burst_at
	var over := _fade * (1.0 - smoothstep(0.0, 0.2, after))
	var color := tint(t)
	var beat := pulse(t, _waited)
	var wake := power(t)
	var dark := gloom(t)
	light.glow(_center, (260.0 + 300.0 * wake) * (1.0 + 0.3 * beat), Color(color, (0.14 + 0.16 * wake + 0.26 * beat) * (1.0 - 0.6 * dark) * over))
	light.flare(_center, lerpf(190.0 + 260.0 * wake, 120.0 + 210.0 * beat, dark) * (1.0 + 0.25 * beat), Color(color, (0.12 + 0.34 * beat + 0.2 * wake * (1.0 - dark)) * over))
	for i: int in plan.strikes.size():
		var age := t - plan.strikes[i]
		if age < 0.0 or age > 0.75:
			continue
		var out := 1.0 - age / 0.75
		var strong := 1.0 if plan.raised[i] else 0.6
		var r := _width * (0.12 + (0.78 if plan.raised[i] else 0.5) * (1.0 - out * out * out))
		_shock(c, r, Color(color.lightened(0.25), out * strong), i)
		light.flare(_center, _width * 0.62 * out * out, Color(color.lightened(0.1), 0.34 * out * strong))
		if plan.raised[i]:
			_shock(c, r * 0.72, Color(color, 0.6 * out), i + 5)
			light.column(_center, 30.0 + 130.0 * out * out, Color(color.darkened(0.3), 0.4 * out * out))
			light.rays(_center, (1.0 - out) * 1.4, _width * 1.1, Color(color, 0.42 * out * out))
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(color.lightened(0.6), 0.2 * strong * pow(maxf(0.0, 1.0 - age / 0.13), 2.0) * Calm.light()))
	if plan.hush_at >= 0.0:
		var split := smoothstep(plan.burst_at - _n("crack_sec"), plan.burst_at, t)
		light.flare(_center, _width * 1.3 * split, Color(TowerPage.RARITY_COLORS["legend"], 0.8 * split * over))
		light.rays(_center, _clock * 1.2, size.length() * 0.62, Color(TowerPage.RARITY_COLORS["legend"], 0.42 * split * split * over))


func _shock(c: Control, r: float, color: Color, turn: int) -> void:
	var side := r / RING_EDGE
	c.draw_set_transform(_center, turn * 1.9, Vector2.ONE)
	c.draw_texture_rect(RING, Rect2(-side, -side, side * 2.0, side * 2.0), false, color)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
