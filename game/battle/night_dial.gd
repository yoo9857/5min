## 긴 밤의 시계판: 안쪽 고리 길에 묻힌 옛 돌시계. 황금 바늘이 한 초에 한 칸씩 끊어 돌고 (한 바퀴 = 고리 하나), 지나간 시각의 숫자에 불이 든다.
## 마지막 열 초에는 남은 돌 틈이 달아오르고, 한 바퀴를 다 돌면 종소리와 함께 빛의 물결이 들판으로 퍼진다.
## 닫지 못한 틈의 상처는 다섯 자리에 그 시대의 빛으로 남는다. 바늘 · 꼬리빛 · 그림자 · 물결은 한 메시라 그리기 호출은 시계판과 바늘 둘뿐이다.
extends Node3D

const FACE := preload("res://game/battle/night_dial.gdshader")
const HAND := preload("res://game/battle/night_hand.gdshader")
const PATCH := preload("res://game/battle/ground_patch.gd")
const BAND := "res://art/terrain/battlefield/dial_band.png"
const NEEDLE := "res://art/terrain/battlefield/dial_hand.png"
const NUMERALS := "res://art/terrain/battlefield/dial_numerals.png"
const WIDTH := 2.9
const SLICES := 144
const MARKS := 5
const SECONDS := 60.0
## 바늘: 광장 밖에서 시작해 숫자판에 닿는다 (고리 반지름의 몫) · 폭 (월드)
const REACH := Vector2(0.335, 0.945)
const NEEDLE_WIDTH := 1.5
## 땅 높이를 바늘의 정점 셰이더에 넘기는 격자: 한 변의 칸 수 · 덮는 반폭
const RELIEF := 96
const RELIEF_HALF := 32.0
## 이만큼 남았을 때부터 달아오르고, 마지막 몇 초는 소리로도 센다
const LAST_SEC := 10.0
const COUNT_SEC := 5
enum Layer { TRAIL, SHADOW, NEEDLE, WAVE }

var _mat: ShaderMaterial
var _arm: ShaderMaterial
var _scars := PackedVector4Array()
var _strike := 0.0
var _hand := 0.0
var _second := -1


func build(layout: MapLayout) -> void:
	name = "NightDial"
	_scars.resize(MARKS)
	_mat = ShaderMaterial.new()
	_mat.shader = FACE
	_mat.render_priority = -10
	_mat.set_shader_parameter("band", load(BAND))
	_mat.set_shader_parameter("numerals", load(NUMERALS))
	_mat.set_shader_parameter("noise_lattice", NoiseLattice.texture())
	_mat.set_shader_parameter("size", Vector2(TAU * 0.5 * (layout.dial_radius.x + layout.dial_radius.y) / 12.0, WIDTH))
	add_child(PATCH.ring(layout, layout.dial_radius, WIDTH, SLICES, _mat))
	_arm = ShaderMaterial.new()
	_arm.shader = HAND
	_arm.render_priority = -8
	_arm.set_shader_parameter("needle", load(NEEDLE))
	_arm.set_shader_parameter("noise_lattice", NoiseLattice.texture())
	_arm.set_shader_parameter("relief", _relief(layout))
	_arm.set_shader_parameter("relief_half", RELIEF_HALF)
	_arm.set_shader_parameter("radius", layout.dial_radius)
	add_child(_needle())


## 땅의 높낮이 (바늘과 물결이 비탈에서도 땅에 붙어 돈다)
func _relief(layout: MapLayout) -> ImageTexture:
	var img := Image.create_empty(RELIEF, RELIEF, false, Image.FORMAT_RH)
	for z: int in RELIEF:
		for x: int in RELIEF:
			var p := (Vector2(x, z) + Vector2.ONE * 0.5) / RELIEF * 2.0 * RELIEF_HALF - Vector2.ONE * RELIEF_HALF
			img.set_pixel(x, z, Color(maxf(MapLayout.WATER_LEVEL, layout.ground_height_at(p)), 0.0, 0.0))
	return ImageTexture.create_from_image(img)


## 층마다의 판을 한 메시로. 자리는 정점 셰이더가 정한다: x = 바늘을 따라 (0 = 광장, 1 = 숫자판), z = 가로 (−1 ~ 1), UV2.x = 층
func _needle() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var first := 0
	for part: Array in [[Layer.TRAIL, 10, 14], [Layer.WAVE, 96, 2], [Layer.SHADOW, 14, 2], [Layer.NEEDLE, 14, 2]]:
		var cols := int(part[1])
		var rows := int(part[2])
		for i: int in cols + 1:
			for k: int in rows + 1:
				var u := float(i) / cols
				var v := float(k) / rows
				st.set_uv(Vector2(u, v))
				st.set_uv2(Vector2(float(part[0]), 0.0))
				st.add_vertex(Vector3(u, 0.0, v * 2.0 - 1.0))
		for i: int in cols:
			for k: int in rows:
				var a := first + i * (rows + 1) + k
				for index: int in [a, a + 1, a + rows + 1, a + 1, a + rows + 2, a + rows + 1]:
					st.add_index(index)
		first += (cols + 1) * (rows + 1)
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = _arm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-RELIEF_HALF, -2.0, -RELIEF_HALF), Vector3(2.0 * RELIEF_HALF, 6.0, 2.0 * RELIEF_HALF))
	_arm.set_shader_parameter("reach", REACH)
	_arm.set_shader_parameter("needle_width", NEEDLE_WIDTH)
	return node


## share = 이번 고리에서 지난 몫 (0 → 1). 되감기면 새 고리가 켜진 것이다
func turn(share: float) -> void:
	if share < _hand - 0.5:
		_strike = 1.0
		set_process(true)
		Sfx.play("raid_bell_low")
	_hand = share
	var now := share * SECONDS
	var second := floori(now)
	var left := SECONDS - now
	if second != _second:
		_second = second
		if left <= COUNT_SEC + 0.05 and left > 0.5:
			Sfx.play("pen_tick")
	var angle := (second - 1.0 + tick(now - second)) / SECONDS
	var heat := clampf(1.0 - left / LAST_SEC, 0.0, 1.0)
	for mat: ShaderMaterial in [_mat, _arm]:
		mat.set_shader_parameter("hand", angle)
		mat.set_shader_parameter("heat", heat)


## 한 칸 넘어가는 움직임: 탁 치고 나가 조금 지나쳤다가 떨며 멎는다 (f = 그 초의 0 ~ 1)
static func tick(f: float) -> float:
	return 1.0 - exp(-f * 11.0) * cos(f * 25.0)


func scar(slot: int, hue: Color, stacks: int) -> void:
	if slot < 0 or slot >= MARKS:
		return
	_scars[slot] = Vector4(hue.srgb_to_linear().r, hue.srgb_to_linear().g, hue.srgb_to_linear().b, float(stacks))
	_mat.set_shader_parameter("scars", _scars)


func _process(delta: float) -> void:
	_strike = maxf(0.0, _strike - delta * 0.55)
	for mat: ShaderMaterial in [_mat, _arm]:
		mat.set_shader_parameter("strike", _strike)
		mat.set_shader_parameter("calm", Calm.light())
	set_process(_strike > 0.0)
