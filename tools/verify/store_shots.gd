## 스토어(Google Play) 스크린샷 장면 8개를 한 언어로 찍는다 (캡션 · 틀 합성은 docs/STORE_ASSETS.md).
## 화면이 필요하므로 --headless 없이, 모니터에 들어가는 9:16 창으로:
##   godot --path . --resolution 792x1408 res://tools/verify/store_shots.tscn -- --lang=ko [--only=boss,legend] [--iphone]   (--fixed-fps 30 … --only=war 또는 war_snow,war_void = 전쟁 장면 연속 촬영)
## 결과: evidence/store_<언어>_<날짜_시각>/ (01_start · 02_fight · 03_cards · 04_boss · 05_tower · 06_legend · 07_endless · 08_enhance · 09_frost · 10_shop(App Store 상품 심사용) .png, summary.json). 종료 코드 = 어긋난 수
## 장면 만들기는 hud_shots · combat_shots · story_shots · gacha_shots · endless_run 과 같다.
extends Node

## App Store 6.9인치 (화면보다 길어 테두리 없는 창으로)
const IPHONE := Vector2i(1320, 2868)
const TOWER_SPOTS := 5
const SPOT_GAP := 3.5
const ROAD_REACH := 3.5
const MONSTERS_PER_GATE := 7
const STEPS_FROM_CORE := 4
const FROST_STAGE := "pass_7"
const WALLET := { "coins": 12500, "gems": 860 }
const ENDLESS_SPEED := 6.0
const ENDLESS_BANNER_SEC := 62.0
## 골렘은 아래쪽 관문 길로, 마법진에서 이만큼 떨어진 자리에 (북쪽이면 「보스 등장!」 띠에 가린다)
const BOSS_GATE := "south"
const BOSS_STEPS_FROM_CORE := 5
## 「보스 등장!」 띠가 떠 있고 골렘이 아직 수호석을 가리지 않을 때
const BOSS_SEC := 0.7
## 무리를 이만큼 뒤에 세우고, 타워 설치 띠가 사라질 때까지 싸우게 둔 뒤 찍는다
const CROWD_BACK := 5
const CROWD_SEC := 3.2
## 전쟁 장면 (--only=war): 길마다 떼로 몰려오는 마물 사이에서 그 용사가 실제로 가진 기술이 터지는 순간을 이어서 찍어 고른다. 이름 → 용사 · 무기 · 자리 (endless = 무한 모드)
const WARS := {
	"war_fire": ["pyromancer", "inferno_core", "isle_8"], "war_ink": ["archivist", "inkcloud_brush", "forest_10"],
	"war_void": ["warlock", "void_scepter", "endless"], "war_whirl": ["swordsman", "royal_blade", "forest_10"],
	"war_frost": ["frost_witch", "glacier_heart", "pass_10"], "war_night": ["pyromancer", "inferno_core", "endless"],
	"war_snow": ["swordsman", "royal_blade", "pass_10"],
}
const HORDE := 150
const WAR_FRAMES := 14
const ARMY_ARC := 200.0
const ARMY_AHEAD := 5.4
const ROW_GAP := 1.05
const SEAT_GAP := 1.15
const WAR_STEP := 3

var _dir := ""
var _lang := "ko"
var _only := PackedStringArray()
var _shots: Array[String] = []
var _problems: Array[String] = []
var _errors_before := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--lang="):
			_lang = arg.trim_prefix("--lang=")
		elif arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",")
		elif arg == "--iphone":
			get_window().borderless = true
			get_window().size = IPHONE
			await _wait(0.3)
			_expect(get_window().size == IPHONE, "창이 %s 로 커짐 (지금 %s)" % [IPHONE, get_window().size])
	_dir = "res://evidence/store_%s_%s/" % [_lang, Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_errors_before = GameLog.error_count
	Profile.unlock_all = true
	Profile.open("user://verify_store.json")
	Profile.set_setting("language", _lang)
	_expect(TranslationServer.get_locale().begins_with(_lang), "언어가 %s 로 바뀜" % _lang)
	Profile.data["wallet"] = WALLET.duplicate()
	var scenes := { "start": _start_shot, "fight": _fight_shot, "cards": _cards_shot, "boss": _boss_shot,
			"lobby": _lobby_shots, "legend": _legend_shot, "endless": _endless_shot, "frost": _frost_shot }
	if not _only.is_empty() and _only[0].begins_with("war"):
		scenes = { "war": _war_shots }
	for scene: String in scenes:
		if _only.is_empty() or scene in _only or scene == "war":
			await (scenes[scene] as Callable).call()
	var result := { "lang": _lang, "size": get_viewport().get_visible_rect().size, "shots": _shots, "problems": _problems,
			"errors_logged": GameLog.error_count - _errors_before }
	JsonIO.write(_dir + "summary.json", result, false)
	GameLog.info("Verify", "스토어 장면 저장: %s  %s" % [ProjectSettings.globalize_path(_dir), JSON.stringify(result)])
	get_tree().paused = false
	get_tree().quit(_problems.size())


## 1. 전투 시작 05:00 · "슬라임이 몰려온다!" (hud_shots play)
func _start_shot() -> void:
	var battle := await _battle({ "class_id": "swordsman" })
	Events.gold_changed.emit(120)
	Events.circle_hp_changed.emit(640.0, 1000.0)
	Events.player_hp_changed.emit(90.0, 160.0)
	battle.set_process(false)
	battle._hud.set_build_available(false)
	await _shot("01_start")
	await _close(battle)


## 2. 타워 5개 + 관문마다 몬스터 무리가 마법진 앞에서 싸우는 순간 (combat_shots)
func _fight_shot() -> void:
	var battle := await _battle({ "class_id": "swordsman" })
	_crowd(battle, false, CROWD_BACK)
	await _play(battle, CROWD_SEC)
	await _shot("02_fight", 0.0)
	await _close(battle)


## 3. 보급 카드 3장 (hud_shots upgrade)
func _cards_shot() -> void:
	var battle := await _battle({ "class_id": "swordsman" })
	battle._upgrades._rng.seed = 7
	battle._hud.show_upgrade(battle._upgrades.roll(int(GameDB.bal("supply.choices", 3))), 10.0)
	await _shot("03_cards")
	await _close(battle)


## 4. 고대 골렘이 마법진 바로 앞까지 와서 싸우는 장면 + 보스 막대
func _boss_shot() -> void:
	var battle := await _battle({ "class_id": "swordsman" })
	_crowd(battle, true)
	await _play(battle, BOSS_SEC)
	await _shot("04_boss", 0.0)
	await _close(battle)


## 5. 타워 탭 · 8. 용사 탭 (story_shots tab_tower · tab_character)
func _lobby_shots() -> void:
	var lobby := await _lobby({})
	lobby.select_tab("tower", false)
	await _shot("05_tower")
	lobby.select_tab("character", false)
	await _shot("08_enhance")
	lobby.select_tab("gacha", false)
	lobby._shop_page.show_section("currency")
	await _shot("10_shop", 0.8)
	lobby.queue_free()
	await _wait(0.2)


## 6. 전설 화염술사 컷인 (gacha_shots legend_cutin)
func _legend_shot() -> void:
	var lobby := await _lobby({ "tab": "gacha" })
	var page: GachaPage = lobby._gacha_page
	page.open_pool("character")
	await _wait(0.3)
	var reveal := page.reveal
	var legend: Array[Dictionary] = [{ "item": "pyromancer", "rarity": "legend", "new": true, "count": 1 }]
	reveal.play("character", legend)
	reveal.open()
	var target: float = reveal.plan.reveal_at[0] + reveal.plan.teases[0] + 1.35
	var left: float = reveal.plan.done_at + 5.0
	while reveal.is_playing() and reveal._t < target and left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time()
	_expect(reveal._t >= target, "전설 컷인까지 진행됨")
	await _snap("06_legend")
	reveal.close()
	lobby.queue_free()
	await _wait(0.2)


## 7. 무한 모드 「긴 밤」 고리 2: 띠가 사라진 뒤 타워와 무리가 맞붙은 순간
func _endless_shot() -> void:
	var battle := await _battle({ "class_id": "swordsman", "mode": EndlessPlan.MODE })
	Engine.time_scale = ENDLESS_SPEED
	var real := 0.0
	while battle.state != Battle.State.ENDED and battle.elapsed < ENDLESS_BANNER_SEC and real < 30.0:
		await get_tree().process_frame
		real += get_process_delta_time() / ENDLESS_SPEED
	_expect(battle.elapsed >= ENDLESS_BANNER_SEC, "무한 모드가 고리 2 까지 진행됨")
	Engine.time_scale = 1.0
	_crowd(battle, false, CROWD_BACK)
	await _play(battle, CROWD_SEC)
	await _snap("07_endless")
	await _close(battle)


## 9. 2장 설원에서 싸우는 순간
func _frost_shot() -> void:
	var battle := await _battle({ "class_id": "swordsman", "stage_id": FROST_STAGE })
	_crowd(battle, false, CROWD_BACK)
	await _play(battle, CROWD_SEC)
	await _shot("09_frost", 0.0)
	await _close(battle)


func _war_shots() -> void:
	for label: String in WARS.keys().filter(func(id: String) -> bool: return "war" in _only or id in _only):
		var plan: Array = WARS[label]
		Profile.gain("weapon", plan[1])
		Profile.equip_weapon(plan[0], plan[1])
		var params := { "class_id": plan[0] }
		params.merge({ "mode": EndlessPlan.MODE } if plan[2] == "endless" else { "stage_id": plan[2] })
		var battle := await _battle(params)
		_crowd(battle, false, CROWD_BACK * 4)
		await _play(battle, 3.0)
		_horde(battle)
		await _play(battle, 0.5)
		for run: Dictionary in battle._skills._runs:
			battle._skills.fire(run)
		for n: int in WAR_FRAMES:
			for skip: int in WAR_STEP:
				await get_tree().process_frame
			await _snap("%s_%02d" % [label, n])
		await _close(battle)


## 용사 앞(화면 위쪽)을 메우고 밀고 내려오는 군대: 용사를 가운데로 한 부채꼴에 줄지어 세우고 수호석으로 걷게 한다
func _horde(battle: Battle) -> void:
	var kinds: Array = GameDB.monsters.keys().filter(func(id: String) -> bool: return battle._spawner._pools.has(id) and not bool(GameDB.monsters[id].get("is_boss", false)))
	var gates: Array = battle._layout.common_gate_ids()
	var hero: Player = battle._players[0]
	var core := battle._circle.global_position
	hero.global_position = Vector3(core.x + 0.6, 0.0, core.z - ARMY_AHEAD)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var made := 0
	var row := 0
	while made < HORDE and row < 30:
		var far := 2.9 + row * ROW_GAP
		var wide := deg_to_rad(ARMY_ARC)
		var seats := maxi(3, int(far * wide / SEAT_GAP))
		for seat: int in seats:
			var m := battle._spawner.call_one({ "monster": kinds[rng.randi() % kinds.size()], "hp": 3.0 }, 0.0, str(gates[made % gates.size()]))
			if m == null:
				return
			made += 1
			var a := -PI * 0.5 + wide * ((seat + 0.5 + rng.randf_range(-0.3, 0.3)) / seats - 0.5)
			var at := Vector2(hero.global_position.x + cos(a) * far, hero.global_position.z + sin(a) * far + rng.randf_range(-0.3, 0.3))
			m._path_i = m._path.size() - 1
			m.global_position = Vector3(at.x, battle._layout.height_at(at), at.y)
		row += 1


## combat_shots 와 같은 배치: 마법진 둘레에 타워 5개, 관문마다 몬스터 무리를 마법진 가까이에 둔다. boss 면 골렘을 맨 앞에.
func _crowd(battle: Battle, boss: bool, back := 0) -> void:
	battle._wallet.add(2000)
	var hero: Player = battle._players[0]
	var ids: Array = GameDB.towers.keys()
	var spots: Array[Vector2] = battle._layout.build_spots(Vector2.ZERO, TOWER_SPOTS + 1, SPOT_GAP, ROAD_REACH)
	var stand: Vector2 = spots.pop_back()
	for i: int in spots.size():
		hero.global_position = Vector3(spots[i].x, battle._layout.height_at(spots[i]), spots[i].y)
		battle.request_build(ids[i % ids.size()])
	# 마지막 자리는 비워 용사가 선다: 길 위에 서면 "지을 수 없어요" 안내가 함께 찍힌다
	hero.global_position = Vector3(stand.x, battle._layout.height_at(stand), stand.y)
	var kinds: Array = GameDB.monsters.keys().filter(func(id: String) -> bool: return battle._spawner._pools.has(id) and not bool(GameDB.monsters[id].get("is_boss", false)))
	var gates: Array = battle._layout.common_gate_ids()
	if boss:
		battle._spawner.call_one({ "monster": "golem_boss" }, 0.0, BOSS_GATE if BOSS_GATE in gates else str(gates.back()))
	for gate: String in gates:
		for n: int in MONSTERS_PER_GATE:
			battle._spawner.call_one({ "monster": kinds[n % kinds.size()] }, 0.0, gate)
	var row := 0
	for node: Node in get_tree().get_nodes_in_group("monsters"):
		var m: Monster = node
		var near := BOSS_STEPS_FROM_CORE if bool(GameDB.monsters.get(m.monster_id, {}).get("is_boss", false)) else STEPS_FROM_CORE + back + (row % MONSTERS_PER_GATE)
		row += 1
		var at := maxi(1, m._path.size() - near)
		m._path_i = at
		m.global_position = Vector3(m._path[at - 1].x, 0.0, m._path[at - 1].y)
		if bool(GameDB.monsters.get(m.monster_id, {}).get("is_boss", false)):
			Events.boss_hp_changed.emit(m.max_hp * 0.8, m.max_hp)


func _battle(params: Dictionary) -> Battle:
	var battle := (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	battle.enter(params)
	add_child(battle)
	await _wait(0.5)
	return battle


## 전투 시계로 기다린다: 첫 화면 준비에 걸린 시간이 달라도 늘 같은 순간이 찍힌다
func _play(battle: Battle, sec: float) -> void:
	var until := battle.elapsed + sec
	while battle.state == Battle.State.RUNNING and battle.elapsed < until:
		await get_tree().process_frame


func _close(battle: Battle) -> void:
	battle.queue_free()
	Events.boss_hp_changed.emit(0.0, 1.0)
	await _wait(0.3)


func _lobby(params: Dictionary) -> Lobby:
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter(params)
	add_child(lobby)
	await _wait(0.5)
	return lobby


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_problems.append(what)
		GameLog.error("Verify", "기대와 다름: " + what)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _shot(label: String, delay := 0.35) -> void:
	if delay > 0.0:
		await _wait(delay)
	await _snap(label)


func _snap(label: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		GameLog.error("Verify", "스크린샷 실패 (--headless 로 실행했나요?)")
		return
	img.save_png(_dir + "%s.png" % label)
	_shots.append(label)
