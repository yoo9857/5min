## 잿불룡의 앞모습 · 들숨 · 옆모습을 같은 관절로 연결한다. 발 기준점은 (432, 478).
## 한 행은 같은 뼈의 ready / recover / inhale / breath 컷 좌표. 마디, 날개살 끝, 뿔, 눈, 턱, 발, 역린 순서.
extends RefCounted

const ACTIONS := ["ready", "recover", "inhale", "breath", "hit", "stagger", "exposed"]
## 반사광이 역린을 치는 구간. recover → hit → stagger → exposed의 양 날개, 머리, 목, 가슴, 발.
const REACTION := [
	[66, 108, 96, 101, 141, 308, 97, 421],
	[199, 55, 203, 50, 245, 194, 190, 376],
	[337, 98, 334, 103, 348, 149, 268, 303],
	[342, 151, 363, 145, 388, 202, 309, 323],
	[344, 241, 374, 221, 393, 247, 337, 362],
	[84, 216, 125, 205, 166, 337, 139, 440],
	[158, 324, 144, 328, 201, 364, 188, 440],
	[271, 346, 258, 352, 292, 354, 261, 434],
	[177, 259, 189, 260, 258, 280, 245, 420],
	[236, 135, 236, 136, 282, 212, 221, 393],
	[761, 91, 790, 359, 737, 467, 794, 464],
	[686, 55, 761, 313, 696, 391, 700, 398],
	[528, 163, 612, 294, 590, 306, 548, 334],
	[516, 248, 541, 336, 510, 343, 509, 360],
	[785, 211, 764, 434, 646, 471, 705, 469],
	[706, 324, 643, 415, 604, 451, 626, 459],
	[597, 357, 574, 414, 562, 404, 563, 414],
	[644, 137, 701, 329, 678, 401, 633, 394],
	[651, 281, 654, 407, 602, 420, 634, 438],
	[434, 216, 470, 200, 496, 222, 488, 216],
	[366, 246, 425, 211, 443, 235, 433, 231],
	[499, 246, 530, 230, 548, 267, 534, 263],
	[405, 211, 464, 187, 491, 210, 482, 206],
	[462, 211, 507, 199, 533, 246, 523, 242],
	[377, 304, 414, 248, 419, 289, 400, 284],
	[491, 304, 496, 283, 516, 322, 502, 313],
	[435, 316, 475, 241, 479, 281, 462, 283],
	[414, 279, 454, 223, 474, 266, 464, 267],
	[453, 279, 495, 224, 510, 288, 496, 282],
	[434, 364, 483, 266, 468, 338, 459, 333],
	[427, 389, 441, 330, 430, 357, 432, 346],
	[411, 428, 432, 416, 404, 419, 425, 424],
	[365, 339, 396, 288, 384, 304, 384, 334],
	[489, 339, 504, 346, 478, 354, 475, 339],
	[259, 468, 323, 468, 281, 467, 298, 460],
	[357, 470, 391, 472, 360, 466, 398, 465],
	[482, 470, 464, 465, 480, 465, 465, 464],
	[579, 468, 539, 468, 570, 468, 575, 460],
	[223, 350, 252, 362, 220, 456, 222, 449],
	[306, 402, 351, 385, 340, 397, 328, 401],
	[534, 400, 481, 395, 525, 414, 524, 401],
]
const JOINTS := [
	[96, 159, 66, 108, 73, 117, 87, 60],
	[219, 91, 199, 55, 223, 29, 186, 29],
	[325, 117, 337, 98, 309, 28, 337, 95],
	[342, 164, 342, 151, 332, 82, 353, 158],
	[374, 145, 375, 137, 366, 71, 388, 146],
	[362, 254, 344, 241, 334, 203, 373, 240],
	[383, 290, 369, 290, 366, 235, 398, 273],
	[115, 262, 84, 216, 77, 248, 122, 157],
	[189, 347, 158, 324, 133, 352, 165, 258],
	[300, 360, 271, 346, 253, 382, 241, 335],
	[235, 306, 212, 277, 190, 280, 215, 233],
	[157, 209, 129, 168, 121, 192, 154, 103],
	[260, 174, 236, 135, 204, 102, 231, 87],
	[241, 269, 211, 236, 193, 218, 221, 185],
	[802, 159, 804, 98, 801, 117, 797, 59],
	[672, 91, 686, 55, 650, 29, 706, 29],
	[573, 117, 532, 109, 564, 28, 543, 95],
	[557, 164, 528, 163, 544, 82, 534, 158],
	[526, 145, 493, 146, 509, 71, 497, 146],
	[536, 254, 516, 248, 544, 203, 516, 240],
	[514, 290, 488, 290, 505, 235, 491, 273],
	[779, 262, 785, 211, 798, 248, 759, 157],
	[708, 347, 706, 324, 737, 352, 717, 258],
	[595, 360, 597, 357, 620, 382, 626, 335],
	[663, 306, 651, 281, 680, 280, 664, 233],
	[743, 209, 742, 168, 750, 192, 726, 103],
	[639, 174, 644, 137, 667, 102, 650, 87],
	[658, 269, 653, 236, 678, 218, 659, 185],
	[449, 233, 434, 216, 437, 143, 386, 309],
	[390, 258, 366, 246, 376, 189, 325, 355],
	[507, 258, 499, 246, 498, 189, 459, 350],
	[429, 224, 405, 211, 403, 158, 372, 313],
	[469, 224, 462, 211, 472, 158, 411, 310],
	[396, 311, 377, 304, 388, 231, 311, 401],
	[500, 311, 491, 304, 488, 231, 400, 411],
	[449, 285, 434, 264, 437, 160, 353, 373],
	[433, 298, 414, 279, 416, 160, 315, 383],
	[465, 298, 453, 279, 458, 160, 357, 389],
	[449, 314, 434, 296, 437, 174, 340, 405],
	[430, 329, 412, 327, 415, 192, 308, 431],
	[467, 329, 456, 327, 459, 192, 359, 436],
	[448, 319, 435, 316, 437, 199, 335, 434],
	[449, 339, 434, 364, 437, 227, 344, 452],
	[400, 359, 365, 339, 362, 272, 310, 407],
	[497, 359, 489, 339, 518, 272, 497, 369],
	[388, 416, 335, 411, 366, 351, 276, 436],
	[509, 416, 518, 411, 509, 351, 539, 410],
	[341, 468, 259, 468, 304, 468, 243, 467],
	[427, 470, 357, 470, 392, 470, 327, 475],
	[473, 470, 482, 470, 483, 470, 503, 472],
	[564, 468, 579, 468, 572, 468, 598, 469],
	[449, 382, 427, 389, 445, 294, 438, 435],
	[448, 433, 411, 428, 436, 410, 389, 460],
	[310, 393, 223, 350, 279, 387, 266, 329],
	[357, 355, 257, 306, 345, 341, 324, 294],
	[342, 444, 299, 417, 338, 436, 314, 387],
]
## 들숨의 발톱과 옆모습의 꼬리가 그리는 호에만 쓰는 위치.
const GUIDES := {
	Vector2i(1, 2): [Vector4(342, 324, 349, 236), Vector4(518, 338, 551, 254)],
	Vector2i(1, 3): [Vector4(275, 395, 270, 372), Vector4(292, 356, 283, 344)],
}
## 앞발이 턱 뒤로, 꼬리가 날개 뒤로 가려질 때는 숨겨진 관절을 이웃 삼각형에 맡긴다.
const HIDDEN := {
	Vector2i(0, 1): [],
	Vector2i(0, 2): [33, 53],
	Vector2i(1, 2): [9, 20],
	Vector2i(1, 3): [6, 9, 20, 31, 33, 43, 55],
}
const SIZE := Vector2(864, 480)
const PIVOT := Vector2(432, 478)
const SEGMENTS := 3
static var _meshes := {}


static func prepare() -> void:
	if not _meshes.is_empty():
		return
	for pair: Vector2i in HIDDEN:
		_prepare_pair(pair, JOINTS, pair.x, pair.y)
	_prepare_pair(Vector2i(1, 4), REACTION, 0, 1)
	_prepare_pair(Vector2i(4, 5), REACTION, 1, 2)
	_prepare_pair(Vector2i(5, 6), REACTION, 2, 3)


static func _prepare_pair(pair: Vector2i, joints: Array, start: int, end: int) -> void:
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	var hidden: Array = HIDDEN.get(pair, [])
	for i: int in joints.size():
		if i in hidden:
			continue
		var mark: Array = joints[i]
		a.append(Vector2(mark[start * 2], mark[start * 2 + 1]))
		b.append(Vector2(mark[end * 2], mark[end * 2 + 1]))
	for guide: Vector4 in GUIDES.get(pair, []):
		a.append(Vector2(guide.x, guide.y))
		b.append(Vector2(guide.z, guide.w))
	for corner: Vector2 in [Vector2.ZERO, SIZE, Vector2(0, 480), Vector2(864, 0), Vector2(432, 0), Vector2(432, 480), Vector2(0, 240), Vector2(864, 240)]:
		a.append(corner)
		b.append(corner)
	var center := PackedVector2Array()
	for i: int in a.size():
		center.append(a[i].lerp(b[i], 0.5))
	var indices := Geometry2D.triangulate_delaunay(center)
	_pair(pair, a, b, indices, false)
	if pair.y == 3:
		for i: int in a.size():
			a[i].x = SIZE.x - a[i].x
		_pair(pair, a, b, indices, true)


static func _pair(pair: Vector2i, a: PackedVector2Array, b: PackedVector2Array, indices: PackedInt32Array, right: bool) -> void:
	var side := 1 if right else 0
	_meshes[Vector3i(pair.x, pair.y, side)] = _mesh(a, b, indices)
	_meshes[Vector3i(pair.y, pair.x, side)] = _mesh(b, a, indices)


static func transition(prior: String, next: String, right: bool) -> ArrayMesh:
	var mirrored := right and (prior == "breath" or next == "breath")
	return _meshes.get(Vector3i(ACTIONS.find(prior), ACTIONS.find(next), 1 if mirrored else 0))


static func _mesh(a: PackedVector2Array, b: PackedVector2Array, triangles: PackedInt32Array) -> ArrayMesh:
	var points := PackedVector3Array()
	var current := PackedVector2Array()
	var previous := PackedVector2Array()
	var indices := PackedInt32Array()
	for j: int in range(0, triangles.size(), 3):
		var u := triangles[j]
		var v := triangles[j+1]
		var w := triangles[j+2]
		for row: int in SEGMENTS + 1:
			var width := SEGMENTS + 1 - row
			for column: int in width:
				var x := float(column) / SEGMENTS
				var y := float(row) / SEGMENTS
				var p := b[u] * (1.0 - x - y) + b[v] * x + b[w] * y
				var q := a[u] * (1.0 - x - y) + a[v] * x + a[w] * y
				var k := points.size()
				points.append(Vector3(p.x - PIVOT.x, p.y - PIVOT.y, 0.0))
				current.append(p / SIZE)
				previous.append(q / SIZE)
				if column + 1 < width:
					indices.append_array(PackedInt32Array([k, k+1, k+width]))
				if column + 2 < width:
					indices.append_array(PackedInt32Array([k+1, k+width+1, k+width]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = current
	arrays[Mesh.ARRAY_TEX_UV2] = previous
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result
