## 입에서 쏜 불덩이의 화면상 궤도를 이동 거리로 샘플링한다.
## 두 점이 수직으로 겹칠 때도 살짝 옆으로 감아 돌며 정점에서 방향이 한 컷에 뒤집히지 않는다.
extends RefCounted

const SEGMENTS := 28
var _start := Vector2.ZERO
var _delta := Vector2.ZERO
var _loft := Vector2.ZERO
var _lengths := PackedFloat32Array()


func _init() -> void:
	_lengths.resize(SEGMENTS+1)


func aim(mouth: Vector2, foot: Vector2, lane: int, unit: float, side: float, volley: bool) -> void:
	_start = mouth
	_delta = foot-mouth
	var height := 101.0 if volley and lane == 0 else 86.0-absf(lane)*22.0
	var rise := minf(height*unit, maxf(42.0*unit,mouth.y-211.0*unit))
	var arch := sqrt(rise)+sqrt(maxf(rise+_delta.y,0.0))
	var bow := lerpf(342.0,112.0,smoothstep(0.0,280.0,absf(_delta.x)/unit))
	if volley:
		bow = lerpf(198.0,0.0,smoothstep(0.0,144.0,absf(_delta.x)/unit)) if lane == 0 else 365.0
	_loft = Vector2(side*bow*unit,-arch*arch)
	var previous := mouth
	for i: int in range(1,SEGMENTS+1):
		var p := _point(float(i)/SEGMENTS)
		_lengths[i] = _lengths[i-1]+p.distance_to(previous)
		previous = p


func _point(u: float) -> Vector2:
	return _start+u*(_delta+_loft*(1.0-u))


func sample(k: float) -> Vector2:
	if k <= 0.0:
		return _start
	if k >= 1.0:
		return _start+_delta
	var traveled := k*(1.06+k*(0.49*k-0.55))
	var d := traveled*_lengths[SEGMENTS]
	var j := clampi(_lengths.bsearch(d),1,SEGMENTS)
	var part := (d-_lengths[j-1])/maxf(0.001,_lengths[j]-_lengths[j-1])
	return _point((j-1.0+part)/SEGMENTS)
