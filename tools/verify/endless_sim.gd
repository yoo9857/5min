## godot --headless --fixed-fps 30 --path . res://tools/verify/endless_sim.tscn -- 1 40 mage/endless/4/skull_staff/wise [skill=smart] [parts=thunder_volley,lionheart,daybreak] [endless.hp_growth=1.2 …]
## 무한 모드를 기준 선수(survival.gd)가 끝날 때까지 싸우고 고리마다 장부를 적는다. 값은 씨앗 · 상한 고리 · 선수, 그 뒤는 키=값. 사람은 python tools/balance.py endless 로 본다 (docs/BALANCE.md 「무한 모드」)
## 규칙 하나만 떼어 볼 때: only=cannon (그 타워만 짓는다) · scars=quick:2 (변이를 새긴 채 시작) · rifts=skip (틈을 모른 척한다)
## 점이 있는 키는 balance.json 의 값을 그 판에서만 바꾼다. 표를 건드리지 않고 곡선을 견줄 때 쓴다.
## 이야기 판과 다른 점: 자리가 있는 만큼 가까운 데부터 짓고, 회복 타워는 수호석에 닿는 자리에만 세우고, 타워는 지금 전장에 있는 마물을 보고 고르고,
## 보급 카드는 기다리지 않고 고른다 (HUD 의 자동 선택과 같은 첫 카드). 시공의 틈이 열리면 그 곁에 몇 채를 짓고 문지기를 친다. 틈의 순서는 씨앗이 정한다.
## skill=smart 는 솜씨 좋은 사람: 지은 타워에 가장 이로운 카드를 고르고, 특별 타워 자리에는 셋 가운데 지금 가장 잘 통하는 것을 짓고, 땅이 갈라질 때부터 틈으로 간다.
## 재 보고 뺀 요령(더 일찍 끝났다): 회복 타워를 더 세우기 · 틈에 레이저만 짓기 · 특별 타워 위주로 짓기 (docs/BALANCE_LOG.md 2026-12-24)
## parts = 특별 타워 1 · 2 · 3 의 조합 (part_sets.csv). 없으면 처음부터 가진 부품 그대로 하나만 쓴다.
extends "res://tools/verify/survival.gd"

const Dps := preload("res://tests/dps_book.gd")
const SITES := 240
## 화력을 셈할 때 폭발 · 연쇄가 닿는 마릿수, 전장을 들여다보는 간격(초)
const CROWD := 3
const LOOK_SEC := 1.0
## 물리 틱 (게임은 60). 걸음 · 타격은 초로 셈하므로 고리마다 번 골드가 1% 안에서 같고 두 배 빠르다
const TICKS := 30
## 틈 하나의 곁(칸)에 짓는 타워 수
const RIFT_NEAR := 7.0
const RIFT_TOWERS := 4
## 용사의 체력이 앞의 몫 아래로 내려가면 틈을 두고 수호석 곁(회복 타워)으로 물러나 뒤의 몫까지 채운다. 짓기는 이어 간다
const SHAKEN := Vector2(0.55, 0.9)
## 못 닿은 자리를 빼 두는 초, 그동안 멀다고 치는 거리
const BLOCKED_SEC := 12.0
const FAR := 1000.0
## 회복 타워에 남겨 두는 수호석 곁 자리
const NESTS := 3
## 회복 · 둔화 · 사거리 카드의 값어치를 피해로 바꾸는 어림 (skill=smart 만 쓴다)
const HEAL_WORTH := 5.0
const SLOW_WORTH := 30.0
var cap := 40
var smart := false
var recipes := PackedStringArray()
var only := ""
var scars := {}
var brave := true
var row: Dictionary
var next_look := 0.0
var began_hp := 0.0
var clock := 0
var field: Array[Monster] = []
var shaken := false
var nests: Array[Vector2] = []
var nest := Vector2.INF
var blocked: Dictionary[Vector2, float] = {}
## 나온 보스마다 { id, ring, hp, born, dead(-1 = 못 잡음), lost(살아 있는 동안 깎인 수호석) }
var bosses: Dictionary = {}
## 열린 틈마다 { id, ring, keeper, hp(문지기의 체력 ÷ 방어 뒤 남는 피해 몫), done(깎은 몫 0 ~ 1), sec(문지기와 싸운 초), sealed(게임이 알린 결과), gate }
var breaches: Dictionary = {}
## 싸우는 타워마다 지금 전장에 통하는 배수
var edges: Dictionary = {}


func _ready() -> void:
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://endless_qa.json")
	var args := OS.get_cmdline_user_args()
	var spec := args[2].split("/") if args.size() > 2 else PackedStringArray()
	if spec.size() != 5 or not GameDB.classes.has(spec[0]) or (spec[3] != "" and not GameDB.weapons.has(spec[3])):
		get_tree().quit(2)
		return
	trial = int(args[0])
	cap = int(args[1])
	wise = spec[4] == "wise"
	for pair: String in args.slice(3):
		var key := pair.get_slice("=", 0)
		var value := pair.trim_prefix(key + "=")
		if key == "skill":
			smart = value == "smart"
		elif key == "only":
			only = value
		elif key == "scars":
			for one: String in value.split(","):
				scars[one.get_slice(":", 0)] = int(one.get_slice(":", 1))
		elif key == "rifts":
			brave = value != "skip"
		elif key == "parts":
			recipes = value.split(",")
		elif not _tune(key, JSON.parse_string(value)):
			push_error("balance.json 에 없는 값: " + pair)
			get_tree().quit(2)
			return
	get_tree().node_added.connect(_watch)
	get_tree().process_frame.connect(_pick)
	Events.monster_attacked.connect(_attack)
	Events.player_hurt.connect(_hurt)
	Events.circle_hp_changed.connect(_stone)
	Events.boss_hp_changed.connect(_boss)
	Events.battle_ended.connect(_finish)
	await _run(spec[0], spec[1], int(spec[2]), spec[3], true)
	get_tree().quit()


func _tune(path: String, value: Variant) -> bool:
	var keys := path.split(".")
	var node: Dictionary = GameDB.balance
	for key: String in keys.slice(0, -1):
		if not node.get(key) is Dictionary:
			return false
		node = node[key]
	if not node.has(keys[-1]) or value == null:
		return false
	node[keys[-1]] = value
	return true


func _outfit() -> void:
	Profile.unlock_all = true
	for i: int in recipes.size():
		for made: Dictionary in GameDB.part_sets:
			if made["id"] == recipes[i]:
				Profile.equip_tower(GameDB.hero_towers.keys()[i], { "base": "base_oak", "body": made["body"], "weapon": made["weapon"], "rune": "rune_chain" })


func _ticket(_stage_name: String) -> Dictionary:
	return { "mode": EndlessPlan.MODE }


func _room() -> int:
	return SITES


## 마물에 막혀 못 닿은 자리는 잠깐 빼고 가까운 다른 자리로 (번호 순서대로 넘어가면 전장 끝까지 헤맨다)
func _other_site() -> int:
	blocked[sites[cursor]] = battle.elapsed + BLOCKED_SEC
	return _site()


func _open_site(i: int) -> bool:
	return float(blocked.get(sites[i], 0.0)) <= battle.elapsed


## 용사와 지킬 곳(열린 틈, 없으면 수호석)에 두루 가까운 자리
func _site() -> int:
	var me := Vector2(hero.position.x, hero.position.z)
	var guard := _post()
	var best := 0
	var least := INF
	for i: int in sites.size():
		var far := sites[i].distance_to(me) + sites[i].distance_to(guard) + (0.0 if _open_site(i) else FAR)
		if far < least:
			least = far
			best = i
	return best


func _post() -> Vector2:
	var rift := _rift()
	return Vector2.ZERO if rift.is_empty() else _mouth(rift)


func _may_build() -> bool:
	var share: float = hero.hp / hero.stats.max_hp
	shaken = share < SHAKEN.x or (shaken and share < SHAKEN.y)
	var rift := _rift()
	if rift.is_empty():
		return true
	var mouth := _mouth(rift)
	return battle._towers.filter(func(t: Tower) -> bool: return Vector2(t.position.x, t.position.z).distance_to(mouth) < RIFT_NEAR and float(t.stats.damage) > 0.0).size() < RIFT_TOWERS


## 지금 상대할 틈 (없으면 빈 사전)
func _rift() -> Dictionary:
	if brave and not shaken:
		for rift: Dictionary in battle.night.rifts:
			if rift.phase == NightWatch.Phase.OPEN or (smart and rift.phase == NightWatch.Phase.OMEN):
				return rift
	return {}


## 문지기가 서 있는 (설) 자리
func _mouth(rift: Dictionary) -> Vector2:
	var keeper: Variant = rift.keeper
	if keeper != null and is_instance_valid(keeper):
		return Vector2((keeper as Monster).position.x, (keeper as Monster).position.z)
	return battle._layout.gate_position(rift.gate) + Vector2(NightWatch.GUARD_AT.x, NightWatch.GUARD_AT.z)


## 틈을 지키는 문지기는 용사를 친다. 사거리가 되는 만큼 더 떨어진다
func _fear(m: Monster) -> float:
	return minf(4.2, float(hero.stats.attack_range) * 0.8) if m.guarding() else super(m)


## 다쳤으면 수호석 둘레를 돌고, 틈이 열렸으면 문지기를 사거리에 두고 수호석 쪽에 선다
func _errand(goal: Vector2) -> Vector2:
	if shaken:
		return Vector2.from_angle(battle.elapsed * 0.79) * 3.4
	var rift := _rift()
	if rift.is_empty():
		return goal
	var mouth := _mouth(rift)
	return mouth.move_toward(Vector2.ZERO, hero.stats.attack_range * 0.8)


func _patience() -> float:
	return 3.0 + sites[cursor].distance_to(Vector2(hero.position.x, hero.position.z)) / 3.0


## 회복 차례면 남겨 둔 자리로, 자리가 떨어졌으면 그다음 차례의 타워로
func _wanted() -> String:
	var id := super()
	if smart and id == "guardian":
		id = _best_special()
	if only != "" and id in FIGHTERS:
		id = only
	var bound := sites.has(nest)
	if id == "heal" and not bound:
		if nests.is_empty():
			return plan[(index + 1) % plan.size()]
		nest = nests.pop_front()
		sites.append(nest)
		cursor = sites.size() - 1
		goal_since = 0.0
	elif id != "heal" and bound:
		sites.erase(nest)
		nests.push_front(nest)
		cursor = _site()
		goal_since = 0.0
	if id == "heal":
		cursor = sites.find(nest)
	return id


func _best_special() -> String:
	var best: String = battle._hero_defs.keys()[index % battle._hero_defs.size()]
	for other: String in battle._hero_defs:
		if float(edges.get(other, 0.0)) > float(edges.get(best, 0.0)):
			best = other
	return best


## 설치 칸의 화살표는 다음 고리의 주된 적 하나만 본다. 여기서는 전장에 보이는 것 모두로 고른다
func _next_foe() -> Dictionary:
	return edges


func _edge(id: String, _foe: Dictionary) -> float:
	return edges[id]


func _field_edge(id: String) -> float:
	var def: Dictionary = GameDB.towers.get(id, battle._hero_defs.get(id, {}))
	var left := 0.0
	var spent := 0.0
	for m: Monster in field:
		if is_instance_valid(m) and m.is_alive():
			left += m.hp
			spent += m.hp / m.match_up(str(def.get("element", "")), Affinity.tower_strike(def))
	return left / spent if spent > 0.0 else 1.0


func _damage(source: Node, monster: String, applied: float, rolled: float) -> void:
	super(source, monster, applied, rolled)
	if not active or row.is_empty():
		return
	var way := "skill" if source != null else "rift"
	if source is Tower:
		way = (source as Tower)._strike
		row.tower += applied
		row.over += rolled - applied
	elif source is Projectile:
		way = (source as Projectile).strike
	row.dealt[way] = row.dealt.get(way, 0.0) + applied


func _stone(now: float, full: float) -> void:
	if active and not row.is_empty() and now < stone:
		row.lost += stone - now
		for boss: Dictionary in bosses.values():
			if boss.dead < 0:
				boss.lost += stone - now
	super(now, full)


func _process(delta: float) -> void:
	super(delta)
	if not active or battle.state != Battle.State.RUNNING:
		return
	if row.is_empty():
		_quiet()
		_save_nests()
		battle.night.week = trial
		Events.rift_closed.connect(_note_rift)
		for id: String in scars:
			battle.night.ward.scar(id, scars[id])
		_open_ring()
	elif battle.ring != int(row.ring):
		_close_ring()
		if battle.ring > cap:
			battle._end(false, "cap")
			return
		_open_ring()
	if battle.elapsed >= next_look:
		next_look = battle.elapsed + LOOK_SEC
		_look()


func _save_nests() -> void:
	var reach := float(GameDB.towers["heal"]["range"]) - 0.3
	nests.assign(sites.filter(func(at: Vector2) -> bool: return at.length() <= reach).slice(0, NESTS))
	for at: Vector2 in nests:
		sites.erase(at)


## 판정에 닿지 않는 연출 · 소리 · 화면을 끈다 (40고리를 몇 분에 돌리려고)
func _quiet() -> void:
	Engine.physics_ticks_per_second = TICKS
	var shows: Array[Node] = [Sfx, battle._hud, battle._fx]
	for show: Node in shows.slice(1):
		show.process_mode = Node.PROCESS_MODE_DISABLED
		show.set("visible", false)
	for heard: Dictionary in Events.get_signal_list():
		for link: Dictionary in Events.get_signal_connection_list(heard["name"]):
			var ear := (link["callable"] as Callable).get_object() as Node
			if ear != null and shows.any(func(show: Node) -> bool: return show == ear or show.is_ancestor_of(ear)):
				Events.disconnect(heard["name"], link["callable"])


func _open_ring() -> void:
	field = Foes.all(get_tree())
	began_hp = _standing()
	clock = Time.get_ticks_msec()
	row = { "ring": battle.ring, "dealt": {}, "tower": 0.0, "over": 0.0, "lost": 0.0, "peak": 0, "alive": 0.0, "busy": 0.0, "looks": 0,
			"gold": -battle._wallet.earned, "skipped": -battle._spawner.skipped_at_cap, "kills": -battle.kills, "hits": -logbook.hits,
			"sealed": -battle.night.sealed, "missed": -battle.night.missed }


func _close_ring() -> void:
	field = Foes.all(get_tree())
	var looks := maxf(1.0, row.looks)
	row.sec = snappedf(battle.elapsed - EndlessPlan.ring_sec() * (int(row.ring) - 1), 0.1)
	row.came = roundi(_sum(row.dealt) + _standing() - began_hp)
	row.gold += battle._wallet.earned
	row.skipped += battle._spawner.skipped_at_cap
	row.kills += battle.kills
	row.hits += logbook.hits
	row.sealed += battle.night.sealed
	row.missed += battle.night.missed
	row.hard = battle.night.ward.hard.duplicate()
	row.scars = battle.night.ward.scars.duplicate()
	row.armor = roundi(field.reduce(func(sum: float, m: Monster) -> float: return sum + m.armor, 0.0) / maxf(1.0, field.size()))
	row.purse = battle._wallet.gold
	row.stone = roundi(battle._circle.hp / battle._circle.max_hp * 100.0)
	row.hp = roundi(hero.hp / hero.stats.max_hp * 100.0)
	row.built = {}
	row.power = 0.0
	for tower: Tower in battle._towers:
		row.built[tower.tower_id] = row.built.get(tower.tower_id, 0) + 1
	for id: String in row.built:
		row.power += row.built[id] * _dps(id, battle._tower_stats(id))
	row.power = roundi(row.power)
	row.alive = roundi(row.alive / looks)
	row.busy = snappedf(row.busy / looks, 0.01)
	row.cards = battle._upgrades._mods.size()
	row.ms = Time.get_ticks_msec() - clock
	for key: String in ["tower", "over", "lost"]:
		row[key] = roundi(row[key])
	for way: String in row.dealt:
		row.dealt[way] = roundi(row.dealt[way])
	row.erase("looks")
	logbook.get_or_add("rings", []).append(row)
	print("RING ", JSON.stringify(row))
	row = {}


## 마릿수 · 싸우는 타워 가운데 지금 쏠 상대가 있는 몫
func _look() -> void:
	field = Foes.all(get_tree())
	row.looks += 1
	row.alive += field.size()
	row.peak = maxi(row.peak, field.size())
	for m: Monster in field:
		if m._sprite != null and m._sprite.visible:
			m._sprite.visible = false
			m._sprite.process_mode = Node.PROCESS_MODE_DISABLED
	edges = {}
	for id: String in FIGHTERS + battle._hero_defs.keys():
		if not field.is_empty():
			edges[id] = _field_edge(id)
	_watch_bosses()
	_watch_rifts()
	var fighters := 0
	var busy := 0
	for tower: Tower in battle._towers:
		if float(tower.stats["damage"]) > 0.0:
			fighters += 1
			busy += int(Foes.nearest(get_tree(), tower.global_position, float(tower.stats["range"])) != null)
	row.busy += busy / maxf(1.0, fighters)


func _watch_bosses() -> void:
	var here := {}
	for m: Monster in field:
		if m.is_alive() and m.is_boss():
			var key := "%d.%d" % [m.get_instance_id(), m.lives]
			here[key] = true
			if not bosses.has(key):
				bosses[key] = { "id": m.monster_id, "ring": battle.ring, "hp": roundi(m.max_hp), "born": roundi(battle.elapsed), "dead": -1, "lost": 0.0 }
	for key: String in bosses:
		if not here.has(key) and bosses[key].dead < 0:
			bosses[key].dead = roundi(battle.elapsed)


## 문지기에게 실제로 닿은 화력 = hp × done ÷ sec
func _watch_rifts() -> void:
	for rift: Dictionary in battle.night.rifts:
		var keeper: Variant = rift.keeper
		var key := float(rift.at)
		if keeper != null and is_instance_valid(keeper) and int(rift.seen) == (keeper as Monster).lives:
			var m := keeper as Monster
			if not breaches.has(key):
				breaches[key] = { "id": rift.world.trait, "ring": battle.ring, "keeper": m.monster_id, "hp": roundi(m.max_hp / NightWard.soak(m.armor)), "done": 0.0, "sec": 0, "sealed": false, "gate": rift.gate }
			breaches[key].done = snappedf(1.0 - m.hp / m.max_hp, 0.01)
			breaches[key].sec += 1


## 닫혔는지는 추측하지 않고 게임이 알린 대로 적는다
func _note_rift(world: Dictionary, gate: String, sealed: bool) -> void:
	for key: float in breaches:
		if breaches[key].gate == gate and breaches[key].id == world["trait"] and not breaches[key].has("closed"):
			breaches[key].closed = true
			breaches[key].sealed = sealed
			if sealed:
				breaches[key].done = 1.0


func _standing() -> float:
	return field.reduce(func(sum: float, m: Monster) -> float: return sum + (maxf(0.0, m.hp) if m.is_alive() else 0.0), 0.0)


static func _sum(parts: Dictionary) -> float:
	return parts.values().reduce(func(a: float, b: float) -> float: return a + b, 0.0)


## 상성 없이 셋이 뭉쳐 선 적에게 주는 초당 피해 (늘 쏠 상대가 있을 때)
func _dps(id: String, stats: Dictionary) -> float:
	var def: Dictionary = GameDB.towers.get(id, battle._hero_defs.get(id, {}))
	return Dps.tower(def, stats, {}, CROWD) if float(stats["damage"]) > 0.0 else 0.0


func _pick() -> void:
	if not active or battle.state != Battle.State.CHOOSING_UPGRADE or battle._hud.upgrade.pending_cards.is_empty():
		return
	var cards := battle._hud.upgrade.pending_cards
	var best: Dictionary = cards[0]
	if smart:
		for card: Dictionary in cards:
			if _worth(card) > _worth(best):
				best = card
	battle._hud.upgrade.pick(best)


## 카드 한 장이 지금 지은 타워들에 더해 주는 값어치
func _worth(card: Dictionary) -> float:
	var sum := 0.0
	var mod := { "target": card["target"], "stat": card["stat"], "op": card["op"], "value": float(card["value"]), "rune": card["kind"] == UpgradeSystem.RUNE }
	for id: String in towers:
		if card["target"] in [UpgradeSystem.ALL, id]:
			var mods := battle._upgrades._mods.filter(func(m: Dictionary) -> bool: return m["target"] in [UpgradeSystem.ALL, id])
			var before := _tower_worth(id, battle._tower_stats(id))
			mods.append(mod)
			var def: Dictionary = GameDB.towers.get(id, battle._hero_defs.get(id, {}))
			sum += towers[id].count * (_tower_worth(id, UpgradeSystem.compute(def, mods, GameDB.bal("towers", {}))) - before)
	return sum


func _tower_worth(id: String, stats: Dictionary) -> float:
	var reach := float(stats["range"]) / 5.0
	return reach * (_dps(id, stats) + float(stats["heal"]) / float(stats["interval"]) * HEAL_WORTH + float(stats["slow_ratio"]) * SLOW_WORTH)


func _finish(win: bool, why: String, summary: Dictionary) -> void:
	if not active:
		return
	if not row.is_empty():
		_close_ring()
	super(win, why, summary)
	logbook.ring = mini(battle.ring, cap)
	for boss: Dictionary in bosses.values():
		boss.lost = roundi(boss.lost)
	logbook.bosses = bosses.values()
	logbook.rifts = breaches.values()
	if why == "cap":
		logbook.end = "cap"
