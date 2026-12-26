## 가이드북 증거 → evidence/guidebook_<방향>_<언어>/: 열한 장을 끝까지 내려 가며 찍는다.
##   godot --path . --resolution 2354x1280 res://tools/verify/guidebook_shots.tscn -- wide [lang=ko] [new] [only=enhance,match]
## new = 막 시작한 사람의 상태 (없으면 어느 정도 키운 상태). sealed = 막 시작한 사람이 보는 봉인된 장들 (없으면 장은 모두 열어 둔다). 칸을 넘친 글 · 폭을 벗어난 칸은 summary.json 의 issues 에 적고 종료 코드 = 그 수
extends Node

var _dir := ""
var _wide := "wide" in OS.get_cmdline_user_args()
var _issues: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var lang := "ko"
	var only: PackedStringArray = []
	var sealed := "sealed" in OS.get_cmdline_user_args()
	var fresh := "new" in OS.get_cmdline_user_args() or sealed
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("lang="):
			lang = arg.trim_prefix("lang=")
		elif arg.begins_with("only="):
			only = arg.trim_prefix("only=").split(",")
	var view := get_window().size
	_dir = "res://evidence/guidebook_%s_%s%s_%d/" % ["wide" if _wide else "tall", lang, "_sealed" if sealed else "_new" if fresh else "", view.x]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	Profile.open("user://verify_guidebook_%s_%s_%d.json" % ["wide" if _wide else "tall", lang, view.x])
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.set_setting("language", lang)
	Profile.set_setting("landscape", _wide)
	_state(fresh)
	if not sealed:
		for id: String in GameDB.bal("guide.chapters", {}):
			Guide.open_chapter(id)
	if view.x > view.y != _wide:
		ScreenMode.apply(_wide)
	await _wait(0.4)
	var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	lobby.enter({})
	add_child(lobby)
	await _wait(0.7)
	if only.is_empty():
		await _shot("00_lobby")
	if "tabs" in OS.get_cmdline_user_args():
		lobby._settings.show()
		await _wait(1.0)
		await _shot("tab_settings")
		lobby._settings.close_sheet()
		lobby.entry.guide.open_match()
		await _wait(0.6)
		await _shot("tab_match")
		get_tree().quit()
		return
	lobby._settings.book.pressed.emit()
	var book := lobby.entry.guide.book
	for id: String in GuideBook.CHAPTERS:
		if not only.is_empty() and not id in only:
			continue
		book.turn_to(id)
		await _wait(0.75)
		var label := "%02d_%s" % [GuideBook.CHAPTERS.keys().find(id) + 1, id]
		await _pages(label, book)
		for side: Array in { "pull": ["pool", ["weapon", "part"]], "stuff": ["item", ["gems", "tickets"]], "match": ["chapter", [1, 2]] }.get(id, ["", []])[1].map(func(to: Variant) -> Array: return [{ "pull": "pool", "match": "chapter" }.get(id, "item"), to]):
			book.leaf.set(str(side[0]), side[1])
			book.leaf.rebuild()
			await _wait(0.3)
			await _pages("%s_%s" % [label, side[1]], book)
			for i: int in (book.leaf as GuideBook.Match).cells.size() if id == "match" else 0:
				book.leaf.set("picked", i)
				book.leaf.rebuild()
				await _wait(0.06)
				_check("%s_%s 의 %d번째 마물" % [label, side[1], i + 1], book.leaf, book.scroll)
	JsonIO.write(_dir + "summary.json", { "issues": _issues }, false)
	print("guidebook: ", ProjectSettings.globalize_path(_dir), " ", _issues)
	get_tree().quit(mini(_issues.size(), 100))


func _state(fresh: bool) -> void:
	(GameDB.balance["gacha"] as Dictionary)["own_everything"] = false
	Profile.data["gacha"] = { "owned": {}, "pity": {}, "free": {} }
	if fresh:
		return
	Profile.data["wallet"] = { "coins": 128400, "gems": 1240, "claws": 4, "scales": 5 }
	for id: String in ["mage", "knight", "druid", "priest"]:
		Profile.gain("character", id)
	for i: int in 5:
		Profile.gain("character", "swordsman")
	for id: String in GameDB.weapons.keys().slice(2, 16):
		Profile.gain("weapon", id)
	for id: String in GameDB.tower_parts.keys().slice(0, 26):
		Profile.gain("part", id)
	Profile.set_enhance_level("character", "swordsman", 7)
	Profile._enhance_book("aura", "character")["swordsman"] = 2
	Profile._enhance_book("aura", Aura.STRIKE)[Aura.SHARED] = 1
	for id: String in ["fight", "build", "supply", "mix", "enhance", "summon"]:
		Guide.learn(id)
	Profile.data["stats"]["plays"] = 14
	Profile.gain("wings", "golden_wings")
	for stage: String in GameDB.stage_ids().slice(0, 10):
		Profile.record_stage(stage, true, 3)


## 한 장을 끝까지 내려 가며 찍고, 넘친 것을 센다
func _pages(label: String, book: GuideBook) -> void:
	_check(label, book.leaf, book.scroll)
	var most := int(maxf(0.0, book.leaf.size.y - book.scroll.size.y))
	var at := 0
	var page := 1
	while true:
		book.scroll.scroll_vertical = at
		await _wait(0.15)
		await _shot(label if most == 0 else "%s_%d" % [label, page])
		if at >= most:
			return
		at = mini(at + int(book.scroll.size.y * 0.86), most)
		page += 1


func _check(label: String, leaf: Control, scroll: ScrollContainer) -> void:
	var room := scroll.get_global_rect()
	var want: float = (leaf as GuideBook.Leaf).room.x
	if leaf.size.x > want + 1.0:
		_issues.append("%s 폭이 넘침 %d > %d" % [label, leaf.size.x, want])
	for node: Node in leaf.find_children("*", "Label", true, false):
		var words := node as Label
		if words.text == "" or not words.is_visible_in_tree():
			continue
		var box := words.get_global_rect()
		var ink := words.get_theme_font("font").get_string_size(words.text, HORIZONTAL_ALIGNMENT_LEFT, -1, words.get_theme_font_size("font_size"))
		if words.text.contains("guidebook.") or words.text.contains("%"+"d"):
			_issues.append("%s 글이 없음: %s" % [label, words.text])
		if words.autowrap_mode == TextServer.AUTOWRAP_OFF and ink.x > words.size.x + 2.0:
			_issues.append("%s 글이 잘림: %s" % [label, words.text])
		if box.position.x < room.position.x - 2.0 or box.end.x > room.end.x + 2.0:
			_issues.append("%s 칸을 벗어남: %s" % [label, words.text])


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true).timeout


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir + label + ".png")
