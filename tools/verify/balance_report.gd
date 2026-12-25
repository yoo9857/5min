## 밸런스 장부를 한 줄 JSON 으로 적는다. 사람은 python tools/balance.py report · dps 로 본다 (docs/BALANCE.md)
extends Node

const Dps := preload("res://tests/dps_book.gd")
const LEVELS: Array[int] = [0, 3, 5, 10]
const CROWDS: Array[int] = [1, 4]


func _ready() -> void:
	var book: RefCounted = preload("res://tests/balance_book.gd").new()
	var sheets := []
	for id: String in GameDB.stage_ids():
		sheets.append(book.sheet(id))
	print("BALANCE ", JSON.stringify({ "sheets": sheets, "problems": book.problems(sheets) }))
	if "dps" in OS.get_cmdline_user_args():
		TranslationServer.set_locale("ko")
		print("DPS ", JSON.stringify(_dps(sheets)))
	get_tree().quit()


## 화면(tools/verify/dps_page.html)이 그대로 그리는 값: 마물 · 타워 · 용사 · 스테이지. 셈은 모두 tests/dps_book.gd 의 공식이다
func _dps(sheets: Array) -> Dictionary:
	var foes: Array[Dictionary] = [{}]
	var labels := [{ "name": "상성 없음", "note": "순수 공격력" }]
	var seen := {}
	for s: Dictionary in sheets:
		for role: String in s["kinds"]:
			var look := str(GameDB.FROST.look(s["stage"], role))
			if not seen.has(look):
				seen[look] = true
				var def := GameDB.foe_def(s["stage"], role)
				foes.append(def)
				labels.append({ "name": T.foe(s["stage"], role), "note": "%s · %s" % [Affinity.name_of(def["element"]), T.t("hide.%s.name" % def["hide"])] })
	return { "foes": labels, "levels": LEVELS, "crowds": CROWDS, "towers": _towers(foes), "heroes": _heroes(foes), "growth": _growth(), "arms": _arms(), "stages": sheets.map(_need) }


func _towers(foes: Array[Dictionary]) -> Array:
	var defs: Array[Dictionary] = []
	for id: String in GameDB.towers:
		if Affinity.tower_strike(GameDB.towers[id]) != "":
			defs.append((GameDB.towers[id] as Dictionary).merged({ "id": id, "title": T.t("tower.%s.name" % id) }, true))
	for set_def: Dictionary in GameDB.part_sets:
		var def := TowerCraft.tower_def("guardian", GameDB.hero_towers["guardian"],
				{ "base": "base_oak", "body": set_def["body"], "weapon": set_def["weapon"], "rune": "rune_chain" }, GameDB.tower_parts, GameDB.part_sets)
		def["title"] = "특별 · " + str(set_def["name"])
		defs.append(def)
	return defs.map(func(def: Dictionary) -> Dictionary:
		var stats := UpgradeSystem.compute(def, [], GameDB.bal("towers", {}))
		return { "name": def["title"], "cost": def["cost"], "note": "%s · %s" % [Affinity.name_of(def["element"]), T.t("strike." + Affinity.tower_strike(def))],
				"dps": CROWDS.map(func(crowd: int) -> Array: return foes.map(func(foe: Dictionary) -> float: return snappedf(Dps.tower(def, stats, foe, crowd), 0.01))) })


func _heroes(foes: Array[Dictionary]) -> Array:
	return GameDB.classes.keys().map(func(id: String) -> Dictionary:
		var weapon := GameDB.starter_weapon(id)
		return { "name": T.t("class.%s.name" % id), "note": T.t("strike." + Affinity.hero_strike(id)),
				"dps": LEVELS.map(func(level: int) -> Array: return foes.map(func(foe: Dictionary) -> Array:
					var parts := Dps.hero(id, weapon, level, level, foe)
					return [snappedf(parts["basic"], 0.01), snappedf(Dps.total(parts) - float(parts["basic"]), 0.01)])) })


## 용사마다 강화 +0 ~ +10 의 DPS (상성 없음, 처음 무기): 무엇을 올리나(둘 다 · 용사만 · 무기만) × 마릿수 × 단계
func _growth() -> Array:
	return GameDB.classes.keys().map(func(id: String) -> Array:
		return [Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 1)].map(func(up: Vector2i) -> Array:
			return CROWDS.map(func(crowd: int) -> Array: return _climb(id, GameDB.starter_weapon(id), up, crowd))))


## 용사마다 무기마다 +0 ~ +10 (용사와 무기를 같이 올릴 때). 첫 줄이 그 용사의 처음 무기 = 견주는 기준
func _arms() -> Array:
	return GameDB.classes.keys().map(func(id: String) -> Array:
		var own := [GameDB.starter_weapon(id)]
		own.append_array(GameDB.weapons.keys().filter(func(w: String) -> bool: return not GameDB.weapons[w]["starter"]))
		return own.map(func(w: String) -> Dictionary:
			return { "name": T.t("weapon.%s.name" % w), "rarity": GameDB.weapons[w]["rarity"],
					"dps": CROWDS.map(func(crowd: int) -> Array: return _climb(id, w, Vector2i.ONE, crowd)) }))


func _climb(id: String, weapon: String, up: Vector2i, crowd: int) -> Array:
	return range(11).map(func(level: int) -> float: return snappedf(Dps.total(Dps.hero(id, weapon, level * up.x, level * up.y, {}, crowd)), 0.1))


## 스테이지가 요구하는 초당 피해(30초마다 수호석에 닿는 체력 ÷ 30)와, 그 판의 마물 구성에 기본 타워가 통하는 배수
func _need(s: Dictionary) -> Dictionary:
	var weights := {}
	for role: String in s["kinds"]:
		weights[role] = s["kinds"][role]["hp"]
	var ways := []
	for id: String in GameDB.towers:
		var strike := Affinity.tower_strike(GameDB.towers[id])
		if strike != "":
			ways.append([T.t("tower.%s.name" % id), snappedf(Dps.edge_over(GameDB.towers[id]["element"], strike, s["stage"], weights), 0.001)])
	return { "code": s["code"], "name": T.t("stage.%s.name" % s["stage"]), "boss_hp": s["boss_hp"], "gold": s["gold"], "ways": ways,
			"need": (s["land_by"] as Array).map(func(hp: float) -> float: return snappedf(hp / 30.0, 0.1)) }
