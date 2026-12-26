## 전투 총괄 (battle.tscn 루트). 각 모듈을 만들고 연결하며 승패를 판정한다.
## 전투 규칙(승리·패배 조건)은 여기에만 있다.
class_name Battle
extends Node3D

const TAG := "Battle"
## 입장 시 용사와 수호석이 겹치지 않도록 광장 왼쪽 아래에서 시작한다.
const PLAYER_SPAWN_OFFSET := Vector2(-2.9, 1.2)
const PLAZA_FOCUS_RADIUS := 3.5

enum State { CLASS_SELECT, RUNNING, CHOOSING_UPGRADE, PAUSED, ENDED }

## 허용된 상태 전이표. docs/STATE_CHART.md 와 tests 가 이 표를 기준으로 검증한다.
const TRANSITIONS := {
	State.CLASS_SELECT: [State.RUNNING, State.ENDED],
	State.RUNNING: [State.CHOOSING_UPGRADE, State.PAUSED, State.ENDED],
	State.CHOOSING_UPGRADE: [State.RUNNING, State.ENDED],
	State.PAUSED: [State.RUNNING, State.ENDED],
	State.ENDED: [],
}

## 전투 정보 창의 표 머리줄 (tower_row · details 의 값 순서와 같다)
## 전투 정보 표 머리 (글자 표 details.col.<키>)
const TOWER_COLUMNS: Array[String] = ["power", "interval", "range", "crit", "special"]
const HERO_COLUMNS: Array[String] = ["hp", "damage", "interval", "range", "move", "pierce"]
## 설치 판 설명에 쓰는 공격 방식 이름 (towers.csv attack)
const ATTACK_LABELS := { "single": "tower.attack.single", "splash": "build.splash", "beam": "tower.attack.beam" }

var state: State = State.CLASS_SELECT
var elapsed := 0.0
var duration := 300.0
var kills := 0
## "story"(이야기 · 5분) 또는 EndlessPlan.MODE(무한 모드 「긴 밤」 — 끝이 없고 고리마다 강해진다)
var mode := "story"
var raid: RaidDirector
## 레이드에서 서버가 준 배속 상한 (Backend.start_raid 의 speed_cap). 보통 전투는 상한이 없다
var speed_cap := INF
## 무한 모드: 지금 켜진 고리 (1 부터)
var ring := 1
## 무한 모드의 진행 (고리 · 시공의 틈 · 적응 · 변이). 이야기 · 보스 모드에서는 null
var night: NightWatch

var _world: Node3D
var _circle: MagicCircle
var _players: Array[Player] = []
var _spawner: WaveSpawner
var _supplies: SupplySchedule
var _towers: Array[Tower] = []
var _class_id := ""
## 이야기 스테이지 (로비가 stage_id 로 넘긴다, "" = 자유 전투)
var stage_id := ""
var _cleared := ""
## 이번에 처음 깨서 축하 선물 우편이 왔다 (기록이 끝난 뒤에만 — 오프라인으로 밀리면 아직 안 왔다)
var _gifted := false
## Router 가 트리에 넣기 전에 넘겨준 값 ({ class_id }). 없으면(편집기에서 바로 실행) 직업 선택 창을 띄운다.
var _route_params: Dictionary = {}
var _upgrades: UpgradeSystem
var _hud: Hud
## 보스가 나오기 전에 읽어 둔 약점 메달 (warm_monster_art)
var _boss_medals: Array[Texture2D] = []
## 용사 · 무기의 자동 스킬 (SkillRunner.equip)
var _skills: SkillRunner
var _projectile_pool: ObjectPool
var _monster_pools: Dictionary = {}
var _pause_on_upgrade := true
var _wallet: Wallet
var _builder: TowerBuilder
var _clearing: TowerClearing
var showdown: Showdown
var _ghost: BuildGhost
## 이번 판 출전 덱의 히어로 타워 정의 (id → 조립된 def)
var _hero_defs: Dictionary = {}
var _layout: MapLayout
var entry := preload("res://game/battle/field_entry.gd").new()
var _cam: Camera3D
var _fx: BattleFx
## 덱 타워를 숨겨 지어 둔 받침대 (warm_tower_art, 리허설이 잠깐 빌려 간다)
var _warm_towers: Node3D
## 카메라가 초점에서 떨어진 자리 (balance camera.height · back 으로 덮어쓴다)
var _cam_offset := Vector3(0, 15, 13.5)
var _cam_follow := 4.0
## 용사 투시 (balance visual.hero_reveal · _update_hero_reveal)
var _reveal_radius := 0.0
var _reveal_lift := 0.0
var _reveal_pull := 0.0

const CAMERA_FOV := 52.0
## 무한 모드 마법진 빛의 최대 (1.0 이면 귀환문이 열린다)
const ENDLESS_CHARGE_MAX := 0.999


func enter(params: Dictionary) -> void:
	_route_params = params
	mode = str(params.get("mode", "story"))
	if mode == RaidDirector.MODE:
		raid = RaidDirector.new(self)
		add_child(raid)
		process_physics_priority = -10
	stage_id = str(params.get("stage_id", "")) if mode == "story" else ""
	if not GameDB.stages.has(stage_id):
		stage_id = ""


func endless() -> bool:
	return mode == EndlessPlan.MODE


## 마법진을 만드는 순간 보내는 첫 체력 신호부터 HUD가 받는다.
func _ready() -> void:
	if not entry.staged:
		while not entry.advance(self):
			pass


func _load_hud() -> bool:
	duration = float(GameDB.bal("boss.duration_sec" if raid != null else "battle_duration_sec", 300.0))
	Engine.time_scale = speed_scale()
	_hud = Hud.new()
	_hud.endless = endless()
	add_child(_hud)
	_hud.lobby_requested.connect(_to_lobby)
	if raid != null and not raid.prepare():
		_fail_fast(T.t("boss.error.map"))
		return false
	return true


func _connect_stage() -> void:
	PerfLab.attach_if_asked(self)
	SpikeLog.attach_if_debug(self)
	_hud.class_chosen.connect(_start_battle)
	_hud.upgrade_chosen.connect(_on_upgrade_chosen)
	_hud.restart_requested.connect(_restart)
	_hud.build_requested.connect(request_build)
	_hud.build_selected.connect(_on_build_selected)
	_hud.resume_requested.connect(resume)
	_hud.pause_requested.connect(pause)
	_hud.details_requested.connect(show_details)
	if Profile.has_perk("speed_x2"):
		_hud.header.add_speed_key()
		_hud.header.speed_requested.connect(_toggle_speed)
	apply_speed()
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


## 레이드 시계 → 전투 개체들의 이동·명중 → RaidDirector의 종료 판정 순.
func _physics_process(delta: float) -> void:
	if raid != null and state == State.RUNNING:
		raid.tick(delta)


func _process(delta: float) -> void:
	if state != State.RUNNING:
		return
	if raid != null:
		raid.frame(delta)
		return
	elapsed += delta
	if endless():
		night.tick(delta)
	else:
		var remaining := duration - elapsed
		_circle.set_charge(elapsed / maxf(duration, 0.01))
		Events.time_changed.emit(remaining, duration)
		if remaining <= 0.0 and not showdown.holds(delta):
			_spawner.update(elapsed)
			_end(true, T.t("battle.stone_ready" if showdown.step == Showdown.Step.QUIET else "battle.boss_down"))
			return
	_spawner.update(elapsed)
	if _supplies.update(elapsed) > 0:
		_offer_upgrade()
	_update_build_preview()
	_follow_camera(delta)
	_update_hero_reveal()


## 닫은 틈의 보상 (NightWatch)
func reward_rift(gold: int, cards: int) -> void:
	_wallet.add(gold)
	_supplies.pending += cards
	_offer_upgrade.call_deferred()


## 광장에서는 수호석과 용사를 함께 담고, 멀어지면 용사에게 초점을 돌린다.
func _camera_goal(heroes: Vector2) -> Vector3:
	if raid != null:
		return raid.camera_goal(heroes)
	var center := Vector2(_circle.global_position.x, _circle.global_position.z)
	var outside := smoothstep(PLAZA_FOCUS_RADIUS, PLAZA_FOCUS_RADIUS * 2.0, heroes.distance_to(center))
	var focus := center.lerp(heroes, lerpf(0.5, 1.0, outside))
	var r := _layout.camera_range
	focus = focus.clamp(r.position, r.end)
	return Vector3(focus.x, 0.0, focus.y) + _cam_offset


func _follow_camera(delta: float) -> void:
	if _cam == null or _players.is_empty():
		return
	var sum := Vector2.ZERO
	for p: Player in _players:
		sum += Vector2(p.global_position.x, p.global_position.z)
	var goal := _camera_goal(sum / _players.size())
	_cam.position = _cam.position.lerp(goal, clampf(_cam_follow * delta, 0.0, 1.0))


func _start_battle(class_id: String) -> void:
	if state != State.CLASS_SELECT:
		return
	_hud.close_modal()
	_class_id = class_id
	if raid == null:
		Backend.start_battle(stage_id, mode, class_id)
	elif raid.timeline == null:
		raid.request(class_id)
		return
	if entry != null and entry.admitted():
		return
	_load_pools()
	_load_player()
	_load_waves()
	if raid != null:
		raid.setup()
	_setup_towers()
	_activate()


func _load_pools() -> void:
	var max_monsters := int(raid.cfg.max_monsters) if raid != null else int(GameDB.bal("max_monsters", 200))
	var ids := _wave_monster_ids()
	var opening := 24 if stage_id.begins_with("forest_") else 40
	_projectile_pool = _make_pool("projectile", func() -> Node: return Projectile.new(), 300, opening)
	for id: String in ids:
		var spec := GameDB.get_monster(GameDB.FROST.role_id(id))
		var batch := 4 if endless() else 10
		if stage_id.begins_with("forest_"):
			if spec.get("is_boss",false):
				batch = 1
			elif spec.get("is_elite",false):
				batch = 3
		_monster_pools[id] = _make_pool(id, func() -> Node: return Monster.new(), max_monsters, batch)
	warm_monster_art(ids, NightWatch.early_faces() if endless() else ids.size())
	Glide.attach(self, _projectile_pool)


func _load_player() -> void:
	var class_id := _class_id
	var player := Player.new()
	_world.add_child(player)
	var spawn := Vector2(_circle.global_position.x, _circle.global_position.z) + PLAYER_SPAWN_OFFSET
	player.position = Vector3(spawn.x, _layout.height_at(spawn), spawn.y)
	_cam.position = _camera_goal(spawn)
	player.setup(class_id, GameDB.get_class_def(class_id), _projectile_pool,
			_layout.move_bounds(), float(GameDB.bal("player_invuln_sec", 0.4)), HeroLook.worn(class_id, ""), _layout)
	_players.append(player)
	_skills = SkillRunner.equip(player, class_id, Profile.worn_weapon(class_id))
	add_child(_skills)


func _load_waves() -> void:
	var max_monsters := int(GameDB.bal("max_monsters", 200))
	_spawner = WaveSpawner.new()
	add_child(_spawner)
	if raid != null:
		_skills.set_process(false)
	elif endless():
		_spawner.setup(EndlessPlan.entries(1), _monster_pools, _layout, max_monsters, 0.0, duration, GameDB.bal("march", {}))
		_spawner.append(EndlessPlan.entries(2))
		night = NightWatch.new(self)
		add_child(night)
		_spawner.dresser = night.dress
		_hud.watch(night)
	else:
		_spawner.setup(_hud.header.use_stage(stage_id), _monster_pools, _layout, max_monsters,
				float(GameDB.bal("hp_scale_per_5min", 1.0)), duration, GameDB.bal("march", {}))
	if stage_id != "":
		var stage: Dictionary = GameDB.stages[stage_id]
		_spawner.set_stage(float(stage["hp_mul"]), float(stage["rate_mul"]), GameDB.bal("story_pressure", {}), stage_id)
		_hud.show_stage_title(stage_id)

	showdown = Showdown.new(self)
	_supplies = SupplySchedule.new(EndlessPlan.supply_times() if endless() else GameDB.bal("supply.at_sec", []), raid == null and bool(GameDB.bal("supply.on_boss_kill", true)))
	_upgrades = UpgradeSystem.new(GameDB.upgrades)
	_pause_on_upgrade = bool(GameDB.bal("supply.pause", true))


func _activate() -> void:
	RehearsalStage.prepare(self)

	Events.monster_killed.connect(_on_monster_killed)
	Events.player_downed.connect(_on_player_downed)
	Events.circle_destroyed.connect(_on_circle_destroyed)

	_change_state(State.RUNNING)
	add_child(preload("res://game/battle/battle_keys.gd").new(self))
	BattleTips.attach(self, FirstSteps.attach(self))
	GameLog.info(TAG, "전투 시작: %s" % _class_id)


func _setup_towers() -> void:
	warm_tower_art(_prepare_deck())
	_show_deck()


func _prepare_deck() -> Array:
	_wallet = Wallet.new(int(raid.cfg.start_gold) if raid != null else int(GameDB.bal("economy.start_gold", 0)))
	var placement: Dictionary = GameDB.bal("placement", {})
	_layout.configure_placement(placement)
	_clearing = TowerClearing.new(_world, _cam, raid.placement if raid != null else _layout.placement_block)
	_builder = TowerBuilder.new(_clearing.block, float(placement.get("min_gap", 2.2)))
	_ghost = BuildGhost.new()
	_world.add_child(_ghost)
	_ghost.setup(float(placement.get("footprint", 1.6)), _layout)
	_ghost.visible = false
	_hero_defs = deck_heroes()
	var deck: Array = deck_basic()
	deck.append_array(_hero_defs.values())
	return deck


func _show_deck() -> void:
	_hud.show_build_bar(deck_basic(), _hero_defs.values(), int(GameDB.bal("deck.hero_slots", 3)))
	_hud.show_minimap(_layout, _cam_offset.z)
	if raid != null:
		_hud.header.minimap.raid = raid.timeline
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
	tower.setup(def, _tower_stats(tower_id), _layout, _circle.canopy_in_front(tower.global_position, _cam))
	_clearing.open(tower)
	_towers.append(tower)
	Events.tower_built.emit(tower_id, _towers.size() - 1)
	return true


## 출전 덱의 기본 타워 (GameDB.basic_deck)
static func deck_basic() -> Array[Dictionary]:
	return GameDB.basic_deck()


func _tower_stats(tower_id: String) -> Dictionary:
	return _upgrades.tower_stats(tower_id, GameDB.towers.get(tower_id, _hero_defs.get(tower_id, {})), GameDB.bal("towers", {}))


## 출전 덱의 히어로 타워: 프로필의 장착 부품으로 조립한 정의 (id → def). 기본 타워와 같은 모양이라 설치·카드·전투가 그대로 쓴다.
static func deck_heroes() -> Dictionary:
	var out := {}
	for id: String in Profile.hero_deck():
		out[id] = TowerCraft.tower_def(id, GameDB.hero_towers[id], Profile.hero_parts(id), GameDB.tower_parts, GameDB.part_sets)
	return out


## 레이드에서는 타워를 직접 고른 동안에만 설치 경고를 띄워 발판 안내와 구별한다.
func _update_build_preview() -> void:
	if _players.is_empty() or _builder == null:
		return
	var hero := _players[0].global_position
	var at := Vector2(hero.x, hero.z)
	var result := _builder.can_place(at)
	var ok := result == TowerBuilder.Result.OK
	var preview := _hud.selected_tower() != "" or ((raid == null or ok) and _hud.has_affordable_tower())
	_ghost.show_at(hero, ok, preview)
	_hud.set_build_reason(_builder.message(result, at) if preview and not ok else "")
	_hud.set_build_available(ok)


## 설치 판에서 타워를 골랐다: 발밑에 사거리 원 + 판 위 한 줄 설명 (강화가 반영된 수치). 빈 id = 고르기 취소
func _on_build_selected(tower_id: String) -> void:
	var def: Dictionary = GameDB.towers.get(tower_id, _hero_defs.get(tower_id, {}))
	for built: Tower in _towers:
		built.show_coverage(not def.is_empty())
	if _ghost == null or def.is_empty():
		if _ghost != null:
			_ghost.show_range(0.0)
		return
	var stats := _tower_stats(tower_id)
	_ghost.show_range(float(stats["range"]))
	_hud.set_build_info(build_info(def, stats))


## 설치 전의 위력과 전투 정보 표는 같은 소수점 정밀도를 사용한다.
static func _power_text(value: float) -> String:
	return ("%.1f" % value).trim_suffix(".0")


static func build_info(def: Dictionary, stats: Dictionary) -> String:
	var table := "hero_tower" if def.get("kind", "") == "hero" else "tower"
	var title := T.data(table, str(def.get("id", "")), "name", str(def.get("name", "")))
	var attack := str(def.get("attack", ""))
	var power: String
	match attack:
		"heal":
			power = T.t("build.power", [T.t("tower.attack.heal"), _power_text(float(stats["heal"]))])
		"slow":
			power = T.t("tower.trait.slow", ["%d%%" % roundi(float(stats["slow_ratio"]) * 100.0)])
		_:
			power = T.t("build.power", [T.t(ATTACK_LABELS.get(attack, "build.attack")), _power_text(float(stats["damage"]))])
	return T.t("build.info", [title, power, "%.1f" % float(stats["range"])])


func _make_pool(p_name: String, factory: Callable, max_size: int, prewarm: int) -> ObjectPool:
	var pool := ObjectPool.new()
	pool.name = "Pool_" + p_name
	_world.add_child(pool)
	pool.setup(p_name, factory, max_size, prewarm, _world)
	return pool


## 처음 나오는 순간의 멈칫을 전투 시작으로 옮긴다: 몬스터 그림 읽기(종류마다 7~20ms — 보스가 처음 나오는 장면) ·
## 보스 체력 줄의 약점 메달 읽기(7ms) · 몬스터 그림판이 처음 트리에 들어갈 때의 셰이더 준비(16ms). 그림은 읽어 캐시하고, 숨긴 그림판 하나를 넣었다 뺀다 (docs/PERFORMANCE.md).
## early = 앞에서 몇 종만 지금 읽나 (무한 모드는 첫 고리들의 종만, 나머지는 NightWatch 가 뒤에서)
func warm_monster_art(ids: Array, early := 99) -> void:
	var art: Array[String] = []
	for id: Variant in ids:
		art.append(GameDB.FROST.sprite(stage_id,str(id)))
	SpriteVisual.keep_monster_art(art)
	for key: String in art.slice(0, early):
		SpriteVisual.frames_of(key)
	for id: Variant in ids.slice(0, early):
		var foe := GameDB.foe_def(stage_id, str(id))
		if raid == null and foe.get("is_boss", false):
			for weak: String in Affinity.losses(str(foe.get("element", ""))):
				_boss_medals.append(Affinity.medal(weak))
	for alpha: float in [1.0, 0.5]:
		var probe := SpriteVisual.create(GameDB.FROST.sprite(stage_id,str(ids[0])), 1.0) if not ids.is_empty() else null
		if probe != null:
			probe.set_alpha(alpha)
			probe.visible = false
			_world.add_child(probe)
			probe.queue_free()


## 타워도 처음 지을 때 멈칫한다 (첫 화살 타워 74ms — 첫 설치 순간). 덱의 타워마다 숨긴 받침대에 멈춘 타워를 하나씩 지어 두고,
## 받침대는 전투 내내 남긴다: 같은 종류의 표준 재질은 셰이더 하나를 함께 쓰다가 마지막 재질이 사라지면 셰이더도 버리므로,
## 지어 보고 지우면 불꽃 파편 셰이더가 다시 버려져 첫 설치가 그대로 멈춘다 (12ms, docs/PERFORMANCE.md). 숨기고 멈춰 두어 그리기 · 계산 비용은 없다.
func warm_tower_art(defs: Array) -> void:
	if _warm_towers == null:
		_warm_towers = Node3D.new()
		_warm_towers.name = "WarmTowers"
		_warm_towers.visible = false
		_warm_towers.process_mode = Node.PROCESS_MODE_DISABLED
		_world.add_child(_warm_towers)
	for def: Dictionary in defs:
		Tower.warm(def, _tower_stats(str(def["id"])), _warm_towers, _layout)


func _wave_monster_ids() -> Array:
	return raid.monster_ids() if raid != null else NightWatch.faces() if endless() else GameDB.wave_ids(stage_id)


func _on_monster_killed(id: String, _pos: Vector3, gold: int) -> void:
	if state == State.ENDED:
		return
	kills += 1
	_wallet.add(gold)
	if showdown.step == Showdown.Step.QUIET and _supplies.on_kill(GameDB.monsters.get(GameDB.FROST.role_id(id), {})) > 0 and state == State.RUNNING:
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
	if raid != null:
		return
	for p: Player in _players:
		if not p.downed:
			return
	_end(false, T.t("battle.all_down"))


func _on_circle_destroyed() -> void:
	if raid == null:
		_end(false, T.t("battle.stone_lost"))


func _end(victory: bool, reason: String) -> void:
	if state == State.ENDED or (not victory and showdown != null and showdown.step == Showdown.Step.WON):
		return
	_change_state(State.ENDED)
	get_tree().paused = true
	var summary := {
		"mode": mode,
		"survived_sec": elapsed if endless() else minf(elapsed, duration), "finish_sec": elapsed,
		"kills": kills,
		"gold": _wallet.gold if _wallet else 0,
		"gold_earned": _wallet.earned if _wallet else 0,
		"towers_built": _towers.size(),
	}
	if raid != null:
		raid.summarize(summary)
	if stage_id != "":
		summary["stage"] = stage_id
		var ratio := _circle.hp / maxf(1.0, _circle.max_hp) if _circle != null else 0.0
		summary["circle_ratio"] = ratio
		summary.merge(Profile.stage_outcome(stage_id, victory, stars_for(ratio)))
		_cleared = stage_id if victory else ""
	if endless():
		summary["ring"] = ring
		summary["rifts_sealed"] = night.sealed
		summary["rifts_missed"] = night.missed
		summary["best_before"] = Profile.endless_best_sec()
		summary["new_record"] = elapsed > Profile.endless_best_sec()
	GameLog.info(TAG, "전투 종료 victory=%s %s" % [victory, str(summary)])
	Backend.report_battle(stage_id, victory, summary, _on_reported)
	if not victory and stage_id != "" and raid == null and Guide.live():
		summary["advice"] = DefeatCoach.read(self)
	if raid == null and victory and _circle != null and _circle.passage_open():
		_hud.visible = false
		_fx.finish()
		_ghost.hide()
		var goal := _cam_offset + _circle.position
		if _cam.position.distance_to(goal) > PLAZA_FOCUS_RADIUS * 2.0:
			_cam.position = goal
		var reveal := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel()
		reveal.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		reveal.tween_property(_cam, "position", goal, 0.6)
		reveal.tween_property(_cam, "fov", 40.0, 1.25)
		_circle.fade_flare(reveal)
		reveal.chain().tween_callback(_finish_homecoming.bind(reason, summary))
		return
	Events.battle_ended.emit(victory, reason, summary)


func _finish_homecoming(reason: String, summary: Dictionary) -> void:
	_hud.visible = true
	Events.battle_ended.emit(true, reason, summary)


func _change_state(next: State) -> bool:
	if not (next in TRANSITIONS[state]):
		GameLog.error(TAG, "허용되지 않은 상태 전이 %s → %s" % [State.keys()[state], State.keys()[next]])
		return false
	state = next
	return true


## 마법진 남은 체력 비율 → 별 수 (1 = 깼다, story.star_circle 의 기준을 넘을 때마다 +1)
## 결과 기록이 끝났다 (local 은 바로, http 는 서버 응답). 결과 화면은 stage_outcome 으로 이미 보였다 — 기록 결과(광고 제안 · 대기 · 거절)는 보상 묶음에 알린다
func _on_reported(result: Dictionary) -> void:
	if raid != null:
		_hud.raid_receipt(result)
	else:
		_hud.reported(result)
		_gifted = bool(result["ok"]) and bool(result.get("first_clear", false)) and not ClearGift.of(stage_id).is_empty()
	if not bool(result["ok"]):
		GameLog.warn(TAG, "전투 결과를 기록하지 못함: %s" % str(result.get("error", "")))


static func stars_for(circle_ratio: float) -> int:
	return StageStars.of(circle_ratio)


## 같은 직업 · 같은 스테이지로 다시 (Router 가 일시정지를 풀고 장면을 새로 만든다)
func _restart() -> void:
	var params := { "stage_id": stage_id, "mode": mode }
	if raid != null:
		params["first_side"] = raid.first_side
	if _class_id != "":
		params["class_id"] = _class_id
	Router.goto(Routes.BATTLE, params)


## 2배속 혜택(상점 VIP · 올인원)이 있고 설정에서 켰으면 전투 전체를 빠르게 (balance shop.battle_speed)
static func speed_scale() -> float:
	if Profile.has_perk("speed_x2") and bool(Profile.setting("battle_speed_x2")):
		return float(GameDB.bal("shop.battle_speed", 2.0))
	return 1.0


## VIP 전투 속도 단추: 1배 ↔ 2배. 고른 값은 설정(battle_speed_x2)에 남아 다음 전투 · 설정 창 · VIP 창이 같은 값을 본다.
## 도중에 바꿔도 서버 검사는 통과한다: 서버는 "가장 빠른 배속으로도 이만큼은 걸렸어야 한다"는 아래 한도만 본다 (보스 기록은 게임 안 시간).
func _toggle_speed() -> void:
	Profile.set_setting("battle_speed_x2", not bool(Profile.setting("battle_speed_x2")))
	apply_speed(true)


## 배속을 엔진에 걸고 단추에 보인다. 레이드는 서버가 준 상한(speed_cap)을 넘지 않고, 상한이 1배면 단추를 숨긴다
func apply_speed(pop := false) -> void:
	Engine.time_scale = minf(speed_scale(), speed_cap)
	if _hud == null or _hud.header.speed_button == null:
		return
	_hud.header.speed_button.visible = speed_cap > 1.0
	_hud.header.set_speed(Engine.time_scale, pop)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	RenderingServer.global_shader_parameter_set(&"hero_reveal", Vector4.ZERO)
	RenderingServer.global_shader_parameter_set(&"boss_reveal", Vector4.ZERO)
## 용사 투시 모양 (hero_reveal.gdshaderinc). 앞뒤 가림은 모두 깊이로 — 용사 · 몬스터 · 타워 · 나무가 같은 billboard_pull 로 당겨져 밑동 자리대로 가려진다.
func _setup_hero_reveal() -> void:
	var reveal: Dictionary = GameDB.bal("visual.hero_reveal", {})
	_reveal_radius = maxf(0.0, float(reveal.get("radius", 0.0)))
	_reveal_lift = float(reveal.get("lift", 0.0))
	_reveal_pull = maxf(0.0, float(GameDB.bal("visual.billboard_pull", 0.0)))
	RenderingServer.global_shader_parameter_set(&"hero_reveal_shape", Vector4(float(reveal.get("keep", 1.0)),
			float(reveal.get("margin", 0.0)), float(reveal.get("aspect", 1.0)), float(reveal.get("soft", 0.0))))
	RenderingServer.global_shader_parameter_set(&"hero_reveal", Vector4.ZERO)
	RenderingServer.global_shader_parameter_set(&"boss_reveal", Vector4.ZERO)
## 매 프레임: 용사 몸 가운데 + 반지름. 용사 그림은 카메라를 향한 판이라, 발을 당긴 자리에서 카메라의 위쪽으로 올린다
## (월드 위쪽으로 올리면 카메라에 더 가까워져 용사 그림보다 앞 깊이가 된다). 용사가 안 보이면 끈다
func _update_hero_reveal() -> void:
	if raid != null:
		raid.update_boss_reveal()
	else:
		RenderingServer.global_shader_parameter_set(&"boss_reveal", Vector4.ZERO)
	if _cam == null or _players.is_empty() or _reveal_radius <= 0.0:
		return
	var hero: Player = _players[0]
	var feet := hero.global_position
	var center := feet + (_cam.global_position - feet).normalized() * _reveal_pull + _cam.global_transform.basis.y * _reveal_lift
	RenderingServer.global_shader_parameter_set(&"hero_reveal",
			Vector4(center.x, center.y, center.z, _reveal_radius if hero.is_visible_in_tree() else 0.0))
func _to_lobby() -> void:
	var params := { "cleared": _cleared } if _cleared != "" else {}
	if _gifted:
		params["notice"] = T.t("mail.clear.notice", [GameDB.stage_code(stage_id)])
	Router.goto(Routes.LOBBY, params)


func _fail_fast(msg: String) -> void:
	GameLog.error(TAG, msg)
	_change_state(State.ENDED)
	_hud.show_fatal(msg)


## 기술 버튼을 눌렀다. 기술 데이터가 붙기 전까지는 효과 없이 시전 표시 → 쿨타임만 돈다 (skills.cast_sec · cooldown_sec 임시 값)
func _on_skill_requested(slot: int) -> void:
	if state == State.RUNNING:
		_hud.start_skill(slot, "기술 %d" % (slot + 1), float(GameDB.bal("skills.cast_sec", 0.6)), float(GameDB.bal("skills.cooldown_sec", 5.0)))


## 일시정지 (HUD 의 II 버튼 · 뒤로 가기 · Esc · 앱이 백그라운드로 갈 때). 계속하기를 눌러야 풀린다.
func pause() -> void:
	if state != State.RUNNING:
		return
	if raid != null:
		raid.cut_entrance()
	_change_state(State.PAUSED)
	get_tree().paused = true
	_hud.show_pause()


## 전투 정보 창 (HUD 의 정보 버튼): 일시정지와 같은 상태로 멈추고, 닫으면 resume 으로 돌아온다
func show_details() -> void:
	if state != State.RUNNING:
		return
	_change_state(State.PAUSED)
	get_tree().paused = true
	_hud.show_details(details())


## 전투 정보 창의 내용: 기록 한 줄 · 타워 표(지금 능력치, 카드로 오른 값 표시) · 용사 표 · 고른 보급 카드
func details() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append({ "chips": [[T.t("details.kills"), str(kills)], [T.t("details.gold"), Hud.format_gold(_wallet.earned if _wallet else 0)], [T.t("details.towers"), str(_towers.size())]] })
	var tower_rows: Array[Dictionary] = []
	var deck: Array[Dictionary] = deck_basic()
	for hero_def: Dictionary in _hero_defs.values():
		deck.append(hero_def)
	for def: Dictionary in deck:
		var id := str(def["id"])
		var base := UpgradeSystem.compute(GameDB.towers.get(id, _hero_defs.get(id, {})), [], GameDB.bal("towers", {}))
		tower_rows.append({ "icon": Hud.TOWER_ICON % id, "name": T.data("tower", id, "short", T.data("tower", id, "name", T.data("hero_tower", id, "name", str(def.get("name", id))))), "values": tower_row(_tower_stats(id), base) })
	out.append({ "title": T.t("details.tower_title"), "table": { "columns": _columns(TOWER_COLUMNS), "rows": tower_rows }, "note": T.t("details.tower_note") })
	if not _players.is_empty():
		var hero: Player = _players[0]
		var st: Dictionary = hero.stats
		var values: Array[Dictionary] = []
		for text: String in ["%d/%d" % [ceili(hero.hp), roundi(float(st["max_hp"]))], str(roundi(float(st["damage"]))), T.t("details.sec", [String.num(hero.attack_interval(), 2)]),
				"%.1f" % float(st["attack_range"]), "%.1f" % float(st["move_speed"]), str(roundi(float(st["pierce"])))]:
			values.append({ "text": text })
		out.append({ "title": T.t("details.hero_title", [T.data("class", hero.class_id, "name", str(GameDB.get_class_def(hero.class_id).get("name", hero.class_id)))]), "table": { "columns": _columns(HERO_COLUMNS), "rows": [{ "values": values }] } })
	var card_lines: Array[Dictionary] = []
	if _upgrades != null:
		for t: Dictionary in _upgrades.taken():
			var card: Dictionary = t["card"]
			card_lines.append({ "badge": "×%d" % int(t["stack"]), "name": UpgradeSystem.card_name(card), "text": UpgradeSystem.card_desc(card) })
	out.append({ "title": T.t("details.cards_title"), "lines": card_lines, "empty": T.t("details.cards_empty") })
	return out


static func _columns(keys: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for key: String in keys:
		out.append(T.t("details.col." + key))
	return out


## 타워 표의 한 줄 (TOWER_COLUMNS 순서): 위력 · 간격 · 사거리 · 치명 · 특수. up = 기본값(base)보다 좋아진 값. 그 타워에 없는 능력은 "–"
static func tower_row(stats: Dictionary, base: Dictionary) -> Array[Dictionary]:
	var attack := str(stats.get("attack", "single"))
	var fights := attack != "heal" and attack != "slow"
	var power := { "text": _power_text(float(stats["damage"])), "up": float(stats["damage"]) > float(base["damage"]) }
	if attack == "heal":
		power = { "text": "+" + _power_text(float(stats["heal"])), "up": float(stats["heal"]) > float(base["heal"]) }
	elif attack == "slow":
		power = { "text": "%d%%" % roundi(float(stats["slow_ratio"]) * 100.0), "up": float(stats["slow_ratio"]) > float(base["slow_ratio"]) }
	var crit := float(stats.get("crit_chance", 0.0))
	var special: Array[String] = []
	var special_up := false
	if attack == "slow":
		special.append(T.t("details.sec", [String.num(float(stats["slow_sec"]), 1)]))
		special_up = float(stats["slow_sec"]) > float(base["slow_sec"])
	if float(stats.get("splash", 0.0)) > 0.0:
		special.append(T.t("details.splash", [String.num(float(stats["splash"]), 1)]))
		special_up = special_up or float(stats["splash"]) > float(base.get("splash", 0.0))
	if int(stats.get("extra_targets", 0)) > 0:
		special.append(T.t("details.chain", [int(stats["extra_targets"])]))
		special_up = true
	return [
		power,
		{ "text": T.t("details.sec", ["%.2f" % float(stats["interval"])]), "up": float(stats["interval"]) < float(base["interval"]) },
		{ "text": "%.1f" % float(stats["range"]), "up": float(stats["range"]) > float(base["range"]) },
		{ "text": "%d%%" % roundi(crit * 100.0) if fights else Hud.DETAILS_NONE, "up": fights and crit > float(base.get("crit_chance", 0.0)) },
		{ "text": _short_special(special), "up": special_up },
	]


## 특수 칸 글자: 하나면 그대로("폭발 1.6"), 둘 이상이면 첫 글자만 남겨 한 칸에 들어가게("폭 1.6 연 +2")
static func _short_special(parts: Array[String]) -> String:
	if parts.is_empty():
		return Hud.DETAILS_NONE
	if parts.size() == 1:
		return parts[0]
	var out: Array[String] = []
	for part: String in parts:
		var words := part.split(" ")
		out.append(words[0].left(1) + part.trim_prefix(words[0]) if words.size() > 1 else part)
	return " ".join(out)


func resume() -> void:
	if state != State.PAUSED:
		return
	_change_state(State.RUNNING)
	_hud.close_modal()
	get_tree().paused = false
	_offer_upgrade.call_deferred()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_GO_BACK_REQUEST or (what == NOTIFICATION_APPLICATION_FOCUS_OUT and ScreenMode.stops_away()):
		pause()


## Esc(PC) · 뒤로 가기(폰)로도 일시정지 메뉴를 연다. 개발 빌드에서는 F3 = HUD 와이어프레임(꺼짐 → 겹쳐 보기 → 설계도)
func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		pause()
	var key := event as InputEventKey
	if OS.is_debug_build() and key != null and key.pressed and not key.echo and key.keycode == KEY_F3:
		_hud.cycle_wireframe()
