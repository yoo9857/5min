## 「신의 축복」의 불: 옆으로 끝없이 이어지는 불의 띠(art/fx/fire_*, tools/art/bake_fire.py)를 용사 둘레에 감는다. 띠 하나 = 고리 · 퍼지는 물결 · 불기둥 · 터지는 불의 왕관, 길을 따라 휘면 불줄기.
## 불꽃을 한 송이씩 늘어놓지 않는다: 촛불을 세워 둔 것처럼 보인다. 장면마다 begin() → band · stream → finish(). 용사보다 먼 것은 behind, 가까운 것은 front 에 그려진다 (둘은 쓰는 쪽이 용사의 앞뒤에 놓는다)
extends RefCounted

const MELT := preload("res://game/ui/radiance_melt.gdshader")
## 열을 녹이는 화면의 높이 (px)
const HEAT_TALL := 860.0
const SHADER := preload("res://game/ui/radiance_flame.gdshader")
const TILT := 0.30
const FPS := 24.0
## 반 바퀴를 가르는 수 · 높이를 가르는 수 · 불줄기의 폭을 가르는 수
const SEGMENTS := 18
const ROWS: Array[int] = [3, 9]
const LANES := 8
## 키만큼 솟는 불 · 천장까지 솟는 불 · 입에서 뿜는 불숨 · 길을 따라 흐르는 긴 불줄기. rise · root 는 굽는 도구가 알려 주는 값, bite = 뜨거운 결과 식은 결의 차이
## 그림은 이름만 적고 불을 만들 때 읽는다: 상수로 읽어 두면 이 스크립트를 아는 모든 화면이 늘 들고 있다 (docs/PERFORMANCE.md §1 의 20)
enum { WALL, COLUMN, BREATH, RIBBON }
const SHEETS: Array[Dictionary] = [
	{ "tex": "res://art/fx/fire_wall.png", "frames": 24, "rise": Vector2(0.056, 0.126), "root": 0.957, "bite": 1.1 },
	{ "tex": "res://art/fx/fire_column.png", "frames": 24, "rise": Vector2(0.068, 0.147), "root": 0.966, "bite": 1.9 },
	{ "tex": "res://art/fx/fire_breath.png", "frames": 24, "rise": Vector2(0.096, -0.034), "root": 0.962, "bite": 1.0 },
	{ "tex": "res://art/fx/fire_ribbon.png", "frames": 24, "rise": Vector2(0.063, -0.010), "root": 0.979, "bite": 1.0 }]
## 단계의 불빛: 테두리 · 몸통 · 속 · 심지 (방에 그려진 촛불의 색에서). 차례 = 불씨 · 황금 불꽃 · 용의 불 · 신성한 불
const TONES := [
	[Color("e0641a"), Color("ff9a34"), Color("ffc35c"), Color("fff3cc")],
	[Color("e27c18"), Color("ffae38"), Color("ffd06a"), Color("fff8da")],
	[Color("cf3a16"), Color("ff7028"), Color("ffa648"), Color("ffecb8")],
	[Color("d56a14"), Color("ffa42c"), Color("ffcc5e"), Color("fff5d2")]]

var behind := Control.new()
var front := Control.new()
var _sheets: Array[Array] = [[], []]
## 열을 녹이는 보이지 않는 화면 · 그 열에 색을 주는 판 (뒤 · 앞)
var _ovens: Array[SubViewport] = []
var _plates: Array[ColorRect] = []


## 불 그림 한 종류를 삼각형 묶음 하나로 그리는 판. 부모만큼 커야 한다: 크기가 0 인 판은 원점이 화면 밖으로 나가면 (화면이 다가갈 때) 엔진이 통째로 빼먹는다
class Sheet extends Control:
	## 하나 = [깊이, 자리, 색, 그림 속 자리, 한 줄의 점 수]
	var strips: Array[Array] = []
	var tex: Texture2D


	func _init(p_tex: Texture2D) -> void:
		tex = p_tex
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED


	func _draw() -> void:
		if strips.is_empty():
			return
		var ends := PackedVector2Array()
		var doses := PackedColorArray()
		var uvs := PackedVector2Array()
		var order := PackedInt32Array()
		for strip: Array in strips:
			var first := ends.size()
			var points: PackedVector2Array = strip[1]
			var across := int(strip[4])
			ends.append_array(points)
			doses.append_array(strip[2])
			uvs.append_array(strip[3])
			for at: int in points.size() - across:
				if at % across < across - 1:
					var a := first + at
					order.append_array([a, a + 1, a + across, a + 1, a + across + 1, a + across])
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), order, ends, doses, uvs, PackedInt32Array(), PackedFloat32Array(), tex.get_rid())


func _init() -> void:
	for near: int in 2:
		var layer := front if near == 1 else behind
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_ovens.append(_oven())
		layer.add_child(_ovens[near])
		_plates.append(_plate(_ovens[near]))
		layer.add_child(_plates[near])
		for look: Dictionary in SHEETS:
			var sheet := Sheet.new(load(str(look["tex"])) as Texture2D)
			var mat := ShaderMaterial.new()
			mat.shader = SHADER
			mat.set_shader_parameter("flame_count", float(look["frames"]))
			mat.set_shader_parameter("flame_rise", look["rise"])
			mat.set_shader_parameter("flame_root", look["root"])
			mat.set_shader_parameter("flame_bite", look["bite"])
			sheet.material = mat
			_ovens[near].add_child(sheet)
			_sheets[near].append(sheet)


static func _oven() -> SubViewport:
	var oven := SubViewport.new()
	oven.transparent_bg = true
	oven.disable_3d = true
	oven.gui_disable_input = true
	oven.size = Vector2i(2, 2)
	oven.render_target_update_mode = SubViewport.UPDATE_DISABLED
	return oven


static func _plate(oven: SubViewport) -> ColorRect:
	var plate := ColorRect.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	plate.hide()
	var mat := ShaderMaterial.new()
	mat.shader = MELT
	mat.set_shader_parameter("melt_heat", oven.get_texture())
	plate.material = mat
	return plate


## step 1 ~ 3 · holy = 타격 축복의 금빛
func dress(step: int, holy: bool) -> void:
	var tones: Array = TONES[3 if holy else clampi(step, 1, 3) - 1]
	for plate: ColorRect in _plates:
		for pair: Array in [["flame_rim", 0], ["flame_body", 1], ["flame_heart", 2], ["flame_core", 3]]:
			(plate.material as ShaderMaterial).set_shader_parameter(pair[0], tones[pair[1]])


func begin() -> void:
	for sheet: Sheet in _sheets[0] + _sheets[1]:
		sheet.strips.clear()


## 보이지 않게 한 번 그려 둔다: 그래픽 칩이 이 불을 처음 그릴 때 준비하느라 몇 장면을 빠뜨리지 않게 (창을 열 때)
func warm() -> void:
	for sheet: Sheet in _sheets[0] + _sheets[1]:
		var dot := PackedVector2Array([Vector2.ZERO, Vector2(2, 0), Vector2(0, 2), Vector2(2, 2)])
		var none := Color(0, 0, 0, 0)
		sheet.strips.append([0.0, dot, PackedColorArray([none, none, none, none]), dot, 2])
	finish()


## 이번 장의 불을 한 덩어리로 녹인다. 열은 결이 부드러워 화면보다 작게 녹여도 테두리는 색을 줄 때 또렷이 선다
func finish() -> void:
	for near: int in 2:
		var burning := (_sheets[near] as Array).any(func(sheet: Sheet) -> bool: return not sheet.strips.is_empty())
		_plates[near].visible = burning
		if not burning:
			continue
		var room := (front if near == 1 else behind).size
		var fine := clampf(HEAT_TALL / maxf(1.0, room.y), 0.25, 1.0)
		var want := Vector2i((room * fine).ceil())
		if _ovens[near].size != want:
			_ovens[near].size = want
			_ovens[near].canvas_transform = Transform2D.IDENTITY.scaled(Vector2.ONE * fine)
		for sheet: Sheet in _sheets[near]:
			sheet.size = room
			sheet.queue_redraw()
		_ovens[near].render_target_update_mode = SubViewport.UPDATE_ONCE


func _frame(kind: int, age: float, own: int) -> float:
	var count := float(SHEETS[kind]["frames"])
	return fposmod(age * FPS + own * 7.3, count) / count


## 바닥의 고리를 따라 이어진 불의 띠. hub = 가운데, wide = 반지름, tall = 높이 (px), heat = 1 이 구운 그대로, cold = 식은 만큼 0 ~ 1, own = 띠마다 다른 수 (같은 불이 겹쳐 보이지 않게). 밑단은 자로 그은 원이 아니라 조금씩 들쭉날쭉하다 (bent).
## 양옆에서는 불꽃이 바늘처럼 눌리지 않게 그림을 덜 감고 (around), 앞뒤 반쪽이 끝나는 자리는 스러지게 한다 (칼로 자른 듯한 옆면이 보이지 않게). span = 띠 하나가 덮는 폭 (px): 고리가 퍼져도 불꽃의 굵기는 그대로다 (고리에 맞춰 늘이고 줄이면 작을 때 풀밭처럼 보인다), flare = 위로 갈수록 벌어지는 만큼 (높이의 배수), open = 앞쪽을 낮추고 식혀 용사를 드러내는 몫 (1 이면 앞쪽이 없다),
## 불기둥은 바람에 비틀리고 양옆이 먼저 식어 찢어진다 (곧게 서면 유리통처럼 보인다). spin = 감은 자리가 도는 만큼 (띠의 수), twist = 위로 갈수록 돌아간 만큼, chase = 두 줄기의 불이 고리를 따라 달리는 자리 (라디안, 음수면 고르게 탄다)
func band(kind: int, hub: Vector2, wide: float, tall: float, age: float, heat: float, cold: float, own: int, span: float, flare := 0.0, open := 0.0, spin := 0.0, twist := 0.0, chase := -1.0) -> void:
	if tall <= 2.0 or cold >= 0.97:
		return
	var frame := _frame(kind, age, own)
	var power := clampf(heat * 0.5, 0.0, 1.0)
	var seen := 1.0 - smoothstep(0.38, 0.85, cold)
	var rows := ROWS[kind]
	for near: int in 2:
		if near == 1 and open >= 1.0:
			continue
		var ends := PackedVector2Array()
		var doses := PackedColorArray()
		var uvs := PackedVector2Array()
		for r: int in rows + 1:
			var k := float(r) / rows
			var sway := Vector2.ZERO
			var swell := 1.0
			if kind == COLUMN:
				sway.x = wide * k * (0.16 * sin(k * 5.2 - age * 7.0 + own * 2.0) + 0.09 * sin(k * 11.0 - age * 12.0 + own))
				swell += 0.13 * sin(k * 8.0 - age * 10.0 + own * 1.7) + 0.08 * sin(k * 17.0 - age * 17.0)
			for i: int in SEGMENTS + 1:
				var turn := PI * (float(i) / SEGMENTS + (0.0 if near == 1 else 1.0))
				var out := Vector2(cos(turn), sin(turn) * TILT)
				var bent := 1.0 + 0.030 * sin(turn * 5.0 + own * 2.3) + 0.022 * sin(turn * 9.0 - own + age * 1.3)
				var facing := open * smoothstep(-0.15, 0.75, sin(turn))
				var high := tall * (1.0 + 0.10 * sin(turn)) * (1.0 - 0.40 * facing)
				var cool := cold + facing * lerpf(0.35, 1.0, k) + (0.6 * smoothstep(0.12, 0.45, cold) if near == 1 else 0.0)
				if chase >= 0.0:
					var past := fposmod((chase - turn) / PI, 1.0)
					var lit := pow(1.0 - past, 1.4) * smoothstep(0.0, 0.12, past)
					high *= 0.45 + 0.70 * lit
					cool += 0.34 * (1.0 - lit)
				cool += smoothstep(0.55, 1.0, absf(out.x)) * 0.62 if kind == COLUMN else smoothstep(0.72, 1.0, absf(out.x)) * lerpf(0.36, 0.86, k)
				ends.append(hub + sway + out * (wide * swell * bent + flare * tall * pow(k, 1.5)) - Vector2(0.0, high * k))
				doses.append(Color(frame, power, clampf(cool, 0.0, 1.0), seen * smoothstep(0.0, 0.30, absf(sin(turn)))))
				var around := lerpf(float(i) / SEGMENTS, 0.5 - 0.5 * cos(PI * i / SEGMENTS), 0.72)
				uvs.append(Vector2(PI * wide / span * (around - 0.5) + (own + 0.5 * near) * 0.381966 + spin + twist * k, 1.0 - k))
		(_sheets[near][kind] as Sheet).strips.append([wide if near == 1 else -wide, ends, doses, uvs, SEGMENTS + 1])


## 길을 따라 흐르는 불. path = 나오는 데부터 끝까지의 자리 (x · y = px, z = 깊이: 앞이 +), wide = 다 벌어진 폭 (px), kind = RIBBON (긴 줄기) · BREATH (입에서 벌어지는 불숨)
## 시작은 좁게 맺혔다가 벌어지고 (open), 긴 줄기의 끝은 가늘어지며 먼저 식는다: 폭이 그대로면 양 끝이 칼로 자른 것처럼 보인다
## span = 불 한 줄기 가운데 지금 보이는 데 (나온 데 ~ 닿은 데): 뻗는 동안 그림을 짧은 길에 구겨 넣으면 납작한 띠가 된다
## across = 자리마다 폭이 놓이는 쪽: 급하게 꺾이는 길에서 길의 직각으로 폭을 주면 줄기가 스스로 접혀 찢어진 것처럼 구겨진다
func stream(path: PackedVector3Array, wide: float, age: float, own: int, heat: float, cold: float, kind := RIBBON, open := 0.30, span := Vector2(0.0, 1.0), across := PackedVector2Array()) -> void:
	var last := path.size() - 1
	if last < 2 or cold >= 0.97 or wide <= 1.0:
		return
	var frame := _frame(kind, age, own)
	var thin := 1.0 if kind == RIBBON else 0.0
	var fresh := 1.0 - smoothstep(0.80, 1.0, span.y)
	var root := lerpf(0.13, 0.62, smoothstep(0.0, 0.30, span.x) * (1.0 - thin))
	var loose := maxf(0.45 * thin, 0.75 * smoothstep(0.0, 0.10, span.x))
	for near: int in 2:
		var ends := PackedVector2Array()
		var doses := PackedColorArray()
		var uvs := PackedVector2Array()
		for i: int in last + 1:
			var way := path[mini(i + 1, last)] - path[maxi(i - 1, 0)]
			var along := float(i) / last
			var tail := smoothstep(0.50, 1.0, along) * thin
			var out := (across[i] if not across.is_empty() else Vector2(way.x, way.y).normalized().orthogonal()) * wide * 0.80 * (1.0 + 0.12 * path[i].z) * lerpf(open, 1.0, smoothstep(0.0, 0.18, along)) * (1.0 - 0.62 * tail)
			var seen := smoothstep(-0.10, 0.34, path[i].z) if near == 1 else 1.0 - smoothstep(0.20, 0.50, path[i].z)
			for k: int in LANES + 1:
				var side := 2.0 * k / LANES - 1.0
				ends.append(Vector2(path[i].x, path[i].y) + out * side)
				doses.append(Color(frame, clampf(heat * 0.5, 0.0, 1.0), clampf(cold + 0.08 * along + 0.20 * tail + 0.50 * fresh * smoothstep(0.60, 1.0, along) + loose * (1.0 - smoothstep(0.0, root, along + 0.16 * (1.0 - side * side) * (1.0 - thin))), 0.0, 1.0), seen * (1.0 - smoothstep(0.74, 1.0, absf(side)))))
				uvs.append(Vector2(0.5 + 0.49 * side * (1.0 if own % 2 == 0 else -1.0), 1.0 - lerpf(span.x, span.y, along)))
		(_sheets[near][kind] as Sheet).strips.append([1.0, ends, doses, uvs, LANES + 1])


## 서로 꼬이며 흐르는 굵은 줄기와 가는 줄기: 한 줄기만 있으면 목도리처럼 보인다. sway = 가는 줄기가 벗어나는 폭 (px)
func rope(path: PackedVector3Array, wide: float, sway: float, age: float, own: int, heat: float, cold: float, span := Vector2(0.0, 1.0)) -> void:
	stream(path, wide, age, own, heat, cold, RIBBON, 0.30, span)
	var last := path.size() - 1
	var twin := PackedVector3Array()
	for i: int in last + 1:
		var way := path[mini(i + 1, last)] - path[maxi(i - 1, 0)]
		var k := lerpf(span.x, span.y, float(i) / last)
		var turn := k * 13.0 - age * 11.0 + own
		var off := Vector2(way.x, way.y).normalized().orthogonal() * sway * sin(turn) * sin(PI * clampf(k * 1.15, 0.0, 1.0))
		twin.append(path[i] + Vector3(off.x, off.y, 0.25 * cos(turn)))
	stream(twin, wide * 0.62, age * 1.15, own + 7, heat * 1.05, cold, RIBBON, 0.30, span)


## 몸을 감아 오르는 두 줄기. head · low = 머리와 꼬리의 높이, wide = 감는 반지름 (키의 배수). 돌려주는 것 = 두 머리의 자리
func coil(foot: Vector2, unit: float, head: float, low: float, wide: float, spin: float, age: float, cold: float) -> PackedVector3Array:
	var tips := PackedVector3Array()
	if head - low <= 0.20:
		return tips
	for i: int in 2:
		var path := PackedVector3Array()
		for j: int in 45:
			var h := lerpf(head, low, j / 44.0)
			var turn := h * 2.1 + PI * i + spin
			var out := wide * (1.0 - 0.45 * smoothstep(1.05, 1.75, h))
			path.append(Vector3(foot.x + sin(turn) * out * unit, foot.y - (h - cos(turn) * out * TILT) * unit, cos(turn)))
		rope(path, 0.36 * unit, 0.12 * unit, age, 2 + i, 1.06, cold, Vector2(0.0, minf(1.0, (head - low) / 2.05)))
		tips.append(path[0])
	return tips


## 불숨: 입에서 쏟아져 바닥을 때린다. unit = 용사의 키 (px), wide = 다 벌어진 폭 (키의 배수), near = 용사의 앞(1) · 뒤(-1), reach = 뻗은 몫, left = 입을 떠난 몫 (끝나는 숨은 입에서부터 끊긴다)
func breath(mouth: Vector2, goal: Vector2, unit: float, wide: float, near: float, reach: float, left: float, age: float, heat: float, cold: float) -> void:
	if reach <= left + 0.02:
		return
	for i: int in 2:
		var path := PackedVector3Array()
		for j: int in 25:
			var k := lerpf(left, reach, j / 24.0)
			var spot := mouth.lerp(goal, k) + Vector2(0.045 * unit * k * sin(k * 5.0 - age * 9.0 + i * 2.0), 0.0)
			path.append(Vector3(spot.x, spot.y, near))
		stream(path, wide * (1.0 - 0.36 * i) * unit, age * (1.0 + 0.17 * i), 5 + i, heat * (1.0 - 0.20 * i), cold, BREATH, 0.62, Vector2(left, reach))


## 바닥을 휘감아 흐르는 불: 제각기 길이가 다른 줄기가 앞을 보고 달리고 꼬리는 떠오르며 식는다. 작은 불꽃을 고리에 세우면 톱니처럼 자글거린다.
## wide = 반지름 (px), thick = 줄기의 굵기 (px), count = 줄기 수, long = 길이 (라디안), spin = 돈 각, lift = 꼬리가 떠오르는 높이 (px)
func whirl(hub: Vector2, wide: float, thick: float, count: int, long: float, spin: float, lift: float, age: float, heat: float, cold: float, own := 0) -> void:
	for i: int in count:
		var two := fposmod(i * 0.618034 + own * 0.31, 1.0)
		var path := PackedVector3Array()
		var across := PackedVector2Array()
		for j: int in 25:
			var k := j / 24.0
			var turn := spin * lerpf(0.92, 1.08, two) + TAU * i / count + long * lerpf(0.75, 1.25, two) * k
			var out := wide * (lerpf(0.90, 1.12, two) + 0.16 * k + 0.05 * sin(turn * 3.0 + age * 2.0 + i))
			path.append(Vector3(hub.x + cos(turn) * out, hub.y + sin(turn) * out * TILT - lift * k * (0.35 + 0.65 * k) - thick * 0.16, sin(turn)))
			across.append(Vector2(cos(turn) * 0.80, sin(turn) * 0.52))
		stream(path, thick * lerpf(0.75, 1.15, two), age, own + i, heat, cold, RIBBON, 0.30, Vector2(0.0, 1.0), across)


## 내리친 불이 바닥에 부딪혀 바깥으로 번진다: 끊긴 데 없는 한 겹의 물결이고 혀끝이 바깥을 본다. 갈래를 따로 뿌리면 식을 때 찢어진 조각으로 남는다.
## inner · outer = 밑동 · 혀끝까지의 거리 (px), lift = 혀끝이 말려 오르는 높이 (px), petals = 갈래의 수 (0 이면 고르게)
func spill(hub: Vector2, inner: float, outer: float, lift: float, age: float, heat: float, cold: float, own: int, petals := 0) -> void:
	if outer <= inner + 2.0 or cold >= 0.97:
		return
	var frame := _frame(WALL, age, own)
	for near: int in 2:
		var ends := PackedVector2Array()
		var doses := PackedColorArray()
		var uvs := PackedVector2Array()
		for r: int in 6:
			var k := r / 5.0
			for i: int in SEGMENTS * 2 + 1:
				var turn := PI * (i / (SEGMENTS * 2.0) + (0.0 if near == 1 else 1.0))
				var far := outer * (1.0 + 0.10 * sin(turn * 3.0 + own) + 0.07 * sin(turn * 7.0 - own * 2.0 + age))
				if petals > 0:
					far = lerpf(inner, far, 0.55 + 0.45 * pow(absf(cos(turn * petals * 0.5)), 3.0))
				var out := lerpf(inner, far, k)
				ends.append(hub + Vector2(cos(turn) * out, sin(turn) * out * TILT - lift * k * k))
				doses.append(Color(frame, clampf(heat * 0.5, 0.0, 1.0), clampf(cold * 0.72 + 0.12 * k, 0.0, 1.0), 1.0 - smoothstep(0.12, 0.50, cold)))
				uvs.append(Vector2(turn / TAU * 2.0 + own * 0.381966, 1.0 - k))
		(_sheets[near][WALL] as Sheet).strips.append([-outer, ends, doses, uvs, SEGMENTS * 2 + 1])
