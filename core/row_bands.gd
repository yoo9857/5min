## 격자 계산을 가로줄 묶음으로 나눠 여러 코어에서 함께 한다. work(from, to) 는 자기 줄(from 이상 to 미만)의 결과만 새로 만들어 돌려주고,
## 함께 읽는 자료는 고치지 않는다. 묶음은 줄 순서대로 돌려주므로 이어 붙이면 한 번에 계산한 것과 같다.
extends RefCounted

const MIN_ROWS := 12
const MAX_BANDS := 8
## 코어가 적으면 나누지 않는다: 부른 쪽도 작업 스레드라서, 기다리는 동안 남는 스레드가 없으면 멈춘다
const MIN_CORES := 4


static func run(rows: int, work: Callable) -> Array:
	var cores := OS.get_processor_count()
	var count := clampi(rows / MIN_ROWS, 1, mini(MAX_BANDS, cores - 2)) if cores >= MIN_CORES else 1
	if count == 1:
		return [work.call(0, rows)]
	var out: Array = []
	out.resize(count)
	var one := func(i: int) -> void:
		out[i] = work.call(rows * i / count, rows * (i + 1) / count)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(one, count, -1, true, "Row bands"))
	return out


static func floats(rows: int, work: Callable) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for band: PackedFloat32Array in run(rows, work):
		out.append_array(band)
	return out


static func vectors(rows: int, work: Callable) -> PackedVector3Array:
	var out := PackedVector3Array()
	for band: PackedVector3Array in run(rows, work):
		out.append_array(band)
	return out
