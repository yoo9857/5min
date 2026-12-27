## 잠깐 타고 사라지는 효과의 묶음: 정해 둔 수만큼을 차례로 돌려 쓰고, 나이(0 ~ 1)를 셰이더에 넘긴다 (INSTANCE_CUSTOM.b)
extends "res://game/battle/fx_layer.gd"

var _ages := PackedFloat32Array()
## 셰이더에 넘기는 값 (r · g = 효과마다 다른 뜻, b = 나이, a = 생김새의 씨앗)
var _runs := PackedColorArray()
var _next := 0


func fill(parent: Node3D, shape: Mesh, count: int) -> void:
	attach(parent, shape, count)
	_ages.resize(count)
	_ages.fill(1.0)
	_runs.resize(count)


## 다음 자리를 새로 켠다 → 그 번호
func light(run: Color, place: Transform3D) -> int:
	var i := _next
	_next = (_next + 1) % instance_count
	_ages[i] = 0.0
	_runs[i] = run
	set_instance_transform(i, place)
	set_instance_custom_data(i, run)
	visible_instance_count = maxi(visible_instance_count, i + 1)
	return i


## i 번째가 타는 시간 (초)
func burn_sec(_i: int) -> float:
	return 1.0


func tick(delta: float) -> void:
	var last := 0
	for i: int in visible_instance_count:
		if _ages[i] >= 1.0:
			continue
		_ages[i] = minf(1.0, _ages[i] + delta / burn_sec(i))
		_runs[i].b = _ages[i]
		set_instance_custom_data(i, _runs[i])
		if _ages[i] < 1.0:
			last = i + 1
	visible_instance_count = last
