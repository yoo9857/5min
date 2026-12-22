## 공방 조합 전용. 네 줄의 그림과 곡선을 같은 아틀라스의 삼각형으로 모아 그린다.
extends RefCounted

const SHEET := preload("res://art/collection/trim/combo_nature.svg")
enum { RIME, ICE, CHIP, SNOW, LEAF, BLADE, PETAL, THORN, PLUME, FLAME, DROP, FOAM, GLINT, THREAD, MIST, HALO }
const CELL := 0.25
const HALF := 0.123

var _points := PackedVector2Array()
var _colors := PackedColorArray()
var _uv := PackedVector2Array()
var _indices := PackedInt32Array()
var _alpha := 1.


func reset(alpha: float) -> void:
	_alpha = alpha
	_points.clear()
	_colors.clear()
	_uv.clear()
	_indices.clear()


func submit(canvas: Control) -> void:
	if _indices.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(),_indices,_points,_colors,_uv,
			PackedInt32Array(),PackedFloat32Array(),SHEET.get_rid())
	reset(_alpha)


func _quad(a: int) -> void:
	_indices.append(a)
	_indices.append(a+1)
	_indices.append(a+2)
	_indices.append(a+1)
	_indices.append(a+3)
	_indices.append(a+2)


func _pair(at: Vector2, across: Vector2, uv: Vector2, tone: Color) -> void:
	_points.append(at-across)
	_points.append(at+across)
	_colors.append(tone)
	_colors.append(tone)
	_uv.append(uv-Vector2(0.,HALF))
	_uv.append(uv+Vector2(0.,HALF))


func sprite(tile: int, at: Vector2, size: Vector2, rotation: float, power: float, tint := Color.WHITE) -> void:
	if power<0.009 or absf(size.y)<0.45 or size.x<0.45:
		return
	var x := Vector2.from_angle(rotation)
	var y := x.orthogonal()*size.y*0.5
	x *= size.x*0.5
	var center := Vector2(tile%4+0.5,floori(tile*0.25)+0.5)*CELL
	var tone := Color(tint,power*_alpha*tint.a)
	_quad(_points.size())
	_pair(at-x,y,center-Vector2(HALF,0.),tone)
	_pair(at+x,y,center+Vector2(HALF,0.),tone)


## 한 줄의 텍스처에 중심광과 보라색 잔광을 담아 같은 굴곡을 네 번 계산하지 않는다.
func strike(path: PackedVector2Array, radius: float, power: float) -> void:
	var last := path.size()-1
	if last<1 or power<0.007:
		return
	var first := _points.size()
	var across := path[0].direction_to(path[last]).orthogonal()*radius
	var opacity := _alpha*power
	for j: int in path.size():
		var u := float(j)/last
		var wide := 0.055+0.945*(1.-u*0.71)*(0.87+0.13*sin(u*21.))
		var tone := Color(1.,1.,1.,opacity*(1.-smoothstep(0.89,1.,u)))
		_pair(path[j],across*wide,Vector2(0.685,0.875),tone)
		if j>0:
			_quad(first+j*2-2)


## 곡선의 폭은 양끝에서 줄인다.
func strip(path: PackedVector2Array, radius: float, start: Color, finish: Color, power: float, mist := false) -> void:
	var last := path.size()-1
	if last<1 or power<0.007 or radius<0.01:
		return
	var first := _points.size()
	var tex := Vector2(0.565 if mist else 0.375,0.875)
	var prev := path[0].direction_to(path[1])
	for j: int in path.size():
		var u := float(j)/last
		var following := path[j].direction_to(path[j+1]) if j<last else prev
		var tangent := (prev+following).normalized()
		var shape := sin(PI*u)
		var amount := smoothstep(0.,0.12,shape)
		var wide := (0.055+0.945*shape)*radius/maxf(0.77,tangent.dot(prev))
		var tone := start.lerp(finish,u)
		tone.a *= amount*power*_alpha
		_pair(path[j],tangent.orthogonal()*wide,tex,tone)
		if j>0:
			_quad(first+j*2-2)
		prev = following
