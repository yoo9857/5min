## 전투 총괄 (battle.tscn 루트). 각 모듈을 만들고 연결하며 승패를 판정한다.
## 전투 규칙(승리·패배 조건)은 여기에만 있다.
class_name Battle
extends Node3D

const TAG := "Battle"
## 용사 시작 위치 (마법진 바로 남쪽)
const PLAYER_SPAWN_Z := 2.5

enum State { CLASS_SELECT, RUNNING, CHOOSING_UPGRADE, PAUSED, ENDED }

## 허용된 상태 전이표. docs/STATE_CHART.md 와 tests 가 이 표를 기준으로 검증한다.
const TRANSITIONS := {
	State.CLASS_SELECT: [State.RUNNING, State.ENDED],
	State.RUNNING: [State.CHOOSING_UPGRADE, State.PAUSED, State.ENDED],
	State.CHOOSING_UPGRADE: [State.RUNNING, State.ENDED],
	State.PAUSED: [State.RUNNING],
	State.ENDED: [],
}

## 설치 판 설명에 쓰는 공격 방식 이름 (towers.csv attack)
const ATTACK_LABELS := { "single": "단일", "splash": "범위", "beam": "광선" }

var state: State = State.CLASS_SELECT
var elapsed := 0.0
var duration := 300.0
var kills := 0

var _world: Node3D
var _circle: MagicCircle
var _players: Array[Player] = []
var _spawner: WaveSpawner
var _supplies: SupplySchedule
var _towers: Array[Tower] = []
var _class_id := ""
## Router 가 트리에 넣기 전에 넘겨준 값 ({ class_id }). 없으면(편집기에서 바로 실행) 직업 선택 창을 띄운다.
var _route_params: Dictionary = {}
var _upgrades: UpgradeSystem
var _hud: Hud
var _projectile_pool: ObjectPool
var _monster_pools: Dictionary = {}
var _pause_on_upgrade := true
var _wallet: Wallet
var _builder: TowerBuilder
var _ghost: BuildGhost
## 이번 판 출전 덱의 히어로 타워 정의 (id → 조립된 def)
var _hero_defs: Dictionary = {}
var _layout: MapLayout
var _cam: Camera3D
var _cam_offset := Vector3(0, 15, 13.5)
var _cam_follow := 4.0

const SKY_COLOR := Color(0.62, 0.78, 0.74)
const AMBIENT_COLOR := Color(0.72, 0.82, 0.95)
const AMBIENT_ENERGY := 0.55
const SUN_COLOR := Color(1.0, 0.93, 0.8)
const SUN_ENERGY := 1.15
const CAMERA_FOV := 52.0
const FOG_BEGIN := 26.0
const FOG_END := 75.0


func enter(params: Dictionary) -> void:
	_route_params = params


func _ready() -> void:
	duration = float(GameDB.bal("battle_duration_sec", 300.0))
	_build_stage()
	_hud = Hud.new()
	add_child(_hud)
	_hud.class_chosen.connect(_start_battle)
	_hud.upgrade_chosen.connect(_on_upgrade_chosen)
	_hud.restart_requested.connect(_restart)
	_hud.lobby_requested.connect(_to_lobby)
	_hud.build_requested.connect(request_build)
	_hud.build_selected.connect(_on_build_selected)
	_hud.resume_requested.connect(resume)
	_hud.skill_requested.connect(_on_skill_requested)
	if GameDB.classes.is_empty():
		_fail_fast("직업 데이터가 없습니다. data/classes.json 을 확인하세요.")
		return
	var routed := str(_route_params.get("class_id", ""))
	if GameDB.classes.has(routed):
		_start_battle.call_deferred(routed)
	else:
		if routed != "":
			GameLog.warn(TAG, "없는 직업 '%s' 으로 진입 → 직업 선택" % routed)
		_hud.show_class_select(GameDB.classes)


func _process(delta: float) -> void:
	if state != State.RUNNING:
		return
	elapsed += delta
	var remaining := maxf(0.0, duration - elapsed)
	Events.time_changed.emit(remaining, duration)
	_spawner.update(elapsed)
	if _supplies.update(elapsed) > 0:
		_offer_upgrade()
	_update_build_preview()
	_follow_camera(delta)
	if remaining <= 0.0:
		_end(true, "귀환 마법 발동! 5분을 버텼다!")



func _build_stage() -> void:
	_world = Node3D.new()
	_world.name = "World"
	add_child(_world)

	_layout = GameDB.map_layout
	_cam_follow = float(GameDB.bal("march.camera_follow", 4.0))
	_cam = Camera3D.new()
	_cam.keep_aspect = Camera3D.KEEP_WIDTH
	_cam.fov = CAMERA_FOV
	_cam.position = _cam_offset
	_world.add_child(_cam)
	_cam.look_at(Vector3(0, 0.5, 0))

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_color = SUN_COLOR
	sun.light_energy = SUN_ENERGY
	_world.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = SKY_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = AMBIENT_COLOR
	env.ambient_light_energy = AMBIENT_ENERGY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.2
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = SKY_COLOR
	env.fog_depth_begin = FOG_BEGIN
	env.fog_depth_end = FOG_END
	env.fog_density = 0.85
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.06
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	_world.add_child(world_env)

	var map_view := MapView.new()
	_world.add_child(map_view)
	map_view.build(_layout)

	_circle = MagicCircle.new()
	_world.add_child(_circle)
	_circle.setup(float(GameDB.bal("circle.max_hp", 1000.0)), float(GameDB.bal("circle.hit_radius", 1.6)),
			float(GameDB.bal("circle.danger_ratio", 0.3)))


## 살아있는 용사들의 가운데를 부드럽게 따라간다. 맵의 camera_range 안에 머문다.
func _follow_camera(delta: float) -> void:
	if _cam == null or _players.is_empty():
		return
	var sum := Vector3.ZERO
	for p: Player in _players:
		sum += p.global_position
	var r := _layout.camera_range
	var focus := Vector2(clampf(sum.x / _players.size(), r.position.x, r.end.x), clampf(sum.z / _players.size(), r.position.y, r.end.y))
	var goal := Vector3(focus.x, 0.0, focus.y) + _cam_offset
	_cam.position = _cam.position.lerp(goal, clampf(_cam_follow * delta, 0.0, 1.0))


func _start_battle(class_id: String) -> void:
	if state != State.CLASS_SELECT:
		return
	_hud.close_modal()
	_class_id = class_id
	var max_monsters := int(GameDB.bal("max_monsters", 200))

	_projectile_pool = _make_pool("projectile", func() -> Node: return Projectile.new(), 300, 40)
	for id: String in _wave_monster_ids():
		_monster_pools[id] = _make_pool(id, func() -> Node: return Monster.new(), max_monsters, 10)

	var player := Player.new()
	_world.add_child(player)
	var spawn := Vector2(0, PLAYER_SPAWN_Z)
	player.position = Vector3(spawn.x, _layout.height_at(spawn), spawn.y)
	var weapon_id := Profile.worn_weapon(class_id)
	player.setup(class_id, GameDB.get_class_def(class_id), _projectile_pool,
			_layout.move_bounds(), float(GameDB.bal("player_invuln_sec", 0.4)), weapon_id)
	_players.append(player)
	if GameDB.weapons.has(weapon_id):
		HeroWeapons.apply(player, GameDB.weapons[weapon_id])

	_spawner = WaveSpawner.new()
	add_child(_spawner)
	_spawner.setup(GameDB.waves, _monster_pools, _layout, max_monsters,
			float(GameDB.bal("hp_scale_per_5min", 1.0)), duration, GameDB.bal("march", {}))

	_supplies = SupplySchedule.new(GameDB.bal("supply.at_sec", []), bool(GameDB.bal("supply.on_boss_kill", true)))
	_upgrades = UpgradeSystem.new(GameDB.upgrades)
	_pause_on_upgrade = bool(GameDB.bal("supply.pause", true))

	_setup_towers()

	Events.monster_killed.connect(_on_monster_killed)
	Events.player_downed.connect(_on_player_downed)
	Events.circle_destroyed.connect(_on_circle_destroyed)

	_change_state(State.RUNNING)
	GameLog.info(TAG, "전투 시작: %s" % class_id)


func _setup_towers() -> void:
	_wallet = Wallet.new(int(GameDB.bal("economy.start_gold", 0)))
	var placement: Dictionary = GameDB.bal("placement", {})
	_layout.configure_placement(placement)
	_builder = TowerBuilder.new(_layout.placement_block, float(placement.get("min_gap", 2.2)))
	_ghost = BuildGhost.new()
	_world.add_child(_ghost)
	_ghost.setup(float(placement.get("footprint", 1.6)))
	_ghost.visible = false
	_hero_defs = deck_heroes()
	_hud.show_build_bar(deck_basic(), _hero_defs.values(), int(GameDB.bal("deck.hero_slots", 3)))
	_hud.show_minimap(_layout, _cam_offset.z)
	Events.gold_changed.emit(_wallet.gold)


## 용사 발밑에 타워 설치 시도 (자유 배치). HUD 버튼과 자동 검증이 같은 길을 쓴다.
func request_build(tower_id: String) -> bool:
	if state != State.RUNNING or _players.is_empty():
		return false
	var at := Vector2(_players[0].global_position.x, _players[0].global_position.z)
	var def: Dictionary = GameDB.towers.get(tower_id, _hero_defs.get(tower_id, {}))
	var result := _builder.check(def, at, _wallet.gold)
	if result != TowerBuilder.Result.OK:
		Events.build_failed.emit(_builder.message(result, at))
		return false
	_wallet.try_spend(int(def["cost"]))
	_builder.occupy(at)
	var tower := Tower.new()
	_world.add_child(tower)
	tower.position = Vector3(at.x, _layout.height_at(at), at.y)
	tower.setup(def, _tower_stats(tower_id))
	_towers.append(tower)
	Events.tower_built.emit(def["name"], _towers.size() - 1)
	return true


## 출전 덱의 기본 타워: kind = basic 을 order 순으로 deck.basic_slots 개
static func deck_basic() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in GameDB.towers:
		var def: Dictionary = (GameDB.towers[id] as Dictionary).duplicate()
		if str(def.get("kind", "")) == "basic":
			def["id"] = id
			out.append(def)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("order", 99)) < int(b.get("order", 99)))
	return out.slice(0, int(GameDB.bal("deck.basic_slots", 5)))


func _tower_stats(tower_id: String) -> Dictionary:
	return _upgrades.tower_stats(tower_id, GameDB.towers.get(tower_id, _hero_defs.get(tower_id, {})), GameDB.bal("towers", {}))


## 출전 덱의 히어로 타워: 프로필의 장착 부품으로 조립한 정의 (id → def). 기본 타워와 같은 모양이라 설치·카드·전투가 그대로 쓴다.
static func deck_heroes() -> Dictionary:
	var out := {}
	for id: String in Profile.hero_deck():
		out[id] = TowerCraft.tower_def(id, GameDB.hero_towers[id], Profile.hero_parts(id), GameDB.tower_parts, GameDB.part_sets)
	return out


## 용사 발밑 미리보기 판(초록/빨강)과 하단 타워 설치 판: 지을 수 있는 땅이면 칸이 켜지고, 아니면 이유를 알려준다
func _update_build_preview() -> void:
	if _players.is_empty() or _builder == null:
		return
	var hero := _players[0].global_position
	var at := Vector2(hero.x, hero.z)
	var result := _builder.can_place(at)
	var ok := result == TowerBuilder.Result.OK
	_ghost.show_at(hero, ok)
	_hud.set_build_reason("" if ok else _builder.message(result, at))
	_hud.set_build_available(ok)


## 설치 판에서 타워를 골랐다: 발밑에 사거리 원 + 판 위 한 줄 설명 (강화가 반영된 수치). 빈 id = 고르기 취소
func _on_build_selected(tower_id: String) -> void:
	var def: Dictionary = GameDB.towers.get(tower_id, _hero_defs.get(tower_id, {}))
	if _ghost == null or def.is_empty():
		if _ghost != null:
			_ghost.show_range(0.0)
		return
	var stats := _tower_stats(tower_id)
	_ghost.show_range(float(stats["range"]))
	_hud.set_build_info(build_info(def, stats))


## "화살 타워 · 단일 6 · 사거리 5.0 — 한 번 더 누르면 설치"
static func build_info(def: Dictionary, stats: Dictionary) -> String:
	var attack := str(def.get("attack", ""))
	var power := "회복 %d" % roundi(float(stats["heal"])) if attack == "heal" else ("둔화 %d%%" % roundi(float(stats["slow_ratio"]) * 100.0) if attack == "slow"
			else "%s %d" % [str(ATTACK_LABELS.get(attack, "공격")), roundi(float(stats["damage"]))])
	return "%s · %s · 사거리 %.1f — 한 번 더 누르면 설치" % [str(def.get("name", "")), power, float(stats["range"])]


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



func _on_monster_killed(id: String, _pos: Vector3, gold: int) -> void:
	if state == State.ENDED:
		return
	kills += 1
	_wallet.add(gold)
	if _supplies.on_kill(GameDB.monsters.get(id, {})) > 0 and state == State.RUNNING:
		_offer_upgrade()


## 쌓인 보급이 있으면 카드 선택 창을 연다 (RUNNING 일 때만. 일시정지·선택 중이면 끝난 뒤에 이어서).
func _offer_upgrade() -> void:
	if state != State.RUNNING or not _supplies.take():
		return
	var options := _upgrades.roll(int(GameDB.bal("supply.choices", 3)))
	if options.is_empty():
		_supplies.pending = 0
		return
	_change_state(State.CHOOSING_UPGRADE)
	if _pause_on_upgrade:
		get_tree().paused = true
	_hud.show_upgrade(options, float(GameDB.bal("supply.auto_pick_sec", 10.0)))


func _on_upgrade_chosen(card: Dictionary) -> void:
	if state != State.CHOOSING_UPGRADE:
		return
	if _upgrades.apply(card):
		for t: Tower in _towers:
			t.apply_stats(_tower_stats(t.tower_id))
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
		"gold": _wallet.gold if _wallet else 0,
		"gold_earned": _wallet.earned if _wallet else 0,
		"towers_built": _towers.size(),
	}
	GameLog.info(TAG, "전투 종료 victory=%s %s" % [victory, str(summary)])
	Profile.record_battle(victory, summary)
	Events.battle_ended.emit(victory, reason, summary)


func _change_state(next: State) -> bool:
	if not (next in TRANSITIONS[state]):
		GameLog.error(TAG, "허용되지 않은 상태 전이 %s → %s" % [State.keys()[state], State.keys()[next]])
		return false
	state = next
	return true


## 같은 직업으로 다시 (Router 가 일시정지를 풀고 장면을 새로 만든다)
func _restart() -> void:
	Router.goto(Routes.BATTLE, { "class_id": _class_id } if _class_id != "" else {})


func _to_lobby() -> void:
	Router.goto(Routes.LOBBY)


func _fail_fast(msg: String) -> void:
	GameLog.error(TAG, msg)
	_change_state(State.ENDED)
	_hud.show_fatal(msg)


## 기술 버튼을 눌렀다. 기술 데이터가 붙기 전까지는 효과 없이 시전 표시 → 쿨타임만 돈다 (skills.cast_sec · cooldown_sec 임시 값)
func _on_skill_requested(slot: int) -> void:
	if state == State.RUNNING:
		_hud.start_skill(slot, "기술 %d" % (slot + 1), float(GameDB.bal("skills.cast_sec", 0.6)), float(GameDB.bal("skills.cooldown_sec", 5.0)))


## 일시정지 (II 버튼, 앱이 백그라운드로 갈 때). 계속하기를 눌러야 풀린다.
func pause() -> void:
	if state != State.RUNNING:
		return
	_change_state(State.PAUSED)
	get_tree().paused = true
	_hud.show_pause()


func resume() -> void:
	if state != State.PAUSED:
		return
	_change_state(State.RUNNING)
	_hud.close_modal()
	get_tree().paused = false
	_offer_upgrade.call_deferred()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		pause()


## 화면에 일시정지 버튼이 없다 → Esc(PC) · 뒤로 가기(폰)로 일시정지 메뉴를 연다
func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		pause()
