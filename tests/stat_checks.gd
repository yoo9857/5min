## 용사 능력치 합치기 (HeroWeapons.combine · HeroLoadout): 최종 = (기본 + 덧셈 합) × 곱셈 곱.
## 붙는 순서와 상관없는지, 화면(HeroLoadout.stats)과 전투 용사(SkillRunner.equip 뒤 Player.stats)가 모든 용사 · 여러 무기 · 강화 단계에서 같은지,
## 투사체 · 관통이 정수인지, 강화가 오를수록 공격력이 줄지 않는지.
extends RefCounted

const LEVELS := [[0, 0], [4, 3], [10, 10]]
const SkillText := preload("res://game/app/pages/collection_skill.gd")


func run(check: Callable, root: Node) -> void:
	_order(check)
	await _battle_matches_screen(check, root)
	_levels_grow(check)
	_resonance(check, root)
	_passive_resonance(check, root)


func _order(check: Callable) -> void:
	var base := HeroWeapons.base_stats({"attack": {"damage": 10.0, "range": 4.0}})
	var mods: Array[Dictionary] = [
		{ "stat": "damage", "op": "mul", "value": 1.3 }, { "stat": "damage", "op": "add", "value": 5.0 },
		{ "stat": "damage", "op": "mul", "value": 1.2 }, { "stat": "pierce", "op": "add", "value": 1.4 },
	]
	var a := HeroWeapons.combine(base, mods)
	var flipped := mods.duplicate()
	flipped.reverse()
	var b := HeroWeapons.combine(base, flipped)
	check.call(is_equal_approx(float(a["damage"]), (10.0 + 5.0) * 1.3 * 1.2) and is_equal_approx(float(a["damage"]), float(b["damage"])),
			"능력치: (기본 + 덧셈) × 곱셈, 순서를 뒤집어도 같다 (%.2f · %.2f)" % [a["damage"], b["damage"]])
	check.call(float(a["pierce"]) == 1.0 and float(a["projectile_count"]) == 1.0, "능력치: 관통 · 투사체는 정수")


## 강화 단계만 바꾸고 세이브 파일은 쓰지 않는다 (조합이 수백 가지라 매번 저장하면 시험 시간의 절반이 디스크 쓰기다)
func _set_level(pool: String, item: String, value: int) -> void:
	Profile._enhance_book("levels", pool)[item] = value


## 무기마다 보정이 다른 것(곱 · 덧 · 투사체 · 관통 · 간격)을 골라 모든 용사에게 끼워 본다
func _battle_matches_screen(check: Callable, root: Node) -> void:
	var weapons: Array[String] = []
	for id: String in GameDB.weapons:
		var mods := str((GameDB.weapons[id] as Dictionary).get("mods", ""))
		if mods != "" and weapons.size() < 8:
			weapons.append(id)
	var saved := {}
	var worst := ""
	var tried := 0
	for cid: String in GameDB.classes:
		saved[cid] = Profile.enhance_level("character", cid)
	for wid: String in weapons:
		saved["w:" + wid] = Profile.enhance_level("weapon", wid)
	for cid: String in GameDB.classes:
		for wid: String in weapons:
			for lv: Array in LEVELS:
				_set_level("character", cid, int(lv[0]))
				_set_level("weapon", wid, int(lv[1]))
				var want := HeroLoadout.stats(cid, wid)
				var player := Player.new()
				root.add_child(player)
				player.setup(cid, GameDB.get_class_def(cid), null, Rect2(-10, -10, 20, 20), 0.0)
				var runner := SkillRunner.equip(player, cid, wid)
				tried += 1
				for stat: String in want:
					if absf(float(want[stat]) - float(player.stats[stat])) > 0.001 and worst == "":
						worst = "%s+%d · %s+%d %s 화면 %.3f 전투 %.3f" % [cid, lv[0], wid, lv[1], stat, want[stat], player.stats[stat]]
				runner.free()
				player.free()
	for cid: String in GameDB.classes:
		_set_level("character", cid, int(saved[cid]))
	for wid: String in weapons:
		_set_level("weapon", wid, int(saved["w:" + wid]))
	check.call(worst == "" and tried > 0, "능력치: 화면 = 전투 (용사 %d × 무기 %d × 강화 %d = %d 조합) %s" % [GameDB.classes.size(), weapons.size(), LEVELS.size(), tried, worst])


func _levels_grow(check: Callable) -> void:
	var shrink := ""
	for cid: String in GameDB.classes:
		var wid := GameDB.starter_weapon(cid)
		var keep := Profile.enhance_level("character", cid)
		var last := 0.0
		for lv: int in 11:
			_set_level("character", cid, lv)
			var dmg := float(HeroLoadout.stats(cid, wid)["damage"])
			if dmg + 0.0001 < last and shrink == "":
				shrink = "%s +%d" % [cid, lv]
			last = dmg
		_set_level("character", cid, keep)
	check.call(shrink == "", "능력치: 용사 강화가 오를수록 공격력이 줄지 않는다 %s" % shrink)


## 공명 스킬: 모든 용사 × 모든 무기에서, 전투(SkillRunner)가 합친 강화 단계 = 둘 중 높은 쪽이고
## 화면 글자(SkillText, 상세 판이 높은 쪽 단계로 넘긴다)의 위력 % 가 전투 위력(값 × 강화 배율 × power)과 같은지
func _resonance(check: Callable, root: Node) -> void:
	var twin: Dictionary = GameDB.bal("hero_skills.resonance", {})
	var power := float(twin.get("power", 1.0))
	var bad := ""
	var pairs := 0
	for lv: Array in [[4, 2], [3, 9]]:
		for cid: String in GameDB.classes:
			for wid: String in GameDB.weapons:
				var hero := HeroSkills.of(GameDB.classes[cid], int(lv[0]))
				var arm := HeroSkills.of(GameDB.weapons[wid], int(lv[1]))
				var shared := HeroSkills.shared(hero, arm)
				if not shared.values().has(true):
					continue
				var all: Array[Dictionary] = []
				all.append_array(hero)
				for s: Dictionary in arm:
					var w := s.duplicate()
					w["from"] = "weapon"
					all.append(w)
				var player := Player.new()
				root.add_child(player)
				player.setup(cid, GameDB.get_class_def(cid), null, Rect2(-10, -10, 20, 20), 0.0)
				var runner := SkillRunner.new()
				runner.setup(player, all)
				for id: String in runner.skill_ids():
					if not runner.is_resonant(id):
						continue
					pairs += 1
					var want := maxi(int(lv[0]), int(lv[1]))
					var def: Dictionary = GameDB.skills[id]
					var level := runner.run_level(id)
					var battle := float(def["value"]) * HeroSkills.scale(def, level) * power
					var shown := { "id": id, "def": def, "level": want }
					var text: String = SkillText.lines(shown, twin)[1]
					var effect := str(def["effect"])
					var expect := String.num(battle * 100.0, 2).trim_suffix(".0") + "%" if effect in ["nova", "strike", "heal"] else ""
					if (level != want or (expect != "" and not text.contains(expect))) and bad == "":
						bad = "%s+%d · %s+%d %s 전투 단계 %d · 화면 '%s' (전투 %s)" % [cid, lv[0], wid, lv[1], id, level, text, expect]
				runner.free()
				player.free()
	check.call(bad == "" and pairs > 0, "공명: 모든 용사 × 무기에서 화면 %% = 전투 (높은 강화 단계, %d 쌍) %s" % [pairs, bad])


## 패시브 공명: 마법사(갈래 사격) + 겁화의 핵(갈래 사격) = 투사체 +1 (두 번 겹쳐 +2 가 아니다) + 공명 보너스(공격력 ×1.12),
## 다른 패시브 무기면 각자 붙는다. 새 능력치: 받는 피해 감소 · 스킬 충전 · 치명타가 전투에서 실제로 먹는지
func _passive_resonance(check: Callable, root: Node) -> void:
	var keep_h := Profile.enhance_level("character", "mage")
	var keep_w := Profile.enhance_level("weapon", "inferno_core")
	Profile.set_enhance_level("character", "mage", 0)
	Profile.set_enhance_level("weapon", "inferno_core", 0)
	var base := HeroWeapons.base_stats(GameDB.classes["mage"])
	var both := HeroLoadout.stats("mage", "inferno_core")
	var bonus := float(HeroSkills.resonance_bonus(GameDB.skills["multishot"])[0]["value"])
	var forge := float(HeroWeapons.combine({ "damage": 1.0, "attack_interval": 1.0, "projectile_count": 1.0, "pierce": 0.0, "move_speed": 1.0, "crit_chance": 0.0, "guard": 0.0, "skill_rate": 1.0 }, HeroWeapons.mods(GameDB.weapons["inferno_core"]))["damage"])
	var want_damage := float(base["damage"]) * forge * bonus
	check.call(float(both["projectile_count"]) == float(base["projectile_count"]) + 1.0 + 1.0 and is_equal_approx(float(both["damage"]), want_damage),
			"패시브 공명: 마법사 + 겁화의 핵 = 무기 +1 · 갈래 사격 한 번 +1 (투사체 %d), 공격력 × 무기 %.2f × 보너스 %.2f = %.1f" % [both["projectile_count"], forge, bonus, both["damage"]])
	Profile.set_enhance_level("character", "mage", keep_h)
	Profile.set_enhance_level("weapon", "inferno_core", keep_w)
	var player := Player.new()
	root.add_child(player)
	player.setup("knight", GameDB.get_class_def("knight"), null, Rect2(-10, -10, 20, 20), 0.0)
	player.apply_modifier("guard", "add", 0.25)
	var hp := player.hp
	player.take_damage(40.0)
	check.call(is_equal_approx(hp - player.hp, 30.0), "패시브 공명 보너스: 받는 피해 감소 25%% → 40 맞으면 30 (%.1f)" % (hp - player.hp))
	var meteor: Dictionary = GameDB.skills["meteor"]
	var plain := SkillRunner.new()
	plain.setup(player, [{ "id": "meteor", "def": meteor, "level": 0, "open": true }])
	plain.advance(1.0)
	var slow_left := float(plain.timers()[0][1])
	player.apply_modifier("skill_rate", "mul", 2.0)
	var fast := SkillRunner.new()
	fast.setup(player, [{ "id": "meteor", "def": meteor, "level": 0, "open": true }])
	fast.advance(1.0)
	var fast_left := float(fast.timers()[0][1])
	check.call(is_equal_approx(slow_left - fast_left, 1.0), "패시브 공명 보너스: 스킬 충전 2배 → 1초에 2초만큼 찬다 (남은 %.1f → %.1f)" % [slow_left, fast_left])
	plain.free()
	fast.free()
	player.free()
	var shot := Projectile.new()
	shot.damage = 10.0
	shot.crit_chance = 1.0
	var crit := shot.roll_hit()
	shot.crit_chance = 0.0
	var normal := shot.roll_hit()
	check.call(is_equal_approx(crit.x, 10.0 * float(GameDB.bal("hero_crit.mult", 1.8))) and crit.y > 0.0 and is_equal_approx(normal.x, 10.0) and normal.y == 0.0,
			"패시브 공명 보너스: 치명타 확률 100%% → 피해 × %.1f, 0%% → 그대로" % float(GameDB.bal("hero_crit.mult", 1.8)))
	shot.free()

