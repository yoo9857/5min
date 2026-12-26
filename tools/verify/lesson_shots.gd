## 수련원 공책 증거 → evidence/lessons_<시각>_<방향>/: 로비 수업(여는 장 · 따라 하기 · 도장) · 전투 안 수업과 도움말 × 언어 4개.
##   godot --path . res://tools/verify/lesson_shots.tscn [-- wide] [lang=ko]
##   godot --path . res://tools/verify/lesson_shots.tscn -- rooms [wide] [lang=ko]      방 둘러보기 다섯 방만
##   godot --path . res://tools/verify/lesson_shots.tscn -- scenes      움직이는 그림을 모두 여섯 순간씩 한 장에
## 종이가 화면을 벗어나거나 누를 단추를 가리거나, 같은 안내의 종이 · 띠 크기가 글에 따라 달라지면 summary.json 의 issues 에 적고 종료 코드 = 그 수
extends Node

const MOMENTS := 6

var _dir := ""
var _wide := "wide" in OS.get_cmdline_user_args()
var _issues: Array[String] = []
## 안내의 종류마다 종이 · 띠의 크기 (언어 · 글 길이가 달라도 하나여야 한다)
var _sizes := {}


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var film := "scenes" in OS.get_cmdline_user_args()
	var way := "scenes" if film else "wide" if _wide else "tall"
	_dir = "res://evidence/lessons_%s_%s/" % [Time.get_datetime_string_from_system().replace(":", "").replace("T", "_"), way]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var langs: Array[String] = ["ko", "en", "ja", "zh"]
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("lang="):
			langs = [arg.trim_prefix("lang=")]
	Profile.open("user://verify_lessons_%s_%s.json" % [way, "".join(langs)])
	if film:
		await _film()
		langs = []
	else:
		ScreenMode.apply(_wide)
		await _wait(0.6)
	for code: String in langs:
		if "rooms" in OS.get_cmdline_user_args():
			await _room_shots(code)
			continue
		await _lobby_shots(code)
		await _battle_shots(code)
	for kind: String in _sizes:
		if (_sizes[kind] as Dictionary).size() > 1:
			_issues.append("%s 크기가 여럿: %s" % [kind, _sizes[kind]])
	JsonIO.write(_dir + "summary.json", { "issues": _issues }, false)
	print("lessons: ", ProjectSettings.globalize_path(_dir), " ", _issues)
	get_tree().quit(mini(_issues.size(), 100))


## 장면마다 한 줄, 시간 순서로 여섯 칸
func _film() -> void:
	var ids: Array = LessonScene.SCENES.keys()
	for half: int in ceili(ids.size() / 5.0):
		var grid := GridContainer.new()
		grid.columns = MOMENTS
		add_child(grid)
		for id: String in ids.slice(half * 5, half * 5 + 5):
			for part: int in MOMENTS:
				var cell := LessonScene.new(Vector2(390, 165))
				grid.add_child(cell)
				cell.play(id)
				cell.clock = float(LessonScene.SCENES[id]) * (part + 0.6) / MOMENTS
				cell.set_process(false)
		var space := get_viewport().get_visible_rect().size
		await _wait(0.2)
		grid.scale = Vector2.ONE * minf(space.x / grid.size.x, space.y / grid.size.y)
		await _wait(0.1)
		await _shot("scenes_%d" % (half + 1))
		grid.queue_free()


func _measure(kind: String, size: Vector2, label: String) -> void:
	(_sizes.get_or_add(kind, {}) as Dictionary).get_or_add(Vector2i(size.round()), label)


func _enter_lobby(code: String) -> Lobby:
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.set_setting("language", code)
	Profile.set_setting("landscape", _wide)
	Profile.data["gacha"] = { "owned": {}, "pity": {}, "free": {} }
	Profile.data["wallet"] = { "coins": 50000, "gems": 900 }
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await _wait(0.5)
	return lobby


func _room_shots(code: String) -> void:
	var lobby := await _enter_lobby(code)
	var rooms := lobby.entry.guide.rooms
	for id: String in RoomTour.rooms():
		rooms.visit(id)
		await _wait(RoomTour.SETTLE_SEC + 0.4)
		if rooms._spots != RoomTour.rooms()[id]:
			_issues.append("%s %s 비출 곳이 빠짐 %s" % [code, id, rooms._spots])
		while rooms.room != "":
			await _wait(0.3)
			var label := "%s_room_%s_%s" % [code, id, rooms._spots[rooms._at]]
			lobby.entry.guide.note.words.visible_ratio = 1.0
			await _check(lobby.entry.guide, label)
			rooms.next()
	lobby.queue_free()
	await _wait(0.1)


func _lobby_shots(code: String) -> void:
	var lobby := await _enter_lobby(code)
	var guide := lobby.entry.guide
	await _open(guide, "fight", code + "_01_fight")
	await _follow(guide, code + "_01_fight_do")
	Profile.data["stats"] = { "plays": 1 }
	guide._finish()
	guide.note.hide()
	for id: String in ["fight", "build", "supply", "mix"]:
		Guide.learn(id)
	await _wait(0.3)
	await _shot(code + "_00_goal")
	await _open(guide, "enhance", code + "_05_enhance")
	await _follow(guide, code + "_05_enhance_1")
	lobby.select_tab("character")
	await _follow(guide, code + "_05_enhance_2")
	lobby._character_page.loadout.enhance_button.pressed.emit()
	guide._process(1.0)
	await _wait(1.5)
	if guide.calm() or guide.note.is_open():
		_issues.append(code + " 강화 의식을 안내가 가린다")
	await _shot(code + "_05_enhance_rite")
	for i: int in 80:
		if guide.calm():
			break
		await _wait(0.1)
	await _follow(guide, code + "_05_enhance_done")
	await _open(guide, "summon", code + "_06_summon")
	lobby.select_tab("gacha")
	await _follow(guide, code + "_06_summon_home")
	lobby._gacha_page.open_pool("character")
	await _follow(guide, code + "_06_summon_do")
	var mate := LessonScene.pair_of(Profile.selected_class())
	await _open(guide, "weapon", code + "_07_weapon")
	Profile.gain("weapon", mate)
	lobby.select_tab("weapon")
	await _follow(guide, code + "_07_weapon_do")
	await _open(guide, "resonance", code + "_08_resonance_read")
	guide._mate = mate
	guide._begun = true
	await _follow(guide, code + "_08_resonance_do")
	await _open(guide, "craft", code + "_09_craft")
	Profile.gain("part", str(GameDB.tower_parts.keys()[-1]))
	lobby.select_tab("tower")
	await _follow(guide, code + "_09_craft_sets")
	if lobby._tower_page._preset_button.is_visible_in_tree():
		lobby._tower_page._preset_button.pressed.emit()
	await _follow(guide, code + "_09_craft_do")
	await _open(guide, "stars", code + "_10_stars")
	guide.note.graduate()
	await _wait(0.5)
	guide.note.scene.clock = 2.6
	await _wait(1.4)
	await _shot(code + "_11_graduate")
	guide._finish()
	lobby.queue_free()
	await _wait(0.1)


func _open(guide: LobbyGuide, lesson: String, label: String) -> void:
	guide._finish()
	guide.lesson = lesson
	guide.look()
	await _wait(0.4)
	guide.note.scene.clock = float(LessonScene.SCENES[lesson]) * 0.62
	await _check(guide, label)
	guide._begun = true


func _follow(guide: LobbyGuide, label: String) -> void:
	await _wait(0.3)
	guide.look()
	await _wait(0.4)
	await _check(guide, label)


func _check(guide: LobbyGuide, label: String) -> void:
	var paper := guide.note.paper_rect()
	if not get_viewport().get_visible_rect().encloses(paper):
		_issues.append(label + " 화면 밖")
	_measure(str(GuideNote.Kind.find_key(guide.note.kind)), paper.size, label)
	if guide.note.kind == GuideNote.Kind.COACH:
		if guide.note.target == null or not guide.note.target.is_visible_in_tree():
			_issues.append(label + " 비출 곳이 없음")
		elif paper.intersects(guide.note.target.get_global_rect()):
			_issues.append(label + " 단추를 가림")
	await _shot(label)


func _battle_shots(code: String) -> void:
	var battle: Battle = (load(Routes.BATTLE) as PackedScene).instantiate()
	battle.enter({ "class_id": "swordsman", "stage_id": GameDB.stage_ids()[0] })
	add_child(battle)
	await _wait(0.9)
	var first := FirstSteps.show_on(battle)
	await _wait(0.5)
	await _shot(code + "_tip_1_fight")
	first.queue_free()
	battle._wallet.add(200)
	Events.gold_changed.emit(battle._wallet.gold)
	var tips := BattleTips.show_on(battle)
	for id: String in BattleTips._all():
		tips._open(id)
		tips._scene.clock = float(LessonScene.SCENES[id]) * 0.6
		await _wait(0.4)
		var area := tips.band_rect()
		_measure("BATTLE", area.size, "%s_%s" % [code, id])
		if not get_viewport().get_visible_rect().encloses(area) or area.intersects(battle._hud.build_bar.tray.get_global_rect()):
			_issues.append("%s %s 자리" % [code, id])
		if code == "ko" or id in ["supply", "boss"]:
			await _shot("%s_tip_%s" % [code, id])
	tips.queue_free()
	for advice: Array in [["gold", [180]], ["hunted", []], ["few", []]]:
		battle._hud.result.show(false, T.t("battle.all_down"), { "stage": GameDB.stage_ids()[0], "survived_sec": 214.0, "kills": 96, "gold_earned": 420, "advice": { "id": advice[0], "args": advice[1] } })
		await _wait(1.6)
		await _shot("%s_lost_%s" % [code, advice[0]])
	battle.queue_free()
	await _wait(0.1)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true).timeout


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir + label + ".png")
