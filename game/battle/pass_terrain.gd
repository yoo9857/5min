## 설원 지형, 설치 제외 영역과 눈길의 좌표를 모두 같은 전장 데이터에서 구한다.
extends RefCounted

const SURFACES := ["trail", "stair", "camp", "star", "causeway", "trestle", "village", "bell", "lake", "citadel"]


static func material_index(terrain: Dictionary) -> int:
	return SURFACES.find(terrain.get("winter", {}).get("surface", ""))


static func footprints(terrain: Dictionary) -> Array[Vector3]:
	var areas: Array[Vector3] = []
	for row: Array in terrain.get("winter", {}).get("sites", []):
		var p := Vector2(row[1],row[2])
		var span := float(row[3])
		match str(row[0]):
			"wall", "palisade":
				var tangent := Vector2.from_angle(float(row[4])) * span
				for i: int in range(-2,3):
					var at := p + tangent * i * 0.82
					areas.append(Vector3(at.x,at.y,0.86 * span + 0.36))
			"festoon":
				for i: int in [-1,1]:
					areas.append(Vector3(p.x+3.4*i,p.y,0.87))
			"steps", "dais":
				areas.append(Vector3(p.x,p.y,2.65*span))
			_:
				areas.append(Vector3(p.x,p.y,span + 0.38))
	return areas


## 고개 옆에 두 개의 단이 있는 암반을 만든다. 물에 잠기는 격자와 행군로는 기존 높이를 보존한다.
static func carve(rows: Array, grid: PackedFloat32Array, origin: Vector2, size: Vector2i, step: float) -> void:
	for row: Array in rows:
		var a := Vector2(row[0],row[1])
		var b := Vector2(row[2],row[3])
		var radius := float(row[4])
		var rise := float(row[5])
		var lo := Vector2i(((a.min(b)-origin-Vector2.ONE*radius)/step).floor()).max(Vector2i.ZERO)
		var hi := Vector2i(((a.max(b)-origin+Vector2.ONE*radius)/step).ceil()).min(size-Vector2i.ONE)
		for iz: int in range(lo.y,hi.y+1):
			for ix: int in range(lo.x,hi.x+1):
				var k := iz*size.x+ix
				if grid[k] < 0.0:
					continue
				var p := origin + Vector2(ix,iz)*step
				var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))/radius
				var face := 1.0 - d + 0.061*sin(p.x*2.4+p.y*0.8)+0.051*sin(p.y*3.2-p.x)
				var ledge := 0.65*smoothstep(0.08,0.31,face) + 0.35*smoothstep(0.44,0.64,face)
				grid[k] = maxf(grid[k],rise*ledge*(0.92 + 0.08*sin(p.x*1.1+p.y)))


## 정점에 횡방향 거리와 수호석까지의 남은 길이를 기록한다. 다리 전후에서도 줄눈의 위상이 이어진다.
static func road_uv(layout: MapLayout, rect: Rect2, nx: int, nz: int) -> PackedVector2Array:
	var uv := PackedVector2Array()
	if not rect.has_point(Vector2.ZERO) or not layout.terrain.has("winter"):
		return uv
	var size := Vector2i(nx,nz)
	var cell := rect.size/Vector2(size)
	uv.resize((nx+1)*(nz+1))
	uv.fill(Vector2(12,0))
	for edge: Dictionary in layout.edges:
		var path: PackedVector2Array = edge.points
		var run := -float(layout._dist.get(edge.to,0.0))-float(edge.length)
		for j: int in path.size()-1:
			var a := path[j]
			var b := path[j+1]
			var length := a.distance_to(b)
			if length < 0.0001:
				continue
			var dir := (b-a)/length
			var lo := Vector2i(((a.min(b)-rect.position-Vector2.ONE*2.5)/cell).floor()).max(Vector2i.ZERO)
			var hi := Vector2i(((a.max(b)-rect.position+Vector2.ONE*2.5)/cell).ceil()).min(size)
			for z: int in range(lo.y,hi.y+1):
				for x: int in range(lo.x,hi.x+1):
					var k := z*(nx+1)+x
					var v := rect.position+Vector2(x,z)*cell-a
					var offset := clampf(v.dot(dir),0.0,length)
					var delta := v-dir*offset
					if delta.length_squared() < uv[k].x*uv[k].x:
						uv[k] = Vector2(delta.length() * (-1 if dir.cross(delta)<0.0 else 1),run+offset)
			run += length
	return uv


## 삼거리에는 같은 돌을 중심으로 맞춘다. 재질에서 모든 갈림길을 매 픽셀마다 탐색하지 않는다.
static func junction_uv(layout: MapLayout, rect: Rect2, nx: int, nz: int) -> PackedVector2Array:
	var uv := PackedVector2Array()
	if not rect.has_point(Vector2.ZERO) or not layout.terrain.has("winter"):
		return uv
	uv.resize((nx+1)*(nz+1))
	uv.fill(Vector2(8,8))
	var cell := rect.size/Vector2(nx,nz)
	for key: String in layout.nodes:
		if key == layout.core_node or layout._adj.get(key,[]).size()<3:
			continue
		var p: Vector2 = layout.nodes[key]
		var lo := Vector2i(((p-rect.position-Vector2.ONE*3.0)/cell).floor()).max(Vector2i.ZERO)
		var hi := Vector2i(((p-rect.position+Vector2.ONE*3.0)/cell).ceil()).min(Vector2i(nx,nz))
		for z: int in range(lo.y,hi.y+1):
			for x: int in range(lo.x,hi.x+1):
				var k := z*(nx+1)+x
				var delta := rect.position+Vector2(x,z)*cell-p
				if delta.length_squared()<uv[k].length_squared():
					uv[k] = delta
	return uv
