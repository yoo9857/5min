## 목적지의 텍스처를 미리 읽고 셰이더도 다른 스레드에서 준비해 둔다 (화면은 멈추지 않는다). 고정된 동시 요청 수로 느린 장치의 메모리와 업로드 부하를 제한한다.
extends RefCounted

const Background := preload("res://core/background.gd")
const SHARP := preload("res://game/entities/sharp_sheet.gd")
const GROUND := preload("res://game/battle/terrain_set.gd")
const BOOK := preload("res://game/app/pages/book_art.gd")
const SLOTS := 6
## 셰이더 준비를 끊어 가는 시간: 처음 만드는 것은 하나씩, 이미 만들어진 것은 한 번에 지나간다
const BAKE_USEC := 3000
const ROOT := "res://art/"
## 전장 쪽 상수(셰이더 · 그림 경로)는 클래스 이름으로 부르지 않고 스크립트에서 꺼낸다: 첫 실행 로딩 화면(Arrival)이 이 파일을 읽으므로,
## 이름으로 부르면 전투 전체가 별자리 하늘보다 먼저 줄줄이 읽혀 실행 직후 멈춘다. 전장으로 갈 때도 전투 장면이 다 읽힌 다음에만(when_ready) 값을 꺼낸다 (docs/PERFORMANCE.md)
const FIRE := "res://game/entities/tower_fire_fx.gd"
const CIRCLE := "res://game/entities/magic_circle.gd"
const MAP := "res://game/battle/map_view.gd"
const DRAGON := "res://game/battle/raid_dragon.gd"
const ARENA := "res://game/battle/raid_arena.gd"
## 발밑 그림자와 무기의 번쩍임: 엔진이 재질을 처음 보는 순간 셰이더를 만든다 → 같은 재질을 먼저 하나 만들어 준비시킨다
const VISUALS := "res://game/entities/visuals.gd"
const RIG := "res://game/entities/hero_rig.gd"
const PARTS := "res://game/entities/tower_art.gd"
## 전장이 처음 서는 순간 쓰는 셰이더. 쓰는 그 자리에서 준비하면 하나에 10 ~ 40ms 씩 로딩 화면이 멈춘다 → 뒤에서 읽고 뒤에서 준비한다.
## 빠진 것은 tools/verify/stall_watch.tscn -- loads 가 이름을 적어 준다
const PAINTS: Array[String] = ["battle/vignette", "battle/broken_ground", "battle/field_air", "entities/hero_attack", "entities/hero_attack_hit", "entities/hero_trail", "entities/build_ghost"]
## 용사 · 타워 · 기술이 함께 쓰는 것
const SKILL_PAINTS: Array[String] = ["entities/tower_part", "entities/tower_part_under", "entities/tower_part_veil", "battle/skill_air", "battle/skill_floor", "battle/skill_dusk",
	"battle/skill_spirit", "battle/skill_matter", "battle/skill_bed", "battle/skill_plasma", "entities/hero_portrait", "entities/hero_rim"]
const FIELD_PAINTS: Array[String] = ["battle/ground", "battle/return_sigil", "battle/water", "battle/prop_billboard", "battle/prop_billboard_under",
	"battle/prop_billboard_veil", "battle/prop_billboard_shadow", "battle/portal", "battle/portal_floor", "battle/field_art",
	"battle/stage_landmarks", "battle/landmark_light"]
const PASS_PAINTS: Array[String] = ["battle/pass_sites", "battle/pass_pool"]
const COURT_PAINTS: Array[String] = ["battle/court_stone", "battle/court_water", "battle/court_halo", "battle/court_beam", "battle/court_shadow",
	"battle/court_hung", "battle/court_track", "battle/field_structures"]
const RAID_PAINTS: Array[String] = ["battle/field_structures", "battle/raid_sanctum", "battle/raid_falls", "battle/raid_bell", "battle/raid_dust", "battle/raid_dusk",
	"battle/raid_silhouette", "battle/raid_impact", "battle/raid_salvo", "battle/raid_flames"]
## 몸 세트를 쓰는 용사 (HeroLook.body_id 와 같은 규칙 — 그 클래스를 부르면 전투가 줄줄이 읽혀 이름만 둔다). 나머지는 portrait_motion/<용사>
const BODY_SET: Array[String] = ["swordsman", "mage"]
## 로비의 탭이 처음 서거나 열리는 순간 쓰는 것
const LOBBY_PAINTS: Array[String] = ["ui/bond_print", "ui/bond_burst", "ui/draft_blot", "ui/draft_ink", "ui/weapon_ink", "ui/light_mix", "ui/aura_light_2d",
	"ui/gilt_ink", "ui/gilt_rails", "ui/gilt_plate", "app/pages/gallery_edge", "app/pages/gacha_foil", "app/pages/collection_print", "app/pages/summon_relics"]
var _queue: Array[String] = []
## 마물의 그림판(한 장이 11MB 까지): 여러 장이 한꺼번에 그래픽 메모리로 올라가면 그리는 쪽이 0.2초까지 기다린다 → 한 번에 한 장만
var _sheets: Array[String] = []
var _inflight: Array[String] = []
var _sheet := ""
var _held: Array[Resource] = []
## 준비할 셰이더 · 재질과, 지금 다른 스레드가 준비하는 묶음
var _programs: Array[Resource] = []
var _baking: Array[Resource] = []
var _oven := -1
var _baked: Array[int] = [0]
var _plan := Callable()
## 시간이 남으면 준비해 둘 셰이더 (spare)
var _later: Array[String] = []
## 한 번 준비한 셰이더는 게임이 꺼질 때까지 든다: 놓으면 준비한 것도 버려져 출전할 때마다 다시 만든다 (크기는 그림 한 장도 안 된다)
static var _made := {}


## 용사 · 무기 · 타워 탭은 책이라 책의 큰 그림도 미리 읽는다
func lobby(hero: String) -> void:
	for file: String in BOOK.ALL:
		_queue.append(BOOK.DIR + file)
	_paint(LOBBY_PAINTS)
	_queue.append(ROOT+"ui/lobby_bg.jpg")
	_queue.append(ROOT+"story/frame_map.png")
	_portrait(hero)
	for picture: String in ["pool_weapon.jpg","pool_part.jpg","rays_thin.png","rays_result.png","card_back.png"]:
		_queue.append(ROOT+"gacha/"+picture)
	for key: String in GameDB.weapons:
		_queue.append(WeaponArt.DIR % key)
	for id: String in GameDB.classes:
		_queue.append_array([ROOT+"collection/cards/%s.jpg" % id,ROOT+"sprites/portraits/%s.png" % id])
	for picture: String in ["account","desk","guide","sound","world"]:
		_queue.append(ROOT+"ui/settings/%s.jpg" % picture)
	_queue.append_array([ROOT+"ui/social/attendance.png",ROOT+"gacha/free.jpg",
		ROOT+"story/ch_%s.jpg" % str((GameDB.stages.get(Profile.current_stage(),{}) as Dictionary).get("chapter","forest"))])
	for fonts: Array in (GameDB.bal("fonts.extra",{}) as Dictionary).values():
		for path: String in fonts:
			if path not in _queue:
				_queue.append(path)
	for id: String in GameDB.elements:
		_queue.append(ROOT+"elements/%s.png" % id)
	for picture: String in ["chest_ready","flag_clear","foot_todo"]:
		_queue.append(ROOT+"story/%s.png" % picture)
	for picture: String in ["button","button_pressed","tab_cell","tab_cell_active"]:
		_queue.append(ROOT+"ui/kit/%s.png" % picture)
	_series(ROOT+"ui/icons/coin_spin/frame_%02d.png")
	_series(ROOT+"ui/icons/tap_spin/frame_%02d.png")


## 처음 켤 때: 로비를 읽는 동안 남는 시간에 전투의 셰이더를 하나씩 먼저 준비한다 → 첫 출전의 로딩이 짧아진다. 조립을 시작하면 그만둔다 (hurry)
func spare() -> void:
	_later = SKILL_PAINTS + PAINTS + FIELD_PAINTS


func hurry() -> void:
	_later.clear()


## 전투 장면이 다 읽힌 뒤에 할 준비 (terrain · raid). 로비가 뜨자마자 출전하면 아직 뒤에서 읽는 중일 수 있다 — 그때 부르면 로딩 화면이 멈춘다
func when_ready(plan: Callable) -> void:
	_plan = plan
	_follow_plan()


func _follow_plan() -> void:
	if _plan.is_valid() and ResourceLoader.has_cached(Routes.BATTLE):
		var plan := _plan
		_plan = Callable()
		plan.call()


func terrain(stage: String, hero: String) -> void:
	_supplies()
	_paint(FIELD_PAINTS)
	var read: Variant = JsonIO.read(GameDB.MAP_DIR+stage+".json")["data"]
	var field: Dictionary = (read as Dictionary).get("terrain",{}) if read is Dictionary else {}
	var usual := str(_const(MAP,"DEFAULT_TERRAIN_SET"))
	var ground := str(field.get("set",usual))
	if stage.begins_with("pass_"):
		_paint(PASS_PAINTS)
	_queue.append(ROOT+"ui/minimap/%s.jpg" % stage)
	_programs.append_array([_const(CIRCLE,"STONE_SHADER"),_const(CIRCLE,"STONE_VEIL_SHADER"),
		_const(CIRCLE,"WARD_SHADER"),_const(CIRCLE,"PASSAGE_SHADER"),preload("res://game/battle/guardian_grove.gdshader")])
	var sprites := str(_const(MAP,"SPRITE_DIR"))
	_queue.append_array(GROUND.pictures(ground))
	if field.has("court"):
		_paint(COURT_PAINTS)
		_queue.append_array(GROUND.court_pictures(field["court"]))
	elif ground == usual:
		_queue.append(ROOT+"terrain/landmarks/"+("frozen_pass.png" if stage.begins_with("pass_") else "relics.png"))
		_paint(["battle/war_line", "battle/field_structures"] as Array[String])
		_queue.append(sprites+"props_war/props_war_sheet.png")
		_queue.append(sprites+"props_relic/props_relic_sheet.png")
		_programs.append_array([preload("res://game/battle/war_fire.gdshader"),preload("res://game/battle/war_glow.gdshader"),preload("res://game/battle/war_mist.gdshader")])
	for suffix: String in ["splat_a.png","splat_b.png"]:
		_queue.append(str(_const(MAP,"SPLAT_DIR")) % stage+suffix)
	_portrait(hero)
	for id: String in GameDB.wave_ids(stage):
		var sprite := GameDB.FROST.sprite(stage,id)
		_sheets.append_array(SHARP.pictures(sprites + sprite + "/", sprite.get_file()))


## 무한 모드: 전용 전장의 바닥과 첫 고리들에 나오는 종
func night(hero: String) -> void:
	terrain(str(GameDB.bal("endless.map", "")),hero)
	for picture: String in ["rift_worlds","rift_cracks","rift_veins","rift_stones","rift_scar","rift_grounds"]:
		_queue.append(ROOT+"fx/%s.png" % picture)
	_paint(["battle/war_line", "battle/field_structures"] as Array[String])
	_programs.append_array([preload("res://game/battle/rift_view.gdshader"),preload("res://game/battle/rift_crack.gdshader"),preload("res://game/battle/rift_walker.gdshader"),preload("res://game/battle/rift_pane.gdshader"),preload("res://game/battle/rift_pane_clear.gdshader"),preload("res://game/battle/rift_stones.gdshader"),preload("res://game/battle/rift_scar.gdshader"),preload("res://game/battle/rift_breath.gdshader"),preload("res://game/battle/rift_ground.gdshader"),preload("res://game/battle/night_dial.gdshader"),
		preload("res://game/battle/war_fire.gdshader"),preload("res://game/battle/war_glow.gdshader"),preload("res://game/battle/war_shot.gdshader"),preload("res://game/battle/war_boulder.gdshader"),preload("res://game/battle/war_mist.gdshader")])
	var sprites := str(_const(MAP,"SPRITE_DIR"))
	for id: String in EndlessPlan.faces(EndlessPlan.this_week(),EndlessPlan.SLOTS,EndlessPlan.EARLY_RINGS):
		var sprite := GameDB.FROST.sprite("",id)
		_sheets.append_array(SHARP.pictures(sprites + sprite + "/", sprite.get_file()))


func raid(hero: String) -> void:
	_supplies()
	_paint(RAID_PAINTS)
	_programs.append_array([preload("res://game/battle/raid_paving.gdshader"),_const(DRAGON,"SKIN"),
		preload("res://game/battle/raid_lava.gdshader"),preload("res://game/battle/raid_crossing.gdshader"),
		_const(ARENA,"SWEEP"),_const(ARENA,"PAD"),_const(ARENA,"STREAM"),preload("res://game/battle/raid_horizon.gdshader"),
		preload("res://game/battle/raid_crags.gdshader"),preload("res://game/battle/raid_ash.gdshader")])
	_series(str(_const(DRAGON,"SHEET")))
	_series(str(_const(DRAGON,"ENTRY_SHEET")))
	_queue.append(ROOT+"raid/flight.png")
	for picture: String in ["terrain/landmarks/volcanic_guardian.png","terrain/landmarks/basalt_cap.png","terrain/forest/plaza.png","map/bell_hollow/splat_b.png"]:
		_queue.append(ROOT+picture)
	for group: Array in GameDB.bal("boss.waves",[]):
		for row: Array in group:
			var sprite := GameDB.FROST.sprite("",str(row[0]))
			_sheets.append_array(SHARP.pictures(ROOT+"sprites/"+sprite+"/",sprite.get_file()))
	_portrait(hero)


## 어느 전장이든 들고 가는 것: 보급 카드의 그림(창이 열리는 순간 석 장을 읽느라 멈칫하지 않게 — HudUpgradeSheet.keep_pictures 가 이어 든다),
## 속성 메달, 덱의 특별 타워 부품, 누른 자리의 불꽃, 용사 · 타워 · 기술의 셰이더와 재료
func _supplies() -> void:
	for card: Dictionary in GameDB.upgrades:
		_queue.append(ROOT+"ui/supply/%s.png" % str(card["id"]))
	for id: String in GameDB.elements:
		_queue.append(ROOT+"elements/%s.png" % id)
	var parts := load(PARTS) as Script
	for tower: String in Profile.hero_deck():
		for part: String in Profile.hero_parts(tower).values():
			_queue.append_array(parts.call("pictures", part))
	for id: String in GameDB.towers:
		_series(ROOT+"sprites/tower_"+id+"/frame_%02d.png")
	_series(ROOT+"ui/icons/tap_spin/frame_%02d.png")
	for picture: String in ["terrain/landmarks/arcana.png","fx/matter.png","fx/spirit.png"]:
		_queue.append(ROOT+picture)
	_programs.append_array([_const(FIRE,"BODY_SHADER"),_const(FIRE,"UNDER_SHADER"),_const(FIRE,"VEIL_SHADER"),_const(FIRE,"BLAST_SHADER")])
	_paint(SKILL_PAINTS)
	_paint(PAINTS)
	_programs.append_array([(load(VISUALS) as Script).call("shadow_ink",1.0,-1),(load(RIG) as Script).call("_additive",0.0)])


func _paint(names: Array[String]) -> void:
	for file: String in names:
		_queue.append("res://game/%s.gdshader" % file)


func _portrait(hero: String) -> void:
	var sprites := ROOT+"sprites/"
	var body := hero in BODY_SET
	var layers: Array[String] = ["directions","head_neutral","weapon","sleeve","glove","fingers"]
	if body:
		layers = ["stride","attack","head_neutral","head_focus","head_shout","sleeve","glove","fingers"]
	for layer: String in layers:
		_queue.append(sprites+(hero+"_body/" if body else "portrait_motion/"+hero+"/")+layer+".png")
	for suffix: String in ["","_glow"]:
		_queue.append(ROOT+"weapons/held/%s%s.png" % [GameDB.starter_weapon(hero),suffix])
	for owner: Dictionary in [GameDB.classes.get(hero,{}),GameDB.weapons.get(Profile.worn_weapon(hero),{})]:
		for slot: String in ["skill1","skill2"]:
			if str(owner.get(slot,"")) != "":
				_queue.append(ROOT+"skills/%s.png" % owner[slot])


func _series(pattern: String) -> void:
	var n := 0
	while ResourceLoader.exists(pattern % n):
		_queue.append(pattern % n)
		n += 1


## 맡긴 그림을 다 읽고 셰이더도 다 준비했나. 덜 읽은 채 전장을 조립하면 같은 그림을 메인 스레드가 읽거나 읽는 스레드를 기다려 로딩 화면이 멈춘다
func idle() -> bool:
	return not _plan.is_valid() and _queue.is_empty() and _sheets.is_empty() and _inflight.is_empty() and _programs.is_empty() and _oven < 0


## 모인 셰이더를 다른 스레드에서 준비한다. 엔진은 셰이더를 처음 찾는 순간(get_rid) 만들므로 먼저 찾아 두면 쓰는 자리에서는 값이 없다.
## 한꺼번에 맡기지 않는다: 만드는 동안 그리는 쪽이 같은 자물쇠를 기다려 로딩 화면이 0.2초까지 멈췄다 (2026-12-28 실측) → BAKE_USEC 마다 끊어 간다
func warm() -> void:
	if _oven >= 0:
		if not WorkerThreadPool.is_task_completed(_oven):
			return
		Background.join(_oven)
		_oven = -1
		_held.append_array(_baking.slice(0,_baked[0]))
		_programs = _baking.slice(_baked[0]) + _programs
		_baking = []
	if not _programs.is_empty():
		_baking = _programs
		_programs = []
		_oven = Background.run(_bake.bind(_baking,_baked), "Shaders")


static func _bake(batch: Array[Resource], done: Array[int]) -> void:
	var began := Time.get_ticks_usec()
	done[0] = 0
	for item: Resource in batch:
		if item != null:
			item.get_rid()
		done[0] += 1
		if Time.get_ticks_usec() - began > BAKE_USEC:
			return


func pump() -> void:
	_follow_plan()
	for i: int in range(_inflight.size()-1,-1,-1):
		var path := _inflight[i]
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_inflight.remove_at(i)
		if status != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_keep(ResourceLoader.load_threaded_get(path))
	while not _sheets.is_empty() and _sheet not in _inflight:
		_sheet = _sheets.pop_front()
		_ask(_sheet)
	while not _queue.is_empty() and _inflight.size() < SLOTS:
		_ask(_queue.pop_front())
	if not _later.is_empty() and idle():
		_paint([_later.pop_front()] as Array[String])


func _ask(path: String) -> void:
	if ResourceLoader.has_cached(path):
		_keep(load(path))
	elif ResourceLoader.exists(path) and Background.read(path) == OK:
		_inflight.append(path)


## 전환이 끝날 때까지 들고 있는다 (들고 있지 않으면 앞 화면이 사라질 때 함께 풀려 조립하며 다시 읽는다)
func _keep(item: Resource) -> void:
	if item != null:
		_held.append(item)
	if item is Shader and not _made.has(item.resource_path):
		_made[item.resource_path] = item
		_programs.append(item)


func release(drain: Array[String]) -> void:
	drain.append_array(_inflight)
	_inflight.clear()
	_queue.clear()
	_sheets.clear()
	_later.clear()
	_plan = Callable()
	_programs.clear()
	if _oven >= 0:
		Background.join(_oven)
		_oven = -1
	_baking = []
	_held.clear()


## 전장 스크립트의 상수 하나 (위 FIRE · MAP … 참고)
static func _const(path: String, key: String) -> Variant:
	return (load(path) as Script).get_script_constant_map().get(key)
