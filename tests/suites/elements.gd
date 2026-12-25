## 상성: 속성표 · 장갑표 · 피해에 곱하기 · 치우치지 않음 · 화면 (docs/DESIGN_ELEMENTS.md)
extends "res://tests/suite_monster.gd"

## 챕터의 모든 마물을 상대했을 때 한 속성의 평균 배수가 머물러야 하는 폭
const FAIR := Vector2(0.85, 1.15)
## 뽑기 없이도 이길 길이 있게: 스테이지마다 기본 타워 가운데 하나는 이만큼 통한다
const BASIC_WAY := 0.95
const Dps := preload("res://tests/dps_book.gd")
const WARM_UP := 12.0


func _foe(element: String, hide: String) -> Monster:
	var m := Monster.new()
	add_child(m)
	m.spawn("slime", GameDB.get_monster("slime").merged({ "element": element, "hide": hide, "max_hp": 1000.0 }, true), Vector3(2, 0, 0), 1.0)
	return m


func _hurt(m: Monster, blow: Callable) -> float:
	var before := m.hp
	blow.call()
	return before - m.hp


func test_chart_is_even() -> void:
	var wrong := PackedStringArray()
	var ring: Array = GameDB.elements.keys()
	ring.sort_custom(func(a: String, b: String) -> bool: return int(GameDB.elements[a]["order"]) < int(GameDB.elements[b]["order"]))
	for i: int in ring.size():
		var id: String = ring[i]
		var prey := Affinity.beats(id)
		if prey.size() != 2 or Affinity.losses(id).size() != 2 or id in prey or not ring[(i + 1) % ring.size()] in prey:
			wrong.append(id)
		for other: String in prey:
			if not GameDB.elements.has(other) or not T.has("element.%s.over.%s" % [id, other]):
				wrong.append("%s>%s" % [id, other])
		if Affinity.medal(id) == null or not T.has("element.%s.name" % id) or not T.has("element.%s.lore" % id):
			wrong.append(id + " 그림 · 글자")
	check(ring.size() >= 12 and wrong.is_empty(), "속성표: %d개가 저마다 2개를 이기고 2개에 지며, 고리에서 다음 칸을 이긴다. 메달 · 이름 · 까닭도 다 있음 %s" % [ring.size(), wrong])


func test_everything_has_an_element() -> void:
	var bare := PackedStringArray()
	for table: Dictionary in [GameDB.monsters, GameDB.frost_foes]:
		for id: String in table:
			if not GameDB.elements.has(table[id].get("element", "")) or not GameDB.hides.has(table[id].get("hide", "")):
				bare.append(id)
	for id: String in GameDB.towers:
		if not GameDB.elements.has(GameDB.towers[id].get("element", "")):
			bare.append(id)
	for id: String in GameDB.tower_parts:
		var part: Dictionary = GameDB.tower_parts[id]
		if part["slot"] == "body" and (not GameDB.elements.has(part.get("element", "")) or not TOWER_LOOKS.has(part.get("look", ""))):
			bare.append(id)
	for id: String in GameDB.skills:
		if GameDB.skills[id].get("element", "") != "" and not GameDB.elements.has(GameDB.skills[id]["element"]):
			bare.append(id)
	for id: String in GameDB.classes:
		if not Affinity.hero_strike(id) in Affinity.STRIKES:
			bare.append(id)
	check(bare.is_empty(), "상성: 마물 · 기본 타워 · 특별 타워 몸체 · 기술 · 용사 무기에 빠진 속성이 없음 %s" % bare)


const TOWER_LOOKS := ["fire", "frost", "storm", "tide", "shade", "grove", "sun"]


func test_edges() -> void:
	var strong := float(GameDB.bal("elements.strong", 0.0))
	var dull := float(GameDB.bal("elements.dull", 0.0))
	check(strong > 1.0 and dull < 1.0 and Affinity.element_edge("fire", "frost") == strong and Affinity.element_edge("frost", "fire") == dull
			and Affinity.element_edge("fire", "fire") == dull and Affinity.element_edge("fire", "star") == 1.0 and Affinity.element_edge("", "fire") == 1.0,
			"속성: 이기면 %.1f배, 지거나 같으면 %.1f배, 상관없거나 속성이 없으면 그대로" % [strong, dull])
	check(Affinity.element_edge("sun", "shade") == strong and Affinity.element_edge("shade", "sun") == strong, "속성: 빛과 어둠은 서로에게 강함")
	check(Affinity.strike_edge("pierce", "stone") < 0.7 and Affinity.strike_edge("crush", "stone") > 1.0 and Affinity.strike_edge("pierce", "shell") < 0.8
			and Affinity.strike_edge("magic", "plate") > 1.0 and Affinity.strike_edge("pierce", "air") > 1.0 and Affinity.strike_edge("crush", "air") < 1.0,
			"장갑: 돌과 껍질은 화살을 튕기고 캐논에 깨지며, 갑옷은 레이저에 녹고, 나는 적은 화살에 약함")


func test_towers_hit_by_the_chart() -> void:
	var arrow := _tower("arrow")
	arrow.stats["crit_chance"] = 0.0
	var plain := _foe("", "")
	var base := _hurt(plain, func() -> void: arrow._attack([plain]))
	plain.free()
	var stone := _foe("mist", "stone")
	var dealt := _hurt(stone, func() -> void: arrow._attack([stone]))
	stone.free()
	check(base > 0.0 and is_equal_approx(dealt, base * Affinity.element_edge("wind", "mist") * Affinity.strike_edge("pierce", "stone")),
			"화살 타워: 맨몸에 %.1f, 안개 속성의 돌 몸에 %.1f (속성과 장갑이 함께 곱해짐)" % [base, dealt])
	arrow.queue_free()
	var ice := _tower("ice")
	var cold := _foe("frost", "soft")
	var wet := _foe("tide", "soft")
	for m: Monster in [cold, wet]:
		m.apply_slow(minf(float(ice.stats["slow_ratio"]) * m.match_up(ice._element, ""), UpgradeSystem.MAX_SLOW), 1.0)
	check(wet._slow_ratio > cold._slow_ratio, "얼음 타워: 물 속성은 더 느려지고(%.2f) 얼음 속성은 덜 느려짐(%.2f)" % [wet._slow_ratio, cold._slow_ratio])
	for node: Node in [ice, cold, wet]:
		node.queue_free()


## 이야기에 나오는 마물 종마다 하나씩: { 스테이지/역할: 정의 } (설원은 같은 역할도 종마다 속성과 몸이 다르다)
func _every_foe() -> Dictionary:
	var out := {}
	var seen := {}
	for stage: String in GameDB.stage_ids():
		for wave: Dictionary in GameDB.stage_waves(stage):
			var def := GameDB.foe_def(stage, wave["monster"])
			var key := "%s %s %s" % [wave["monster"], def["element"], def["hide"]]
			if not seen.has(key):
				seen[key] = true
				out["%s/%s" % [stage, wave["monster"]]] = def
	return out


## 표에서 바로 구한 배수 (게임이 쓰는 Affinity 를 부르지 않는다 — 같은 식으로 견주면 틀려도 모른다)
func _by_hand(element: String, strike: String, foe: Dictionary) -> float:
	var out := float(GameDB.hides[foe["hide"]][strike]) if strike != "" else 1.0
	if element == "":
		return out
	var theirs := str(foe["element"])
	if theirs in GameDB.elements[element]["beats"]:
		return out * float(GameDB.bal("elements.strong", 0.0))
	return out * float(GameDB.bal("elements.dull", 0.0)) if element == theirs or element in GameDB.elements[theirs]["beats"] else out


func _stand(def: Dictionary, at: Vector3, hp := 100000.0) -> Monster:
	var m := Monster.new()
	add_child(m)
	m.spawn("slime", def, at, hp / float(def["max_hp"]))
	m.set_physics_process(false)
	return m


func _fly(pool: ObjectPool, sec: float) -> void:
	for shot: Projectile in pool._active.values():
		shot._physics_process(sec)


## 어긋난 것만 모은다. 체력 10만에서 빼서 재므로 소수 둘째 자리까지 본다
func _compare(wrong: PackedStringArray, who: String, got: float, want: float) -> void:
	if want <= 0.0 or absf(got - want) > maxf(0.03, want * 0.002):
		wrong.append("%s %.2f (표로는 %.2f)" % [who, got, want])


## 타워: 기본 타워와 특별 타워(몸체의 속성 × 무기의 공격 방식)가 모든 마물을 실제로 때려 깎은 체력 = 공격력 × 속성 × 장갑, 폭발도 맞은 적마다 따로
func test_every_tower_blow_matches_the_tables() -> void:
	var ways := { "single": "pierce", "splash": "crush", "beam": "magic" }
	var towers: Array[Dictionary] = []
	for id: String in GameDB.towers:
		if ways.has(GameDB.towers[id]["attack"]):
			towers.append((GameDB.towers[id] as Dictionary).merged({ "id": id }, true))
	var arms := {}
	for id: String in GameDB.tower_parts:
		if GameDB.tower_parts[id]["slot"] == "weapon":
			arms[GameDB.tower_parts[id]["attack"]] = id
	for id: String in GameDB.tower_parts:
		if GameDB.tower_parts[id]["slot"] == "body":
			for attack: String in arms:
				towers.append(TowerCraft.tower_def("guardian", GameDB.hero_towers["guardian"],
						{ "base": "base_oak", "body": id, "weapon": arms[attack], "rune": "rune_wing" }, GameDB.tower_parts, GameDB.part_sets))
	var foes := _every_foe()
	var wrong := PackedStringArray()
	var blows := 0
	for def: Dictionary in towers:
		var tower := Tower.new()
		add_child(tower)
		tower.setup(def, UpgradeSystem.compute(def, [], GameDB.bal("towers", {})))
		tower.set_physics_process(false)
		tower.stats["crit_chance"] = 0.0
		tower.stats["extra_targets"] = 0
		var element := str(GameDB.tower_parts[def["parts"]["body"]]["element"]) if def.has("parts") else str(def["element"])
		var strike := str(ways[def["attack"]])
		for key: String in foes:
			var hit := _stand(foes[key], Vector3(2, 0, 0))
			var near := _stand(foes[key], Vector3(2.2, 0, 0))
			tower._attack([hit])
			var who := "%s %s → %s" % [def["id"], element, key]
			_compare(wrong, who, hit.max_hp - hit.hp, float(tower.stats["damage"]) * _by_hand(element, strike, foes[key]))
			if float(tower.stats["splash"]) > 0.0:
				_compare(wrong, who + " 폭발", near.max_hp - near.hp,
						float(tower.stats["damage"]) * float(tower.stats["splash_ratio"]) * _by_hand(element, strike, foes[key]))
			blows += 1
			hit.free()
			near.free()
		tower.free()
	check(blows > 0 and wrong.is_empty(), "상성 실측 · 타워 %d종 × 마물 %d종 = %d번: 깎인 체력이 공격력 × 속성 × 장갑 %s" % [towers.size(), foes.size(), blows, wrong.slice(0, 5)])


## 용사: 모든 용사의 기본 공격(무기의 방식) · 모든 피해 기술(기술의 속성, 강화 +4)이 모든 마물을 실제로 때려 깎은 체력
func test_every_hero_blow_matches_the_tables() -> void:
	var foes := _every_foe()
	var wrong := PackedStringArray()
	var blows := 0
	var pool := ObjectPool.new()
	add_child(pool)
	pool.setup("matchup", func() -> Node: return Projectile.new(), 60)
	for id: String in GameDB.classes:
		var hero := Player.new()
		add_child(hero)
		hero.setup(id, GameDB.get_class_def(id), pool, Rect2(-10, -10, 20, 20), 0.0)
		hero.set_physics_process(false)
		hero.stats["crit_chance"] = 0.0
		var type := str(GameDB.weapons[GameDB.starter_weapon(id)]["type"])
		var skills := [""] if id != "mage" else [""] + GameDB.skills.keys().filter(func(s: String) -> bool:
				return str(GameDB.skills[s]["effect"]) in ["nova", "strike", "volley", "frost"])
		for skill: String in skills:
			for key: String in foes:
				var foe := _stand(foes[key], Vector3(0, 0, -1.5))
				var want := float(hero.stats["damage"])
				var got := 0.0
				if skill == "" or GameDB.skills[skill]["effect"] == "volley":
					want *= _by_hand("", str(GameDB.weapon_types[type]["strike"]), foes[key]) if skill == "" else _by_hand(str(GameDB.skills[skill]["element"]), "", foes[key])
					hero._fire(Vector3.FORWARD, false, skill)
					_fly(pool, 0.5)
					got = foe.max_hp - foe.hp
					pool.release_all()
				else:
					var def: Dictionary = GameDB.skills[skill]
					var runner := SkillRunner.new()
					add_child(runner)
					runner.setup(hero, [])
					runner.set_process(false)
					runner.fire({ "id": skill, "def": def, "level": 4 })
					var edge := _by_hand(str(def["element"]), "", foes[key])
					var force := float(def["value"]) * (1.0 + float(def["per_level"]) * 4)
					if def["effect"] == "frost":
						got = foe._slow_ratio
						want = minf(minf(force, 0.9) * edge, 0.9)
					else:
						for i: int in 20:
							runner.advance(0.1)
						got = foe.max_hp - foe.hp
						want *= force * edge
					runner.free()
				_compare(wrong, "%s %s → %s" % [id, skill if skill != "" else type, key], got, want)
				blows += 1
				foe.free()
		hero.free()
	pool.free()
	check(blows > 0 and wrong.is_empty(), "상성 실측 · 용사 %d명의 기본 공격과 피해 · 둔화 기술, 마물 %d종 = %d번: 깎인 체력이 표와 같음 %s" % [GameDB.classes.size(), foes.size(), blows, wrong.slice(0, 5)])


## DPS 공식(tests/dps_book.gd) = 진짜 타워가 60초 때린 피해. 하나 · 뭉친 넷, 치명타는 빼고 잰 뒤 기댓값만 따로 본다
func test_tower_dps_formula() -> void:
	var foe: Dictionary = GameDB.foe_def("forest_9", "golem_boss")
	var wrong := PackedStringArray()
	var shown := PackedStringArray()
	var defs: Array[Dictionary] = []
	for id: String in ["arrow", "cannon", "laser"]:
		defs.append((GameDB.towers[id] as Dictionary).merged({ "id": id }, true))
	for weapon: String in GameDB.tower_parts:
		if GameDB.tower_parts[weapon]["slot"] == "weapon":
			defs.append(TowerCraft.tower_def("guardian", GameDB.hero_towers["guardian"],
					{ "base": "base_oak", "body": "body_orbit", "weapon": weapon, "rune": "rune_eddy" if defs.size() % 2 == 0 else "rune_wing" }, GameDB.tower_parts, GameDB.part_sets))
	for def: Dictionary in defs:
		for crowd: int in [1, 4]:
			var tower := Tower.new()
			add_child(tower)
			tower.setup(def, UpgradeSystem.compute(def, [], GameDB.bal("towers", {})))
			tower.set_physics_process(false)
			tower.stats["crit_chance"] = 0.0
			var pack: Array[Monster] = []
			for i: int in crowd:
				pack.append(_stand(foe, Vector3(2.0 + i * 0.05, 0, 0), 1.0e7))
			for i: int in int(Dps.SPAN * 60):
				tower._physics_process(1.0 / 60.0)
			var got := 0.0
			for m: Monster in pack:
				got += m.max_hp - m.hp
				m.free()
			var want := Dps.tower_damage(def, tower.stats, foe, crowd)
			var who := str(def["parts"]["weapon"]) if def.has("parts") else str(def["id"])
			if absf(got / want - 1.0) > 0.03:
				wrong.append("%s ×%d 실제 %.1f 공식 %.1f" % [who, crowd, got / Dps.SPAN, want / Dps.SPAN])
			elif not def.has("parts"):
				shown.append("%s ×%d %.1f" % [who, crowd, got / Dps.SPAN])
			tower.free()
	check(wrong.is_empty(), "DPS 공식 · 타워 %d종 × 하나 · 넷: 60초 실제 피해와 3%% 안 (골렘에게 %s) %s" % [defs.size(), ", ".join(shown), wrong])
	var sure := Projectile.new()
	sure.damage = 10.0
	sure.crit_chance = 0.3
	seed(5)
	var sum := 0.0
	for i: int in 20000:
		sum += sure.roll_hit().x
	sure.free()
	check(absf(sum / 200000.0 / Dps.crit(0.3, float(GameDB.bal("hero_crit.mult", 1.8))) - 1.0) < 0.02, "DPS 공식 · 치명타 기댓값 = 1 + 확률 × (배율 − 1)")


## DPS 공식 = 진짜 용사(기본 공격 + 자동 기술 + 무기 + 강화 + 공명)가 60초 때린 피해
func test_hero_dps_formula() -> void:
	var foe: Dictionary = GameDB.foe_def("forest_9", "golem_boss")
	var wrong := PackedStringArray()
	var pool := ObjectPool.new()
	add_child(pool)
	pool.setup("dps", func() -> Node: return Projectile.new(), 200)
	var arms := ["", "inferno_core", "rage_axe", "sun_hammer", "judgement", "dragon_lance", "void_scepter", "inkpot_wand"]
	var tried := 0
	for id: String in GameDB.classes:
		var weapon: String = arms[tried % arms.size()]
		weapon = weapon if weapon != "" else GameDB.starter_weapon(id)
		var heroes: Dictionary = Profile._enhance_book("levels", "character")
		var weapons: Dictionary = Profile._enhance_book("levels", "weapon")
		var keep := [heroes.get(id, 0), weapons.get(weapon, 0)]
		heroes[id] = 4
		weapons[weapon] = 3
		var hero := Player.new()
		add_child(hero)
		hero.setup(id, GameDB.get_class_def(id), pool, Rect2(-10, -10, 20, 20), 0.0)
		hero.set_physics_process(false)
		var runner := SkillRunner.equip(hero, id, weapon)
		add_child(runner)
		runner.set_process(false)
		heroes[id] = keep[0]
		weapons[weapon] = keep[1]
		seed(11)
		var target := _stand(foe, Vector3(0, 0, -2.0), 1.0e7)
		# 재사용 대기 기술은 첫 발동까지 한 바퀴를 기다리므로, 가장 긴 바퀴(12초)만큼 먼저 싸운 뒤부터 잰다
		for i: int in int((WARM_UP + Dps.SPAN) * 60):
			if i == int(WARM_UP * 60):
				target.hp = target.max_hp
			hero._physics_process(1.0 / 60.0)
			runner.advance(1.0 / 60.0)
			_fly(pool, 1.0 / 60.0)
		var got := (target.max_hp - target.hp) / Dps.SPAN
		var parts := Dps.hero(id, weapon, 4, 3, foe)
		if absf(got / Dps.total(parts) - 1.0) > 0.08:
			wrong.append("%s + %s 실제 %.1f 공식 %.1f %s" % [id, weapon, got, Dps.total(parts), parts])
		tried += 1
		pool.release_all()
		target.free()
		runner.free()
		hero.free()
	pool.free()
	check(tried > 0 and wrong.is_empty(), "DPS 공식 · 용사 %d명 + 무기 · 강화 · 공명: 60초 실제 피해와 8%% 안 %s" % [tried, wrong])


func test_no_element_is_left_behind() -> void:
	for chapter: String in GameDB.chapters:
		var sums := {}
		var stages := GameDB.stages.keys().filter(func(id: String) -> bool: return GameDB.stages[id]["chapter"] == chapter)
		if stages.is_empty():
			continue
		var stuck := PackedStringArray()
		for stage: String in stages:
			var weight := {}
			var whole := 0.0
			for wave: Dictionary in GameDB.stage_waves(stage):
				var runs := 1.0 if bool(wave.get("once", false)) else maxf(1.0, (float(wave["end"]) - float(wave["start"])) / float(wave["interval"]))
				var mass := float(GameDB.foe_def(stage, wave["monster"])["max_hp"]) * float(wave["count"]) * runs
				weight[wave["monster"]] = float(weight.get(wave["monster"], 0.0)) + mass
				whole += mass
			for element: String in GameDB.elements:
				var mean := 0.0
				for role: String in weight:
					mean += Affinity.element_edge(element, str(GameDB.foe_def(stage, role)["element"])) * float(weight[role]) / whole
				sums[element] = float(sums.get(element, 0.0)) + mean / stages.size()
			var best := 0.0
			for id: String in GameDB.towers:
				var def: Dictionary = GameDB.towers[id]
				if Affinity.tower_strike(def) != "":
					var mean := 0.0
					for role: String in weight:
						mean += Affinity.edge(def["element"], Affinity.tower_strike(def), GameDB.foe_def(stage, role)) * float(weight[role]) / whole
					best = maxf(best, mean)
			if best < BASIC_WAY:
				stuck.append("%s %.2f" % [stage, best])
		var low: String = sums.keys().reduce(func(a: String, b: String) -> String: return a if sums[a] < sums[b] else b)
		var high: String = sums.keys().reduce(func(a: String, b: String) -> String: return a if sums[a] > sums[b] else b)
		check(sums[low] >= FAIR.x and sums[high] <= FAIR.y, "상성 균형 · %s: 가장 불리한 속성 %s %.2f, 가장 유리한 속성 %s %.2f" % [chapter, low, sums[low], high, sums[high]])
		check(stuck.is_empty(), "상성 균형 · %s: 스테이지마다 잘 통하는 기본 타워가 하나는 있음 %s" % [chapter, stuck])


func test_chart_window() -> void:
	var sheet := ElementSheet.new()
	add_child(sheet)
	await get_tree().process_frame
	check(sheet._medals.size() == GameDB.elements.size() and sheet._page.visible and sheet._list.get_child_count() == 1, "속성표 창: 메달 %d개, 장갑표 쪽은 없다" % sheet._medals.size())
	sheet.pick("mist")
	check(sheet.picked == "mist" and (sheet._medals["wind"] as Button).modulate == Color.WHITE and (sheet._medals["frost"] as Button).modulate != Color.WHITE,
			"속성표 창: 메달을 고르면 얽힌 속성만 밝음")
	sheet.queue_free()


## 새 규칙이 말해야 하는 자리마다 말하는가: 지도 깃발 · 스테이지 카드 · 용사 화면
func test_the_lobby_tells_the_matchup() -> void:
	for id: String in GameDB.stage_ids():
		check(GameDB.has_boss(id) or not GameDB.must_beat_boss(id), "보스 깃발: %s 는 보스를 잡아야 하므로 보스가 있다" % id)
	check(not GameDB.has_boss(GameDB.stage_ids()[0]) and GameDB.stage_ids().any(GameDB.has_boss), "보스 깃발: 보스가 있는 판만")
	var asked: Array[String] = []
	var row := WeakRow.new()
	add_child(row)
	row.listen(func(element: String) -> void: asked.append(element))
	row.of({ "element": "earth" })
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	row._gui_input(tap)
	check(asked == ["earth"], "약점 메달: 누르면 그 적의 속성으로 속성표를 연다 %s" % str(asked))
	row.queue_free()
	for id: String in GameDB.classes:
		check(Affinity.hero_strike(id) in Affinity.STRIKES, "용사 화면: %s 의 때리는 방식을 적을 수 있다" % id)


func test_slots_answer_the_next_foe() -> void:
	var battle: Node = (load(Routes.BATTLE) as PackedScene).instantiate()
	battle.enter({ "class_id": GameDB.classes.keys()[0], "stage_id": "forest_1" })
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	var bar: HudBuildBar = battle._hud.build_bar
	bar.versus("forest_9", "golem_boss")
	check(bar.buttons["arrow"]._edge < 1.0 and bar.buttons["cannon"]._edge > 1.0 and bar.buttons["heal"]._edge == 1.0,
			"설치 칸: 골렘이 오면 화살은 아래 · 캐논은 위 화살표 (화살 %.2f · 캐논 %.2f)" % [bar.buttons["arrow"]._edge, bar.buttons["cannon"]._edge])
	bar.versus("", "")
	check(bar.buttons["arrow"]._edge == 1.0, "설치 칸: 다음 적이 없으면 화살표가 없음")
	var fx: BattleFx = battle._fx
	Profile.set_setting("damage_numbers", true)
	for blow: Array in [[1.4, "element.hit_strong"], [0.5, "element.hit_clang"], [1.0, ""]]:
		fx._edge_wait = 0.0
		fx._shown_this_frame = 0
		var from := fx._next_text
		fx._on_monster_hit(battle._players[0].global_position + Vector3(4, 0, 0), 20.0, false, blow[0])
		var says := range(from, fx._next_text).map(func(i: int) -> String: return fx._texts[i % fx._texts.size()].text)
		check(says == (["20", T.t(blow[1])] if blow[1] != "" else ["20"]), "피해 숫자: 배수 %.1f 이면 %s" % [blow[0], says])
	get_tree().paused = false
	battle.queue_free()
	await get_tree().process_frame


## 가로 화면 스테이지 카드: 몬스터는 제 몸집 순서대로 같은 땅에 서고, 소개 판의 앞말과 값은 줄마다 같은 자리에서 시작한다
func test_wide_stage_card() -> void:
	var card := (load("res://game/app/pages/stage_brief.gd") as GDScript).new() as Control
	add_child(card)
	card.size = Vector2(396, 372)
	card.tall = true
	var tall := {}
	var astray: Array[String] = []
	for id: String in ["slime", "goblin", "orc_elite", "golem_boss", "bat"]:
		var foe: Dictionary = GameDB.get_monster(id)
		card.foe.texture = load("res://art/sprites/%s/frame_00.png" % id)
		card.foe_name.text = T.data("monster", id, "name", id)
		card.weak.of(foe)
		card.girth = float(foe.radius)
		card.flying = str(foe.hide) == "air"
		card.title.text = "x"
		card.display(0, true, null, Vector2.ONE * 0.5, 3, 5, null)
		await get_tree().process_frame
		var body: Rect2 = card._body
		tall[id] = sqrt(body.get_area())
		if body.intersects(card._plate) or not card._scene.grow(1).encloses(body) or (not card.flying and absf(body.end.y - card._ground) > 1.5):
			astray.append(id)
		var medal := card.weak.get_child(1) as Control
		if absf(card.weak.position.x - card._danger.position.x) > 1.0 or absf(card.weak.position.x + medal.position.x - card._danger.get_rect().end.x) > 4.0 or card.weak.get_combined_minimum_size().x > card._plate.size.x - 20.0:
			astray.append(id + " 줄")
	check(tall["bat"] < tall["slime"] and tall["slime"] < tall["goblin"] and tall["goblin"] < tall["orc_elite"] and tall["orc_elite"] < tall["golem_boss"],
			"스테이지 카드(가로): 작은 몬스터는 작게, 골렘은 크게 %s" % tall)
	check(astray.is_empty(), "스테이지 카드(가로): 같은 땅에 서고 소개 판과 겹치지 않으며 위협 · 약점이 한 줄로 맞는다 %s" % str(astray))
	check(card.weak.get_child_count() > 3, "스테이지 카드(가로): 약점은 그림 옆에 이름도 적는다")
	card.tall = false
	card.size = Vector2(680, 276)
	card.weak.of(GameDB.get_monster("golem_boss"))
	card.display(0, true, null, Vector2.ONE * 0.5, 3, 5, null)
	await get_tree().process_frame
	check(card.weak.get_child_count() == 3 and not card.foe.get_rect().intersects(card.weak.get_rect()) and not card.foe_name.get_rect().intersects(card._danger.get_rect()),
			"스테이지 카드(세로): 돌리면 이름 없는 메달로 돌아가고, 약점이 몬스터를 가리지 않는다")
	card.queue_free()
