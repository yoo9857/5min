## 폰에서 마물 떼의 빠르기 재기 (개발용): 끊김 기록기가 붙는 빌드(SpikeLog.on)를 환경 변수 FIVE_HORDE="100,150,220" 로 켜면, 로비에서 저절로 무한 모드에 들어가
## 그만큼씩 죽지 않는 마물을 마법진 둘레에 세우고 단계마다 SPAN 초 동안 프레임을 잰 뒤 로비로 돌아온다. 결과는 game.log 의 [Horde] 줄 (tools/ios_run.sh --horde).
## 판을 서버에 알리지 않고 시작하므로 기록 · 보상에는 남지 않는다
class_name HordeProbe
extends Node

const TAG := "Horde"
const SETTLE := 4.0
const SPAN := 12.0
const TOUGH := 1.0e9
const NEAR := Vector2(2.5, 9.0)

var _battle: Battle
var _levels: Array[int] = []
var _clock := 0.0
var _last := 0
var _frames := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()


## 전투가 부른다. 로비에서 전투로 보내는 일은 SpikeLog 가 한다 (로비가 이 파일을 읽으면 첫 화면이 무거워진다)
static func attach_if_asked(host: Battle) -> void:
	if not SpikeLog.horde():
		return
	var probe := HordeProbe.new()
	probe._battle = host
	host.add_child(probe)


func _ready() -> void:
	for part: String in OS.get_environment(SpikeLog.HORDE).split(",", false):
		_levels.append(part.to_int())
	_rng.seed = 5


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	_last = now
	_clock += delta / maxf(Engine.time_scale, 0.01)
	if _battle.state != Battle.State.RUNNING:
		_clock = 0.0
		return
	_battle._circle.hp = _battle._circle.max_hp
	for hero: Player in _battle._players:
		hero.hp = float(hero.stats["max_hp"])
	if _levels.is_empty():
		set_process(false)
		OS.unset_environment(SpikeLog.HORDE)
		GameLog.info(TAG, "끝")
		Router.goto(Routes.LOBBY)
		return
	_fill(_levels[0])
	if _clock < SETTLE:
		return
	_frames.append(ms)
	if _clock >= SETTLE + SPAN:
		_tell()
		_levels.pop_front()
		_frames.clear()
		_clock = 0.0


func _fill(goal: int) -> void:
	var ids: Array = GameDB.monsters.keys().filter(func(id: String) -> bool:
		return _battle._monster_pools.has(id) and not bool(GameDB.monsters[id].get("is_boss", false)))
	for n: int in mini(8, goal - _battle._spawner.alive_count()):
		var id: String = ids[_rng.randi() % ids.size()]
		var m := (_battle._monster_pools[id] as ObjectPool).acquire() as Monster
		if m == null:
			return
		var core := _battle._circle.global_position
		var way := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(NEAR.x, NEAR.y)
		var at := Vector2(core.x, core.z) + way
		m.spawn(id, GameDB.get_monster(id), Vector3(at.x, _battle._layout.height_at(at), at.y), TOUGH, PackedVector2Array(), 4.0, _battle._layout)


func _tell() -> void:
	var sorted := _frames.duplicate()
	sorted.sort()
	var sum := 0.0
	for ms: float in sorted:
		sum += ms
	var count := sorted.size()
	GameLog.info(TAG, "마물 %d (살아 있는 %d): 평균 %.1ffps · 중간 %.1fms · 느린 5%% %.1fms · 느린 1%% %.1fms · 가장 느림 %.1fms · 25ms 넘은 화면 %.1f%% · 3D %.2f" % [_levels[0], _battle._spawner.alive_count(),
			count * 1000.0 / maxf(sum, 1.0), sorted[count / 2], sorted[int(count * 0.95)], sorted[int(count * 0.99)], sorted[count - 1],
			100.0 * (count - sorted.bsearch(25.0)) / count, get_viewport().scaling_3d_scale])
