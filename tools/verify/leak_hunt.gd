## 메모리 누수 찾기: 같은 화면을 여러 번 열고 닫으며 객체 · 노드 · 자원 · 자동 로드에 걸린 신호 수가 늘어나는지 센다.
## 사용: godot --headless --path . res://tools/verify/leak_hunt.tscn [-- [wide] [steam] <이름> ...]   (이름을 안 주면 모두)
## 먼저 객체 수가 멈출 때까지 돌려 캐시가 차는 몫을 빼고, 그 뒤 바퀴마다 늘어난 수를 본다. 종료 코드 = 새는 화면 수
extends Node

## 캐시가 찰 때까지 돌리는 바퀴: 적어도 WARM, 멈추지 않으면 WARM_MOST 까지 (따로 불러오는 그림은 여러 바퀴에 걸쳐 찬다)
const WARM := 2
const WARM_MOST := 8
const ROUNDS := 5
## 바퀴마다 이보다 많이 늘면 새는 것으로 본다 (시계 · 소리처럼 스스로 도는 것의 흔들림을 뺀 값)
const SLACK := 2.0
const AUTOLOADS := ["Events", "Profile", "Backend", "Router", "GameDB", "Sfx", "Pad"]

var _cases: Dictionary[String, Callable] = {}
var _leaks := 0
## 새는 화면을 한 번 더 열어 누가 들고 있는지 이름을 찾는 중
var _naming := false


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://leak_hunt_%d.json" % OS.get_process_id())
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.unlock_all = true
	Profile.set_setting("language", "ko")
	Profile.select_class("bellkeeper")
	var wanted := Array(OS.get_cmdline_user_args())
	get_tree().root.size = Vector2i(2276, 1280) if "wide" in wanted else Vector2i(720, 1280)
	Edition.steam = "steam" in wanted
	wanted = wanted.filter(func(arg: String) -> bool: return arg not in ["wide", "steam"])
	var stars := {}
	for id: String in GameDB.stage_ids():
		stars[id] = 3
	Profile.data["story"] = { "stars": stars, "stage": "forest_3" }
	_cases = {
		"preview": _preview, "lobby": _lobby, "tabs": _tabs, "sheets": _sheets, "guide": _guide, "aura": _aura, "enhance": _enhance, "pull": _pull,
		"battle": _battle.bind({ "stage_id": "forest_3" }), "snow": _battle.bind({ "stage_id": "pass_7" }), "isle": _battle.bind({ "stage_id": "isle_7" }), "sluice": _battle.bind({ "stage_id": "isle_1" }),
		"boss": _battle.bind({ "mode": "boss" }), "endless": _battle.bind({ "mode": "endless" }), "fight": _fight, "result": _result, "turn": _turn,
	}
	var seen := 0
	for id: String in _cases:
		if wanted.is_empty() or id in wanted:
			seen += 1
			await _measure(id, _cases[id])
	print("leak_hunt: 화면 %d개 중 새는 화면 %d · 기록된 오류 %d" % [seen, _leaks, GameLog.error_count])
	get_tree().quit(_leaks if seen > 0 else 1)


func _measure(id: String, act: Callable) -> void:
	var first := {}
	var began := Time.get_ticks_msec()
	var warm := 0
	var before := -1.0
	while warm < WARM_MOST:
		await act.call()
		await _settle()
		first = _count()
		warm += 1
		if warm >= WARM and is_equal_approx(before, float(first["objects"])):
			break
		before = float(first["objects"])
	for i: int in ROUNDS:
		await act.call()
		await _settle()
	var last := _count()
	var grown: Array[String] = []
	var leaking := false
	for key: String in last:
		var each := (float(last[key]) - float(first[key])) / ROUNDS
		if absf(each) >= 0.2:
			grown.append("%s %+.1f" % [key, each])
		if each > SLACK and key != "resources" or (key.begins_with("신호") and each >= 1.0) or (key == "orphans" and each >= 1.0):
			leaking = true
	if leaking:
		_leaks += 1
		_name_orphans()
		_naming = true
		await act.call()
		_naming = false
	print("%s %-8s %5d ms  바퀴마다 %s" % ["✗" if leaking else "✓", id, (Time.get_ticks_msec() - began) / (warm + ROUNDS), ", ".join(grown) if not grown.is_empty() else "변화 없음"])


## 나무에 붙지 않고 남은 노드가 무엇인지 (스크립트 · 이름 · 자식 수)
func _name_orphans() -> void:
	var kinds := {}
	for id: int in Node.get_orphan_node_ids():
		var node := instance_from_id(id) as Node
		if node == null or node.get_parent() != null:
			continue
		var script := node.get_script() as Script
		var tag := "%s %s (자식 %d)" % [node.get_class(), script.resource_path.get_file() if script != null else str(node.name), node.get_child_count()]
		if script == null and node is Control:
			tag += " 글 '%s' 도움말 '%s' 신호 %s 꾸밈 %s" % [str(node.get("text")), (node as Control).tooltip_text + (node as Control).accessibility_name, _wires(node), _looks(node)]
		kinds[tag] = int(kinds.get(tag, 0)) + 1
	for tag: String in kinds:
		print("    남은 노드 %dx %s" % [kinds[tag], tag])


## 멤버로 만들어 놓고 화면에 붙이지 않은 노드: 주인이 사라지면 그대로 남는다
func _name_unplaced(root_node: Node) -> void:
	var seen := {}
	var queue: Array[Object] = [root_node]
	queue.append_array(root_node.find_children("*", "", true, false))
	while not queue.is_empty():
		var thing: Object = queue.pop_back()
		if thing == null or seen.has(thing.get_instance_id()):
			continue
		seen[thing.get_instance_id()] = true
		var script := thing.get_script() as Script
		if script == null:
			continue
		for prop: Dictionary in thing.get_property_list():
			if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
				continue
			var value: Variant = thing.get(prop["name"])
			if value is Node and is_instance_valid(value) and (value as Node).get_parent() == null:
				print("    붙이지 않은 노드 %s.%s (%s)" % [script.resource_path.get_file(), prop["name"], (value as Node).get_class()])
			elif value is RefCounted and (value as Object).get_script() != null:
				queue.append(value)


func _looks(node: Node) -> String:
	var out: Array[String] = []
	for prop: Dictionary in node.get_property_list():
		var key := str(prop["name"])
		if (key.begins_with("theme_override") or key in ["size", "custom_minimum_size", "focus_mode"]) and node.get(key) != null:
			out.append("%s=%s" % [key.get_file(), str(node.get(key)).left(40)])
	return ", ".join(out) + " meta " + str(node.get_meta_list())


## 이 노드의 신호를 듣는 함수 이름들 (누가 만들었는지 짚는 실마리)
func _wires(node: Node) -> String:
	var out: Array[String] = []
	for s: Dictionary in node.get_signal_list():
		for wire: Dictionary in node.get_signal_connection_list(s["name"]):
			var to := (wire["callable"] as Callable).get_object()
			var script := to.get_script() as Script if to != null else null
			out.append("%s→%s.%s" % [s["name"], script.resource_path.get_file() if script != null else "?", (wire["callable"] as Callable).get_method()])
	return ", ".join(out)


func _count() -> Dictionary:
	var out := {
		"objects": Performance.get_monitor(Performance.OBJECT_COUNT), "nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), "orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
	}
	for name_of: String in AUTOLOADS:
		var node := get_tree().root.find_child(name_of, false, false)
		if node == null:
			continue
		for s: Dictionary in node.get_signal_list():
			var hung := node.get_signal_connection_list(s["name"]).size()
			if hung > 0:
				out["신호 %s.%s" % [name_of, s["name"]]] = hung
	return out


func _settle() -> void:
	for i: int in 6:
		await get_tree().process_frame


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _open_lobby(tab := "battle") -> Lobby:
	var lobby := (load(Routes.LOBBY) as PackedScene).instantiate() as Lobby
	lobby.enter({ "tab": tab })
	add_child(lobby)
	await _settle()
	return lobby


func _close(node: Node) -> void:
	if _naming:
		_name_unplaced(node)
	node.queue_free()
	await _settle()


func _preview() -> void:
	var preview := HeroPreview.new()
	preview.size = Vector2(300, 300)
	preview.aura_view = 3
	add_child(preview)
	for cls: String in ["bellkeeper", "swordsman", "mage"]:
		preview.show_hero(cls, "")
		await get_tree().process_frame
	await _close(preview)


func _lobby() -> void:
	await _close(await _open_lobby())


func _tabs() -> void:
	var lobby := await _open_lobby()
	for tab: String in ["character", "tower", "weapon", "gacha", "battle"]:
		lobby.select_tab(tab, false)
		await _settle()
	await _close(lobby)


func _sheets() -> void:
	var lobby := await _open_lobby()
	for open: Callable in [lobby.open_attendance, lobby.open_daily, lobby.open_events, lobby.open_mail, lobby.open_community, lobby.open_elements, lobby.open_wings,
			lobby.open_invite, lobby.open_account, lobby._ranking.open, lobby._boss.open, lobby._settings.show]:
		open.call()
		await _settle()
		lobby._close_side_menu()
	await _close(lobby)


## 가이드북: 봉인된 장과 열린 장을 모두 넘기고 닫았다가 다시 편다. 마지막 장은 봉인이 풀리는 도중에 덮는다
func _guide() -> void:
	var lobby := await _open_lobby()
	var guide := lobby.entry.guide
	Profile.set_setting(Guide.KEPT, {})
	Guide.settle_chapters()
	for pass_no: int in 2:
		guide.open_book()
		for chapter: String in GuideBook.CHAPTERS:
			guide.book.turn_to(chapter)
			await get_tree().process_frame
		guide.book.shut()
		for chapter: String in GameDB.bal("guide.chapters", {}):
			Guide.open_chapter(chapter)
	guide.bookmark.tell(["echo"], 0.2)
	for room: String in RoomTour.rooms():
		guide.rooms.visit(room)
		await _settle()
		guide.rooms.next()
	guide.rooms.leave()
	await _settle()
	guide.open_book("echo")
	await get_tree().process_frame
	await _close(lobby)


func _aura() -> void:
	var lobby := await _open_lobby("character")
	lobby._character_page.shelf.aura.pressed.emit()
	await _settle()
	var sheet := lobby._aura as AuraSheet
	for id: String in ["strike", "wings", "character"]:
		sheet.pick(id)
		await get_tree().process_frame
	for i: int in sheet.panel.rungs.size():
		sheet.panel.rungs[i].pressed.emit()
		await get_tree().process_frame
	await _close(lobby)


func _enhance() -> void:
	Profile.data["wallet"]["coins"] = 9000000
	Profile.data["enhance"] = { "levels": {}, "spent": {}, "aura": {} }
	var lobby := await _open_lobby("character")
	lobby._character_page.loadout.enhance_button.pressed.emit()
	await _wait(0.3)
	await _close(lobby)


func _pull() -> void:
	Profile.data["wallet"]["gems"] = 900000
	var lobby := await _open_lobby("gacha")
	lobby._shop_page.show_section("gacha")
	await _settle()
	lobby._gacha_page.pull(10)
	await _wait(1.0)
	await _close(lobby)


func _open_battle(params: Dictionary) -> Battle:
	var battle := (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	battle.enter(params.merged({ "class_id": "bellkeeper" }))
	add_child(battle)
	await _settle()
	return battle


func _battle(params: Dictionary) -> void:
	var battle := await _open_battle(params)
	await _wait(0.5)
	await _close(battle)


## 마물이 나오고 싸우고 쓰러지는 판
func _fight() -> void:
	var battle := await _open_battle({ "stage_id": "forest_3" })
	for i: int in 12:
		var id: String = ["goblin", "slime", "bat"][i % 3]
		if not battle._monster_pools.has(id):
			continue
		var foe := (battle._monster_pools[id] as ObjectPool).acquire() as Monster
		var at := battle._players[0].global_position + Vector3(1.0 + i * 0.2, 0.0, 0.5)
		foe.spawn(id, GameDB.get_monster(id), at, 1.0, PackedVector2Array(), 0.0, battle._layout)
	await _wait(1.6)
	await _close(battle)


## 이기고 지는 판의 결과 창 · 일시정지 · 전투 정보
func _result() -> void:
	for won: bool in [true, false]:
		var battle := await _open_battle({ "stage_id": "forest_3" })
		battle._end(won, "time" if won else "circle")
		await _wait(0.4)
		get_tree().paused = false
		await _close(battle)


## 화면을 돌린다 (세로 ⇄ 가로): 같은 부품을 옮겨 쓰는 용사 · 무기 · 타워 탭
func _turn() -> void:
	var lobby := await _open_lobby("character")
	var was := get_tree().root.size
	for size: Vector2i in [Vector2i(2276, 1280), Vector2i(720, 1280), was]:
		get_tree().root.size = size
		for tab: String in ["character", "weapon", "tower", "battle"]:
			lobby.select_tab(tab, false)
			await _settle()
	await _close(lobby)
