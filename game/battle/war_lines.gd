## 전쟁터의 땅에 길게 남은 흔적: 물 고인 바퀴 자국 · 참호 · 널빤지 길 · 불씨가 남은 금. 땅의 굴곡을 따라 눕는 띠이고 종류마다 메시 하나다.
## 보이는 것뿐이라 길 · 설치 · 걷는 높이는 그대로다. 어디에 놓을지는 war_camp.gd 가 정한다.
extends RefCounted

enum Kind { RUTS, TRENCH, BOARDS, BURN }

const Slices := preload("res://core/slices.gd")
const PAINT := preload("res://game/battle/war_line.gdshader")
const PICTURE := "res://art/terrain/battlefield/%s.png"
## 빈 이름 = 그림 없이 셰이더가 그린다 (바퀴 자국 · 불씨가 남은 금)
const NAMES: Array[String] = ["", "trench", "boards", ""]
## 폭 (월드) · 땅에서 띄운 높이 (겹치면 뒤의 것이 위)
const WIDTHS: Array[float] = [1.45, 2.5, 1.25, 1.7]
const LIFTS: Array[float] = [0.022, 0.030, 0.040, 0.026]
const STEP := 0.4
const ACROSS := 4

## 종류 → [{ points, fade: 점마다의 짙기 }]
var _runs: Dictionary[int, Array] = {}


## 띠 하나. ends = 양 끝이 풀리는 길이, gaps(지나온 거리) → 0 ~ 1 이면 군데군데 끊긴다, rooted = 첫머리는 짧게만 푼다 (구덩이에서 뻗는 금)
func lay(kind: Kind, path: PackedVector2Array, ends := 1.4, gaps := Callable(), rooted := false) -> void:
	var points := _even(path)
	if points.size() < 5:
		return
	var fade := PackedFloat32Array()
	var last := points.size() - 1
	for i: int in points.size():
		var edge := clampf(minf(i * STEP / (0.9 if rooted else ends), (last - i) * STEP / ends), 0.0, 1.0)
		fade.append(edge * (float(gaps.call(points[i])) if gaps.is_valid() else 1.0))
	(_runs.get_or_add(kind, []) as Array).append({ "points": points, "fade": fade })


func count(kind: Kind) -> int:
	return (_runs.get(kind, []) as Array).size()


func build(root: Node3D, layout: MapLayout) -> void:
	var steps: Array[Callable] = []
	for kind: int in _runs:
		steps.append(_lay.bind(kind, root, layout))
	Slices.build(steps)


func _lay(kind: int, root: Node3D, layout: MapLayout) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = PAINT
	mat.render_priority = -12
	if NAMES[kind] != "":
		mat.set_shader_parameter("paint", load(PICTURE % NAMES[kind]))
	mat.set_shader_parameter("kind", kind)
	mat.set_shader_parameter("noise_lattice", NoiseLattice.texture())
	var node := MeshInstance3D.new()
	node.name = "WarLine_%d" % kind
	node.mesh = _mesh(kind, layout)
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)


## 고른 간격으로 다시 찍은 점
func _even(path: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var rest := 0.0
	for i: int in path.size() - 1:
		var gap := path[i + 1] - path[i]
		var run := gap.length()
		while rest <= run and run > 0.0:
			out.append(path[i] + gap * (rest / run))
			rest += STEP
		rest -= run
	return out


func _mesh(kind: int, layout: MapLayout) -> ArrayMesh:
	var width := WIDTHS[kind]
	var span := 1.0
	if NAMES[kind] != "":
		var tex := load(PICTURE % NAMES[kind]) as Texture2D
		span = width * tex.get_width() / tex.get_height()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var first := 0
	for run: Dictionary in _runs[kind]:
		var points: PackedVector2Array = run["points"]
		var fade: PackedFloat32Array = run["fade"]
		var offset := fposmod(points[0].x * 0.37 + points[0].y * 0.61, 1.0)
		for i: int in points.size():
			var way := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
			var side := Vector2(-way.y, way.x)
			for k: int in ACROSS + 1:
				var share := float(k) / ACROSS
				var at := points[i] + side * (share - 0.5) * width
				st.set_uv(Vector2(offset + i * STEP / span, share))
				st.set_uv2(side)
				st.set_color(Color(1.0, 1.0, 1.0, fade[i]))
				st.add_vertex(Vector3(at.x, layout.ground_height_at(at) + LIFTS[kind], at.y))
		for i: int in points.size() - 1:
			for k: int in ACROSS:
				var a := first + i * (ACROSS + 1) + k
				for index: int in [a, a + 1, a + ACROSS + 1, a + 1, a + ACROSS + 2, a + ACROSS + 1]:
					st.add_index(index)
		first += points.size() * (ACROSS + 1)
	return st.commit()
