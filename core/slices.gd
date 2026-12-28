## 큰 화면을 여러 프레임에 나눠 짓는다. 로딩 화면이 도는 동안(on)만 나누고, 그 밖에는(테스트 · 화면만 따로 열 때) 그 자리에서 끝까지 짓는다.
## 화면의 _ready 가 build([단계, …]) 로 제 일을 맡기면 로딩 화면이 한 프레임에 조금씩 step() 으로 꺼내 한다. 한 단계 안에서 다시 build() 를 부르면
## (화면 안의 화면) 그 단계들이 바깥의 남은 단계보다 먼저 간다 → 어느 쪽이든 하는 순서는 한 번에 지을 때와 같다.
extends RefCounted

static var on := false
## [할 일, 그 일의 주인]. 주인을 함께 들지 않으면, 짓기만 하고 버리는 물건(RefCounted)은 build() 를 부른 자리에서 사라져 남은 단계가 조용히 빠진다
static var _left: Array[Array] = []
## 지금 하는 단계가 새로 맡긴 일이 들어갈 자리
static var _slot := 0


static func start(share: bool) -> void:
	on = share
	_left.clear()
	_slot = 0


static func build(steps: Array[Callable]) -> void:
	for each: Callable in steps:
		if on:
			_left.insert(_slot, [each, each.get_object()])
			_slot += 1
		else:
			each.call()


static func pending() -> bool:
	return not _left.is_empty()


## 한 단계를 한다. 그사이 화면이 사라졌으면 건너뛴다. 할 것이 없으면 false
static func step() -> bool:
	if _left.is_empty():
		return false
	_slot = 0
	var turn: Array = _left.pop_front()
	var next: Callable = turn[0]
	if next.is_valid():
		next.call()
	return true
