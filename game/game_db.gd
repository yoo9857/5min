## 런타임 데이터 (autoload: GameDB)
## - data/config/balance.json  : 손으로 고치는 설정값
## - data/generated/*.json     : tools/build_data.gd 가 CSV 에서 만든 검증된 압축 데이터 (직접 수정 금지)
## - data/config/maps/<id>.json : 스테이지와 같은 id의 맵, 자유 전투는 balance.map
## 빌드 단계에서 타입 검증이 끝났으므로 여기선 존재·교차 규칙만 확인하고, 문제 항목은 버리고 계속 진행한다.
extends Node

const TAG := "GameDB"
const BALANCE_PATH := "res://data/config/balance.json"
const GENERATED_DIR := "res://data/generated/"
const MAP_DIR := "res://data/config/maps/"
const FROST := preload("res://game/entities/frost_roster.gd")
## 번역이 빈 칸일 때 먼저 대신 쓸 언어
const FALLBACK_LOCALE := "en"

var balance: Dictionary = {}
var classes: Dictionary = {}
var monsters: Dictionary = {}
var waves: Array = []
## 이야기 전장마다의 시간표 { 스테이지 id: [행 …] 시작 순 } · 설원 마물의 수치 배수 { 종: 행 }
var _stage_plans: Dictionary = {}
var frost_foes: Dictionary = {}
## 속성표 · 장갑표 (Affinity, docs/DESIGN_ELEMENTS.md)
var elements: Dictionary = {}
var hides: Dictionary = {}
var _foe_defs: Dictionary = {}
var upgrades: Array = []
## 조립형 히어로 타워 (docs/DESIGN_TOWER_CRAFT.md)
var tower_parts: Dictionary = {}
## 용사 무기 (로비 [무기] 탭) · 무기 종류 (손에 든 길이 · 휘두르기 · 발사 위치, docs/DESIGN_HERO_EQUIP.md)
var weapons: Dictionary = {}
var weapon_types: Dictionary = {}
var hero_towers: Dictionary = {}
var part_sets: Array = []
## 용사 등의 빛 날개 (HeroWings)
var wings: Dictionary = {}
var gacha: Array = []
var skills: Dictionary = {}
var gacha_seasons: Array = []
## 상점 상품 (data/source/shop.csv) id → 행
var shop: Dictionary = {}
## 출석 체크 보상 (data/source/attendance.csv) day 순서
var attendance: Array = []
## 일일 미션 (data/source/missions.csv) id → 행
var missions: Dictionary = {}
## 이벤트 (data/source/events.csv) id → 행 · 미션 이벤트의 미션 { 이벤트 id: [행 …] } · 출석 이벤트의 날짜별 보상 { 이벤트 id: [행 …] }
var events: Dictionary = {}
var event_missions: Dictionary = {}
var event_login: Dictionary = {}
## 무한 모드 웨이브 패턴 (data/source/endless_waves.csv)
var endless_waves: Array = []
## 무한 모드의 시공의 틈: 너머의 시대마다 한 줄 (data/source/endless_rifts.csv)
var endless_rifts: Array = []
## 일일 미션이 세는 것 (missions.csv event)
const MISSION_EVENTS: Array[String] = ["attendance", "battle", "win", "kills", "gold", "pull", "enhance"]
## 상점 평생 혜택 (shop.csv perks)
const SHOP_PERKS: Array[String] = ["no_ads", "speed_x2"]
var towers: Dictionary = {}
## 이야기 (로비 [전투] 탭): 챕터 · 스테이지(한 판). 순서는 chapter_ids · stage_ids
var chapters: Dictionary = {}
var stages: Dictionary = {}
## 이야기 순서로 줄 세운 id (챕터 → 그 챕터의 스테이지들, "" = 모두). 지도가 매 프레임 여러 번 물어서 읽을 때 한 번만 만든다. 고치지 못하는 목록이다
var _chapter_order: Array[String] = []
var _stage_order: Dictionary[String, Array] = {}
var map_layout: MapLayout = MapLayout.new()
var _lighting: Dictionary = {}
var load_errors: PackedStringArray = []
## 지금 쓰는 표 묶음의 지문 (LivePatch.hash_of). 서버에 http 요청마다 알려서, 보여 준 확률 · 가격이 서버와 다르면 서버가 돈 드는 요청을 막는다.
## 서버를 쓰지 않는 실행이 켤 때마다 셈하지 않게, 처음 물을 때 셈한다
var data_hash := "":
	get:
		if data_hash == "":
			data_hash = LivePatch.hash_of(LivePatch.shipped() if _live.is_empty() else _live)
		return data_hash
## 서버에서 받은 표 (파일 이름 → 글). 비어 있으면 앱에 든 것 (LivePatch)
var _live: Dictionary = {}
var _translations: Array[Translation] = []


func _ready() -> void:
	var kept := LivePatch.stored() if LivePatch.enabled() else {}
	if kept.is_empty():
		reload()
	elif not use_live(kept["files"], kept["hash"]):
		LivePatch.refuse(kept["hash"], "load")


## 서버에서 받은 표로 갈아 끼운다 ({} = 앱에 든 것으로). 하나라도 문제가 있으면 앱에 든 것으로 돌아가고 false. 화면은 부른 쪽이 다시 연다
func use_live(files: Dictionary, hash: String = "") -> bool:
	_live = files
	if reload() and Boot.fatal_problems().is_empty():
		data_hash = hash
		return true
	if files.is_empty():
		return false
	GameLog.warn(TAG, "받은 표에 문제: %s" % " / ".join(load_errors.slice(0, 3)))
	_live = {}
	reload()
	return false


func reload() -> bool:
	load_errors.clear()
	data_hash = ""
	balance = _read_dict(BALANCE_PATH)
	skills = _read_dict(GENERATED_DIR + "skills.json")
	for id: String in skills.keys():
		if not _skill_ok(id, skills[id]):
			skills.erase(id)
	classes = _read_dict(GENERATED_DIR + "classes.json")
	monsters = _read_dict(GENERATED_DIR + "monsters.json")
	hides = _read_dict(GENERATED_DIR + "hides.json")
	elements = _read_dict(GENERATED_DIR + "elements.json")
	for id: String in elements:
		elements[id]["beats"] = str(elements[id].get("beats", "")).split(";", false)
	_lighting = _read_dict("res://data/config/terrain/lighting.json")
	map_layout = _load_map(str(balance.get("map", "")))
	waves = _read_list(GENERATED_DIR + "waves.json").filter(_wave_ok)
	towers = _read_dict(GENERATED_DIR + "towers.json")
	upgrades = _read_list(GENERATED_DIR + "upgrades.json").filter(_card_ok)
	tower_parts = _read_dict(GENERATED_DIR + "tower_parts.json")
	for id: String in tower_parts.keys():
		if not _part_ok(id, tower_parts[id]):
			tower_parts.erase(id)
	hero_towers = _read_dict(GENERATED_DIR + "hero_towers.json")
	for id: String in hero_towers.keys():
		if not _hero_ok(id, hero_towers[id]):
			hero_towers.erase(id)
	part_sets = _read_list(GENERATED_DIR + "part_sets.json").filter(_set_ok)
	wings = _read_dict(GENERATED_DIR + "wings.json")
	for id: String in wings.keys():
		if not _wings_ok(id, wings[id]):
			wings.erase(id)
	weapon_types = _read_dict(GENERATED_DIR + "weapon_types.json")
	weapons = _read_dict(GENERATED_DIR + "weapons.json")
	for id: String in weapons.keys():
		if not _weapon_ok(id, weapons[id]):
			weapons.erase(id)
	for id: String in classes:
		_starter_ok(id)
	gacha = _read_list(GENERATED_DIR + "gacha.json").filter(_gacha_ok)
	gacha_seasons = _read_list(GENERATED_DIR + "gacha_seasons.json").filter(_season_ok)
	shop = _read_dict(GENERATED_DIR + "shop.json")
	attendance = _read_list(GENERATED_DIR + "attendance.json")
	attendance.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["day"]) < int(b["day"]))
	if not _attendance_ok():
		attendance = []
	missions = _read_dict(GENERATED_DIR + "missions.json")
	for id: String in missions.keys():
		if not _mission_ok(id, missions[id]):
			missions.erase(id)
	_load_events()
	for id: String in shop.keys():
		if not _shop_ok(id, shop[id]):
			shop.erase(id)
	_load_texts()
	chapters = _read_dict(GENERATED_DIR + "chapters.json")
	stages = _read_dict(GENERATED_DIR + "stages.json")
	frost_foes = _read_dict(GENERATED_DIR + "frost_foes.json")
	endless_waves = _read_list(GENERATED_DIR + "endless_waves.json").filter(_night_ok)
	endless_rifts = _read_list(GENERATED_DIR + "endless_rifts.json").filter(func(r: Dictionary) -> bool:
		return [r["first"], r["second"], r["keeper"]].all(knows_foe))
	EndlessPlan.forget()
	_foe_defs.clear()
	_stage_plans.clear()
	for row: Variant in _read_list(GENERATED_DIR + "stage_waves.json"):
		if _wave_ok(row, false):
			(_stage_plans.get_or_add(str(row["stage"]), []) as Array).append(row)
	for plan: Array in _stage_plans.values():
		plan.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.start < b.start)
	_chapter_order = []
	_stage_order.clear()
	if load_errors.is_empty():
		GameLog.info(TAG, "데이터 로드: 직업 %d, 몬스터 %d, 웨이브 %d, 카드 %d, 타워 %d, 맵 '%s' 관문 %d"
				% [classes.size(), monsters.size(), waves.size(), upgrades.size(), towers.size(),
				map_layout.map_name, map_layout.gates.size()])
	else:
		GameLog.warn(TAG, "데이터 문제 %d건 — 해당 항목 제외하고 진행" % load_errors.size())
	return load_errors.is_empty()



## "circle.max_hp" 처럼 점 경로 가능. 없거나 타입이 다르면 default.
func bal(path: String, default: Variant) -> Variant:
	var node: Variant = balance
	for key: String in path.split("."):
		if node is Dictionary and (node as Dictionary).has(key):
			node = node[key]
		else:
			GameLog.warn_once("bal:" + path, TAG, "balance.%s 없음 → 기본값 %s" % [path, str(default)])
			return default
	var both_numbers := (node is int or node is float) and (default is int or default is float)
	if typeof(node) != typeof(default) and not both_numbers:
		GameLog.warn_once("baltype:" + path, TAG, "balance.%s 타입 불일치 → 기본값" % path)
		return default
	if default is int:
		return int(node)
	if default is float:
		return float(node)
	return node


func get_class_def(id: String) -> Dictionary:
	if classes.has(id):
		return classes[id]
	GameLog.error(TAG, "알 수 없는 직업 '%s'" % id)
	return classes.values()[0] if not classes.is_empty() else {}


## 그 직업의 기본 무기 id (weapons.csv starter). 아무것도 안 꼈을 때 손에 든다. 없으면 "".
func starter_weapon(class_id: String) -> String:
	for id: String in weapons:
		var w: Dictionary = weapons[id]
		if str(w.get("class", "")) == class_id and bool(w.get("starter", false)):
			return id
	return ""


## 지원하는 언어 (balance.json locales, 첫 번째가 기본)
func locales() -> Array[String]:
	var out: Array[String] = []
	for code: Variant in bal("locales", ["ko"]):
		out.append(str(code))
	return out


## 글자 표(texts.json)를 언어마다 Translation 으로 등록한다 (다시 읽으면 예전 것은 뺀다). 빈 칸은 기본 언어 글자로
func _load_texts() -> void:
	for old: Translation in _translations:
		TranslationServer.remove_translation(old)
	_translations.clear()
	var rows := _read_dict(GENERATED_DIR + "texts.json")
	var codes := locales()
	for code: String in codes:
		var table := Translation.new()
		table.locale = code
		for key: String in rows:
			var row: Dictionary = rows[key]
			table.add_message(key, text_in(row, code, codes))
		TranslationServer.add_translation(table)
		_translations.append(table)


## 그 언어의 글자. 빈 칸이면 FALLBACK_LOCALE(영어) → 기본 언어(목록의 첫 번째) 순으로 대신한다 (번역이 덜 된 채로도 빈 화면이 안 나오게)
static func text_in(row: Dictionary, code: String, codes: Array[String]) -> String:
	for pick: String in [code, FALLBACK_LOCALE, codes[0]]:
		var text := str(row.get(pick, ""))
		if text != "":
			return text
	return str(row.get("key", ""))


## 챕터 id 를 이야기 순서대로
func chapter_ids() -> Array[String]:
	if _chapter_order.is_empty() and not chapters.is_empty():
		var ids: Array[String] = []
		ids.assign(chapters.keys())
		ids.sort_custom(func(a: String, b: String) -> bool: return int(chapters[a]["order"]) < int(chapters[b]["order"]))
		ids.make_read_only()
		_chapter_order = ids
	return _chapter_order


## 스테이지 id 를 이야기 순서대로 (chapter_id 를 주면 그 챕터 것만)
func stage_ids(chapter_id: String = "") -> Array[String]:
	if _stage_order.has(chapter_id):
		return _stage_order[chapter_id]
	var ids: Array[String] = []
	for chapter: String in chapter_ids():
		if chapter_id != "" and chapter != chapter_id:
			continue
		var own: Array[String] = []
		for id: String in stages:
			if str(stages[id]["chapter"]) == chapter:
				own.append(id)
		own.sort_custom(func(a: String, b: String) -> bool: return int(stages[a]["order"]) < int(stages[b]["order"]))
		ids.append_array(own)
	ids.make_read_only()
	_stage_order[chapter_id] = ids
	return ids


## 이야기에서 그 다음 스테이지 ("" = 마지막, 체험판은 그 챕터의 마지막)
func next_stage(id: String) -> String:
	var ids := stage_ids()
	var at := ids.find(id)
	return ids[at + 1] if at >= 0 and at + 1 < ids.size() and Edition.has_stage(ids[at + 1]) else ""


## 화면에 쓰는 번호 "챕터-스테이지" (예: 1-3). 모르는 id 면 ""
func stage_code(id: String) -> String:
	if not stages.has(id):
		return ""
	var stage: Dictionary = stages[id]
	return "%d-%d" % [int((chapters.get(str(stage["chapter"]), {}) as Dictionary).get("order", 0)), int(stage["order"])]


func get_monster(id: String) -> Dictionary:
	if monsters.has(id):
		return monsters[id]
	GameLog.error(TAG, "알 수 없는 몬스터 '%s'" % id)
	return {}


## 테스트용 공개
func parse_json_text(text: String, context: String) -> Variant:
	var res := JsonIO.parse(text, context)
	if res["error"] != "":
		_fail(res["error"])
	return res["data"]



func _gacha_ok(row: Variant) -> bool:
	if not (row is Dictionary) or not Gacha.item_exists(str((row as Dictionary).get("pool", "")), str((row as Dictionary).get("item", ""))):
		_fail("gacha.csv: 없는 물건 %s" % str(row))
		return false
	return true


## 시즌의 픽업은 그 묶음의 뽑기 표에 있는 물건이어야 하고, 기간은 시작 ≤ 끝
func _season_ok(row: Variant) -> bool:
	if not (row is Dictionary):
		return _fail("gacha_seasons.csv: 읽을 수 없는 줄")
	var season: Dictionary = row
	if str(season.get("start", "")) > str(season.get("end", "")):
		return _fail("gacha_seasons.csv: 시즌 '%s' 의 기간이 거꾸로" % str(season.get("id", "")))
	for pool: String in Gacha.POOLS:
		var pick := str(season.get("pick_" + pool, ""))
		if pick != "" and not gacha.any(func(g: Dictionary) -> bool: return str(g["pool"]) == pool and str(g["item"]) == pick):
			return _fail("gacha_seasons.csv: 시즌 '%s' 의 %s 픽업 '%s' 이 gacha.csv 에 없음" % [str(season.get("id", "")), pool, pick])
	return true


## 패시브는 mods 가 읽혀야 하고, 자동 스킬은 발동 조건 값(every)이 있어야 한다
func _skill_ok(id: String, s: Variant) -> bool:
	if not (s is Dictionary):
		return _fail("스킬 '%s' 형식 오류" % id)
	var skill: Dictionary = s
	if str(skill.get("kind", "")) == "passive":
		var errors := PackedStringArray()
		TowerCraft.parse_mods(str(skill.get("mods", "")), errors, HeroWeapons.STATS)
		if not errors.is_empty() or str(skill.get("mods", "")) == "":
			return _fail("패시브 스킬 '%s' mods 오류: %s" % [id, " / ".join(errors)])
	elif float(skill.get("every", 0.0)) <= 0.0:
		return _fail("자동 스킬 '%s' 의 every 가 0" % id)
	return true


## 받은 표가 있으면 그것을, 없으면 앱에 든 파일을
func _read(path: String) -> Dictionary:
	var file := path.get_file()
	return JsonIO.parse(str(_live[file]), file) if _live.has(file) and LivePatch.path_of(file) == path else JsonIO.read(path)


func _read_dict(path: String) -> Dictionary:
	var res := _read(path)
	if res["error"] != "":
		_fail(res["error"])
	elif not (res["data"] is Dictionary):
		_fail("%s 최상위는 객체여야 함" % path)
	else:
		return res["data"]
	return {}


func _read_list(path: String) -> Array:
	var res := _read(path)
	if res["error"] != "":
		_fail(res["error"])
	elif not (res["data"] is Array):
		_fail("%s 최상위는 배열이어야 함" % path)
	else:
		return res["data"]
	return []


## 출전 덱의 기본 타워: kind = basic 을 order 순으로 deck.basic_slots 개. 로비 화면도 개수를 묻는다 — Battle 을 부르면 로비가 전투 코드를 통째로 읽는다
func basic_deck() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in towers:
		var def: Dictionary = (towers[id] as Dictionary).duplicate()
		if str(def.get("kind", "")) == "basic":
			def["id"] = id
			out.append(def)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("order", 99)) < int(b.get("order", 99)))
	return out.slice(0, int(bal("deck.basic_slots", 5)))


## 5분을 버티는 것만으로는 이기지 못하고 보스까지 쓰러뜨려야 하는 판인가 (stages.csv win, 전투에서는 Showdown)
func must_beat_boss(stage_id: String) -> bool:
	return str((stages.get(stage_id, {}) as Dictionary).get("win", "")) == "boss"


## 그 이야기 전장의 시간표 (data/source/stage_waves.csv, 고치는 법은 docs/BALANCE.md). 전투와 HUD가 동일한 사본을 사용한다.
func stage_waves(stage_id: String) -> Array:
	if not stages.has(stage_id):
		return waves
	if not _stage_plans.has(stage_id):
		GameLog.warn_once("plan:" + stage_id, TAG, "스테이지 시간표가 없어 기본 웨이브 사용: %s" % stage_id)
		return waves.duplicate(true)
	return (_stage_plans[stage_id] as Array).duplicate(true)


## 그 이야기 판에 보스가 나오는가 (지도의 보스 깃발)
func has_boss(stage_id: String) -> bool:
	return (_stage_plans.get(stage_id, []) as Array).any(func(row: Dictionary) -> bool: return bool(get_monster(str(row.monster)).get("is_boss", false)))


## 그 전장에서 싸우는 마물의 수치. 설원과 성의 무리는 같은 역할이라도 종마다 다르다 (data/source/frost_foes.csv 배수)
func foe_def(stage_id: String, role: String) -> Dictionary:
	var base := get_monster(FROST.role_id(role))
	var trait_row: Dictionary = frost_foes.get(FROST.species(stage_id, role), {})
	if trait_row.is_empty():
		return base
	var key := stage_id + "/" + role
	if not _foe_defs.has(key):
		var own := base.duplicate()
		own["max_hp"] = float(base.max_hp) * float(trait_row.hp)
		own["move_speed"] = float(base.move_speed) * float(trait_row.speed)
		own["damage"] = float(base.damage) * float(trait_row.damage)
		own["attack_interval"] = float(base.attack_interval) * float(trait_row.interval)
		own["element"] = str(trait_row.element)
		own["hide"] = str(trait_row.hide)
		own["size"] = float(trait_row.get("size", 1.0))
		_foe_defs[key] = own
	return _foe_defs[key]


## 갈라진 조각의 정의: 원래 몸과 같지만 골드가 없다
func shard_def(stage_id: String, id: String) -> Dictionary:
	var key := "shard/%s/%s" % [stage_id, id]
	if not _foe_defs.has(key):
		var own := foe_def(stage_id, id).duplicate()
		own["gold"] = 0
		_foe_defs[key] = own
	return _foe_defs[key]


## 틈의 문지기: 보스 역할의 종도 정예로 선다 (보스 줄 · 보스 음악 없이). 골드는 틈을 닫은 보상으로 준다
func keeper_def(id: String) -> Dictionary:
	var key := "keeper/" + id
	if not _foe_defs.has(key):
		var own := foe_def("", id).duplicate()
		own.merge({ "gold": 0, "is_boss": false, "is_elite": true }, true)
		_foe_defs[key] = own
	return _foe_defs[key]


## 전투가 부르는 이름("slime" · "frost/yeti")을 아는가
func knows_foe(id: String) -> bool:
	return frost_foes.has(id.get_file()) if FROST.is_kin(id) else monsters.has(id)


## 무한 모드 웨이브 한 줄: 종(kin)의 역할이 적힌 역할과 같아야 한다
func _night_ok(row: Dictionary) -> bool:
	var kin := str(row.get("kin", ""))
	if monsters.has(str(row.get("monster", ""))) and (kin == "" or str((frost_foes.get(kin, {}) as Dictionary).get("role", "")) == str(row["monster"])):
		return true
	_fail("무한 모드 웨이브의 종이 역할과 다름: %s / %s" % [row.get("monster", ""), kin])
	return false


## 로딩과 개체 풀이 해당 전장에서 실제 등장하는 종만 준비한다.
func wave_ids(stage_id: String) -> Array:
	var ids: Array = []
	for entry: Dictionary in stage_waves(stage_id):
		if not entry.monster in ids:
			ids.append(entry.monster)
	return ids


## 입장할 때만 높이 격자를 만든다. 다른 전투의 경로·건설 판정을 전역에 덮어쓰지 않는다.
func layout_for_stage(stage_id: String, defer_height := false) -> MapLayout:
	if stage_id.is_empty() or not stages.has(stage_id):
		return map_layout
	if not FileAccess.file_exists(MAP_DIR + stage_id + ".json"):
		GameLog.warn_once("layout:" + stage_id, TAG, "스테이지 맵이 없어 기본 맵 사용: %s" % stage_id)
		return map_layout
	var layout := _load_map(stage_id,defer_height)
	if not layout.is_valid():
		return map_layout
	for entry: Dictionary in stage_waves(stage_id):
		if not layout.knows_gate_key(str(entry.get("gate", ""))):
			_fail("스테이지 %s 에 웨이브 관문이 없음: %s" % [stage_id, entry.get("gate", "")])
			return map_layout
	return layout


## 무한 모드 「긴 밤」의 전용 전장. 맵이 없으면 기본 맵으로 돈다 (틈은 열리지 않는다)
func layout_for_endless(defer_height := false) -> MapLayout:
	var id := str(bal("endless.map", ""))
	var night := _load_map(id, defer_height) if id != "" and FileAccess.file_exists(MAP_DIR + id + ".json") else null
	return night if night != null and night.is_valid() else map_layout


## 레이드에는 자유 전투용 대체 맵이 없다.
func layout_for_raid(defer_height := false) -> MapLayout:
	var id := str(bal("boss.map_id", ""))
	if id == "" or not FileAccess.file_exists(MAP_DIR + id + ".json"):
		return null
	var arena := _load_map(id,defer_height)
	for gate: Variant in bal("boss.gates", []):
		if not arena.gates.has(str(gate)):
			return null
	return arena


func _load_map(id: String, defer_height := false) -> MapLayout:
	if id == "":
		_fail("balance.map 이 없음 — 전투 맵을 고를 수 없음")
		return MapLayout.new()
	var layout := MapLayout.from_dict(_read_dict(MAP_DIR + id + ".json"), id,defer_height)
	layout.lighting = _lighting.get(id, _lighting.get("forest_edge", {}))
	if not layout.is_valid():
		_fail("맵 '%s' 에 쓸 수 있는 관문이 없음" % id)
	return layout


## CSV 한 줄 검사로는 못 잡는 교차 규칙
## common = 기본 맵의 웨이브. 이야기 전장의 관문은 그 전장의 맵으로 따로 확인한다 (layout_for_stage)
func _wave_ok(e: Variant, common := true) -> bool:
	if not (e is Dictionary) or not monsters.has(e.get("monster", "")):
		return _fail("웨이브 몬스터 없음: %s" % str(e))
	if float(e.get("end", 0)) <= float(e.get("start", 0)):
		return _fail("웨이브 end ≤ start: %s" % str(e))
	if common and not map_layout.knows_gate_key(str(e.get("gate", ""))):
		return _fail("웨이브 관문 '%s' 이 맵에 없음 (all / random / 관문 id): %s" % [e.get("gate", ""), str(e)])
	return true


func _card_ok(c: Variant) -> bool:
	if not (c is Dictionary):
		return _fail("보급 카드 형식 오류: %s" % str(c))
	var target := str(c.get("target", ""))
	if target != UpgradeSystem.ALL and not towers.has(target):
		return _fail("보급 카드 '%s' 대상 '%s' 이 타워 표에 없음 (all 또는 타워 id)" % [c.get("id", "?"), target])
	return true


func _part_ok(id: String, p: Variant) -> bool:
	if not (p is Dictionary):
		return _fail("부품 '%s' 형식 오류" % id)
	var errors := PackedStringArray()
	TowerCraft.parse_mods(str(p.get("mods", "")), errors)
	if not errors.is_empty():
		return _fail("부품 '%s' mods 오류: %s" % [id, " / ".join(errors)])
	if str(p.get("slot", "")) == "weapon" and not (str(p.get("attack", "")) in TowerCraft.ATTACKS):
		return _fail("타워 무기 '%s' 의 attack 이 없거나 틀림 (%s)" % [id, ", ".join(TowerCraft.ATTACKS)])
	return true


## 히어로 타워의 처음 부품은 그 부위의 부품이어야 한다 (받침 칸에 몸체 금지)
func _hero_ok(id: String, h: Variant) -> bool:
	if not (h is Dictionary):
		return _fail("히어로 타워 '%s' 형식 오류" % id)
	for slot: String in TowerCraft.SLOTS:
		var part: Variant = tower_parts.get(str(h.get(slot, "")))
		if not (part is Dictionary) or str(part.get("slot", "")) != slot:
			return _fail("히어로 타워 '%s' 의 %s 칸에 %s 부품이 아님: '%s'" % [id, slot, slot, h.get(slot, "")])
	return true


func _wings_ok(id: String, w: Variant) -> bool:
	if not (w is Dictionary) or float(w.get("reach", 0.0)) <= 0.0:
		return _fail("날개 '%s' 형식 오류 (reach > 0)" % id)
	for key: String in ["core", "tone", "rim"]:
		if not Color.html_is_valid(str(w.get(key, ""))):
			return _fail("날개 '%s' 의 %s 색이 아님: '%s'" % [id, key, w.get(key, "")])
	return true


func _weapon_ok(id: String, w: Variant) -> bool:
	if not (w is Dictionary):
		return _fail("무기 '%s' 형식 오류" % id)
	var holder := str((w as Dictionary).get("class", ""))
	if bool((w as Dictionary).get("starter", false)) and not classes.has(holder):
		return _fail("기본 무기 '%s' 의 용사(class)가 없음" % id)
	if holder != "" and not classes.has(holder):
		return _fail("무기 '%s' 의 용사(class) '%s' 가 없음" % [id, holder])
	if not weapon_types.has(str((w as Dictionary).get("type", ""))):
		return _fail("무기 '%s' 의 종류(type)가 weapon_types 에 없음" % id)
	var errors := PackedStringArray()
	TowerCraft.parse_mods(str(w.get("mods", "")), errors, HeroWeapons.STATS)
	if not errors.is_empty():
		return _fail("무기 '%s' mods 오류: %s" % [id, " / ".join(errors)])
	return true


## 직업마다 기본 무기(starter)가 꼭 하나 — 없으면 맨손 용사가 화면에 나오고, 둘이면 어느 것을 들지 모른다
func _starter_ok(class_id: String) -> bool:
	var n := 0
	for id: String in weapons:
		var w: Dictionary = weapons[id]
		if str(w.get("class", "")) == class_id and bool(w.get("starter", false)):
			n += 1
	if n != 1:
		return _fail("직업 '%s' 의 기본 무기(starter)가 %d개 (1개여야 함)" % [class_id, n])
	return true


func _set_ok(e: Variant) -> bool:
	if not (e is Dictionary):
		return _fail("조합 보너스 형식 오류: %s" % str(e))
	var errors := PackedStringArray()
	TowerCraft.parse_mods(str(e.get("mods", "")), errors)
	if not errors.is_empty():
		return _fail("조합 보너스 '%s' mods 오류: %s" % [e.get("id", "?"), " / ".join(errors)])
	return true


func _fail(msg: String) -> bool:
	load_errors.append(msg)
	GameLog.error(TAG, msg)
	return false


## 상점 상품: 함께 주는 물건(items: pool:id)이 뽑기 표에 있어야 하고, 혜택(perks)은 아는 것만
func _shop_ok(id: String, row: Dictionary) -> bool:
	for perk: String in shop_perks(row):
		if not SHOP_PERKS.has(perk):
			return _fail("shop.csv: '%s' 의 모르는 혜택 '%s'" % [id, perk])
	for pool: String in shop_tickets(row):
		if not gacha.any(func(r: Dictionary) -> bool: return str(r.get("pool", "")) == pool):
			return _fail("shop.csv: '%s' 의 뽑기권 종류 '%s' 이 gacha.csv 에 없음" % [id, pool])
	for pair: Array in shop_items(row):
		if not gacha.any(func(r: Dictionary) -> bool: return str(r.get("pool", "")) == pair[0] and str(r.get("item", "")) == pair[1]):
			return _fail("shop.csv: '%s' 의 물건 '%s:%s' 이 gacha.csv 에 없음" % [id, pair[0], pair[1]])
	return true


static func shop_perks(row: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for part: String in str(row.get("perks", "")).split(";", false):
		out.append(part.strip_edges())
	return out


## 보상 한 묶음(표의 줄 · 우편 · 서버 응답)의 재화만: { coins, gems, claws, scales } (JSON 숫자 → 정수)
static func reward_amounts(row: Dictionary) -> Dictionary:
	var out := {}
	for key: String in ["coins", "gems", "claws", "scales"]:
		out[key] = int(row.get(key, 0))
	return out


## 뽑기권 { pool: 장수 }
static func shop_tickets(row: Dictionary) -> Dictionary:
	var out := {}
	for part: String in str(row.get("tickets", "")).split(";", false):
		var bits := part.strip_edges().split(":")
		if bits.size() == 2 and bits[1].is_valid_int():
			out[bits[0]] = int(out.get(bits[0], 0)) + int(bits[1])
	return out


## [[pool, id], ...]
static func shop_items(row: Dictionary) -> Array:
	var out := []
	for part: String in str(row.get("items", "")).split(";", false):
		var bits := part.strip_edges().split(":")
		if bits.size() == 2:
			out.append([bits[0], bits[1]])
	return out


## 상점 상품 id 를 order 순으로
func shop_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: String in shop:
		if Edition.sells(shop[id]):
			ids.append(id)
	ids.sort_custom(func(a: String, b: String) -> bool: return int(shop[a]["order"]) < int(shop[b]["order"]))
	return ids


## 출석 표: day 가 1 부터 빠짐없이, 뽑기권 종류는 뽑기 표에 있는 것
func _attendance_ok() -> bool:
	for i: int in attendance.size():
		var row: Dictionary = attendance[i]
		if int(row.get("day", 0)) != i + 1:
			return _fail("attendance.csv: day 가 1 부터 빠짐없이 이어지지 않음 (%d 번째 줄 = %d)" % [i + 1, int(row.get("day", 0))])
		for pool: String in shop_tickets(row):
			if not gacha.any(func(r: Dictionary) -> bool: return str(r.get("pool", "")) == pool):
				return _fail("attendance.csv: %d 일의 뽑기권 종류 '%s' 이 gacha.csv 에 없음" % [i + 1, pool])
	return true


func _mission_ok(id: String, row: Dictionary) -> bool:
	if not MISSION_EVENTS.has(str(row.get("event", ""))):
		return _fail("missions.csv: '%s' 의 모르는 event '%s'" % [id, str(row.get("event", ""))])
	for pool: String in shop_tickets(row):
		if not gacha.any(func(r: Dictionary) -> bool: return str(r.get("pool", "")) == pool):
			return _fail("missions.csv: '%s' 의 뽑기권 종류 '%s' 이 gacha.csv 에 없음" % [id, pool])
	return true


## 일일 미션 id 를 order 순으로
func mission_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: String in missions:
		ids.append(id)
	ids.sort_custom(func(a: String, b: String) -> bool: return int(missions[a]["order"]) < int(missions[b]["order"]))
	return ids


## 이벤트 표 셋을 읽고 맞춰 본다: 미션 · 출석 줄은 그 종류의 이벤트에만, 출석 day 는 1 부터 빠짐없이, 뽑기권 종류는 뽑기 표에
func _load_events() -> void:
	events = _read_dict(GENERATED_DIR + "events.json")
	event_missions = {}
	event_login = {}
	for row: Dictionary in _read_list(GENERATED_DIR + "event_missions.json"):
		var eid := str(row.get("event_id", ""))
		if str((events.get(eid, {}) as Dictionary).get("kind", "")) != "missions":
			_fail("event_missions.csv: '%s' 는 미션 이벤트가 아님" % eid)
			continue
		if _mission_ok("%s/%s" % [eid, str(row.get("id", ""))], row):
			if not event_missions.has(eid):
				event_missions[eid] = []
			(event_missions[eid] as Array).append(row)
	for eid: String in event_missions:
		(event_missions[eid] as Array).sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["order"]) < int(b["order"]))
	for row: Dictionary in _read_list(GENERATED_DIR + "event_login.json"):
		var eid := str(row.get("event_id", ""))
		if str((events.get(eid, {}) as Dictionary).get("kind", "")) != "login":
			_fail("event_login.csv: '%s' 는 출석 이벤트가 아님" % eid)
			continue
		if not event_login.has(eid):
			event_login[eid] = []
		(event_login[eid] as Array).append(row)
	for eid: String in event_login.keys():
		var days: Array = event_login[eid]
		days.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["day"]) < int(b["day"]))
		for i: int in days.size():
			if int((days[i] as Dictionary)["day"]) != i + 1:
				_fail("event_login.csv: '%s' 의 day 가 1 부터 빠짐없이 이어지지 않음" % eid)
				event_login.erase(eid)
				break


## 이벤트 id 를 order 순으로
func event_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: String in events:
		ids.append(id)
	ids.sort_custom(func(a: String, b: String) -> bool: return int(events[a]["order"]) < int(events[b]["order"]))
	return ids


## 미션 이벤트의 미션 한 줄 ({} = 없음)
func event_mission(event_id: String, mission_id: String) -> Dictionary:
	for row: Dictionary in event_missions.get(event_id, []):
		if str(row["id"]) == mission_id:
			return row
	return {}

