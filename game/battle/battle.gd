## 전투 총괄 (main.tscn 루트). 각 모듈을 만들고 연결하며 승패를 판정한다.
## 전투 규칙(승리·패배 조건)은 여기에만 있다.
extends Node3D

const TAG := "Battle"

enum State { CLASS_SELECT, RUNNING, CHOOSING_UPGRADE, ENDED }

## 허용된 상태 전이표. docs/STATE_CHART.md 와 tests 가 이 표를 기준으로 검증한다.
const TRANSITIONS := {
	State.CLASS_SELECT: [State.RUNNING, State.ENDED],
	State.RUNNING: [State.CHOOSING_UPGRADE, State.ENDED],
	State.CHOOSING_UPGRADE: [State.RUNNING, State.ENDED],
	State.ENDED: [],
}

var state: State = State.CLASS_SELECT
var elapsed := 0.0
var duration := 300.0
var kills := 0

var _world: Node3D
var _circle: MagicCircle
var _players: Array[Player] = []
var _spawner: WaveSpawner
var _levels: LevelSystem
var _upgrades: UpgradeSystem
var _hud: Hud
var _projectile_pool: ObjectPool
var _monster_pools: Dictionary = {}
var _pause_on_upgrade := true
var _wallet: Wallet
var _builder: TowerBuilder
var _sites: Array[TowerSite] = []


func _ready() -> void:
	duration = float(GameDB.bal("battle_duration_sec", 300.0))
	_build_stage()
	_hud = Hud.new()
	add_child(_hud)
	_hud.class_chosen.connect(_start_battle)
	_hud.upgrade_chosen.connect(_on_upgrade_chosen)
	_hud.restart_requested.connect(_restart)
	_hud.build_requested.connect(request_build)
	if GameDB.classes.is_empty():
		_fail_fast("직업 데이터가 없습니다. data/classes.json 을 확인하세요.")
		return
	_hud.show_class_select(GameDB.classes)


func _process(delta: float) -> void:
	if state != State.RUNNING:
		return
	elapsed += delta
	var remaining := maxf(0.0, duration - elapsed)
	Events.time_changed.emit(remaining, duration)
	_spawner.update(elapsed)
	_update_site_highlight()
	if remaining <= 0.0:
		_end(true, "귀환 마법 발동! 5분을 버텼다!")



func _build_stage() -> void:
	_world = Node3D.new()
	_world.name = "World"
	add_child(_world)

	var cam := Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 60.0
	cam.position = Vector3(0, 20, 13)
	_world.add_child(cam)
	cam.look_at(Vector3.ZERO)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, 30, 0)
	_world.add_child(sun)

	var arena := float(GameDB.bal("arena_radius", 11.0))
	var ground := Visuals.disc(arena + 1.5, Color(0.36, 0.62, 0.32))
	ground.position.y = -0.06
	_world.add_child(ground)

	_circle = MagicCircle.new()
	_world.add_child(_circle)
	_circle.setup(float(GameDB.bal("circle.max_hp", 1000.0)), float(GameDB.bal("circle.hit_radius", 1.6)),
			float(GameDB.bal("circle.danger_ratio", 0.3)))


func _start_battle(class_id: String) -> void:
	if state != State.CLASS_SELECT:
		return
	var max_monsters := int(GameDB.bal("max_monsters", 200))

	_projectile_pool = _make_pool("projectile", func() -> Node: return Projectile.new(), 300, 40)
	for id: String in _wave_monster_ids():
		_monster_pools[id] = _make_pool(id, func() -> Node: return Monster.new(), max_monsters, 10)

	var player := Player.new()
	_world.add_child(player)
	player.position = Vector3(0, 0, 2.5)
	player.setup(class_id, GameDB.get_class_def(class_id), _projectile_pool,
			float(GameDB.bal("arena_radius", 11.0)), float(GameDB.bal("player_invuln_sec", 0.4)))
	_players.append(player)

	_spawner = WaveSpawner.new()
	add_child(_spawner)
	_spawner.setup(GameDB.waves, _monster_pools, float(GameDB.bal("spawn_radius", 13.0)), max_monsters,
			float(GameDB.bal("hp_scale_per_5min", 1.0)), duration)

	_levels = LevelSystem.new(float(GameDB.bal("xp_curve.base", 5.0)), float(GameDB.bal("xp_curve.growth", 1.25)))
	_upgrades = UpgradeSystem.new(GameDB.upgrades)
	_pause_on_upgrade = bool(GameDB.bal("upgrade.pause_on_upgrade", true))

	_setup_towers()

	Events.monster_killed.connect(_on_monster_killed)
	Events.player_downed.connect(_on_player_downed)
	Events.circle_destroyed.connect(_on_circle_destroyed)
	Events.level_up.connect(_on_level_up)

	_change_state(State.RUNNING)
	Events.xp_changed.emit(0, _levels.needed_for(1), 1)
	GameLog.info(TAG, "전투 시작: %s" % class_id)


func _setup_towers() -> void:
	_wallet = Wallet.new(int(GameDB.bal("economy.start_gold", 0)))
	var positions: Array[Vector2] = []
	for p: Variant in GameDB.bal("towers.sites", []):
		if p is Array and (p as Array).size() == 2:
			positions.append(Vector2(float(p[0]), float(p[1])))
		else:
			GameLog.error(TAG, "balance.towers.sites 항목은 [x, z] 형식이어야 함: %s" % str(p))
	_builder = TowerBuilder.new(positions, float(GameDB.bal("towers.site_radius", 1.6)))
	for pos: Vector2 in positions:
		var site := TowerSite.new()
		_world.add_child(site)
		site.position = Vector3(pos.x, 0, pos.y)
		site.setup(_builder.site_radius)
		_sites.append(site)
	_hud.show_build_bar(GameDB.towers)
	Events.gold_changed.emit(_wallet.gold)


## 용사 위치에서 타워 설치 시도. HUD 버튼과 자동 검증이 같은 길을 쓴다.
func request_build(tower_id: String) -> bool:
	if state != State.RUNNING or _players.is_empty():
		return false
	var player_pos := Vector2(_players[0].global_position.x, _players[0].global_position.z)
	var def: Dictionary = GameDB.towers.get(tower_id, {})
	var result := _builder.check(def, player_pos, _wallet.gold)
	if result != TowerBuilder.Result.OK:
		Events.build_failed.emit(TowerBuilder.MESSAGES[result])
		return false
	_wallet.try_spend(int(def["cost"]))
	var index := _builder.occupy_near(player_pos)
	var tower := Tower.new()
	_world.add_child(tower)
	tower.position = _sites[index].position
	tower.setup(def)
	_sites[index].hide_marker()
	Events.tower_built.emit(def["name"], index)
	return true


func _update_site_highlight() -> void:
	if _players.is_empty() or _builder == null:
		return
	var pos := Vector2(_players[0].global_position.x, _players[0].global_position.z)
	var near := _builder.free_site_near(pos)
	for i: int in _sites.size():
		_sites[i].set_highlight(i == near)


func _make_pool(p_name: String, factory: Callable, max_size: int, prewarm: int) -> ObjectPool:
	var pool := ObjectPool.new()
	pool.name = "Pool_" + p_name
	_world.add_child(pool)
	pool.setup(p_name, factory, max_size, prewarm, _world)
	return pool


func _wave_monster_ids() -> Array:
	var ids := []
	for e: Dictionary in GameDB.waves:
		if not (e["monster"] in ids):
			ids.append(e["monster"])
	return ids



func _on_monster_killed(_id: String, _pos: Vector3, xp: int, gold: int) -> void:
	if state == State.ENDED:
		return
	kills += 1
	_wallet.add(gold)
	_levels.add_xp(xp)


func _on_level_up(_new_level: int) -> void:
	if state == State.RUNNING:
		_offer_upgrade()


func _offer_upgrade() -> void:
	if _levels.pending_level_ups <= 0:
		return
	var options := _upgrades.roll(int(GameDB.bal("upgrade.choices", 3)))
	if options.is_empty():
		_levels.pending_level_ups = 0
		return
	_change_state(State.CHOOSING_UPGRADE)
	if _pause_on_upgrade:
		get_tree().paused = true
	_hud.show_upgrade(options, float(GameDB.bal("upgrade.auto_pick_sec", 10.0)))


func _on_upgrade_chosen(card: Dictionary) -> void:
	if state != State.CHOOSING_UPGRADE:
		return
	_levels.pending_level_ups = maxi(0, _levels.pending_level_ups - 1)
	if not _players.is_empty():
		_upgrades.apply(card, _players[0])
	_change_state(State.RUNNING)
	get_tree().paused = false
	_offer_upgrade.call_deferred()


func _on_player_downed(_player: Node) -> void:
	for p: Player in _players:
		if not p.downed:
			return
	_end(false, "모든 용사가 쓰러졌다...")


func _on_circle_destroyed() -> void:
	_end(false, "귀환 마법진이 파괴되었다...")



func _end(victory: bool, reason: String) -> void:
	if state == State.ENDED:
		return
	_change_state(State.ENDED)
	get_tree().paused = true
	var summary := {
		"survived_sec": minf(elapsed, duration),
		"kills": kills,
		"level": _levels.level if _levels else 1,
		"gold": _wallet.gold if _wallet else 0,
		"towers_built": _sites.size() - _sites.filter(func(s: TowerSite) -> bool: return s.is_marker_visible()).size(),
	}
	GameLog.info(TAG, "전투 종료 victory=%s %s" % [victory, str(summary)])
	Events.battle_ended.emit(victory, reason, summary)


func _change_state(next: State) -> bool:
	if not (next in TRANSITIONS[state]):
		GameLog.error(TAG, "허용되지 않은 상태 전이 %s → %s" % [State.keys()[state], State.keys()[next]])
		return false
	state = next
	return true


func _restart() -> void:
	get_tree().paused = false
	var err := get_tree().reload_current_scene()
	if err != OK:
		GameLog.error(TAG, "씬 재시작 실패: %s" % error_string(err))


func _fail_fast(msg: String) -> void:
	GameLog.error(TAG, msg)
	_change_state(State.ENDED)
	_hud.show_fatal(msg)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and state == State.RUNNING:
		get_tree().paused = true
	elif what == NOTIFICATION_APPLICATION_RESUMED and state == State.RUNNING:
		get_tree().paused = false
