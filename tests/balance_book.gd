## 밸런스 장부 (docs/BALANCE.md): 스테이지마다 몇 마리 · 체력 · 골드가 언제 나와 언제 닿는지 셈하고 규칙에 어긋난 곳을 찾는다.
## 셈은 게임의 스포너(interval_at · spawn_health)와 맵의 길을 그대로 부른다. 시험(tests/suites/balance.gd)과 보고서(tools/verify/balance_report.gd)가 같이 쓴다.
extends RefCounted

const TARGETS := "res://tests/balance_targets.json"
const WINDOW := 30.0
const DURATION := 300.0
const ROUTES := 16

var targets: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TARGETS))
var _rng := RandomNumberGenerator.new()


## 스테이지 한 판의 장부. hp · gold 는 5분 안에 닿는 부하의 것 (보스는 boss_hp, 닿지 못하는 것은 late)
func sheet(stage: String) -> Dictionary:
	var info: Dictionary = GameDB.stages[stage]
	var spawner := WaveSpawner.new()
	spawner._hp_scale = float(GameDB.bal("hp_scale_per_5min", 1.0))
	spawner.set_stage(float(info.hp_mul), float(info.rate_mul), GameDB.bal("story_pressure", {}), stage)
	var roads := _roads(stage)
	var windows := int(DURATION / WINDOW)
	var out := { "stage": stage, "code": GameDB.stage_code(stage), "face": GameDB.FROST.featured_role(stage, str(info.threat)),
			"count": 0, "gold": 0, "hp": 0.0, "boss_hp": 0.0, "late": 0.0, "hp_by": _zeros(windows), "gold_by": _zeros(windows), "hunt_by": _zeros(windows),
			"land_by": _zeros(windows), "kinds": {}, "rows": [] }
	for row: Dictionary in GameDB.stage_waves(stage):
		var def := GameDB.foe_def(stage, str(row.monster))
		var road: Vector2 = roads["main" if row.get("main_road", false) else str(row.gate)]
		var walk := (road.x + road.y) * 0.5 / float(def.move_speed)
		var line := { "start": row.start, "end": row.end, "monster": row.monster, "label": row.get("label", ""), "once": row.once,
				"n": 0, "hp": 0.0, "arrive": float(row.start) + walk }
		var at := float(row.start)
		while at < float(row.end):
			var n := int(row.count)
			var hp := float(def.max_hp) * spawner.spawn_health(str(row.monster), at) * float(row.get("hp", 1.0)) * n
			var slot := mini(windows - 1, int(at / WINDOW))
			line.n += n
			line.hp += hp
			if def.get("is_boss", false):
				out.boss_hp += hp
			elif at + walk < DURATION:
				out.hp += hp
				out.gold += int(def.gold) * n
				out.hp_by[slot] += hp
				out.gold_by[slot] += int(def.gold) * n
				out.land_by[mini(windows - 1, int((at + walk) / WINDOW))] += hp
				if str(def.target) == "player":
					out.hunt_by[slot] += float(def.damage) / float(def.attack_interval) * n
			else:
				out.late += hp
			if row.once:
				break
			at += spawner.interval_at(row, at)
		out.count += line.n
		var kind: Dictionary = out.kinds.get_or_add(str(row.monster), { "n": 0, "hp": 0.0 })
		kind.n += line.n
		kind.hp += line.hp
		out.rows.append(line)
	spawner.free()
	return out


## 규칙에 어긋난 곳 (빈 목록 = 통과). 숫자는 balance_targets.json, 뜻은 docs/BALANCE.md 「규칙」
func problems(sheets: Array) -> PackedStringArray:
	var out := PackedStringArray()
	var rule: Dictionary = targets.rules
	for i: int in sheets.size():
		var s: Dictionary = sheets[i]
		var goal: Dictionary = targets.stages[s.stage]
		if absf(s.hp / 1000.0 / float(goal.hp_k) - 1.0) > float(rule.hp_tolerance):
			out.append("예산 %s: 체력 합 %.1fk, 목표 %.1fk ±%d%%" % [s.code, s.hp / 1000.0, goal.hp_k, roundi(rule.hp_tolerance * 100)])
		if absf(s.gold / float(goal.gold) - 1.0) > float(rule.gold_tolerance):
			out.append("골드 %s: %d, 목표 %d ±%d%%" % [s.code, s.gold, goal.gold, roundi(rule.gold_tolerance * 100)])
		if s.gold_by[0] < float(rule.first_gold):
			out.append("첫 타워 %s: 처음 30초에 나오는 골드 %d < %d" % [s.code, s.gold_by[0], rule.first_gold])
		var bosses := 0
		for row: Dictionary in s.rows:
			bosses += int(GameDB.monsters[row.monster].get("is_boss", false))
			if (row.label != "" or row.once) and row.arrive > float(rule.arrive_by):
				out.append("도착 %s: %d초 %s 은 %d초에야 닿는다 (한계 %d초)" % [s.code, row.start, row.monster, row.arrive, rule.arrive_by])
		var due := int(int(GameDB.stages[s.stage].order) >= int(rule.first_boss))
		if bosses != due:
			out.append("보스 %s: %d마리 (%d번째 스테이지부터 한 판에 하나, 그 앞은 정예가 끝을 맡는다)" % [s.code, bosses, int(rule.first_boss)])
		for k: int in range(int(rule.spike_from_window), s.hp_by.size()):
			if s.hp_by[k] > maxf(float(rule.spike_floor), s.hp_by[k - 1]) * float(rule.spike):
				out.append("급증 %s: %d초 구간 체력 %.1fk 가 앞 구간 %.1fk 의 %.1f배를 넘는다" % [s.code, k * WINDOW, s.hp_by[k] / 1000.0, s.hp_by[k - 1] / 1000.0, rule.spike])
		for k: int in (rule.hunt_max as Array).size():
			if s.hunt_by[k] > float(rule.hunt_max[k]) * float(goal.get("hunt", 1.0)):
				out.append("추격 %s: %d초 구간 추격자 화력 %.0f > %.0f" % [s.code, k * WINDOW, s.hunt_by[k], float(rule.hunt_max[k]) * float(goal.get("hunt", 1.0))])
		if i > 0 and differ(s, sheets[i - 1]) < float(rule.differ):
			out.append("개성 %s: 앞 스테이지와 구성이 %d%% 만 다르다 (%d%% 이상)" % [s.code, roundi(differ(s, sheets[i - 1]) * 100), roundi(rule.differ * 100)])
		out.append_array(_climb(s, sheets))
		if _lead(s, sheets) < float(rule.face_lead):
			out.append("주인공 %s: %s 의 몫이 장 평균의 %.2f배 (%.1f배 이상)" % [s.code, s.face, _lead(s, sheets), rule.face_lead])
	return out


## 앞 장의 같은 번호 판보다 약해진 곳: 가장 센 정예 한 마리는 모든 장이, 보스는 rules.boss_climb_from 번째 장부터 앞 장보다 단단하다.
## 마지막 결전의 보스(8 ~ 10)는 그 장 안에서도 뒤로 갈수록 단단하다. (3장의 정예가 2장의 셋째 몫, 3-10 의 보스가 2-10 의 절반이던 것을 총량 규칙은 못 잡았다)
func _climb(s: Dictionary, sheets: Array) -> PackedStringArray:
	var out := PackedStringArray()
	var info: Dictionary = GameDB.stages[s.stage]
	var chapters := GameDB.chapter_ids()
	var at := chapters.find(str(info.chapter))
	var late := at + 1 >= int(targets.rules.boss_climb_from)
	for other: Dictionary in sheets:
		var past: Dictionary = GameDB.stages[other.stage]
		var back := at - chapters.find(str(past.chapter))
		if back == 1 and int(past.order) == int(info.order):
			for flag: String in ["is_elite", "is_boss"] if late else ["is_elite"]:
				if toughest(s, flag) <= toughest(other, flag) and toughest(other, flag) > 0.0:
					out.append("오름 %s: 가장 센 %s 의 체력 %.1fk 가 %s 의 %.1fk 보다 낮다" % [s.code, "정예" if flag == "is_elite" else "보스", toughest(s, flag) / 1000.0, other.code, toughest(other, flag) / 1000.0])
			if late:
				for part: Array in [["평균", 0], ["3:30 뒤", 7]]:
					var mine := _pace(s, part[1])
					var theirs := _pace(other, part[1])
					if mine <= theirs:
						out.append("오름 %s: %s에 필요한 초당 피해 %.0f 이 %s 의 %.0f 보다 낮다" % [s.code, part[0], mine, other.code, theirs])
		elif back == 0 and late and int(past.order) == int(info.order) - 1 and int(past.order) > int(targets.rules.first_boss) and toughest(s, "is_boss") <= toughest(other, "is_boss"):
			out.append("오름 %s: 보스의 체력 %.1fk 가 앞 판의 %.1fk 보다 낮다" % [s.code, toughest(s, "is_boss") / 1000.0, toughest(other, "is_boss") / 1000.0])
	return out


## 그 칸(30초)부터 끝까지 수호석에 닿는 체력을 초당으로 (DPS 장부의 「필요 DPS」 와 같은 셈)
static func _pace(s: Dictionary, from: int) -> float:
	var part: Array = (s.land_by as Array).slice(from)
	return part.reduce(func(sum: float, hp: float) -> float: return sum + hp, 0.0) / (part.size() * WINDOW)


## 그 판에서 가장 단단한 정예(is_elite) · 보스(is_boss) 한 마리의 체력. 없으면 0
static func toughest(s: Dictionary, flag: String) -> float:
	var top := 0.0
	for row: Dictionary in s.rows:
		if GameDB.monsters[row.monster].get(flag, false):
			top = maxf(top, float(row.hp) / maxi(1, int(row.n)))
	return top


## 두 판의 구성이 다른 정도 0 ~ 1 (종마다 체력 몫의 차이 합 ÷ 2). 2장은 역할이 같아도 종이 다르면 다른 마물이다
static func differ(a: Dictionary, b: Dictionary) -> float:
	var left := _shares(a)
	var right := _shares(b)
	var sum := 0.0
	for id: String in left:
		sum += absf(left[id] - right.get(id, 0.0))
	for id: String in right:
		if not left.has(id):
			sum += right[id]
	return sum * 0.5


static func _shares(s: Dictionary) -> Dictionary:
	var out := {}
	for id: String in s.kinds:
		out[GameDB.FROST.look(s.stage, id)] = _share(s, id)
	return out


static func _share(s: Dictionary, id: String) -> float:
	return (s.kinds[id].hp if s.kinds.has(id) else 0.0) / maxf(1.0, s.hp + s.boss_hp + s.late)


## 주인공 마물(지도에 얼굴이 나오는 마물)의 체력 몫이 같은 장 평균의 몇 배인가
static func _lead(s: Dictionary, sheets: Array) -> float:
	var chapter := str(GameDB.stages[s.stage].chapter)
	var sum := 0.0
	var n := 0
	for other: Dictionary in sheets:
		if str(GameDB.stages[other.stage].chapter) == chapter:
			sum += _share(other, s.face)
			n += 1
	return _share(s, s.face) / maxf(0.001, sum / maxi(1, n))


static func _zeros(n: int) -> Array:
	var out := []
	out.resize(n)
	out.fill(0.0)
	return out


## 관문 열쇠마다 수호석까지의 길이 (가장 짧은, 가장 긴). all · random 은 일반 관문 전부, main 은 보스의 큰길
func _roads(stage: String) -> Dictionary:
	var layout := GameDB.layout_for_stage(stage, true)
	_rng.seed = 77
	var out := {}
	var common := Vector2(INF, 0)
	for gate: String in layout.gates:
		var span := Vector2(INF, 0)
		for k: int in ROUTES:
			var length := _length(layout.march(gate, _rng, 0.0))
			span = Vector2(minf(span.x, length), maxf(span.y, length))
		out[gate] = span
		if layout.gates[gate]["common"]:
			common = Vector2(minf(common.x, span.x), maxf(common.y, span.y))
	out[MapLayout.GATE_ALL] = common
	out[MapLayout.GATE_RANDOM] = common
	var main := _length(layout.march("south", _rng, 0.0, true))
	out["main"] = Vector2(main, main)
	return out


static func _length(path: PackedVector2Array) -> float:
	var sum := 0.0
	for i: int in range(1, path.size()):
		sum += path[i].distance_to(path[i - 1])
	return sum
