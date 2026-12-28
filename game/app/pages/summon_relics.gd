## 한 장의 완성형 프레임. 문양과 모서리가 끊기지 않게 연속된 UV를 유지하고 명패에 필요한 높이만 확보한다.
extends Control

## 큰 그림 둘은 처음 짤 때 읽어 카드가 들고 있는다 (상수로 두면 전투까지 따라간다, docs/PERFORMANCE.md 1장 20번)
const ART := "res://art/gacha/sentinel_frame.png"
const GLYPHS := "res://art/gacha/hourglass_relics.png"
const FINISH := preload("res://game/app/pages/summon_relics.gdshader")
const SKY := Color("3fe1ff")
const QUARTZ := Color("bc81ff")
const AMBER := Color("ff633b")
const ENAMEL := [Color("c4d7ec"), SKY, QUARTZ, Color("ffac38")]
const ALLOY := [Color("a2afc1"), Color("469afa"), Color("ac6de9"), Color("ffc759")]
const U := [0, 23, 110, 174, 460, 564, 850, 914, 1001, 1024]
const V := [0, 40, 150, 196, 1190, 1265, 1370, 1499, 1536]

var _art: Texture2D
var _surface := ShaderMaterial.new()
var _mesh := ArrayMesh.new()
var _hero := ""
var _grade := -1
var _box := Rect2()
var _line := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_surface.shader = FINISH
	material = _surface


func mount(card: Rect2, line: float, rank: int, solo: bool) -> void:
	var changed := _grade != rank
	if changed:
		_grade = rank
		_surface.set_shader_parameter("etching", [0.0, 0.68, 0.9, 1.0][rank])
		_surface.set_shader_parameter("alloy", ALLOY[rank])
		_surface.set_shader_parameter("enamel", ENAMEL[rank])
		_surface.set_shader_parameter("gilt", [0.0, 0.0, 0.04, 1.0][rank])
	if changed or _box != card or _line != line:
		_build(card, line, (0.225 if solo else 0.096) * [0.86, 1.0, 1.08, 1.18][rank])


static func accent(id: String) -> Color:
	match id:
		"archivist":
			return QUARTZ
		"pyromancer":
			return AMBER
		"bellkeeper":
			return Color("64eaff")
	return SKY


func unveil(extent: Vector2, id: String, elapsed: float, returning: float) -> void:
	if _hero != id:
		_hero = id
		_surface.set_shader_parameter("enamel", accent(id))
		_surface.set_shader_parameter("plume", id == "archivist")
	if size != extent or _box.size.x == 0:
		size = extent
		var y := extent.y * 0.715
		var pad := 12.0
		var rect := Rect2(pad, 17, extent.x - 2 * pad, y + 68)
		_build(rect, y - 63, 0.472)
		_surface.set_shader_parameter("height", rect.end.y)
		_surface.set_shader_parameter("width", extent.x)
	_surface.set_shader_parameter("age", elapsed)
	modulate.a = 1.0 - smoothstep(0.0, 0.68, returning)
	show()


func _build(rect: Rect2, split: float, factor: float) -> void:
	if _art == null:
		_art = load(ART) as Texture2D
		_surface.set_shader_parameter("glyphs", load(GLYPHS))
	_box = rect
	_line = split
	var a := rect.position
	var b := rect.end
	var mid := rect.get_center().x
	var x := [a.x - 23*factor, a.x, a.x + 87*factor, a.x + 151*factor, mid - 52*factor,
			mid + 52*factor, b.x - 151*factor, b.x - 87*factor, b.x, b.x + 23*factor]
	var y := [a.y - 40*factor, a.y, a.y + 110*factor, a.y + 156*factor, split - 75*factor,
			split, b.y - 129*factor, b.y, b.y + 37*factor]
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var faces := PackedInt32Array()
	var cols := U.size()
	for j: int in V.size():
		for i: int in cols:
			var n := points.size()
			points.append(Vector2(x[i], y[j]))
			uv.append(Vector2(U[i], V[j]) / _art.get_size())
			if j == V.size() - 1 or i == cols - 1:
				continue
			if j == 3 and i >= 3 and i <= 5:
				continue
			faces.append_array(PackedInt32Array([n, n + 1, n + cols, n + 1, n + cols + 1, n + cols]))
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_INDEX] = faces
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	queue_redraw()


func _draw() -> void:
	if _mesh.get_surface_count() > 0:
		draw_mesh(_mesh, _art)
