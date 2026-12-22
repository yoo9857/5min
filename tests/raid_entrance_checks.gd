## 용 등장 장면. 화면이 없는 실행에서는 장면을 건너뛰므로 여기서만 켜서 본다:
## 실루엣의 길이 끊기지 않는지, 컷이 시간표 순서로 나오는지, 장면 동안 전투가 서 있는지, 끝나면 0초에서 시작하고 등장 그림을 놓는지,
## 건너뛰기 · 일시정지가 곧장 전투 구도로 넘기는지.
extends RefCounted

const STEP := 1.0 / 30.0
## 숨 한 번 동안 차례로 보여야 하는 컷
const BREATH_CLIPS := ["ready", "recover", "inhale", "recover", "breath", "recover", "hit", "stagger", "exposed"]
var _check: Callable
var _tree: SceneTree
var _root: Node


func run(check: Callable, root: Node) -> void:
	_check = check
	_root = root
	_tree = root.get_tree()
	_sky_road()
	var saved: Dictionary = Profile.data.duplicate(true)
	Profile.data["story"] = { "stars": { str(GameDB.bal("boss.unlock_stage", "")): 1 }, "stage": "forest_1" }
	Profile.data["raid"] = {}
	var full := await _entrance("처음")
	Profile.data["raid"] = { "records": { str(int(GameDB.bal("boss.rules_version", 1))): { "best_ms": 200000 } } }
	var brief := await _entrance("이긴 뒤")
	var intro: Dictionary = GameDB.bal("boss.intro", {})
	var tail := float(intro.end_sec) + float(intro.hold_sec) - float(intro.lead_sec) + float(intro.return_sec)
	_check.call(absf(full - float(intro.land_sec) - tail) < 0.2 and absf(brief - float(intro.short_land_sec) - tail) < 0.2 and brief < full * 0.7,
			"레이드 등장: 처음은 비행부터(%.1f초), 이긴 뒤에는 어둠에서 바로 착지(%.1f초)" % [full, brief])
	await _interrupted()
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()


func _sky_road() -> void:
	var flight: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RaidEntryFx.FLIGHT_META))
	var track: Array = flight.track
	var intro: Dictionary = GameDB.bal("boss.intro", {})
	var widest := 0.0
	var grows := true
	for i: int in range(1, track.size()):
		var a: Array = track[i - 1]
		var b: Array = track[i]
		widest = maxf(widest, Vector2(float(a[0]), float(a[1])).distance_to(Vector2(float(b[0]), float(b[1]))))
		grows = grows and float(b[5]) >= float(a[5]) and int(b[4]) < flight.frames.size()
	var first: Array = track[0]
	var last: Array = track[-1]
	var ends := float(flight.first) + (track.size() - 1) / float(flight.hz)
	_check.call(float(first[0]) < 0.0 and widest < 20.0 and grows and float(last[5]) > 2000.0 and absf(float(last[0]) - 360.0) < 60.0
			and ends >= float(intro.black_sec) and is_equal_approx(float(flight.turn), float(intro.turn_sec)),
			"레이드 등장: 실루엣이 화면 왼쪽 밖에서 들어와 끊기지 않고 커지며, 화면이 다 가려질 때까지 가운데로 덮쳐 옴")
	var entry: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RaidDragon.ENTRY_META))
	var drawn := true
	for cut: String in RaidCinema.ORDER:
		drawn = drawn and intro.cuts.has(cut) and entry.clips.has("ready" if cut == "rest" else cut)
	_check.call(drawn and entry.cell == RaidDragon._meta.cell and entry.anchor == RaidDragon._meta.anchor,
			"레이드 등장: 시간표의 컷마다 그림이 있고, 등장 컷은 전투 자세와 같은 칸 · 같은 발 기준점")


func _open() -> Battle:
	var battle := (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	battle.enter({ "class_id": "swordsman", "mode": "boss" })
	battle.raid.intro = true
	_root.add_child(battle)
	await _tree.process_frame
	await _tree.process_frame
	return battle


func _close(battle: Battle) -> void:
	_tree.paused = false
	battle.queue_free()
	await _tree.process_frame


## 장면을 끝까지 돌리고 걸린 시간을 돌려준다.
func _entrance(label: String) -> float:
	var battle: Battle = await _open()
	var raid := battle.raid
	var staged := raid.cinema != null and not battle._hud.visible and raid.keeper.staged and not raid.keeper.dragon.visible
	_check.call(battle.state == Battle.State.RUNNING and staged, "레이드 등장(%s): 용이 날아오는 동안 HUD 를 내리고 전장의 용은 내려앉을 때까지 보이지 않음" % label)
	if not staged:
		await _close(battle)
		return 0.0
	var home := raid.cinema._home
	raid.cinema.skip()
	for i: int in 90:
		battle._physics_process(STEP)
		raid._physics_process(STEP)
	_check.call(raid.cinema.beat < RaidCinema.Beat.RETURN and not raid.cinema._skipping and raid.timeline.elapsed == 0.0 and battle.elapsed == 0.0
			and battle._spawner.alive_count() == 0 and not raid.keeper.is_alive(),
			"레이드 등장(%s): 장면 동안 전투 시계 · 마물 · 보스 표적이 서 있고, 시작 직후의 누름은 건너뛰기로 치지 않음" % label)
	var frames := 0
	var landed := [0]
	var landed_at := [0.0]
	var bell_cut := raid._sanctum._bell.relief.visible
	var intro: Dictionary = raid.cfg.intro
	var dragon := raid.keeper.dragon
	var cuts: Array[String] = []
	var veiled := true
	var held: Array[Vector4] = []
	var early := false
	var planted := true
	var clean_air := true
	var sprays := Vector3i.ZERO
	var first_wave := Vector2.INF
	var wave_fixed := true
	var white := false
	var last_fov := battle._cam.fov
	var struck_gems := false
	var struck_tree := false
	var in_order := true
	var clean := true
	raid.cinema.landed.connect(func(_at: Vector3) -> void:
		landed[0] += 1
		landed_at[0] = raid.cinema.clock)
	while raid.cinema != null and frames < 3000:
		var film := raid.cinema
		raid.frame(STEP)
		bell_cut = bell_cut and raid._sanctum._bell.relief.visible
		if raid._landing >= 0.0:
			var gems: Vector2 = raid._sanctum._finish_mat.get_shader_parameter("strike_age")
			var tree_age: float = battle._circle._raid_core.get_shader_parameter("strike_age")
			var shock: Vector2 = raid.ground._paving.get_shader_parameter("shock")
			if not struck_gems and gems.x >= 0.0:
				in_order = in_order and is_equal_approx(gems.x, gems.y) and tree_age < 0.0 and shock.x > 0.0
				struck_gems = true
			if not struck_tree and tree_age >= 0.0:
				in_order = in_order and struck_gems and gems.x > 0.05 and shock.x > 0.0
				struck_tree = true
			clean = clean and battle._circle.hp == battle._circle.max_hp and raid.timeline.locked.is_empty()
		if raid.cinema != null and film.beat < RaidCinema.Beat.RETURN:
			var scene := film._scene()
			var stop := scene >= float(intro.cuts.impact) and scene < float(intro.cuts.impact) + float(intro.hold_sec)
			var fx := film._curtain.fx
			var count := film._dust.multimesh.visible_instance_count
			if landed[0] == 0 or fx.seconds >= float(intro.cuts.r_end):
				clean_air = clean_air and count == 0
			elif fx.seconds < float(intro.cuts.ready):
				sprays.x = maxi(sprays.x, count)
			elif fx.seconds < float(intro.cuts.r_start):
				sprays.y = maxi(sprays.y, count)
			else:
				sprays.z = maxi(sprays.z, count)
			if not fx._origins.is_empty():
				if not first_wave.is_finite():
					first_wave = fx._origins[0]
				wave_fixed = wave_fixed and first_wave.is_equal_approx(fx._origins[0])
			if dragon.visible and (cuts.is_empty() or cuts[-1] != dragon._cut):
				cuts.append(dragon._cut)
			if absf(battle._cam.fov - last_fov) > 1.0:
				veiled = veiled and film._curtain.curtain_fade > 0.6
			if stop:
				white = white or dragon._cut_tint.x > 0.9
				held.append(dragon._cut_shape)
				early = early or landed[0] > 0 or dragon._cut != "impact"
			if landed[0] > 0:
				planted = planted and dragon._cut_slide == Vector2.ZERO and dragon._cut_tint == Vector2.ZERO
		last_fov = battle._cam.fov
		frames += 1
	_check.call(bell_cut and raid._sanctum._bell.relief.visible, "레이드 등장(%s): 비행 중 일식을 가리지 않고 착지 장면에서 종탑과 사슬 표시" % label)
	var order: Array[String] = []
	for cut: String in RaidCinema.ORDER:
		order.append("ready" if cut == "rest" else cut)
	var frozen := held.size() >= 2 and not early
	for shape: Vector4 in held:
		frozen = frozen and shape == held[0]
	var released := dragon._cut == "" and dragon._entry_sheets.is_empty() and dragon._clip == "ready"
	var hit := float(intro.short_land_sec if label != "처음" else intro.land_sec) - float(intro.lead_sec) + float(intro.cuts.impact) + float(intro.hold_sec)
	_check.call(cuts == order, "레이드 등장(%s): 급강하 → 제동 → 접지 → 날개 접기 → 일어섬 → 포효 → 대기의 컷이 시간표 순서로 빠짐없이 나옴 %s" % [label, "" if cuts == order else str(cuts)])
	_check.call(veiled and white and frozen and planted and absf(landed_at[0] - hit) <= STEP,
			"레이드 등장(%s): 카메라는 어둠 속에서만 바뀌고, 접지 순간 흰 한 컷으로 멈췄다가 %.2f초에 충격이 퍼지며, 그 뒤로 발이 땅에 붙어 있음" % [label, landed_at[0]])
	_check.call(clean_air and sprays.x > sprays.y and sprays.y > sprays.z and sprays.z > 0,
			"레이드 등장(%s): 정지 해제 전과 포효 뒤 먼지 없음, 접지 → 앞발 → 포효 순으로 줄어듦 %s" % [label, sprays])
	_check.call(first_wave.is_finite() and wave_fixed, "레이드 등장(%s): 고개를 돌려도 첫 물결의 출발점 유지" % label)
	_check.call(struck_gems and struck_tree and in_order and clean,
			"레이드 등장(%s): 두 수정과 나무가 거리 순으로 반응하고 발판 충전·수호석 피해 없음" % label)
	_check.call(_settled(battle), "레이드 등장(%s): 전투가 시작되면 반동과 불씨 분출 종료" % label)
	_check.call(raid.cinema == null and landed[0] == 1 and battle._hud.visible and not raid.keeper.staged and dragon.visible
			and dragon.global_position.is_equal_approx(raid.keeper.position) and battle._cam.global_transform.is_equal_approx(home)
			and is_equal_approx(battle._cam.fov, Battle.CAMERA_FOV) and battle._players[0].is_physics_processing(),
			"레이드 등장(%s): 한 번 내려앉고 전투 카메라 · HUD · 조작이 제자리로" % label)
	var stood := battle._cam.unproject_position(dragon.head_point())
	dragon.stage("ready", 1.0, 1.0, 0.0, Vector2.ZERO, 0.0, 0.0)
	dragon.advance(0.0)
	var staged_head := battle._cam.unproject_position(dragon.head_point())
	dragon.unstage()
	dragon.advance(0.0)
	_check.call(released and stood.distance_to(staged_head) < 2.0,
			"레이드 등장(%s): 끝나면 등장 그림 묶음을 놓고, 같은 자리의 전투 대기 자세로 이어짐 (머리 어긋남 %.1fpx)" % [label, stood.distance_to(staged_head)])
	battle._physics_process(0.5)
	_check.call(is_equal_approx(raid.timeline.elapsed, 0.5), "레이드 등장(%s): 장면이 끝난 뒤 전투 시계가 0초에서 시작" % label)
	await _close(battle)
	return frames * STEP


func _settled(battle: Battle) -> bool:
	var raid := battle.raid
	return raid._landing < 0.0 and raid.stage._quake == 0.0 and raid.keeper._shadow_height == 0.0 and (
			raid._sanctum._finish_mat.get_shader_parameter("strike_age") == -Vector2.ONE
			and battle._circle._raid_core.get_shader_parameter("strike_age") == -1.0)


func _interrupted() -> void:
	var battle: Battle = await _open()
	var raid := battle.raid
	for i: int in 30:
		raid.frame(STEP)
	raid.cinema.skip()
	var skipping := raid.cinema.beat == RaidCinema.Beat.RETURN
	raid.frame(STEP)
	skipping = skipping and raid.keeper.dragon.visible and raid.keeper.dragon._cut == "ready"
	for i: int in 30:
		if raid.cinema != null:
			raid.frame(STEP)
	_check.call(skipping and raid.cinema == null and battle._hud.visible and raid._sanctum._bell.relief.visible, "레이드 등장: 화면을 누르면 용을 앉히고 0.4초 안에 종이 보이는 전투 구도로")
	_check.call(raid._landing < 0.0 and raid.stage._quake == 0.0, "레이드 등장: 비행을 건너뛰면 착지 반동을 재생하지 않음")
	_dragon_poses(battle)
	await _close(battle)
	battle = await _open()
	battle.pause()
	_check.call(battle.state == Battle.State.PAUSED and battle.raid.cinema == null and battle._hud.visible and battle.raid.keeper.dragon.visible,
			"레이드 등장: 장면 중 일시정지는 장면을 끝내고 일시정지 창을 보임")
	await _close(battle)
	battle = await _open()
	for i: int in 420:
		if battle.raid.cinema == null or battle.raid.cinema.beat == RaidCinema.Beat.RETURN:
			break
		battle.raid.frame(STEP)
	var returning := battle.raid.cinema != null
	battle.pause()
	_check.call(returning and battle.raid.cinema == null and battle._hud.visible and battle.state == Battle.State.PAUSED,
			"레이드 등장: 포효 뒤 카메라 복귀 도중 일시정지해도 장면 종료")
	await _close(battle)
	battle = await _open()
	for i: int in 450:
		if battle.raid._landing > 0.46 or battle.raid.cinema == null:
			break
		battle.raid.frame(STEP)
	var shaking := battle.raid.stage._quake > 0.0
	var dust := battle.raid.cinema._dust
	var blowing := dust.multimesh.visible_instance_count > 0
	battle.raid.cinema.skip()
	battle.raid.frame(STEP)
	_check.call(blowing and dust.multimesh.visible_instance_count == 0, "레이드 등장: 착지 중 건너뛴 첫 프레임에 재를 거둠")
	battle.raid.cut_entrance()
	_check.call(shaking and _settled(battle), "레이드 등장: 충격파가 수관을 흔드는 중 즉시 복귀하면 반동이 남지 않음")
	await _close(battle)


## 건너뛴 뒤 돌아온 전투 카메라로, 숨과 반사광이 실제로 쓰는 좌표를 확인한다.
func _dragon_poses(battle: Battle) -> void:
	var keeper := battle.raid.keeper
	var dragon := keeper.dragon
	var cam := battle._cam
	var feet := keeper.global_position
	dragon.settle(feet)
	for pose: String in RaidDragon.CLIPS:
		dragon.act(pose, true)
		var valid: bool = RaidDragon._meta.clips.has(RaidDragon.CLIPS[pose])
		for delta: float in [0.0, STEP]:
			dragon.advance(delta)
			valid = valid and dragon.global_position.is_equal_approx(feet) and _distinct_points(dragon, cam)
		_check.call(valid, "레이드 용(%s): 자세를 바꾼 직후와 다음 프레임에 기준점 고정, 머리 · 입 · 역린의 투영점 분리" % pose)

	dragon.act("breath", true)
	var center := cam.unproject_position(feet).x
	for pad: Vector2 in keeper.cycle.pads:
		var target := Vector3(pad.x, battle._layout.height_at(pad), pad.y)
		dragon.watch(target)
		for i: int in 30:
			dragon.advance(STEP)
		var mouth := cam.unproject_position(dragon.mouth_point())
		var side := cam.unproject_position(target).x - center
		_check.call((mouth.x - center) * side > 0.0 and dragon.global_position.is_equal_approx(feet),
				"레이드 용: 발 위치를 유지하며 화면 %s 발판 쪽으로 입을 돌림" % ("왼쪽" if side < 0.0 else "오른쪽"))
	dragon.look = 0.0
	dragon.mouth = 0.0
	dragon.heart = 0.0
	dragon.act("perch", true)
	for hz: int in [30, 40, 60]:
		for side: int in 2:
			_breath(battle, hz, side)
			_sweep(battle, hz, side)
		_twin_turn(dragon, hz)
		_flight(hz)
	_fire_sparks(battle)
	_damage_tracks(battle)
	var standing := RaidDragonView.picture()
	var struck := RaidDragonView.picture(true)
	var inside := true
	for at: Vector2 in [RaidDragonView.feet(), RaidDragonView.heart(), RaidDragonView.heart(true)]:
		inside = inside and Rect2(0.2, 0.2, 0.6, 0.7).has_point(at)
	var faces := load("res://art/raid/seal.png") as Texture2D
	_check.call(inside and standing.region.size == struck.region.size and struck.region.end.x <= standing.atlas.get_width()
			and RaidDragonView.heart().y < RaidDragonView.feet().y and faces.get_width() == faces.get_height() * 5,
			"레이드 용: 초상은 서 있는 자세 · 맞은 자세 두 칸이고 발과 역린이 칸 안에 있으며, 전투 화면의 얼굴은 다섯 칸")


## 입 바로 아래를 노려도 정점에서 한 프레임 이상 머물거나 회전하며 순간이동하지 않아야 한다.
func _flight(hz: int) -> void:
	var arc := preload("res://game/battle/raid_fire_arc.gd").new()
	var mouth := Vector2(360,340)
	var frames := roundi(RaidKeeper.METEOR_FLIGHT*hz)
	var slowest := INF
	var fastest := 0.0
	var contact := true
	for lane: int in [-1,0,1]:
		var foot := Vector2(360+lane*216,640+lane*60)
		arc.aim(mouth,foot,lane,1.0,-1.0 if lane < 0 else 1.0,true)
		var previous := arc.sample(0.0)
		contact = contact and previous.is_equal_approx(mouth)
		for i: int in range(1,frames+1):
			var p := arc.sample(float(i)/frames)
			var step := previous.distance_to(p)*hz
			slowest = minf(slowest,step)
			fastest = maxf(fastest,step)
			previous = p
		contact = contact and previous.is_equal_approx(foot)
	_check.call(contact and slowest > 360.0 and fastest < 2050.0, "레이드 운석(%dHz): 세 궤적의 입·착탄점 일치, 속도 %.0f~%.0fpx/초" % [hz,slowest,fastest])
	var advancing := true
	for duration: float in [RaidKeeper.BREATH_LEAD,RaidKeeper.SWEEP_LEAD,RaidKeeper.CROSS_LEAD]:
		var n := roundi(duration*hz)
		var last := 0.0
		for i: int in range(1,n+1):
			var front := RaidArena._jet_front(float(i)/n)
			advancing = advancing and (front-last)*hz > 1.8 and (i == n or front < 1.0)
			last = front
		advancing = advancing and is_equal_approx(last,1.0)
	_check.call(advancing,"레이드 화염(%dHz): 직사·쓸어내기·교차 모두 마지막 프레임까지 전진 후 착탄" % hz)


## 삼연발은 표식 세 곳에서 따로 튀며 같은 전투 시각을 다시 그려도 입자가 움직이지 않는다.
func _fire_sparks(battle: Battle) -> void:
	var fx := battle.raid.stage._salvo
	var saved := fx._cycle
	var clock := RaidTimeline.new(saved.cfg,battle.duration)
	fx._cycle = clock
	clock.phase = 2
	clock.salvo.begin(clock.cfg,2,0,2)
	var s := clock.salvo._make("meteor",5.85,1.85)
	clock.salvo.current = s
	clock.time = s.at+0.15
	fx.refresh(false,false)
	var paths := fx._embers._tips.duplicate()
	var lanes := 0
	for lane: int in range(-1,2):
		var foot := fx._project(s.origin+s.axis*(s.spacing*lane))
		for i: int in range(0, paths.size(), 2):
			if paths[i].distance_to(foot) < 60.0:
				lanes += 1
				break
	_check.call(lanes == 3 and paths.size() == fx._embers._color.size()*2, "레이드 불비: 세 착탄점마다 별도의 불티와 잔광")
	fx.refresh(false,false)
	_check.call(paths == fx._embers._tips, "레이드 불비: 멈춘 전투 시각에서는 잔불의 위치와 방향 유지")
	clock.salvo.current = null
	fx.refresh(false,false)
	_check.call(fx._embers._tips.is_empty() and fx._count == 0, "레이드 불비: 종료 후 잔상과 불티가 남지 않음")
	fx._cycle = saved
	fx.refresh(false,false)


func _twin_turn(dragon: RaidDragon, hz: int) -> void:
	var dt := 1.0 / hz
	dragon.look = 0.0
	dragon.mouth = 1.0
	dragon.act("recover", true)
	dragon.advance(RaidKeeper.BRACE_LEAD - RaidKeeper.TURN_LEAD)
	var previous := dragon.mouth_point()
	var fastest := 0.0
	dragon.act("torrent")
	for i: int in ceili(0.45 * hz):
		dragon.advance(dt)
		var here := dragon.mouth_point()
		fastest = maxf(fastest, here.distance_to(previous) * hz)
		previous = here
	_check.call(fastest < 10.0 and dragon._shoulders.is_zero_approx(),
			"레이드 쌍발 브레스(%dHz): 정면 발사 후 어깨를 천천히 펴기, 턱 최대 속도 %.1f칸/초" % [hz, fastest])
	dragon.mouth = 0.0
	dragon.act("perch", true)


func _damage_tracks(battle: Battle) -> void:
	var fx := battle._fx
	var numbers := bool(Profile.setting("damage_numbers"))
	Profile.data.settings.damage_numbers = true
	var collisions := 0
	var peak := 0
	var origin := battle.raid.keeper.global_position
	for frame: int in 60:
		fx._process(1.0 / 60.0)
		if frame in [0, 5, 10]:
			for i: int in 4:
				fx._on_monster_hit(origin, float(9 + i * 7), i == 3)
		var taken: Array[Rect2] = []
		for i: int in fx._text_runs.size():
			var label_data := fx._text_runs[i]
			if label_data.is_empty() or not label_data.boss or not fx._texts[i].visible:
				continue
			var box: Rect2 = label_data.bounds
			for earlier: Rect2 in taken:
				if box.intersects(earlier):
					collisions += 1
			taken.append(box)
		peak = maxi(taken.size(), peak)
	Profile.data.settings.damage_numbers = numbers
	_check.call(peak == 12 and collisions == 0, "레이드 피해 숫자: 연속 3회 일반·치명타 최대 %d개, 상승 중 겹침 %d건" % [peak, collisions])


## 판정 시계만 교체한다. 실제 발판을 확정한 뒤, 자세는 직접 지정하지 않고 전투와 같은 순서로 진행한다.
func _breath(battle: Battle, hz: int, side: int) -> void:
	var keeper := battle.raid.keeper
	var dragon := keeper.dragon
	var cam := battle._cam
	var feet := keeper.global_position
	var origin := cam.unproject_position(feet)
	var saved := keeper.cycle
	var clock := RaidTimeline.new(saved.cfg, battle.duration, side == 1)
	keeper.cycle = clock
	var lock := float(clock.cfg.lock_sec)
	var echo := float(clock.cfg.echo_sec)
	var launch := echo - RaidKeeper.BREATH_LEAD
	var stage := battle.raid.stage
	stage._cycle = clock
	clock.advance(lock - 1.0, clock.pads[side])
	var seen := 0
	var aimed := true
	var fixed := true
	var lift := -INF
	var lunge := INF
	var recoil := -INF
	var frames := 0
	var rebound_frames := 0
	var contact := false
	var connected := true
	var folded := false
	var protected := true
	var clips := {}
	var last_tip := 0.0
	var turn_steps := 0
	var recovery_steps := 0
	var impact_steps := 0
	var heart_step := 0.0
	var previous_heart := Vector3.INF
	var jaw_speed := 0.0
	var prior_mouth := Vector3.INF
	for tick: int in roundi((echo - lock + 2.46) * hz):
		clock.advance(1.0 / hz, Vector2.ZERO)
		keeper.sync()
		keeper._physics_process(1.0 / hz)
		if clock.time < lock:
			continue
		if dragon._state == "coil" and dragon._fold > 0.8 and dragon._pose.z < 0.90:
			folded = true
		if (seen > 0 or folded) and seen < BREATH_CLIPS.size() and dragon._clip == BREATH_CLIPS[seen]:
			seen += 1
		var head := dragon.head_point()
		var jaw := dragon.mouth_point()
		var heart := dragon.heart_point()
		if clock.time >= echo + RaidKeeper.RETURN_HIT and previous_heart.is_finite():
			heart_step = maxf(heart_step, previous_heart.distance_to(heart) * hz)
			if dragon._clip == "hit" and dragon._progress < 1.0:
				impact_steps += 1
		previous_heart = heart
		if dragon._progress < 1.0 and prior_mouth.is_finite():
			jaw_speed = maxf(jaw_speed, jaw.distance_to(prior_mouth) * hz)
			if dragon._clip == "breath":
				turn_steps += 1
			elif clock.time > echo and dragon._clip == "recover":
				recovery_steps += 1
		prior_mouth = jaw
		var height := cam.global_basis.y.dot(head - feet)
		var mouth := cam.unproject_position(dragon.mouth_point())
		fixed = fixed and dragon.global_position.is_equal_approx(feet) and mouth.y > cam.unproject_position(head).y
		stage._streams(clock.time - echo, false, 0.0)
		var jet := stage._jets[0]
		if jet.visible:
			var shader := jet.material as ShaderMaterial
			var span: Vector2 = shader.get_shader_parameter("span")
			if shader.get_shader_parameter("returning"):
				rebound_frames += 1
				connected = connected and clock.reflected and frames > 0
			else:
				frames += 1
				var zones := battle._fx._protected_bounds(cam)
				protected = protected and zones.size() == 3 and zones[-1].has_point(mouth) and zones[-1].has_point(cam.unproject_position(head))
				clips[dragon._cell_index] = true
				var tip := jet.position + Vector2.DOWN.rotated(jet.rotation) * jet.size.y * 0.5
				connected = connected and span.x == 0.0 and tip.distance_to(mouth) < 0.5 and span.y >= last_tip
				last_tip = span.y
				if is_equal_approx(clock.time, echo):
					var aim := cam.unproject_position(keeper.breath_targets()[0])
					var end := tip + Vector2.from_angle(jet.rotation) * jet.size.x
					contact = clock.reflected and is_equal_approx(span.y, 1.0) and end.distance_to(aim) < 0.5
		if clock.time < launch:
			lift = maxf(lift, height)
		elif clock.time <= echo:
			lunge = minf(lunge, height)
			aimed = aimed and dragon._clip == "breath" and (mouth.x - origin.x) * clock.pads[side].x > 0.0
		else:
			recoil = maxf(recoil, height)
	stage._cycle = saved
	stage._streams(saved.time - echo, false, 0.0)
	keeper.cycle = saved
	keeper.sync()
	var label := "레이드 용(%dHz · %s)" % [hz, "왼쪽" if side == 0 else "오른쪽"]
	_check.call(clock.reflected and seen == BREATH_CLIPS.size(), "%s: 웅크림 → 들숨 → 불길 → 반사 경직의 컷 %d장이 차례로" % [label, seen])
	_check.call(impact_steps >= floori(hz * 0.10) and heart_step < 23.0,
			"%s: 반사 피격 전환 %d컷, 역린 최대 속도 %.1f칸/초" % [label, impact_steps, heart_step])
	_check.call(aimed and fixed, "%s: 착지점을 유지하며 발사부터 명중까지 입에서 발판 방향으로 불을 뿜음" % label)
	_check.call(protected, "%s: 분사 중 피해 숫자가 피하는 영역에 머리와 입 모두 포함" % label)
	_check.call(mini(turn_steps, recovery_steps) >= floori(hz * 0.18) and jaw_speed < 27.0,
			"%s: 발사 전환 %d컷, 회수 전환 %d컷, 턱 최대 속도 %.1f칸/초" % [label, turn_steps, recovery_steps, jaw_speed])
	_check.call(minf(lift, recoil) - lunge > 0.4, "%s: 들숨 → 발사 → 반동에 맞춰 머리 높이 변화 %.2f → %.2f → %.2f" % [label, lift, lunge, recoil])
	_check.call(connected and contact and clips.size() == int(RaidDragon._meta.clips.breath.count),
			"%s: 불줄기가 모든 분사 컷의 입을 따라가고 15초에 발판 접촉" % label)
	_check.call(absi(frames - roundi(0.70 * hz)) <= 1 and absi(rebound_frames - roundi(0.63 * hz)) <= 1,
			"%s: 브레스 비행 0.36초와 잔압 0.34초(%d프레임), 반사 0.63초(%d프레임)" % [label, frames, rebound_frames])


func _sweep(battle: Battle, hz: int, side: int) -> void:
	var keeper := battle.raid.keeper
	var stage := battle.raid.stage
	var saved := keeper.cycle
	var clock := RaidTimeline.new(saved.cfg, battle.duration, side == 1)
	clock.advance(4.4, clock.pads[clock.first])
	clock.advance(10.6, Vector2.ZERO)
	clock.hit(99999)
	clock.advance(15.0, Vector2.ZERO)
	clock.next_round()
	clock.advance(4.4, clock.pads[clock.first])
	clock.advance(20.6, Vector2.ZERO)
	keeper.cycle = clock
	stage._cycle = clock
	var dt := 1.0 / hz
	var samples := 0
	var errors := 0
	var gap := 0.0
	var furthest := 0.0
	var last := 0.0
	var turn := 0.0
	var strike := float(clock.cfg.sweep_sec)
	var aligned := false
	var timing_ok := true
	var peak := 0
	var wake := false
	var fx := stage._salvo
	fx._cycle = clock
	for i: int in roundi((strike + RaidArena.BURN_SEC + 0.04 - clock.time)*hz):
		clock.advance(dt,Vector2.ZERO)
		keeper.sync()
		keeper._physics_process(dt)
		var age := clock.time - strike
		if absf(age) <= dt * 0.51:
			var target := keeper.sweep_target()
			aligned = Vector2(target.x, target.z).distance_to(keeper.sweep_origin()) < 0.01
		stage._streams(clock.time-float(clock.cfg.echo_sec),true,age)
		fx.refresh(false,false)
		peak = maxi(peak,fx._count)
		if age >= RaidKeeper.SWEEP_TAIL and not fx._embers._tips.is_empty():
			wake = true
		var jet := stage._jets[0]
		if age < -RaidKeeper.SWEEP_LEAD or age >= RaidKeeper.SWEEP_TAIL:
			if jet.visible:
				errors += 1
			continue
		var mat := jet.material as ShaderMaterial
		var origin := jet.position + Vector2.DOWN.rotated(jet.rotation) * jet.size.y * 0.5
		var mouth := battle._cam.unproject_position(keeper.dragon.mouth_point())
		gap = maxf(gap,origin.distance_to(mouth))
		var bend := float(mat.get_shader_parameter("bend"))
		var spill := float(mat.get_shader_parameter("contact"))
		if age <= 0.0:
			timing_ok = timing_ok and spill == 0.0
		elif age > 0.12:
			timing_ok = timing_ok and spill >= 0.99
		if samples > 0:
			turn = maxf(turn,absf(bend-last))
		last = bend
		samples += 1
		if not jet.visible or stage._jets[1].visible or keeper.dragon._clip != "breath":
			errors += 1
		if age >= 0.0 and age <= RaidKeeper.SWEEP_TRAVEL:
			var end := origin + Vector2.from_angle(jet.rotation)*jet.size.x
			var fire := keeper.sweep_target()
			furthest = maxf(furthest,fire.x*(1.0 if side == 1 else -1.0))
			if end.distance_to(battle._cam.unproject_position(fire)) > 0.5 or float(mat.get_shader_parameter("power")) < 0.99:
				errors += 1
	keeper.cycle = saved
	stage._cycle = saved
	var clear := fx._count == 0 and fx._embers._tips.is_empty()
	fx._cycle = saved
	fx.refresh(false,false)
	keeper.sync()
	stage._streams(saved.time-float(saved.cfg.echo_sec),false,0.0)
	var label := "레이드 쓸어내기(%dHz · %s)" % [hz, "왼쪽" if side == 0 else "오른쪽"]
	_check.call(timing_ok and wake and clear and peak > 24 and peak <= fx.CAPACITY,
			"%s: 착탄 후에만 확산, 분사 종료 뒤 잔불과 소멸, 최대 %d갈래" % [label,peak])
	_check.call(aligned, "%s: 첫 착탄점이 마법진의 눈과 일치" % label)
	_check.call(errors == 0 and gap < 0.5 and absf(samples*dt-1.88) <= dt,
			"%s: %d프레임 동안 입과 불줄기의 최대 간격 %.3fpx, 끊김 %d" % [label,samples,gap,errors])
	_check.call(furthest > 9.2 and turn < 0.3, "%s: 불길 끝이 %.2f칸까지 도달, 굽힘 최대 변화 %.3f" % [label,furthest,turn])


func _distinct_points(dragon: RaidDragon, cam: Camera3D) -> bool:
	var points := PackedVector2Array()
	for point: Vector3 in [dragon.head_point(), dragon.mouth_point(), dragon.heart_point()]:
		if not point.is_finite() or cam.is_position_behind(point):
			return false
		var projected := cam.unproject_position(point)
		if not projected.is_finite():
			return false
		for prior: Vector2 in points:
			if projected.is_equal_approx(prior):
				return false
		points.append(projected)
	return true
