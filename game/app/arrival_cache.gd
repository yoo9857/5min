## 목적지의 텍스처를 미리 읽고 지형을 계산하는 동안 셰이더를 하나씩 준비한다. 고정된 동시 요청 수로 느린 장치의 메모리와 업로드 부하를 제한한다.
extends RefCounted

const Background := preload("res://core/background.gd")
const SHARP := preload("res://game/entities/sharp_sheet.gd")
const GROUND := preload("res://game/battle/terrain_set.gd")
const BOOK := preload("res://game/app/pages/book_art.gd")
const SLOTS := 6
const ROOT := "res://art/"
## 전장 쪽 상수(셰이더 · 그림 경로)는 클래스 이름으로 부르지 않고 스크립트에서 꺼낸다: 첫 실행 로딩 화면(Arrival)이 이 파일을 읽으므로,
## 이름으로 부르면 전투 전체가 별자리 하늘보다 먼저 줄줄이 읽혀 실행 직후 멈춘다. 전장으로 갈 때도 전투 장면이 다 읽힌 다음에만(when_ready) 값을 꺼낸다 (docs/PERFORMANCE.md)
const FIRE := "res://game/entities/tower_fire_fx.gd"
const CIRCLE := "res://game/entities/magic_circle.gd"
const MAP := "res://game/battle/map_view.gd"
const DRAGON := "res://game/battle/raid_dragon.gd"
const ARENA := "res://game/battle/raid_arena.gd"
## 몸 세트를 쓰는 용사 (HeroLook.body_id 와 같은 규칙 — 그 클래스를 부르면 전투가 줄줄이 읽혀 이름만 둔다). 나머지는 portrait_motion/<용사>
const BODY_SET: Array[String] = ["swordsman", "mage"]
var _queue: Array[String] = []
var _inflight: Array[String] = []
var _held: Array[Resource] = []
var _programs: Array[Shader] = []
var _plan := Callable()


## 용사 · 무기 · 타워 탭은 책이라 책의 큰 그림도 미리 읽는다
func lobby(hero: String) -> void:
	for file: String in BOOK.ALL:
		_queue.append(BOOK.DIR + file)
	_queue.append(ROOT+"ui/lobby_bg.jpg")
	_queue.append(ROOT+"story/frame_map.png")
	_portrait(hero)
	for picture: String in ["pool_weapon.jpg","pool_part.jpg","rays_thin.png","rays_result.png","card_back.png"]:
		_queue.append(ROOT+"gacha/"+picture)
	for key: String in GameDB.weapons:
		_queue.append(WeaponArt.DIR % key)
	_series(ROOT+"ui/icons/coin_spin/frame_%02d.png")
	_series(ROOT+"ui/icons/tap_spin/frame_%02d.png")


## 전투 장면이 다 읽힌 뒤에 할 준비 (terrain · raid). 로비가 뜨자마자 출전하면 아직 뒤에서 읽는 중일 수 있다 — 그때 부르면 로딩 화면이 멈춘다
func when_ready(plan: Callable) -> void:
	_plan = plan
	_follow_plan()


func _follow_plan() -> void:
	if _plan.is_valid() and ResourceLoader.has_cached(Routes.BATTLE):
		var plan := _plan
		_plan = Callable()
		plan.call()


func terrain(stage: String, hero: String, ground := "") -> void:
	_supplies()
	_programs.assign([_const(FIRE,"BODY_SHADER"),_const(FIRE,"UNDER_SHADER"),_const(FIRE,"VEIL_SHADER"),
		preload("res://game/entities/tower_part.gdshader"),preload("res://game/entities/tower_part_under.gdshader"),preload("res://game/entities/tower_part_veil.gdshader"),
		_const(FIRE,"BLAST_SHADER"),_const(CIRCLE,"STONE_SHADER"),_const(CIRCLE,"STONE_VEIL_SHADER"),
		_const(CIRCLE,"WARD_SHADER"),_const(CIRCLE,"PASSAGE_SHADER"),preload("res://game/battle/guardian_grove.gdshader"),
		preload("res://game/battle/skill_air.gdshader"),preload("res://game/battle/skill_floor.gdshader"),
		preload("res://game/battle/skill_dusk.gdshader"),preload("res://game/battle/skill_spirit.gdshader"),
		preload("res://game/battle/skill_matter.gdshader"),preload("res://game/battle/skill_bed.gdshader"),preload("res://game/battle/skill_plasma.gdshader"),
		preload("res://game/entities/hero_portrait.gdshader"),preload("res://game/entities/hero_rim.gdshader")])
	_queue.append(ROOT+"terrain/landmarks/arcana.png")
	_queue.append(ROOT+"fx/matter.png")
	_queue.append(ROOT+"fx/spirit.png")
	var sprites := str(_const(MAP,"SPRITE_DIR"))
	_queue.append_array(GROUND.pictures(ground if ground != "" else str(_const(MAP,"DEFAULT_TERRAIN_SET"))))
	if ground == "":
		_queue.append(ROOT+"terrain/landmarks/"+("frozen_pass.png" if stage.begins_with("pass_") else "relics.png"))
		_queue.append(sprites+"props_war/props_war_sheet.png")
		_queue.append(sprites+"props_relic/props_relic_sheet.png")
		_programs.append_array([preload("res://game/battle/war_fire.gdshader"),preload("res://game/battle/war_glow.gdshader"),preload("res://game/battle/war_mist.gdshader")])
	for suffix: String in ["splat_a.png","splat_b.png"]:
		_queue.append(str(_const(MAP,"SPLAT_DIR")) % stage+suffix)
	_portrait(hero)
	for id: String in GameDB.towers:
		_series(sprites+"tower_"+id+"/frame_%02d.png")
	for id: String in GameDB.wave_ids(stage):
		var sprite := GameDB.FROST.sprite(stage,id)
		_queue.append_array(SHARP.pictures(sprites + sprite + "/", sprite.get_file()))


## 무한 모드: 전용 전장의 바닥과 첫 고리들에 나오는 종
func night(hero: String) -> void:
	terrain(str(GameDB.bal("endless.map", "")),hero,str(GameDB.layout_for_endless().terrain.get("set","")))
	_queue.append(ROOT+"fx/rift_worlds.png")
	_programs.append_array([preload("res://game/battle/rift.gdshader"),preload("res://game/battle/rift_floor.gdshader"),preload("res://game/battle/night_dial.gdshader"),
		preload("res://game/battle/war_fire.gdshader"),preload("res://game/battle/war_glow.gdshader"),preload("res://game/battle/war_shot.gdshader"),preload("res://game/battle/war_boulder.gdshader"),preload("res://game/battle/war_mist.gdshader")])
	var sprites := str(_const(MAP,"SPRITE_DIR"))
	for id: String in EndlessPlan.faces(EndlessPlan.this_week(),EndlessPlan.SLOTS,EndlessPlan.EARLY_RINGS):
		var sprite := GameDB.FROST.sprite("",id)
		_queue.append_array(SHARP.pictures(sprites + sprite + "/", sprite.get_file()))


func raid(hero: String) -> void:
	_supplies()
	_programs.assign([preload("res://game/battle/raid_paving.gdshader"),_const(DRAGON,"SKIN"),
		preload("res://game/battle/raid_lava.gdshader"),preload("res://game/battle/raid_crossing.gdshader"),
		_const(ARENA,"SWEEP"),_const(ARENA,"PAD"),_const(ARENA,"STREAM"),preload("res://game/battle/raid_horizon.gdshader"),
		preload("res://game/battle/raid_crags.gdshader"),preload("res://game/battle/raid_ash.gdshader")])
	_series(str(_const(DRAGON,"SHEET")))
	_series(str(_const(DRAGON,"ENTRY_SHEET")))
	_queue.append(ROOT+"raid/flight.png")
	_queue.append(ROOT+"terrain/landmarks/volcanic_guardian.png")
	_portrait(hero)


## 보급 카드의 그림: 창이 열리는 순간 석 장을 읽느라 멈칫하지 않게 (HudUpgradeSheet.keep_pictures 가 이어 든다)
func _supplies() -> void:
	for card: Dictionary in GameDB.upgrades:
		_queue.append(ROOT+"ui/supply/%s.png" % str(card["id"]))


func _portrait(hero: String) -> void:
	var sprites := ROOT+"sprites/"
	var body := hero in BODY_SET
	var layers: Array[String] = ["directions","head_neutral","weapon","sleeve","glove","fingers"]
	if body:
		layers = ["stride","attack","head_neutral","head_focus","head_shout","sleeve","glove","fingers"]
	for layer: String in layers:
		_queue.append(sprites+(hero+"_body/" if body else "portrait_motion/"+hero+"/")+layer+".png")


func _series(pattern: String) -> void:
	var n := 0
	while ResourceLoader.exists(pattern % n):
		_queue.append(pattern % n)
		n += 1


## 맡긴 그림을 다 읽었나. 덜 읽은 채 전장을 조립하면 같은 그림을 메인 스레드가 읽거나 읽는 스레드를 기다려 로딩 화면이 멈춘다
func idle() -> bool:
	return not _plan.is_valid() and _queue.is_empty() and _inflight.is_empty()


func warm_one() -> void:
	if not _programs.is_empty():
		var shader: Shader = _programs.pop_front()
		shader.get_rid()


func pump() -> void:
	_follow_plan()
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
		if Background.read(path,"Texture2D") == OK:
			_inflight.append(path)


func release(drain: Array[String]) -> void:
	drain.append_array(_inflight)
	_inflight.clear()
	_queue.clear()
	_plan = Callable()
	_held.clear()
	_programs.clear()


## 전장 스크립트의 상수 하나 (위 FIRE · MAP … 참고)
static func _const(path: String, key: String) -> Variant:
	return (load(path) as Script).get_script_constant_map().get(key)
