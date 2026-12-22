## godot --headless --fixed-fps 30 --path . res://tools/verify/survival.tscn -- 1045 mage/forest_1 knight/pass_5
## 로컬 전용 프로필, 기본 무기와 강화 0, 기본 배속. mage/pass_10/3은 용사·무기 +3. 보급은 HUD가 자동 선택한다.
## 개별 타워의 실제 기여량을 건설 시점부터 종료까지의 가동 시간으로 나눈다.
extends Node

const PLAN := ["arrow", "cannon", "heal", "laser", "ice", "cannon", "arrow", "laser", "cannon", "laser"]
const LIMIT := 24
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
	Events.battle_ended.connect(_finish)
	for spec: String in args.slice(1):
		var parts := spec.split("/")
		if parts.size() not in [2, 3] or not GameDB.classes.has(parts[0]) or not GameDB.stages.has(parts[1]):
			get_tree().quit(2)
			return
		var level := int(parts[2]) if parts.size() == 3 else 0
		if level < 0 or level > int(GameDB.bal("enhance.max", 10)):
			get_tree().quit(2)
			return
		await _run(parts[0], parts[1], level)
	get_tree().quit()


func _run(id: String, stage: String, level: int) -> void:
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.data.story = {"stars": {}, "stage": stage}
	if level > 0:
		Profile.set_enhance_level("character", id, level)
		Profile.set_enhance_level("weapon", Profile.worn_weapon(id), level)
	for prev: String in GameDB.stage_ids():
		if prev == stage:
			break
		Profile.data.story.stars[prev] = 3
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
	battle.enter({"stage_id":stage})
	add_child(battle)
	battle._start_battle(id)
	battle._spawner._rng.seed = trial
	battle._upgrades._rng.seed = trial
	hero = battle._players[0]
	sites = battle._layout.build_spots(Vector2.ZERO, LIMIT, 2.65, 3.6)
	hero.set_move_driver(_drive)
	logbook = {"hero":id,"seed":trial,"stage":stage,"weapon":Profile.worn_weapon(id),"level":level,
			"hp_max":hero.hp,"speed":Engine.time_scale,"hits":0,"loss":0.0,"first_hit":-1,
			"by":{},"hero_damage":0.0,"build":[],"snapshots":[]}
	active = true
	print("BEGIN ",id, " ",stage, " ",trial," ", Engine.time_scale)
	while not done:
		await get_tree().process_frame
	print("SURVIVAL ",JSON.stringify(logbook))
	get_tree().paused = false
	battle.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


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
	var build := not sites.is_empty() and battle._wallet.gold >= int(GameDB.towers[PLAN[index % PLAN.size()]].cost)
	if build:
		if goal_since == 0.0:
			goal_since = battle.elapsed
		if battle.elapsed - goal_since >= 4.0:
			cursor = (cursor + 1) % sites.size()
			goal_since = battle.elapsed
		goal = sites[cursor]
	var away := Vector2.ZERO
	var closest := 11.0
	for node: Node in get_tree().get_nodes_in_group("monsters"):
		var m := node as Monster
		if m == null or not m.is_alive():
			continue
		var enemy := Vector2(m.position.x, m.position.z)
		if m.monster_id not in ["bat","goblin"]:
			if not build and enemy.length() < closest:
				closest = enemy.length()
				goal = enemy.move_toward(Vector2.ZERO, minf(closest - 2.1, hero.stats.attack_range * 0.50))
			continue
		var v := me - enemy
		if v.length_squared() < 9.0:
			away += v.normalized() * (3.0 - v.length())
	var diff := goal - me
	motion = (diff * 4.0).limit_length(1.0)
	if away.length() > 0.3 and (not build or diff.length() > 0.85):
		var tangent := away.normalized().orthogonal()
		if tangent.dot(motion) < 0.0:
			tangent = -tangent
		motion = (motion + away.limit_length(1.25) + tangent * 0.68).normalized()
	return motion


func _process(_delta: float) -> void:
	if not active or battle.state != Battle.State.RUNNING:
		return
	if battle.elapsed >= (logbook.snapshots.size() + 1) * 30.0:
		logbook.snapshots.append([roundi(hero.hp),roundi(battle._circle.hp),battle._wallet.earned,index,logbook.hits])
	if sites.is_empty() or battle.elapsed < next_try:
		return
	next_try = battle.elapsed + 0.10
	var id: String = PLAN[index % PLAN.size()]
	var at := Vector2(hero.position.x,hero.position.z)
	if battle._wallet.gold < int(GameDB.towers[id].cost) or at.distance_to(sites[cursor]) > 0.28:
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
		cursor = 0
	goal_since = 0.0


func _finish(win: bool, _why: String, summary: Dictionary) -> void:
	if not active:
		return
	active = false
	done = true
	var time := float(summary.survived_sec)
	for id: String in towers:
		var row: Dictionary = towers[id]
		row.seconds += time * row.count
		row.dps = snappedf(row.damage / maxf(row.seconds, 0.01),0.01)
		row.damage = roundi(row.damage)
		row.over = roundi(row.over)
	logbook.merge({"win":win,"end":"win" if win else ("hero" if hero.downed else "stone"),
			"sec":snappedf(time,0.1),"stone":roundi(summary.circle_ratio * battle._circle.max_hp),
			"hp":roundi(hero.hp),"heal":roundi(hero.hp + logbook.loss - logbook.hp_max),
			"skipped":battle._spawner.skipped_at_cap,
			"kills":summary.kills,"gold":battle._wallet.earned,"towers":towers,
			"cards":battle._upgrades.taken().map(func(c: Dictionary) -> String: return c.card.id)})
