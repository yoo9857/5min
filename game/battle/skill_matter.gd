## 기술이 땅에서 솟게 하는 물체: 얼음 · 바위 · 가시 덩굴 · 공허 결정 · 먹물 (art/fx/matter.png, 칸 6 × 5). 불길(SkillPlasma)과 달리
## 속이 찬 그림이라 소품처럼 깊이를 쓴다 — 앞에 선 마물은 가리고 뒤에 선 마물은 가려진다. 피해와 판정에는 관여하지 않는다.
## 조각 하나의 일생: 땅을 뚫고 솟았다가(넘쳤다 돌아옴) 버티고, 잡음이 먹어 들어가며 부서진다. 길이는 월드 단위다.
extends RefCounted

const LAYER := preload("res://game/battle/fx_layer.gd")
const SHADER := preload("res://game/battle/skill_matter.gdshader")
const ATLAS := preload("res://art/fx/matter.png")
const CAP := 72
const GRID := Vector2(6, 5)
## 칸의 가로 ÷ 세로
const ASPECT := 0.8
## water 는 그림에 없는 줄이다: 셰이더가 먹물 그림을 맑은 물로 읽는다
const ROWS := { "ice": 0, "rock": 1, "thorn": 2, "void": 3, "ink": 4, "water": 5 }
enum { LEAN_LEFT, PAIR, LEAN_RIGHT, LOW, HOOK, LUMP }
## 설정에서 부르는 그림 이름: low 낮고 넓은 무더기 · lump 홑덩이 (바위 줄에서는 유성)
const LOOKS := { "low": LOW, "lump": LUMP }
const RISE_SEC := 0.1
const SETTLE_SEC := 0.2

var _mesh: MultiMesh
var _pieces: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _clock := 0.0


func setup(root: Node3D) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("atlas", ATLAS)
	mat.set_shader_parameter("grid", GRID)
	mat.set_shader_parameter("lattice", NoiseLattice.texture())
	mat.set_shader_parameter("pull", maxf(0.0, float(GameDB.bal("visual.billboard_pull", 0.0))))
	var quad := QuadMesh.new()
	quad.center_offset = Vector3(0.0, 0.5, 0.0)
	quad.material = mat
	var batch := LAYER.new()
	batch.attach(root, quad, CAP)
	_mesh = batch


## 둘레에 n 개. ring = 반경의 몫, tall = 키, gap = 한 개씩 늦는 시간. 용사 바로 앞(화면 아래쪽 가운데)은 낮게 세워 용사를 가리지 않는다
func ring(at: Vector3, part: Dictionary, radius: float, hue: Color) -> Array[Dictionary]:
	var made: Array[Dictionary] = []
	var n := int(part.get("n", 6))
	var turn := _rng.randf() * TAU
	var tall := float(part.get("tall", 2.0))
	for i: int in n:
		var a := turn + TAU * (i + _rng.randf_range(-0.22, 0.22)) / n
		var out := Vector3(cos(a), 0.0, sin(a))
		var far := radius * float(part.get("ring", 0.6)) * _rng.randf_range(0.88, 1.12)
		var high := tall * _rng.randf_range(0.78, 1.16)
		high *= 1.0 - 0.18 * maxf(0.0, out.z)
		if out.z > 0.0 and absf(out.x) * far < 1.0 and far < 2.6:
			high *= 0.55
		made.append(add(at + out * far, part, hue, high, out.x, float(part.get("lag", 0.0)) + float(part.get("gap", 0.0)) * i))
	return made


## 조각 하나. side < 0 이면 왼쪽으로, > 0 이면 오른쪽으로 벌어지는 그림을 고른다
func add(at: Vector3, part: Dictionary, hue: Color, tall: float, side: float, lag: float) -> Dictionary:
	var cell := int(LOOKS.get(str(part.get("look", "")), -1))
	var flip := false
	if cell < 0:
		var pick := _rng.randf()
		if absf(side) > 0.35:
			flip = side < 0.0
			cell = LEAN_RIGHT
			if pick > 0.74:
				cell = HOOK
			elif pick > 0.42:
				cell = LEAN_LEFT
				flip = not flip
		else:
			cell = PAIR if pick < 0.55 else LOW
			flip = pick < 0.28 or pick > 0.8
	elif side < 0.0:
		flip = true
	if cell == LOW:
		tall *= 0.72
	if _pieces.size() >= CAP:
		_pieces.pop_front()
	var wide := tall * ASPECT * (1.35 if cell == LOW else 1.0) * (-1.0 if flip else 1.0)
	var piece := { "cell": int(ROWS.get(str(part.get("set", "ice")), 0)) * int(GRID.x) + cell, "at": at, "age": -lag, "tall": tall,
			"wide": wide, "lit": 0.5 - 0.5 * clampf(side * 1.6, -1.0, 1.0) * signf(wide), "lean": side * float(part.get("lean", 0.16)),
			"hold": float(part.get("hold", 0.5)), "fade": maxf(0.05, float(part.get("fade", 0.3))), "sway": float(part.get("sway", 0.0)),
			"hue": hue.srgb_to_linear(), "seed": _rng.randf() }
	_pieces.append(piece)
	return piece


## 하늘에서 떨어져 박히는 덩이 (유성): from 에서 at 까지 sec 초 동안 돌며 떨어지고, 땅에 반쯤 묻혀 식는다
func drop(from: Vector3, at: Vector3, sec: float, part: Dictionary, hue: Color) -> void:
	var piece := add(at, part, hue, float(part.get("tall", 2.0)), 0.3, 0.0)
	piece["from"] = from
	piece["fall"] = maxf(0.03, sec)
	piece["age"] = -float(piece["fall"])


func shown() -> int:
	return _pieces.size()


func clear() -> void:
	_pieces.clear()
	_mesh.visible_instance_count = 0


func tick(delta: float) -> void:
	if _pieces.is_empty():
		if _mesh.visible_instance_count > 0:
			_mesh.visible_instance_count = 0
		return
	_clock += delta
	var shown_now := 0
	for i: int in range(_pieces.size() - 1, -1, -1):
		var piece := _pieces[i]
		piece["age"] = float(piece["age"]) + delta
		if float(piece["age"]) >= float(piece["hold"]) + float(piece["fade"]):
			_pieces.remove_at(i)
		elif float(piece["age"]) >= 0.0 or piece.has("from"):
			_place(piece, shown_now)
			shown_now += 1
	_mesh.visible_instance_count = shown_now


func _place(piece: Dictionary, slot: int) -> void:
	var t := float(piece["age"])
	var at: Vector3 = piece["at"]
	var tall := float(piece["tall"])
	var wide := float(piece["wide"])
	var lean := -float(piece["lean"])
	var rise := 1.0
	var glow := 0.0
	var melt := clampf((t - float(piece["hold"])) / float(piece["fade"]), 0.0, 1.0)
	if piece.has("from"):
		if t < 0.0:
			var k := 1.0 + t / float(piece["fall"])
			lean = 2.6 * (1.0 - k)
			at = (piece["from"] as Vector3).lerp(at, k)
			at -= Vector3(-sin(lean), cos(lean) - 1.0, 0.0) * tall * 0.5
			glow = 0.35
		else:
			rise = 0.72 - 0.2 * melt
			glow = 0.95 * exp(-3.2 * t)
	else:
		var k := clampf(t / RISE_SEC, 0.0, 1.0)
		var settle := sin(PI * clampf((t - RISE_SEC * 0.6) / SETTLE_SEC, 0.0, 1.0))
		rise = (1.0 - pow(1.0 - k, 3.0)) * (1.0 - 0.3 * melt)
		tall *= 1.0 + 0.2 * settle
		wide *= 1.0 - 0.1 * settle
		glow = exp(-7.5 * t)
		lean += float(piece["sway"]) * sin(_clock * 7.0 + float(piece["seed"]) * TAU)
	var c := cos(lean)
	var s := sin(lean)
	_mesh.set_instance_transform(slot, Transform3D(Basis(Vector3(c, s, 0.0) * wide, Vector3(-s, c, 0.0) * tall, Vector3.BACK), at))
	_mesh.set_instance_custom_data(slot, Color(float(piece["cell"]), rise, melt, glow))
	var hue: Color = piece["hue"]
	_mesh.set_instance_color(slot, Color(hue.r, hue.g, hue.b, float(piece["lit"])))
