## 뒤에서 하는 일(파일 읽기 · 계산)의 창구. 시작한 일을 적어 두었다가 게임이 꺼질 때 settle() 이 끝까지 기다린다.
## 장면을 뒤에서 읽는 동안 엔진은 다른 스레드에서 스크립트를 컴파일한다. 그 사이에 게임을 꺼서 자동 로드가 먼저 사라지면
## 컴파일이 깨지며 비정상 종료된다 (2026-12-22: 로딩 중에 끄면 20번 가운데 13번). 그래서 직접 부르지 않고 여기를 거친다 (lint: background)
extends RefCounted

## 자리가 다 차기를 기다리는 가장 긴 시간 (스레드 수를 잘못 안 기기에서도 반드시 꺼지게)
const DRAIN_MS := 3000

static var _paths: Dictionary = {}
static var _jobs: Array[int] = []


## 파일을 뒤에서 읽기 시작한다. 받는 쪽은 ResourceLoader.load_threaded_get_status · load_threaded_get 을 그대로 쓴다
static func read(path: String, type: String = "", split: bool = false) -> Error:
	var err := ResourceLoader.load_threaded_request(path, type, split)
	if err == OK:
		_paths[path] = true
	return err


## 다 읽은 것을 받는다 (아직 읽는 중이면 기다린다). 실패한 것도 반드시 거둔다: 두고 가면 엔진이 그 실패를 기억해 다시 읽어 달라고 해도 옛 실패만 돌려준다
static func take(path: String) -> Resource:
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		return null
	return ResourceLoader.load_threaded_get(path)


## 계산을 다른 스레드에서 시작한다. 돌려준 번호는 반드시 join() 으로 마무리한다
static func run(job: Callable, label: String = "") -> int:
	var id := WorkerThreadPool.add_task(job, false, label)
	_jobs.append(id)
	return id


static func join(id: int) -> void:
	_jobs.erase(id)
	WorkerThreadPool.wait_for_task_completion(id)


## 아직 끝나지 않은 일이 있나 (다 읽었지만 받아 가지 않은 파일은 세지 않는다)
static func waiting() -> bool:
	return _jobs.any(func(id: int) -> bool: return not WorkerThreadPool.is_task_completed(id)) or _paths.keys().any(func(path: String) -> bool:
		return ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS)


## 게임이 꺼질 때: 아직 도는 일을 모두 마무리한다. 이미 받아 간 파일은 상태가 "없음" 이라 건너뛴다
static func settle() -> void:
	while not _jobs.is_empty():
		join(_jobs[0])
	for path: String in _paths:
		if ResourceLoader.load_threaded_get_status(path) in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED]:
			ResourceLoader.load_threaded_get(path)
	_paths.clear()
	_drain()


## 엔진이 스스로 벌인 일(처음 그리는 화면의 셰이더 준비)도 끝나야 한다: 남은 채 엔진이 정리를 시작하면 서로 기다리며 영영 안 꺼진다
## (전투 화면이 뜨고 두세 프레임 안에 끄면 늘 그랬다). 남은 일의 수를 묻는 길이 없어, 빈 일 하나로 줄 선 일이 모두 시작됐음을 확인하고
## 작업 스레드 수만큼의 자리가 한꺼번에 찰 때까지 기다린다 (자리가 다 찼다 = 아무도 다른 일을 하고 있지 않다)
static func _drain() -> void:
	join(run(func() -> void: pass, "Drain"))
	var seats := OS.get_processor_count()
	var until := Time.get_ticks_msec() + DRAIN_MS
	var gate := Mutex.new()
	var seated := [0]
	var sit := func(_seat: int) -> void:
		gate.lock()
		seated[0] += 1
		gate.unlock()
		while seated[0] < seats and Time.get_ticks_msec() < until:
			OS.delay_msec(1)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(sit, seats, seats, true, "Drain"))
