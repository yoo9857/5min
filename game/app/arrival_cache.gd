## 목적지의 텍스처를 미리 읽고 지형을 계산하는 동안 셰이더를 하나씩 준비한다. 고정된 동시 요청 수로 느린 장치의 메모리와 업로드 부하를 제한한다.
extends RefCounted

const SLOTS := 6
const ROOT := "res://art/"
## 전장 쪽 상수(셰이더 · 그림 경로)는 클래스 이름으로 부르지 않고 스크립트에서 꺼낸다: 첫 실행 로딩 화면(Arrival)이 이 파일을 읽으므로,
## 이름으로 부르면 전투 전체가 별자리 하늘보다 먼저 줄줄이 읽혀 실행 직후 멈춘다. 전장으로 갈 때는 이미 읽힌 스크립트라 값만 꺼낸다 (docs/PERFORMANCE.md)
const FIRE := "res://game/entities/tower_fire_fx.gd"
const TOWER := "res://game/entities/tower.gd"
const CIRCLE := "res://game/entities/magic_circle.gd"
const MAP := "res://game/battle/map_view.gd"
const DRAGON := "res://game/battle/raid_dragon.gd"
const ARENA := "res://game/battle/raid_arena.gd"
var _queue: Array[String] = []
var _inflight: Array[String] = []
var _held: Array[Resource] = []
var _programs: Array[Shader] = []


func lobby(hero: String) -> void:
	_queue.append(ROOT+"ui/lobby_bg.jpg")
	_queue.append(ROOT+"story/frame_map.png")
	_portrait(hero)
	for picture: String in ["pool_weapon.jpg","pool_part.jpg","rays_thin.png","rays_result.png","card_back.png"]:
		_queue.append(ROOT+"gacha/"+picture)
	for key: String in GameDB.weapons:
		_queue.append(WeaponArt.DIR % key)
	_series(ROOT+"ui/icons/coin_spin/frame_%02d.png")
	_series(ROOT+"ui/icons/tap_spin/frame_%02d.png")


func terrain(stage: String, hero: String) -> void:
	_programs.assign([_const(FIRE,"BODY_SHADER"),_const(FIRE,"UNDER_SHADER"),_const(FIRE,"VEIL_SHADER"),
		_const(FIRE,"BLAST_SHADER"),_const(TOWER,"SHOT_FX"),_const(CIRCLE,"STONE_SHADER"),_const(CIRCLE,"STONE_VEIL_SHADER"),
		_const(CIRCLE,"WARD_SHADER"),_const(CIRCLE,"PASSAGE_SHADER"),preload("res://game/battle/guardian_grove.gdshader"),
		preload("res://game/battle/skill_air.gdshader"),preload("res://game/battle/skill_floor.gdshader"),
		preload("res://game/battle/spell_stack.gdshader"),preload("res://game/battle/skill_plasma.gdshader"),
		preload("res://game/entities/hero_portrait.gdshader"),preload("res://game/entities/hero_rim.gdshader")])
	_queue.append(ROOT+"terrain/landmarks/arcana.png")
	var sprites := str(_const(MAP,"SPRITE_DIR"))
	for layer: String in ["grass","lush","sunny","flowers","forest","road","bank","decals","ford","cave"]:
		_queue.append(ROOT+"terrain/"+str(_const(MAP,"DEFAULT_TERRAIN_SET"))+"/"+layer+".png")
	for suffix: String in ["splat_a.png","splat_b.png"]:
		_queue.append(str(_const(MAP,"SPLAT_DIR")) % stage+suffix)
	for s: Array in _const(MAP,"PROP_SETS"):
		_series(sprites+str(s[0])+"/frame_%02d.png")
	_portrait(hero)
	for id: String in GameDB.wave_ids(stage):
		var sprite := GameDB.FROST.sprite(stage,id)
		var sheet := sprites + sprite + "/moves.png"
		if ResourceLoader.exists(sheet):
			_queue.append(sheet)


func raid(hero: String) -> void:
	_programs.assign([preload("res://game/battle/raid_paving.gdshader"),_const(DRAGON,"SKIN"),
		preload("res://game/battle/raid_lava.gdshader"),preload("res://game/battle/raid_crossing.gdshader"),
		_const(ARENA,"SWEEP"),_const(ARENA,"PAD"),_const(ARENA,"STREAM"),preload("res://game/battle/raid_horizon.gdshader"),
		preload("res://game/battle/raid_crags.gdshader"),preload("res://game/battle/raid_ash.gdshader")])
	_series(str(_const(DRAGON,"SHEET")))
	_series(str(_const(DRAGON,"ENTRY_SHEET")))
	_queue.append(ROOT+"raid/flight.png")
	_queue.append(ROOT+"terrain/landmarks/volcanic_guardian.png")
	_portrait(hero)


func _portrait(hero: String) -> void:
	var sprites := str(_const(MAP,"SPRITE_DIR"))
	for layer: String in ["directions","head_neutral","weapon","sleeve","glove"]:
		_queue.append(sprites+"portrait_motion/"+hero+"/"+layer+".png")


func _series(pattern: String) -> void:
	var n := 0
	while ResourceLoader.exists(pattern % n):
		_queue.append(pattern % n)
		n += 1


func warm_one() -> void:
	if not _programs.is_empty():
		var shader: Shader = _programs.pop_front()
		shader.get_rid()


func pump() -> void:
	for i: int in range(_inflight.size()-1,-1,-1):
		var path := _inflight[i]
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_inflight.remove_at(i)
		if status != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			var item := ResourceLoader.load_threaded_get(path)
			if item != null:
				_held.append(item)
	while not _queue.is_empty() and _inflight.size() < SLOTS:
		var path: String = _queue.pop_front()
		if ResourceLoader.has_cached(path) or not ResourceLoader.exists(path):
			continue
		if ResourceLoader.load_threaded_request(path,"Texture2D") == OK:
			_inflight.append(path)


func release(drain: Array[String]) -> void:
	drain.append_array(_inflight)
	_inflight.clear()
	_queue.clear()
	_held.clear()
	_programs.clear()


## 전장 스크립트의 상수 하나 (위 FIRE · MAP … 참고)
static func _const(path: String, key: String) -> Variant:
	return (load(path) as Script).get_script_constant_map().get(key)
