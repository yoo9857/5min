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
	State.PAUSED: [State.RUNNING],
	State.ENDED: [],
}

## 전투 정보 창의 표 머리줄 (tower_row · details 의 값 순서와 같다)
const TOWER_COLUMNS: Array[String] = ["위력", "간격", "사거리", "치명", "특수"]
const HERO_COLUMNS: Array[String] = ["체력", "공격력", "간격", "사거리", "이동", "관통"]
## 설치 판 설명에 쓰는 공격 방식 이름 (towers.csv attack)
const ATTACK_LABELS := { "single": "tower.attack.single", "splash": "build.splash", "beam": "tower.attack.beam" }

var state: State = State.CLASS_SELECT
var elapsed := 0.0
var duration := 300.0
var kills := 0
## "story"(이야기 · 5분) 또는 EndlessPlan.MODE(무한 모드 「긴 밤」 — 끝이 없고 고리마다 강해진다)
var mode := "story"
## 무한 모드: 지금 켜진 고리 (1 부터)
var ring := 1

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
## Router 가 트리에 넣기 전에 넘겨준 값 ({ class_id }). 없으면(편집기에서 바로 실행) 직업 선택 창을 띄운다.
var _route_params: Dictionary = {}
var _upgrades: UpgradeSystem
var _hud: Hud
## 용사 · 무기의 자동 스킬 (HeroLoadout.apply)
var _skills: SkillRunner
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
var _fx: BattleFx
## 카메라가 초점에서 떨어진 자리 (balance camera.height · back 으로 덮어쓴다)
var _cam_offset := Vector3(0, 15, 13.5)
var _cam_follow := 4.0

const SKY_COLOR := Color(0.62, 0.78, 0.74)
const AMBIENT_COLOR := Color(0.72, 0.82, 0.95)
const AMBIENT_ENERGY := 0.55
const SUN_COLOR := Color(1.0, 0.93, 0.8)
const SUN_ENERGY := 1.15
const CAMERA_FOV := 52.0
const VIGNETTE_SHADER := "res://game/battle/vignette.gdshader"
## 무한 모드 마법진 빛의 최대 (1.0 이면 귀환문이 열린다)
const ENDLESS_CHARGE_MAX := 0.999


func enter(params: Dictionary) -> void:
	_route_params = params
	mode = EndlessPlan.MODE if str(params.get("mode", "")) == EndlessPlan.MODE else "story"
	stage_id = "" if endless() else str(params.get("stage_id", ""))
	if not GameDB.stages.has(stage_id):
		stage_id = ""


func endless() -> bool:
	return mode == EndlessPlan.MODE


## 마법진을 만드는 순간 보내는 첫 체력 신호부터 HUD가 받는다.
func _ready() -> void:
	duration = float(GameDB.bal("battle_duration_sec", 300.0))
	Engine.time_scale = speed_scale()
	_hud = Hud.new()
	_hud.endless = endless()
	add_child(_hud)
	_build_stage()
	_hud.class_chosen.connect(_start_battle)
	_hud.upgrade_chosen.connect(_on_upgrade_chosen)
	_hud.restart_requested.connect(_restart)
	_hud.lobby_requested.connect(_to_lobby)
	_hud.build_requested.connect(request_build)
	_hud.build_selected.connect(_on_build_selected)
	_hud.resume_requested.connect(resume)
	_hud.pause_requested.connect(pause)
	_hud.details_requested.connect(show_details)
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
	if endless():
		_tick_endless()
	else:
		var remaining := maxf(0.0, duration - elapsed)
		_circle.set_charge(elapsed / maxf(duration, 0.01))
		Events.time_changed.emit(remaining, duration)
		if remaining <= 0.0:
			_spawner.update(elapsed)
			_end(true, T.t("battle.stone_ready"))
			return
	_spawner.update(elapsed)
	if _supplies.update(elapsed) > 0:
		_offer_upgrade()
	_update_build_preview()
	_follow_camera(delta)


## 무한 모드 한 프레임: 고리가 바뀌면 그다음 고리 시간표를 스포너에 미리 (관문 예고가 고리 시작 전에 뜨게).
## 마법진의 빛 고리는 게임 고리 하나에 하나씩 켜지고 다섯 개(보스 주기)마다 처음부터 — 끝까지 차지 않아 귀환문은 열리지 않는다
func _tick_endless() -> void:
	var now := EndlessPlan.ring_at(elapsed)
	if now > ring:
		ring = now
		_spawner.append(EndlessPlan.entries(ring + 1))
		Events.ring_started.emit(ring)
	var cycle := EndlessPlan.ring_sec() * float(MagicCircle.RINGS)
	_circle.set_charge(minf(ENDLESS_CHARGE_MAX, fmod(elapsed, cycle) / cycle))
	Events.endless_changed.emit(elapsed, ring, EndlessPlan.ring_left(elapsed))



func _build_stage() -> void:
	_world = Node3D.new()
	_world.name = "World"
	add_child(_world)

	_layout = GameDB.layout_for_stage(stage_id)
	_cam_follow = float(GameDB.bal("march.camera_follow", 4.0))
	_cam_offset = Vector3(0.0, float(GameDB.bal("camera.height", _cam_offset.y)), float(GameDB.bal("camera.back", _cam_offset.z)))
	_cam = Camera3D.new()
	_cam.keep_aspect = Camera3D.KEEP_WIDTH
	_cam.fov = CAMERA_FOV
	_cam.position = _cam_offset
	_world.add_child(_cam)
	_cam.look_at(Vector3(0, 0.5, 0))

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_color = _layout.tone("sun", SUN_COLOR)
	sun.light_energy = float(_layout.lighting.get("power", SUN_ENERGY))
	_world.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = _layout.tone("sky", SKY_COLOR)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = _layout.tone("shade", AMBIENT_COLOR)
	env.ambient_light_energy = AMBIENT_ENERGY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.2
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = env.background_color
	env.fog_depth_begin = float(GameDB.bal("camera.fog_begin", 26.0))
	env.fog_depth_end = float(GameDB.bal("camera.fog_end", 75.0))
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
	var air := preload("res://game/battle/field_air.gd").new()
	_world.add_child(air)
	air.setup(_layout)
	_fx = BattleFx.new()
	_world.add_child(_fx)
	var shade_layer := CanvasLayer.new()
	shade_layer.layer = -1
	add_child(shade_layer)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shade_mat := ShaderMaterial.new()
	shade_mat.shader = load(VIGNETTE_SHADER) as Shader
	shade_mat.set_shader_parameter("strength", float(GameDB.bal("camera.vignette", 0.35)))
	shade_mat.set_shader_parameter("light", sun.light_color)
	shade_mat.set_shader_parameter("shaft", float(_layout.lighting.get("shaft", 0.0)))
	shade_mat.set_shader_parameter("tone", env.background_color.darkened(0.85))
	shade.material = shade_mat
	shade_layer.add_child(shade)

	_circle = MagicCircle.new()
	_world.add_child(_circle)
	_circle.setup(float(GameDB.bal("circle.max_hp", 1000.0)), float(GameDB.bal("circle.hit_radius", 1.6)),
			float(GameDB.bal("circle.danger_ratio", 0.3)), _layout)


## 광장에서는 수호석과 용사를 함께 담고, 멀어지면 용사에게 초점을 돌린다.
func _camera_goal(heroes: Vector2) -> Vector3:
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
	Backend.start_battle(stage_id, mode)
	var max_monsters := int(GameDB.bal("max_monsters", 200))

	_projectile_pool = _make_pool("projectile", func() -> Node: return Projectile.new(), 300, 40)
	for id: String in _wave_monster_ids():
		_monster_pools[id] = _make_pool(id, func() -> Node: return Monster.new(), max_monsters, 10)
	warm_monster_art(_wave_monster_ids())

	var player := Player.new()
	_world.add_child(player)
	var spawn := Vector2(_circle.global_position.x, _circle.global_position.z) + PLAYER_SPAWN_OFFSET
	player.position = Vector3(spawn.x, _layout.height_at(spawn), spawn.y)
	_cam.position = _camera_goal(spawn)
	player.setup(class_id, GameDB.get_class_def(class_id), _projectile_pool,
			_layout.move_bounds(), float(GameDB.bal("player_invuln_sec", 0.4)), HeroLook.worn(class_id, ""), _layout)
	_players.append(player)
	var weapon_id := Profile.worn_weapon(class_id)
	if GameDB.weapons.has(weapon_id):
		HeroWeapons.apply(player, GameDB.weapons[weapon_id])
	_skills = HeroLoadout.apply(player, class_id, weapon_id)
	add_child(_skills)

	_spawner = WaveSpawner.new()
	add_child(_spawner)
	if endless():
		_spawner.setup(EndlessPlan.entries(1), _monster_pools, _layout, max_monsters, 0.0, duration, GameDB.bal("march", {}))
		_spawner.append(EndlessPlan.entries(2))
	else:
		_spawner.setup(GameDB.waves, _monster_pools, _layout, max_monsters,
				float(GameDB.bal("hp_scale_per_5min", 1.0)), duration, GameDB.bal("march", {}))
	if stage_id != "":
		var stage: Dictionary = GameDB.stages[stage_id]
		_spawner.set_stage(float(stage["hp_mul"]), float(stage["rate_mul"]))
		_hud.show_stage_title(stage_id)

	_supplies = SupplySchedule.new(EndlessPlan.supply_times() if endless() else GameDB.bal("supply.at_sec", []), bool(GameDB.bal("supply.on_boss_kill", true)))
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
	_ghost.setup(float(placement.get("footprint", 1.6)), _layout)
	_ghost.visible = false
	_hero_defs = deck_heroes()
	var deck: Array = deck_basic()
	deck.append_array(_hero_defs.values())
	warm_tower_art(deck)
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
	tower.setup(def, _tower_stats(tower_id), _layout)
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


## 현재 묶음에서 살 수 있는 타워가 생기면 발밑 표시와 설치 불가 사유를 함께 보여 준다.
func _update_build_preview() -> void:
	if _players.is_empty() or _builder == null:
		return
	var hero := _players[0].global_position
	var at := Vector2(hero.x, hero.z)
	var result := _builder.can_place(at)
	var ok := result == TowerBuilder.Result.OK
	var preview := _hud.selected_tower() != "" or _hud.has_affordable_tower()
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


## "화살 타워 · 단일 6 · 사거리 5.0 · 한 번 더 누르면 설치"
static func build_info(def: Dictionary, stats: Dictionary) -> String:
	var table := "hero_tower" if def.get("kind", "") == "hero" else "tower"
	var title := T.data(table, str(def.get("id", "")), "name", str(def.get("name", "")))
	var attack := str(def.get("attack", ""))
	var power: String
	match attack:
		"heal":
			power = T.t("build.power", [T.t("tower.attack.heal"), roundi(float(stats["heal"]))])
		"slow":
			power = T.t("tower.trait.slow", ["%d%%" % roundi(float(stats["slow_ratio"]) * 100.0)])
		_:
			power = T.t("build.power", [T.t(ATTACK_LABELS.get(attack, "build.attack")), roundi(float(stats["damage"]))])
	return T.t("build.info", [title, power, "%.1f" % float(stats["range"])])


func _make_pool(p_name: String, factory: Callable, max_size: int, prewarm: int) -> ObjectPool:
	var pool := ObjectPool.new()
	pool.name = "Pool_" + p_name
	_world.add_child(pool)
	pool.setup(p_name, factory, max_size, prewarm, _world)
	return pool


## 처음 나오는 순간의 멈칫 두 가지를 전투 시작으로 옮긴다: 몬스터 그림 읽기(종류마다 7~20ms — 보스가 처음 나오는 장면)와
## 몬스터 그림판이 처음 트리에 들어갈 때의 셰이더 준비(16ms). 그림은 읽어 캐시하고, 숨긴 그림판 하나를 넣었다 뺀다 (docs/PERFORMANCE.md).
func warm_monster_art(ids: Array) -> void:
	for id: Variant in ids:
		SpriteVisual.frames_of(str(id))
	var probe := SpriteVisual.create(str(ids[0]), 1.0) if not ids.is_empty() else null
	if probe != null:
		probe.visible = false
		_world.add_child(probe)
		probe.queue_free()



## 타워도 처음 지을 때 멈칫한다 (첫 화살 타워 74ms — 첫 설치 순간). 덱의 타워마다 숨긴 받침대에 멈춘 타워를 하나씩 지어 두고,
## 받침대는 전투 내내 남긴다: 같은 종류의 표준 재질은 셰이더 하나를 함께 쓰다가 마지막 재질이 사라지면 셰이더도 버리므로,
## 지어 보고 지우면 불꽃 파편 셰이더가 다시 버려져 첫 설치가 그대로 멈춘다 (12ms, docs/PERFORMANCE.md). 숨기고 멈춰 두어 그리기 · 계산 비용은 없다.
func warm_tower_art(defs: Array) -> void:
	var holder := Node3D.new()
	holder.name = "WarmTowers"
	holder.visible = false
	holder.process_mode = Node.PROCESS_MODE_DISABLED
	_world.add_child(holder)
	for def: Dictionary in defs:
		Tower.warm(def, _tower_stats(str(def["id"])), holder, _layout)

func _wave_monster_ids() -> Array:
	var ids := []
	for e: Dictionary in (GameDB.endless_waves if endless() else GameDB.waves):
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
	_end(false, T.t("battle.stone_lost"))



func _end(victory: bool, reason: String) -> void:
	if state == State.ENDED:
		return
	_change_state(State.ENDED)
	get_tree().paused = true
	var summary := {
		"mode": mode,
		"survived_sec": elapsed if endless() else minf(elapsed, duration),
		"kills": kills,
		"gold": _wallet.gold if _wallet else 0,
		"gold_earned": _wallet.earned if _wallet else 0,
		"towers_built": _towers.size(),
	}
	if stage_id != "":
		summary["stage"] = stage_id
		var ratio := _circle.hp / maxf(1.0, _circle.max_hp) if _circle != null else 0.0
		summary["circle_ratio"] = ratio
		summary.merge(Profile.stage_outcome(stage_id, victory, stars_for(ratio)))
		_cleared = stage_id if victory else ""
	if endless():
		summary["ring"] = ring
		summary["best_before"] = Profile.endless_best_sec()
		summary["new_record"] = elapsed > Profile.endless_best_sec()
	GameLog.info(TAG, "전투 종료 victory=%s %s" % [victory, str(summary)])
	Backend.report_battle(stage_id, victory, summary, _on_reported)
	if victory and _circle != null and _circle.passage_open():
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
## 결과 기록이 끝났다 (local 은 바로, http 는 서버 응답). 결과 화면은 stage_outcome 으로 이미 보였다 — 실패하면 기록만 못 한 것
func _on_reported(result: Dictionary) -> void:
	if not bool(result["ok"]):
		GameLog.warn(TAG, "전투 결과를 기록하지 못함: %s" % str(result.get("error", "")))


static func stars_for(circle_ratio: float) -> int:
	var stars := 1
	for need: Variant in GameDB.bal("story.star_circle", []):
		if circle_ratio >= float(need):
			stars += 1
	return stars


## 같은 직업 · 같은 스테이지로 다시 (Router 가 일시정지를 풀고 장면을 새로 만든다)
func _restart() -> void:
	var params := { "stage_id": stage_id, "mode": mode }
	if _class_id != "":
		params["class_id"] = _class_id
	Router.goto(Routes.BATTLE, params)


## 2배속 혜택(상점 VIP · 올인원)이 있고 설정에서 켰으면 전투 전체를 빠르게 (balance shop.battle_speed)
static func speed_scale() -> float:
	if Profile.has_perk("speed_x2") and bool(Profile.setting("battle_speed_x2")):
		return float(GameDB.bal("shop.battle_speed", 2.0))
	return 1.0


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _to_lobby() -> void:
	Router.goto(Routes.LOBBY, { "cleared": _cleared } if _cleared != "" else {})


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
	out.append({ "chips": [["처치", str(kills)], ["번 골드", Hud.format_gold(_wallet.earned if _wallet else 0)], ["지은 타워", str(_towers.size())]] })
	var tower_rows: Array[Dictionary] = []
	var deck: Array[Dictionary] = deck_basic()
	for hero_def: Dictionary in _hero_defs.values():
		deck.append(hero_def)
	for def: Dictionary in deck:
		var id := str(def["id"])
		var base := UpgradeSystem.compute(GameDB.towers.get(id, _hero_defs.get(id, {})), [], GameDB.bal("towers", {}))
		tower_rows.append({ "icon": Hud.TOWER_ICON % id, "name": str(def.get("name", id)).trim_suffix(" 타워"), "values": tower_row(_tower_stats(id), base) })
	out.append({ "title": "타워", "table": { "columns": TOWER_COLUMNS, "rows": tower_rows }, "note": "초록색 = 보급 카드로 오른 값" })
	if not _players.is_empty():
		var hero: Player = _players[0]
		var st: Dictionary = hero.stats
		var values: Array[Dictionary] = []
		for text: String in ["%d/%d" % [ceili(hero.hp), roundi(float(st["max_hp"]))], str(roundi(float(st["damage"]))), "%.2f초" % float(st["attack_interval"]),
				"%.1f" % float(st["attack_range"]), "%.1f" % float(st["move_speed"]), str(roundi(float(st["pierce"])))]:
			values.append({ "text": text })
		out.append({ "title": "용사 · %s" % str(GameDB.get_class_def(hero.class_id).get("name", hero.class_id)), "table": { "columns": HERO_COLUMNS, "rows": [{ "values": values }] } })
	var card_lines: Array[Dictionary] = []
	if _upgrades != null:
		for t: Dictionary in _upgrades.taken():
			var card: Dictionary = t["card"]
			card_lines.append({ "badge": "×%d" % int(t["stack"]), "name": str(card.get("name", "")), "text": str(card.get("desc", "")) })
	out.append({ "title": "고른 보급 카드", "lines": card_lines, "empty": "아직 고른 카드가 없어요" })
	return out


## 타워 표의 한 줄 (TOWER_COLUMNS 순서): 위력 · 간격 · 사거리 · 치명 · 특수. up = 기본값(base)보다 좋아진 값. 그 타워에 없는 능력은 "–"
static func tower_row(stats: Dictionary, base: Dictionary) -> Array[Dictionary]:
	var attack := str(stats.get("attack", "single"))
	var fights := attack != "heal" and attack != "slow"
	var power := { "text": str(roundi(float(stats["damage"]))), "up": float(stats["damage"]) > float(base["damage"]) }
	if attack == "heal":
		power = { "text": "+%d" % roundi(float(stats["heal"])), "up": float(stats["heal"]) > float(base["heal"]) }
	elif attack == "slow":
		power = { "text": "%d%%" % roundi(float(stats["slow_ratio"]) * 100.0), "up": float(stats["slow_ratio"]) > float(base["slow_ratio"]) }
	var crit := float(stats.get("crit_chance", 0.0))
	var special: Array[String] = []
	var special_up := false
	if attack == "slow":
		special.append("%.1f초" % float(stats["slow_sec"]))
		special_up = float(stats["slow_sec"]) > float(base["slow_sec"])
	if float(stats.get("splash", 0.0)) > 0.0:
		special.append("폭발 %.1f" % float(stats["splash"]))
		special_up = special_up or float(stats["splash"]) > float(base.get("splash", 0.0))
	if int(stats.get("extra_targets", 0)) > 0:
		special.append("연쇄 +%d" % int(stats["extra_targets"]))
		special_up = true
	return [
		power,
		{ "text": "%.2f초" % float(stats["interval"]), "up": float(stats["interval"]) < float(base["interval"]) },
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
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		pause()


## Esc(PC) · 뒤로 가기(폰)로도 일시정지 메뉴를 연다. 개발 빌드에서는 F3 = HUD 와이어프레임(꺼짐 → 겹쳐 보기 → 설계도)
func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		pause()
	var key := event as InputEventKey
	if OS.is_debug_build() and key != null and key.pressed and not key.echo and key.keycode == KEY_F3:
		_hud.cycle_wireframe()
