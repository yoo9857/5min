## 피해 공식 한곳 (docs/BALANCE.md 「피해 공식」): 능력치만 보고 초당 피해(DPS)를 셈한다. 노드를 모르는 순수 계산이라 스테이지가 늘어도 바로 나온다.
##   한 번의 피해 = 공격력 × 치명타 기댓값 × 속성 배수 × 장갑 배수
##   치명타 기댓값 = 1 + 확률 × (배율 − 1)
##   용사 공격력 = (기본 + 덧셈 합) × 곱셈 곱 (HeroWeapons.combine)
## 게임과 같은지는 suites/elements.gd 가 진짜 타워 · 용사를 60초 싸우게 해 견준다.
extends RefCounted

const SPAN := 60.0


static func crit(chance: float, mult: float) -> float:
	return 1.0 + chance * (mult - 1.0)


## 타워가 sec 초 동안 주는 피해. foe = 마물 정의({} = 상성 없음), crowd = 폭발 · 연쇄가 다 닿게 뭉쳐 선 마릿수
## 레이저는 같은 적을 때릴수록 1 + ramp × 맞힌 수 (상한 beam_max_mult) — 첫 표적만. 폭발은 splash_ratio, 한 번 쏠 때 한 적에 한 번
static func tower_damage(def: Dictionary, stats: Dictionary, foe := {}, crowd := 1, sec := SPAN) -> float:
	var hit := float(stats["damage"]) * crit(float(stats["crit_chance"]), float(stats["crit_mult"]))
	if not foe.is_empty():
		hit *= Affinity.edge(str(def.get("element", "")), Affinity.tower_strike(def), foe)
	var shots := int((sec - 0.0001) / float(stats["interval"])) + 1
	var main := float(shots)
	if str(stats["attack"]) == "beam":
		main = 0.0
		for n: int in shots:
			main += minf(1.0 + float(stats["ramp"]) * n, float(stats["beam_max_mult"]))
	var limit := 1 + int(stats["extra_targets"])
	var beside := mini(limit, crowd) - 1
	var blown := 0
	if float(stats["splash"]) > 0.0 and crowd > 1:
		blown = crowd - 1 if limit == 1 else crowd
	return hit * (main + shots * (beside + float(stats["splash_ratio"]) * blown))


static func tower(def: Dictionary, stats: Dictionary, foe := {}, crowd := 1) -> float:
	return tower_damage(def, stats, foe, crowd) / SPAN


## 용사의 스킬 목록과 능력치 (HeroLoadout 과 같은 합치기, 강화 단계만 세이브 대신 받는다)
static func loadout(class_id: String, weapon_id: String, hero_level: int, weapon_level: int) -> Dictionary:
	var skills := HeroSkills.of(GameDB.classes[class_id], hero_level)
	for s: Dictionary in HeroSkills.of(GameDB.weapons[weapon_id], weapon_level):
		s["from"] = "weapon"
		skills.append(s)
	var mods := HeroWeapons.mods(GameDB.weapons[weapon_id])
	mods.append_array(HeroSkills.level_mods("character", hero_level))
	mods.append_array(HeroSkills.level_mods("weapon", weapon_level, Enhance.rarity("weapon", weapon_id)))
	mods.append_array(HeroSkills.passive_set(skills))
	return { "stats": HeroWeapons.combine(HeroWeapons.base_stats(GameDB.classes[class_id]), mods), "skills": skills }


## crowd = 뭉쳐 선 마릿수: 기본 공격은 투사체 수 × (1 + 관통)마리까지, 기술은 모두에게 닿는다고 본 위쪽 끝값
## 용사가 적 하나에게 주는 초당 피해 { basic: 기본 공격, <기술 id>: … }. 체력이 낮을 때만 터지는 기술은 뺀다.
## 기술 피해 = 공격력 × value × (1 + per_level × 강화) × 공명 power × 속성 배수. 치명타는 기본 공격과 둘레 사격에만 붙는다.
## 둘레 사격은 한 적에 많아야 한 발이고 맞을 확률이 거리에 달려 있어 at 칸 떨어진 적으로 어림한다
static func hero(class_id: String, weapon_id: String, hero_level: int, weapon_level: int, foe := {}, crowd := 1, at := 2.0) -> Dictionary:
	var kit := loadout(class_id, weapon_id, hero_level, weapon_level)
	var stats: Dictionary = kit["stats"]
	var tempo := float(stats["skill_rate"])
	var runs := {}
	for s: Dictionary in kit["skills"]:
		if str(s["def"]["kind"]) != "auto" or not bool(s["open"]):
			continue
		var again: bool = runs.has(s["id"])
		runs[s["id"]] = { "def": s["def"], "level": maxi(int(s["level"]), int(runs[s["id"]]["level"]) if again else 0),
				"power": HeroSkills.power_of(s["def"], str(s.get("from", "character")), again) }
	var interval := float(stats["attack_interval"])
	var rate := 1.0 / interval
	var calm := rate
	var cry := ""
	for id: String in runs:
		var def: Dictionary = runs[id]["def"]
		if def["effect"] == "frenzy" and def["trigger"] == "cooldown":
			var quick := clampf(1.0 - float(def["value"]) * HeroSkills.scale(def, int(runs[id]["level"])), 0.2, 1.0)
			var share := minf(1.0, float(def["duration"]) * float(runs[id]["power"]) * tempo / float(def["every"]))
			cry = id
			rate = (1.0 - share) / interval + share / maxf(0.08, interval * quick)
	var blow := float(stats["damage"]) * crit(float(stats["crit_chance"]), float(GameDB.bal("hero_crit.mult", 1.8)))
	var out := { "basic": blow * rate * minf(crowd, float(stats["projectile_count"]) * (1.0 + float(stats["pierce"]))) * (Affinity.edge("", Affinity.hero_strike(class_id), foe) if not foe.is_empty() else 1.0) }
	# 광폭으로 더 때린 몫은 기본 공격이 아니라 그 기술의 것으로 적는다 (합은 같다)
	if cry != "":
		out[cry] = float(out["basic"]) * (1.0 - calm / rate)
		out["basic"] = float(out["basic"]) * calm / rate
	for id: String in runs:
		var def: Dictionary = runs[id]["def"]
		if not str(def["effect"]) in ["nova", "strike", "volley"] or def["trigger"] == "low_hp":
			continue
		var per_sec := tempo / float(def["every"])
		if def["trigger"] == "attacks":
			per_sec = rate / ceilf((float(def["every"]) - 0.5) / tempo - 0.001)
		var edge := Affinity.edge(Affinity.skill_element(id), "", foe) if not foe.is_empty() else 1.0
		var force := float(def["value"]) * HeroSkills.scale(def, int(runs[id]["level"])) * float(runs[id]["power"])
		if def["effect"] == "volley":
			var reach := 0.25 + float(foe.get("radius", 0.5))
			out[id] = crowd * blow * edge * per_sec * minf(1.0, roundf(force) * asin(minf(1.0, reach / at)) / PI)
		else:
			out[id] = crowd * float(stats["damage"]) * force * edge * per_sec
	return out


static func total(parts: Dictionary) -> float:
	return parts.values().reduce(func(a: float, b: float) -> float: return a + b, 0.0)


## 여러 마물을 차례로 잡을 때의 배수. 걸리는 시간은 체력 ÷ 배수의 합이라 산술 평균이 아니라 조화 평균이다 (산술로 내면 늘 후하게 나온다)
static func edge_over(element: String, strike: String, stage: String, weights: Dictionary) -> float:
	var hp := 0.0
	var spent := 0.0
	for role: String in weights:
		hp += float(weights[role])
		spent += float(weights[role]) / Affinity.edge(element, strike, GameDB.foe_def(stage, role))
	return hp / maxf(0.001, spent)
