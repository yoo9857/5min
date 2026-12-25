## godot --headless --fixed-fps 30 --path . res://tools/verify/survival.tscn -- 1045 mage/forest_1 knight/pass_5
## 로컬 전용 프로필, 기본 무기와 강화 0, 기본 배속. mage/pass_10/3은 용사·무기 +3, mage/pass_10/3/inferno_core/hero 는 그 무기를 들고 특별 타워도 짓는다. hero 대신 wise 면 설치 칸의 화살표(다음 적에게 통하는가)를 보고 고른다. 보급은 HUD가 자동 선택한다.
## 개별 타워의 실제 기여량을 건설 시점부터 종료까지의 가동 시간으로 나눈다.
## 무한 모드는 endless_sim.gd 가 이 선수를 이어받아 싸운다 (_ticket 부터 _next_foe 까지의 자리를 갈아 끼운다).
extends Node

const PLAN := ["arrow", "cannon", "heal", "laser", "ice", "cannon", "arrow", "laser", "cannon", "laser"]
## 특별 타워(처음부터 가진 부품 그대로)를 섞어 짓는 순서
const HERO_PLAN := ["arrow", "cannon", "guardian", "laser", "ice", "guardian", "heal", "cannon", "guardian", "laser"]
## 화살표를 보는 선수: 정해 둔 타워가 다음 적에게 이만큼도 안 통하면 지금 살 수 있는 것 가운데 가장 잘 통하는 것으로 바꾼다
const DULL_EDGE := 0.88
const FIGHTERS := ["arrow", "cannon", "laser", "guardian"]
const LIMIT := 24
var plan := PLAN
var wise := false
var battle: Battle
var hero: Player
var sites: Array[Vector2]
var index := 0
var cursor := 0
var next_try := 0.0
var next_steer := 0.0
var goal_since := 0.0
var motion := Vector2.ZERO
var trial := 0
var active := false
var towers: Dictionary
var logbook: Dictionary
var attacker := ""
var stone := 0.0
var done := false


func _ready() -> void:
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://survival_qa.json")
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		get_tree().quit(2)
		return
	trial = int(args[0])
	get_tree().node_added.connect(_watch)
	Events.monster_attacked.connect(_attack)
	Events.player_hurt.connect(_hurt)
	Events.circle_hp_changed.connect(_stone)
	Events.boss_hp_changed.connect(_boss)
	Events.battle_ended.connect(_finish)
	for spec: String in args.slice(1):
		var parts := spec.split("/")
		if parts.size() not in [2, 3, 4, 5] or not GameDB.classes.has(parts[0]) or not GameDB.stages.has(parts[1]):
			get_tree().quit(2)
			return
		var level := int(parts[2]) if parts.size() >= 3 else 0
		if level < 0 or level > int(GameDB.bal("enhance.max", 10)):
			get_tree().quit(2)
			return
		var weapon := parts[3] if parts.size() > 3 else ""
		if weapon != "" and not GameDB.weapons.has(weapon):
			get_tree().quit(2)
			return
		wise = parts.size() > 4 and parts[4] == "wise"
		await _run(parts[0], parts[1], level, weapon, parts.size() > 4 and parts[4] in ["hero", "wise"])
	get_tree().quit()


func _run(id: String, stage: String, level: int, weapon := "", hero_towers := false) -> void:
	plan = HERO_PLAN if hero_towers else PLAN
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.data.story = {"stars": {}, "stage": stage}
	if weapon != "":
		Profile.unlock_all = true
		Profile.equip_weapon(id, weapon)
	if level > 0:
		Profile.set_enhance_level("character", id, level)
		Profile.set_enhance_level("weapon", Profile.worn_weapon(id), level)
	for prev: String in GameDB.stage_ids():
		if prev == stage:
			break
		Profile.data.story.stars[prev] = 3
	_outfit()
	seed(trial)
	index = 0
	cursor = 0
	next_try = 0.0
	next_steer = 0.0
	goal_since = 0.0
	motion = Vector2.ZERO
	towers = {}
	done = false
	battle = load("res://scenes/battle.tscn").instantiate()
	battle.enter(_ticket(stage))
	add_child(battle)
	battle._start_battle(id)
	battle._spawner._rng.seed = trial
	battle._upgrades._rng.seed = trial
	hero = battle._players[0]
	sites.assign(battle._layout.build_spots(Vector2.ZERO, _room() * 2, 2.65, 3.6).filter(_can_stand).slice(0, _room()))
	hero.set_move_driver(_drive)
	logbook = {"hero":id,"seed":trial,"stage":stage,"weapon":Profile.worn_weapon(id),"level":level,
			"hp_max":hero.hp,"speed":Engine.time_scale,"hits":0,"loss":0.0,"first_hit":-1,
			"by":{},"stone_by":{},"boss":{"left":1.0,"dead":-1},"peak":0,"hero_damage":0.0,"build":[],"snapshots":[]}
	stone = battle._circle.max_hp
	active = true
	print("BEGIN ",id, " ",stage, " ",trial," ", Engine.time_scale)
	while not done:
		await get_tree().process_frame
	print("SURVIVAL ",JSON.stringify(logbook))
	get_tree().paused = false
	battle.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


## 용사 · 무기 말고 더 갖출 것
func _outfit() -> void:
	pass


## 전투에 들어갈 때 넘기는 값
func _ticket(stage: String) -> Dictionary:
	return {"stage_id": stage}


## 지을 수 있는 타워의 수
func _room() -> int:
	return LIMIT


## 지금 짓고 싶은가 (골드와 상관없이)
func _may_build() -> bool:
	return true


## 다음에 지을 자리 (sites 의 번호)와 거기까지 걷다가 포기하는 초
func _site() -> int:
	return 0


func _patience() -> float:
	return 4.0


## 이 마물에게서 떨어져 있을 거리 (0 = 피하지 않는다)
func _fear(m: Monster) -> float:
	return 3.0 if str(m._def.target) == "player" else 0.0


## 짓는 중이 아닐 때 갈 곳 (goal = 수호석에 다가온 마물 곁)
func _errand(goal: Vector2) -> Vector2:
	return goal


## 타워를 고를 때 견주는 적 (설치 칸의 화살표가 보는 것)
func _next_foe() -> Dictionary:
	return battle._hud.build_bar._foe


## 게임이 짓게 해 주는 자리인가 (명소에 묻히는 자리는 TowerClearing 이 막는다)
func _can_stand(spot: Vector2) -> bool:
	return battle._builder.can_place(spot) == TowerBuilder.Result.OK


func _attack(id: String, _from: Vector3, _to: Vector3) -> void:
	attacker = id


func _hurt(player: Node3D, amount: float, _push: Vector3) -> void:
	if not active or player != hero:
		return
	logbook.hits += 1
	logbook.loss += amount
	if logbook.first_hit < 0:
		logbook.first_hit = snappedf(battle.elapsed, 0.1)
	logbook.by[attacker] = logbook.by.get(attacker, 0.0) + amount


## 수호석을 깎은 마물마다의 양 (회복은 세지 않는다)
func _stone(now: float, _full: float) -> void:
	if active and now < stone:
		logbook.stone_by[attacker] = roundi(logbook.stone_by.get(attacker, 0.0) + stone - now)
	stone = now


func _boss(now: float, full: float) -> void:
	if not active:
		return
	logbook.boss.left = snappedf(now / maxf(1.0, full), 0.01)
	if now <= 0.0 and logbook.boss.dead < 0:
		logbook.boss.dead = snappedf(battle.elapsed, 0.1)


func _watch(node: Node) -> void:
	if node is Monster and not node.damage_applied.is_connected(_damage):
		node.damage_applied.connect(_damage)


func _damage(source: Node, _monster: String, applied: float, rolled: float) -> void:
	if not active:
		return
	if source is Tower:
		var row: Dictionary = towers[source.tower_id]
		row.damage += applied
		row.over += rolled - applied
	else:
		logbook.hero_damage += applied


func _drive() -> Vector2:
	if not active:
		return Vector2.ZERO
	if battle.elapsed < next_steer:
		return motion
	next_steer = battle.elapsed + 0.1
	var me := Vector2(hero.position.x, hero.position.z)
	var goal := Vector2.from_angle(battle.elapsed * 0.79) * 3.4
	var build := not sites.is_empty() and _may_build() and battle._wallet.gold >= _price(_wanted())
	if build:
		if goal_since == 0.0:
			goal_since = battle.elapsed
		if battle.elapsed - goal_since >= _patience():
			cursor = _other_site()
			goal_since = battle.elapsed
		goal = sites[cursor]
	var away := Vector2.ZERO
	var closest := 11.0
	for node: Node in get_tree().get_nodes_in_group("monsters"):
		var m := node as Monster
		if m == null or not m.is_alive():
			continue
		var enemy := Vector2(m.position.x, m.position.z)
		var fear := _fear(m)
		if fear <= 0.0:
			if not build and enemy.length() < closest:
				closest = enemy.length()
				goal = enemy.move_toward(Vector2.ZERO, minf(closest - 2.1, hero.stats.attack_range * 0.50))
			continue
		var v := me - enemy
		if v.length_squared() < fear * fear:
			away += v.normalized() * (fear - v.length())
	if not build:
		goal = _errand(goal)
	var diff := goal - me
	motion = (diff * 4.0).limit_length(1.0)
	if away.length() > 0.3 and (not build or diff.length() > 0.85):
		var tangent := away.normalized().orthogonal()
		if tangent.dot(motion) < 0.0:
			tangent = -tangent
		motion = (motion + away.limit_length(1.25) + tangent * 0.68).normalized()
	return motion


## 제때 닿지 못한 자리 대신
func _other_site() -> int:
	return (cursor + 1) % sites.size()


## 다음에 지을 타워
func _wanted() -> String:
	var id: String = plan[index % plan.size()]
	var foe := _next_foe()
	if not wise or not id in FIGHTERS or foe.is_empty() or _edge(id, foe) >= DULL_EDGE:
		return id
	var room := maxi(_price(id), battle._wallet.gold)
	for other: String in FIGHTERS:
		if _price(other) <= room and _edge(other, foe) > _edge(id, foe):
			id = other
	return id


func _edge(id: String, foe: Dictionary) -> float:
	var def: Dictionary = GameDB.towers.get(id, battle._hero_defs.get(id, {}))
	return Affinity.edge(str(def.get("element", "")), Affinity.tower_strike(def), foe)


func _price(id: String) -> int:
	return int((GameDB.towers.get(id, battle._hero_defs.get(id, {})) as Dictionary).get("cost", 0))


func _process(_delta: float) -> void:
	if not active or battle.state != Battle.State.RUNNING:
		return
	if battle.elapsed >= (logbook.snapshots.size() + 1) * 30.0:
		logbook.snapshots.append([roundi(hero.hp),roundi(battle._circle.hp),battle._wallet.earned,index,logbook.hits])
		logbook.peak = maxi(logbook.peak, battle._spawner.alive_count())
	if sites.is_empty() or battle.elapsed < next_try or not _may_build():
		return
	next_try = battle.elapsed + 0.10
	var id := _wanted()
	var at := Vector2(hero.position.x,hero.position.z)
	if battle._wallet.gold < _price(id) or at.distance_to(sites[cursor]) > 0.28:
		return
	if battle._builder.can_place(at) != TowerBuilder.Result.OK or not battle.request_build(id):
		return
	battle._towers.back()._rng.seed = trial + index
	if not towers.has(id):
		towers[id] = {"damage":0.0,"over":0.0,"seconds":0.0,"count":0}
	towers[id].seconds -= battle.elapsed
	towers[id].count += 1
	logbook.build.append([snappedf(battle.elapsed,0.1),id,cursor])
	index += 1
	sites.remove_at(cursor)
	if not sites.is_empty():
		cursor = _site()
	goal_since = 0.0


func _finish(win: bool, _why: String, summary: Dictionary) -> void:
	if not active:
		return
	active = false
	done = true
	var time := float(summary.finish_sec)
	for id: String in towers:
		var row: Dictionary = towers[id]
		row.seconds += time * row.count
		row.dps = snappedf(row.damage / maxf(row.seconds, 0.01),0.01)
		row.damage = roundi(row.damage)
		row.over = roundi(row.over)
	logbook.merge({"win":win,"end":"win" if win else ("hero" if hero.downed else "stone"),
			"sec":snappedf(time,0.1),"stone":roundi(battle._circle.hp),
			"hp":roundi(hero.hp),"heal":roundi(hero.hp + logbook.loss - logbook.hp_max),
			"skipped":battle._spawner.skipped_at_cap,
			"kills":summary.kills,"gold":battle._wallet.earned,"towers":towers,
			"cards":battle._upgrades.taken().map(func(c: Dictionary) -> String: return c.card.id)})
