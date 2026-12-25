## 별을 묶은 쇠사슬 한 줄. 고리는 구운 입체(tools/art/bake_summon.py)이고, 늘어짐 · 출렁임 · 채찍질은 밧줄 물리로 움직인다.
## 끊기면 가까운 고리 몇 개가 튀어 나가고(한둘은 화면 앞으로), 남은 사슬은 기둥에 매달려 흔들린다.
extends MultiMeshInstance2D

const POSES := preload("res://art/gacha/chain_poses.png")
const STEEL := preload("res://game/app/pages/summon_chain.gdshader")
const STEP := 1.0 / 90.0
const MOST_STEPS := 4
const TIGHTEN := 9
## 고리 한 단위가 화면에서 차지하는 점 · 이웃한 고리 사이 · 구운 한 칸 (고리 단위)
const UNIT := 45.0
const PITCH := 0.97
const CELL := 1.72
const SLACK := 1.014
const GRAVITY := 1500.0
const DRAG := 0.993
const LOOSE := 4
const COLUMNS := 12
const MOST_LINKS := 90
const STAR_GAP := 50.0

class Rope:
	var hook := Vector2.ZERO
	var clasp := Vector2.ZERO
	var seg := 1.0
	var free := false
	var at := PackedVector2Array()
	var was := PackedVector2Array()
	var roll := PackedFloat32Array()

class Loose:
	var at := Vector2.ZERO
	var speed := Vector2.ZERO
	var turn := 0.0
	var spin := 0.0
	var tumble := 0.0
	var flip := 0.0
	var size := 1.0
	var grow := 0.0

var _ropes: Array[Rope] = []
var _loose: Array[Loose] = []
var _rng := RandomNumberGenerator.new()
var _left := 0.0
var _steel := ShaderMaterial.new()


func _init(number: int) -> void:
	_rng.seed = 41 + number
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = MOST_LINKS
	multimesh.visible_instance_count = 0
	_steel.shader = STEEL
	_steel.set_shader_parameter("poses", POSES)
	material = _steel


## 두 갈고리에서 별까지 팽팽하게 건다
func string(hooks: PackedVector2Array, star: Vector2) -> void:
	_ropes.clear()
	_loose.clear()
	_left = 0.0
	for hook: Vector2 in hooks:
		var rope := Rope.new()
		var way := star - hook
		rope.hook = hook
		rope.clasp = star - way.normalized() * STAR_GAP
		var room := hook.distance_to(rope.clasp)
		var links := maxi(4, roundi(room * SLACK / (UNIT * PITCH)))
		rope.seg = room * SLACK / links
		for j: int in links + 1:
			var u := float(j) / links
			var point := hook.lerp(rope.clasp, u) + Vector2.DOWN * sin(u * PI) * room * 0.07
			rope.at.append(point)
			rope.was.append(point)
			rope.roll.append((6.0 if j % 2 == 1 else 0.0) + _rng.randf_range(-0.6, 0.6))
		_ropes.append(rope)


func is_broken() -> bool:
	return not _ropes.is_empty() and _ropes[0].free


## 끊는다: 별 쪽 고리는 튀어 나가고, 남은 줄은 끝에서부터 채찍처럼 감긴다
func snap() -> void:
	for rope: Rope in _ropes:
		if rope.free:
			continue
		rope.free = true
		var away := (rope.hook - rope.clasp).normalized()
		var side := away.orthogonal()
		for k: int in LOOSE:
			var last := rope.at.size() - 1
			if last < 4:
				break
			var bit := Loose.new()
			bit.at = (rope.at[last] + rope.at[last - 1]) * 0.5
			bit.turn = away.angle()
			bit.speed = away * _rng.randf_range(260.0, 1050.0) + side * _rng.randf_range(-620.0, 620.0) + Vector2.UP * _rng.randf_range(120.0, 640.0)
			bit.spin = _rng.randf_range(-11.0, 11.0)
			bit.tumble = _rng.randf_range(0.0, COLUMNS)
			bit.flip = _rng.randf_range(14.0, 46.0) * (1.0 if _rng.randf() < 0.5 else -1.0)
			bit.grow = _rng.randf_range(2.6, 4.2) if k == 1 else _rng.randf_range(-0.1, 0.6)
			_loose.append(bit)
			rope.at.remove_at(last)
			rope.was.remove_at(last)
		var kick := _rng.randf_range(-1.0, 1.0)
		for j: int in rope.at.size():
			var u := float(j) / (rope.at.size() - 1)
			rope.was[j] = rope.at[j] - (away * 900.0 * u + side * kick * 760.0 * u * u + Vector2.UP * 260.0 * u) * STEP


## pull = 별이 사슬을 당기는 정도(점), shiver = 끊어지기 직전의 떨림 0..1
func advance(delta: float, pull: float, shiver: float) -> void:
	_left = minf(_left + delta, STEP * MOST_STEPS)
	while _left >= STEP:
		_left -= STEP
		for rope: Rope in _ropes:
			_swing(rope, pull, shiver)
		for i: int in range(_loose.size() - 1, -1, -1):
			var bit := _loose[i]
			bit.speed += Vector2.DOWN * GRAVITY * 1.15 * STEP
			bit.at += bit.speed * STEP
			bit.turn += bit.spin * STEP
			bit.tumble += bit.flip * STEP
			bit.size += bit.grow * STEP
			if bit.at.y > 3000.0 or bit.size > 5.0:
				_loose.remove_at(i)


func _swing(rope: Rope, pull: float, shiver: float) -> void:
	var last := rope.at.size() - 1
	for j: int in range(1, last + 1):
		var now := rope.at[j]
		rope.at[j] = now + (now - rope.was[j]) * DRAG + Vector2.DOWN * GRAVITY * STEP * STEP
		rope.was[j] = now
	var toward := (rope.clasp - rope.hook).normalized()
	var held := rope.clasp + toward * pull + toward.orthogonal() * shiver * _rng.randf_range(-7.0, 7.0)
	for turn: int in TIGHTEN:
		rope.at[0] = rope.hook
		if not rope.free:
			rope.at[last] = held
		for j: int in last:
			var gap := rope.at[j + 1] - rope.at[j]
			var far := maxf(gap.length(), 0.001)
			var fix := gap * ((far - rope.seg) / far)
			var a := 0.0 if j == 0 else 0.5
			var b := 0.0 if j == last - 1 and not rope.free else 0.5
			if a + b > 0.0:
				rope.at[j] += fix * (a / (a + b))
				rope.at[j + 1] -= fix * (b / (a + b))


## 별빛과 어둠을 받아 그린다. 눕힌 고리를 먼저, 세운 고리를 나중에 그려야 서로 꿰인 것처럼 보인다. heat = 끊어지기 직전의 달아오름
func paint(star: Vector2, glow: Color, power: float, dim: float, heat: float, alpha: float) -> void:
	_steel.set_shader_parameter("star", star)
	_steel.set_shader_parameter("glow", glow)
	_steel.set_shader_parameter("power", power)
	_steel.set_shader_parameter("dim", dim)
	var n := 0
	for pass_side: int in 2:
		for rope: Rope in _ropes:
			for j: int in rope.at.size() - 1:
				if (j % 2 == 1) != (pass_side == 1) or n >= MOST_LINKS:
					continue
				var way := rope.at[j + 1] - rope.at[j]
				var sway := (rope.at[j] - rope.was[j]).dot(way.normalized().orthogonal()) * 0.35
				var pose := fposmod(rope.roll[j] + clampf(sway, -2.0, 2.0), COLUMNS)
				var u := float(j) / (rope.at.size() - 1)
				_put(n, (rope.at[j] + rope.at[j + 1]) * 0.5, way.angle(), rope.seg / PITCH * CELL, pose, 1.0, 0.0 if rope.free else heat * u * u, alpha)
				n += 1
	for bit: Loose in _loose:
		if n >= MOST_LINKS:
			break
		_put(n, bit.at, bit.turn, UNIT * CELL * maxf(0.2, bit.size), fposmod(bit.tumble, COLUMNS), 0.0, 0.0, alpha * (1.0 - smoothstep(2.6, 4.6, bit.size)))
		n += 1
	multimesh.visible_instance_count = n


func _put(n: int, at: Vector2, turn: float, side: float, pose: float, line: float, heat: float, alpha: float) -> void:
	multimesh.set_instance_transform_2d(n, Transform2D(turn, Vector2.ONE * side, 0.0, at))
	multimesh.set_instance_custom_data(n, Color(mini(floori(pose), COLUMNS - 1), line, heat, 0.0))
	multimesh.set_instance_color(n, Color(1.0, 1.0, 1.0, alpha))
