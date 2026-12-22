## 단일 레이드 전투의 입장, 주기, 판정과 정산을 한 장면에 묶는다.
class_name RaidDirector
extends Node

const MODE := "boss"
const Sanctum := preload("res://game/battle/raid_sanctum.gd")
const Ground := preload("res://game/battle/raid_caldera.gd")
var _sanctum: Sanctum
var ground: Ground
var host: Battle
var cfg: Dictionary
var timeline: RaidTimeline
var keeper: RaidKeeper
var stage: RaidArena
var cinema: RaidCinema
var intro := DisplayServer.get_name() != "headless"
var outcome := ""
var first_side := ""
var battle_id := ""
var _requesting := false
var _last_cue := ""
var _last_hp := -1.0
var _carry := 0.0
var _landing := -1.0
var _gem_delay := Vector2.ZERO
var _tree_delay := 0.0
var _body := Vector2.ZERO
var _focus := Vector2.ZERO


func _init(battle: Battle) -> void:
	host = battle
	process_physics_priority = 10
	cfg = GameDB.bal("boss", {})


func prepare() -> bool:
	host._hud.set_raid()
	host._hud.raid_ready_requested.connect(to_ready)
	host._hud.raid_quit_requested.connect(quit)
	host._hud.raid_cue(T.t("boss.error.wait"))
	if host._layout == null:
		host._layout = GameDB.layout_for_raid()
	if host._layout == null or cfg.get("pads", []).size() != 2 or cfg.get("shell_hp", []).size() != 3 or cfg.get("gates", []).size() != 2:
		return false
	if cfg.get("blast_radii", []).size() != 3 or cfg.get("sweep_gaps", []).size() != 3:
		return false
	_body = Vector2(cfg.boss_at[0], cfg.boss_at[1])
	host._layout.road_phase = 1
	_focus = Vector2(cfg.camera_focus[0], cfg.camera_focus[1])
	for group: Array in cfg.waves:
		for row: Array in group:
			if not GameDB.monsters.has(row[0]):
				return false
	ground = Ground.new()
	ground.set_marks(_body, MapLayout.points(cfg.pads))
	return true


func request(class_id: String) -> void:
	if _requesting:
		return
	_requesting = true
	Backend.start_raid(class_id, func(receipt: Dictionary) -> void:
		if not is_instance_valid(host) or not host.is_inside_tree() or host.state != Battle.State.CLASS_SELECT:
			return
		battle_id = str(receipt.get("battle_id", ""))
		if not receipt.get("ok", false) or battle_id == "" or int(receipt.get("rules_version", -1)) != int(cfg.rules_version):
			host._fail_fast(T.t("boss.closed" if receipt.get("error", "") == "unavailable" else "boss.error.entry"))
			return
		first_side = str(receipt.get("first_side", "left"))
		host.speed_cap = float(receipt.get("speed_cap", 1.0))
		host.apply_speed()
		timeline = RaidTimeline.new(cfg, host.duration, first_side == "right")
		host._start_battle(class_id)
	, str(host._route_params.get("first_side", "")))


func setup() -> void:
	load_keeper()
	load_sanctum()
	hang_bell()
	load_arena()
	load_patterns()
	begin_intro()


func load_keeper() -> void:
	host._spawner.setup([], host._monster_pools, host._layout, int(cfg.max_monsters), 0.0, host.duration, GameDB.bal("march", {}))
	host._spawner.append(timeline.entries())
	keeper = RaidKeeper.new()
	host._world.add_child(keeper)
	keeper.setup(host._layout, timeline, _body, host._world)
	host._fx.raid_dragon = keeper.dragon


func load_sanctum() -> void:
	_sanctum = Sanctum.new(host._layout, Vector2.ZERO, Vector2.DOWN)
	_sanctum.build_pads(host._world, timeline, keeper.position, keeper.dragon, ground)


func hang_bell() -> void:
	_sanctum.hang_bell(host._world, keeper.position)


func load_arena() -> void:
	stage = RaidArena.new()
	host.add_child(stage)
	stage.prepare_pads(host,timeline,keeper)


func load_patterns() -> void:
	stage.prepare_sweep()
	timeline.attuned.connect(_attuned)
	timeline.impact.connect(_impact)
	timeline.sweep.connect(_sweep)
	timeline.salvo.warned.connect(_warn)
	timeline.salvo.struck.connect(_strike)


func begin_intro() -> void:
	_present()
	if intro and cfg.has("intro"):
		_stage_entrance()


## 용이 날아와 내려앉을 때까지 전투 시계 · 조작 · HUD 를 세워 둔다.
func _stage_entrance() -> void:
	keeper.staged = true
	_sanctum.show_bell(true)
	host._hud.visible = false
	host._players[0].set_physics_process(false)
	cinema = RaidCinema.new()
	host.add_child(cinema)
	cinema.landed.connect(_land)
	cinema.finished.connect(_open_battle)
	cinema.setup(host, keeper, cfg.intro, Profile.raid_best_ms() > 0 or host._route_params.has("first_side"))


## 바닥 파문의 거리 곡선을 역으로 풀어 각 받침과 뿌리에 닿는 시각을 구한다.
func _arrival(distance: float) -> float:
	var travel := clampf((distance - 0.56 - 0.28) / 10.5, 0.0, 1.0)
	return RaidArena.QUAKE_SEC * (1.65 - sqrt(1.65 * 1.65 - 2.6 * travel)) / 1.3


func _land(at: Vector3) -> void:
	var origin := Vector2(at.x, at.z)
	var marks := MapLayout.points(host._layout.terrain.landmarks)
	for side: int in 2:
		_gem_delay[side] = _arrival(origin.distance_to(marks[side]))
	var core: Vector2 = host._layout.nodes[host._layout.core_node]
	_tree_delay = _arrival(origin.distance_to(core))
	stage.quake(at)
	_sanctum.land()
	_landing = 0.0
	_advance_landing(0.0)


func _advance_landing(delta: float) -> void:
	_landing += delta
	var k := minf(1.0, _landing / RaidArena.QUAKE_SEC)
	stage.set_quake(1.0 - k)
	ground.impact(1.0 - k, 0.28 + 10.5 * k * (1.65 - 0.65 * k))
	_sanctum.recoil(Vector2.ONE * _landing - _gem_delay)
	host._circle.shake_canopy(_landing - _tree_delay)


func _open_battle() -> void:
	_sanctum.show_bell(true)
	if _landing >= 0.0:
		_landing = -1.0
		stage.set_quake(0.0)
		ground.impact(0.0, 0.0)
		_sanctum.recoil(-Vector2.ONE)
		host._circle.shake_canopy(-1.0)
	cinema.queue_free()
	cinema = null
	keeper.staged = false
	host._hud.visible = true
	host._players[0].set_physics_process(true)


## 일시정지 · 앱 전환처럼 장면을 이어 갈 수 없을 때 곧장 전투 구도로 넘긴다.
func cut_entrance() -> void:
	if cinema != null:
		cinema.skip(true)
		cinema.advance(RaidCinema.SKIP_RETURN_SEC)


## 그리는 프레임마다: 등장 장면이면 카메라를 맡기고 (장면은 전투 배속과 무관한 실제 시간으로 흐른다), 전투 중이면 설치 미리보기 · 카메라 · 표식을 갱신한다.
func frame(delta: float) -> void:
	var opening := cinema != null
	if opening:
		delta /= maxf(Engine.time_scale, 0.01)
	if _landing >= 0.0:
		_advance_landing(delta)
	if opening:
		cinema.advance(delta)
		if cinema != null:
			_sanctum.show_bell(true)
	_sanctum.advance(delta)
	if not opening:
		host._update_build_preview()
		host._follow_camera(delta)
		host._update_hero_reveal()
	stage.refresh()


func update_boss_reveal() -> void:
	var dragon := keeper.dragon if keeper != null else null
	if dragon != null and is_instance_valid(dragon) and dragon.visible:
		var at := dragon.heart_point()
		RenderingServer.global_shader_parameter_set(&"boss_reveal", Vector4(at.x, at.y, at.z, 6.4))
	else:
		RenderingServer.global_shader_parameter_set(&"boss_reveal", Vector4.ZERO)


func monster_ids() -> Array:
	var ids := []
	for group: Array in cfg.waves:
		for row: Array in group:
			if row[0] not in ids:
				ids.append(row[0])
	return ids


func to_ready() -> void:
	Router.goto(Routes.LOBBY, { "tab": "battle", "boss_ready": true })


func quit() -> void:
	if host.state == Battle.State.PAUSED:
		finish("quit")


func camera_goal(hero: Vector2) -> Vector3:
	var screen := host.get_viewport().get_visible_rect().size
	var short := 1.0 - smoothstep(1.32, 1.78, screen.y / maxf(1.0, screen.x))
	var home := _focus + Vector2.DOWN * (0.81 - short * 1.43)
	var margin := Vector2(4.9, 5.1 - short * 0.54)
	var focus := hero - (hero - home).clamp(-margin, margin)
	var distance := 1.245 + 0.236 * short
	if timeline != null:
		var t := timeline.time
		var echo := float(cfg.echo_sec)
		var cast := smoothstep(float(cfg.lock_sec), echo, t) * (1.0 - smoothstep(echo, echo + 0.65, t))
		var volley := smoothstep(echo, echo + 1.0, t) * (1.0 - smoothstep(float(cfg.fade_sec) - 1.0, float(cfg.fade_sec), t))
		var side := -1.0 if timeline.first == 0 else 1.0
		var center := 1.0 - smoothstep(4.0, 7.0, hero.distance_to(home))
		focus.x += side * center * (0.52 * cast + 0.35 * (1.0 - smoothstep(0.0, 5.0, t)))
		focus.y -= center * (0.68 * volley + 0.38 * cast)
		distance += center * (0.075 * (1.0 - smoothstep(0.0, 4.0, t)) - (0.036 * cast + 0.076 * volley) * (1.0 - short * 0.63))
	var rect := host._layout.camera_range
	focus = focus.clamp(rect.position, rect.end)
	return Vector3(focus.x, 0.0, focus.y) + host._cam_offset * distance


func placement(p: Vector2) -> int:
	if host._towers.size() >= int(cfg.max_towers):
		return MapLayout.Block.LIMIT
	if p.distance_to(_body) <= float(cfg.boss_clear):
		return MapLayout.Block.BELL
	for pad: Vector2 in timeline.pads:
		if p.distance_to(pad) <= float(cfg.pad_clear):
			return MapLayout.Block.BELL
	return host._layout.placement_block(p)


func _attuned(side: int) -> void:
	Sfx.play("raid_bell_low" if side == 0 else "raid_bell_high")


func _impact(stone_damage: float, hero_damage: float) -> void:
	if stone_damage > 0.0:
		host._circle.take_damage(stone_damage, keeper)
	if hero_damage > 0.0:
		host._players[0].take_damage(hero_damage, keeper)
	Sfx.play("raid_echo" if timeline.reflected else "raid_toll")


func _sweep(damage: float) -> void:
	Sfx.play("raid_breath", keeper.dragon.global_position)
	if damage > 0.0:
		host._players[0].take_damage(damage, keeper)


func _warn() -> void:
	Sfx.play("raid_tick")


func _strike(kind: String, position: Vector2, damage: float) -> void:
	var at := Vector3(position.x, host._layout.height_at(position), position.y)
	match kind:
		"rake": Sfx.play("skill_whirl", at)
		"meteor", "cinder": Sfx.play("skill_meteor", at)
		"cross": Sfx.play("skill_fireball", at)
		"nova": Sfx.play("skill_earth_slam", at)
		"ring": Sfx.play("raid_breath", at)
	if damage > 0.0:
		host._players[0].take_damage(damage, keeper)


## 보스의 개방 여부는 투사체가 도착할 물리 틱의 시각을 따른다.
func tick(delta: float) -> void:
	if cinema != null:
		return
	var player := host._players[0]
	var p := player.global_position
	if timeline.complete():
		timeline.next_round()
		host._layout.road_phase = timeline.phase
		host._wallet.add(int(cfg.round_gold))
		host._spawner.append(timeline.entries())
	var step := minf(delta + _carry, float(cfg.cycle_sec) - timeline.time)
	_carry = maxf(0.0, delta + _carry - step)
	var previous := timeline.time
	timeline.advance(step, Vector2(p.x, p.z))
	host.elapsed = timeline.elapsed
	keeper.sync()
	var contact := float(cfg.echo_sec) + RaidKeeper.RETURN_HIT
	if timeline.reflected and previous < contact and timeline.time >= contact:
		keeper.strike()
		var side := 0.0 if timeline.locked.size() > 1 else (0.56 if timeline.first == 0 else -0.56)
		host._fx.reflect(keeper.impact_point(), RaidArena.TONES[timeline.first], Vector2(side, 1.0))


## 같은 틱의 자동 기술까지 반영한 뒤 한 번만 종료·보급을 판정한다.
func _physics_process(delta: float) -> void:
	if host.state != Battle.State.RUNNING or cinema != null:
		return
	host._skills.advance(delta)
	var end := timeline.verdict(host._circle.hp, host._players[0].hp)
	host._circle.set_charge(minf(host.elapsed / host.duration, Battle.ENDLESS_CHARGE_MAX))
	Events.time_changed.emit(maxf(0.0, host.duration - host.elapsed), host.duration)
	_present()
	if end != "":
		finish(end)
		return
	host._spawner.update(host.elapsed)
	if host._supplies.update(host.elapsed) > 0:
		host._offer_upgrade()


func _present() -> void:
	host._hud.raid_clock(timeline)
	if _last_hp != timeline.hp:
		Events.boss_hp_changed.emit(timeline.hp, timeline.total)
		_last_hp = timeline.hp
	var strike := timeline.salvo.current
	var countdown := maxi(1, ceili(strike.at - timeline.time)) if strike != null and not strike.fired else 0
	var stamp := "%d/%d/%d/%d/%d" % [timeline.index, floori(timeline.time), timeline.locked.size(), int(timeline.broken), countdown]
	if stamp == _last_cue:
		return
	_last_cue = stamp
	var t := timeline.time
	if t >= float(cfg.lock_sec) and t < float(cfg.echo_sec) and cinema == null:
		Sfx.play("raid_tick")
	var hud := host._hud
	var left := ceili(float(cfg.cycle_sec) - t)
	var target := timeline.target()
	var names := [T.t("boss.cue.left"), T.t("boss.cue.right")]
	if countdown > 0:
		hud.raid_cue(T.t("boss.cue." + strike.kind, [countdown]), "salvo")
	elif timeline.broken:
		hud.raid_cue(T.t("boss.cue.rest", [left]), "open")
	elif t < float(cfg.lock_sec) and target >= 0:
		if timeline.phase == 3 and timeline.locked.is_empty():
			hud.raid_cue(T.t("boss.cue.both", [names[target], names[1 - target], ceili(float(cfg.lock_sec) - t)]))
		elif t < float(cfg.activate_sec):
			hud.raid_cue(T.t("boss.cue.preview", [names[target], ceili(float(cfg.activate_sec) - t)]))
		else:
			hud.raid_cue(T.t("boss.cue.go", [names[target], ceili(float(cfg.lock_sec) - t)]))
	elif t < float(cfg.echo_sec) and not timeline.locked.is_empty():
		hud.raid_cue(T.t("boss.cue.out", [ceili(float(cfg.echo_sec) - t)]), "evade")
	elif timeline.phase > 1 and t >= float(cfg.fade_sec) and t < float(cfg.sweep_sec):
		hud.raid_cue(T.t("boss.cue.sweep_right" if timeline.first == 0 else "boss.cue.sweep_left", [ceili(float(cfg.sweep_sec) - t)]), "sweep")
	elif not timeline.reflected:
		hud.raid_cue(T.t("boss.cue.miss" if timeline.locked.is_empty() else "boss.cue.half"), "miss")
	elif t < float(cfg.fade_sec):
		hud.raid_cue(T.t("boss.cue.open", [ceili(float(cfg.fade_sec) - t)]), "open")
	else:
		hud.raid_cue(T.t("boss.cue.fade", [left]), "open")


func finish(reason: String) -> void:
	if outcome != "":
		return
	outcome = reason
	keeper.sync()
	if reason == "victory":
		Sfx.play("raid_calm")
	host._end(reason == "victory", T.t("boss.end." + reason))


func summarize(summary: Dictionary) -> void:
	var player := host._players[0]
	summary.merge({
		"raid_id": cfg.id, "difficulty": "normal", "raid_battle_id": battle_id,
		"outcome": outcome, "boss_hp": timeline.hp, "phase": timeline.phase,
		"echoes": timeline.echoes, "attempts": timeline.rounds.size(), "rounds": timeline.rounds.duplicate(true),
		"circle_ratio": host._circle.hp / host._circle.max_hp,
		"hero_ratio": player.hp / float(player.stats.max_hp), "gold_earned": 0,
	}, true)
