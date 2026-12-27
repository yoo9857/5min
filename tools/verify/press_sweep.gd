## 모든 화면의 보이는 단추를 진짜 마우스로 짚어 본다: 크기가 0 이거나 · 화면 밖이거나 · 다른 것에 덮였거나 · 눌러도 이어진 일이 없는 단추를 찾는다.
## 밀어서 넘기는 목록은 그 안의 무엇이 손가락을 가로채는지도 본다 (2026-12-27: 용사 · 무기 도감은 카드 위에서 밀면 꼼짝하지 않았다)
## 단추의 pressed 를 대신 부르는 시험은 이것을 모른다 (2026-12-26: 가이드북 [펼쳐 보기] 는 높이가 0 으로 밀려나 있었고, 가이드북의 X 는 아무 데도 이어져 있지 않았다)
##   godot --headless --path . res://tools/verify/press_sweep.tscn [-- wide] [steam] [lang=ko] [이름 …]      종료 코드 = 어긋난 단추 수
extends Node

const CLICK := "click_fx.gd"
const SMALL := 20.0

var _bad := {}
var _seen := 0
var _wanted: Array = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	Profile.open("user://verify_press.json")
	_wanted = Array(OS.get_cmdline_user_args())
	get_tree().root.size = Vector2i(2276, 1280) if "wide" in _wanted else Vector2i(720, 1280)
	Edition.steam = "steam" in _wanted
	var lang := "ko"
	for arg: String in _wanted:
		if arg.begins_with("lang="):
			lang = arg.trim_prefix("lang=")
	_wanted = _wanted.filter(func(arg: String) -> bool: return arg not in ["wide", "steam"] and not arg.begins_with("lang="))
	for grown: bool in [true, false]:
		_fresh(grown, lang)
		await _lobby("다 가진 사람" if grown else "막 시작한 사람")
	_fresh(true, lang)
	if _wanted.is_empty() or "battle" in _wanted:
		await _battle()
	for line: String in _bad:
		print("✗ ", line, "  (", _bad[line], ")")
	print("press_sweep: 단추 %d개를 짚어 어긋난 것 %d개 · 기록된 오류 %d" % [_seen, _bad.size(), GameLog.error_count])
	get_tree().quit(mini(_bad.size(), 100) if _seen > 0 else 1)


func _fresh(grown: bool, lang: String) -> void:
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.unlock_all = grown
	Profile.set_setting("language", lang)
	Profile.data["wallet"] = { "coins": 900000, "gems": 90000 } if grown else { "coins": 0, "gems": 0 }
	Profile.data["gacha"] = { "owned": {}, "pity": {}, "free": {} }
	if not grown:
		return
	var stars := {}
	for id: String in GameDB.stage_ids():
		stars[id] = 3
	Profile.data["story"] = { "stars": stars, "stage": "forest_3" }
	for id: String in GameDB.bal("guide.chapters", {}):
		Guide.open_chapter(id)


func _frames(count := 4) -> void:
	for i: int in count:
		await get_tree().process_frame


func _lobby(who: String) -> void:
	var lobby := (load(Routes.LOBBY) as PackedScene).instantiate() as Lobby
	lobby.enter({})
	add_child(lobby)
	await _frames(20)
	for tab: String in ["battle", "character", "weapon", "tower", "gacha"]:
		if not _wanted.is_empty() and tab not in _wanted:
			continue
		lobby.select_tab(tab, false)
		await _frames(12)
		if tab != "gacha":
			await _sweep("%s · %s 탭" % [who, tab], lobby)
			continue
		for section: String in ShopPage.SECTIONS:
			lobby._shop_page.show_section(section)
			await _frames(8)
			await _sweep("%s · 상점 %s" % [who, section], lobby)
		lobby._shop_page.show_section("gacha")
		for pool: String in ["character", "weapon", "part"]:
			lobby._gacha_page.open_pool(pool)
			await _frames(8)
			await _sweep("%s · 소환 %s" % [who, pool], lobby)
	lobby.select_tab("battle", false)
	await _frames(8)
	if _wanted.is_empty() or "sheets" in _wanted:
		var windows := { "출석": lobby.open_attendance, "일일 미션": lobby.open_daily, "이벤트": lobby.open_events, "우편함": lobby.open_mail, "커뮤니티": lobby.open_community, "속성표": lobby.open_elements,
				"친구 초대": lobby.open_invite, "계정": lobby.open_account, "랭킹": lobby._ranking.open, "보스 모드": lobby._boss.open }
		for label: String in windows:
			(windows[label] as Callable).call()
			await _frames(30)
			await _sweep("%s · %s 창" % [who, label], lobby, true)
			lobby._close_side_menu()
			await _frames(3)
	if _wanted.is_empty() or "settings" in _wanted:
		await _settings(who, lobby)
	if _wanted.is_empty() or "guide" in _wanted:
		await _guide(who, lobby)
	if (_wanted.is_empty() or "bless" in _wanted) and lobby._character_page != null:
		lobby.select_tab("character", false)
		await _frames(8)
		lobby._character_page.shelf.aura.pressed.emit()
		await _frames(30)
		for slot: String in ["character", "strike", "wings"]:
			(lobby._aura as AuraSheet).pick(slot)
			await _frames(20)
			await _sweep("%s · 신의 축복 %s" % [who, slot], lobby._aura)
	lobby.queue_free()
	await _frames()


func _settings(who: String, lobby: Lobby) -> void:
	var sheet := lobby._settings
	sheet.show()
	await _frames(20)
	for page: String in sheet.IDS:
		sheet.turn_to(page)
		await _frames(20)
		await _sweep("%s · 설정 %s" % [who, page], sheet)
	sheet.turn_to("profile")
	await _frames(8)
	sheet._danger.pressed.emit()
	await _frames(8)
	await _sweep("%s · 설정의 물음" % who, sheet)
	sheet._cancel.pressed.emit()
	sheet.hide()
	await _frames()


func _guide(who: String, lobby: Lobby) -> void:
	var guide := lobby.entry.guide
	guide.open_book()
	for chapter: String in GuideBook.CHAPTERS:
		guide.book.turn_to(chapter)
		await _frames(12)
		await _sweep("%s · 가이드북 %s" % [who, chapter], guide.book)
	guide.book.shut()
	await _frames()
	for room: String in RoomTour.rooms():
		guide.rooms.visit(room)
		await get_tree().create_timer(RoomTour.SETTLE_SEC + 0.2).timeout
		await _sweep("%s · 둘러보기 %s" % [who, room], guide.note)
		guide.rooms.leave()
		await _frames()


func _battle() -> void:
	var battle := (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	battle.enter({ "class_id": "bellkeeper", "stage_id": "forest_3" })
	add_child(battle)
	await get_tree().create_timer(1.2).timeout
	await _sweep("전투 화면", battle._hud)
	battle._hud.pause_requested.emit()
	await _frames(20)
	await _sweep("전투 · 일시정지", battle._hud.modal.overlay, true)
	battle._hud.resume_requested.emit()
	await _frames(8)
	battle._end(false, "circle")
	await get_tree().create_timer(2.4, true).timeout
	await _sweep("전투 · 결과", battle._hud.modal.overlay, true)
	get_tree().paused = false
	battle.queue_free()
	await _frames()


## covered = 창이 떠 있다: 창 뒤에 덮인 단추는 덮이는 것이 맞으므로 세지 않는다
func _sweep(where: String, root: Node, covered := false) -> void:
	_drags(where, root)
	for node: Node in root.find_children("*", "BaseButton", true, false):
		if not is_instance_valid(node):
			continue
		var b := node as BaseButton
		if b.disabled or not b.is_visible_in_tree() or b.mouse_filter == Control.MOUSE_FILTER_IGNORE or _faint(b):
			continue
		var area := b.get_global_rect()
		if minf(area.size.x, area.size.y) < 1.0:
			_tell(where, b, "크기가 0 (%s)" % area.size)
			continue
		var box := _scroll_of(b)
		if box != null and not box.get_global_rect().encloses(area):
			box.ensure_control_visible(b)
			await get_tree().process_frame
			area = b.get_global_rect()
		var seen := get_viewport().get_visible_rect()
		if box != null:
			seen = seen.intersection(box.get_global_rect())
		var frame := _clip_of(b)
		if not frame.has_point(area.get_center()):
			continue
		var at := area.intersection(seen).get_center()
		if not seen.has_point(area.get_center()) and not area.intersection(seen).has_area():
			if box == null:
				_tell(where, b, "화면 밖 %s" % area)
			continue
		var over := _under(at)
		var mine := over == b or (over != null and b.is_ancestor_of(over))
		if covered and not mine and (over == null or not _same_window(b, over)):
			continue
		_seen += 1
		if not mine:
			_tell(where, b, "%s 에 덮임" % _name(over))
		elif minf(area.size.x, area.size.y) < SMALL:
			_tell(where, b, "너무 작음 %s" % area.size)
		elif not _wired(b):
			_tell(where, b, "눌러도 이어진 일이 없음")


## 진짜 마우스를 그 자리에 둔다 → 눌릴 것
func _under(at: Vector2) -> Control:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	get_viewport().push_input(move, true)
	return get_viewport().gui_get_hovered_control()


## 덮은 것이 같은 창 안에 있나 (로비의 바로 아래 자식이 같다)
func _same_window(a: Node, b: Node) -> bool:
	return _window(a) == _window(b)


func _window(node: Node) -> Node:
	var at := node
	while at.get_parent() != null and not (at.get_parent() is Lobby or at.get_parent() is CanvasLayer):
		at = at.get_parent()
	return at


func _scroll_of(node: Node) -> ScrollContainer:
	var at := node.get_parent()
	while at != null:
		if at is ScrollContainer:
			return at
		at = at.get_parent()
	return null


## 잘라 보이는 상자들이 남겨 둔 자리 (주머니처럼 여러 장을 돌려 보이는 곳에서 옆으로 물러난 장을 가려낸다). 스크롤은 밀어서 볼 수 있으므로 뺀다
func _clip_of(node: Node) -> Rect2:
	var out := get_viewport().get_visible_rect().grow(100000.0)
	var at := node.get_parent()
	while at != null:
		var box := at as Control
		if box != null and box.clip_contents and not (box is ScrollContainer):
			out = out.intersection(box.get_global_rect())
		at = at.get_parent()
	return out


func _faint(node: CanvasItem) -> bool:
	var alpha := node.self_modulate.a
	var at: Node = node
	while at is CanvasItem:
		alpha *= (at as CanvasItem).modulate.a
		at = at.get_parent()
	return alpha < 0.05


## 누르는 소리(ClickFx) 말고 듣는 것이 있나
func _wired(b: BaseButton) -> bool:
	if b.button_group != null and not b.button_group.pressed.get_connections().is_empty():
		return true
	for s: String in ["pressed", "toggled", "button_down", "button_up", "gui_input", "item_selected"]:
		if not b.has_signal(s):
			continue
		for wire: Dictionary in b.get_signal_connection_list(s):
			var call_of := wire["callable"] as Callable
			var to := call_of.get_object()
			var script := (to if to is Script else to.get_script() if to != null else null) as Script
			if script == null or script.resource_path.get_file() != CLICK:
				return true
	return false


func _name(node: Control) -> String:
	if node == null:
		return "아무것도 아닌 것"
	var script := node.get_script() as Script
	var words := str(node.get("text")) if node.get("text") else ""
	return "%s '%s'" % [script.resource_path.get_file() if script != null and script.resource_path != "" else node.get_class(), (words if words != "" else node.accessibility_name).left(24)]


func _tell(where: String, b: BaseButton, what: String) -> void:
	var holder := b.get_parent()
	while holder != null and (holder.get_script() == null or (holder.get_script() as Script).resource_path == ""):
		holder = holder.get_parent()
	var line := "%s: %s [%s] %s" % [where, _name(b), (holder.get_script() as Script).resource_path.get_file() if holder != null else "", what]
	_bad[line] = int(_bad.get(line, 0)) + 1


## 넘칠 만큼 긴 목록 안에서 손가락을 가로채는 칸 (제가 끌리는 것 · 글을 고치는 칸은 뺀다)
func _drags(where: String, root: Node) -> void:
	for node: Node in root.find_children("*", "ScrollContainer", true, false):
		var area := node as ScrollContainer
		var bar := area.get_v_scroll_bar()
		if not area.is_visible_in_tree() or area.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED or bar.max_value <= bar.page + 8.0:
			continue
		for inner: Node in area.find_children("*", "Control", true, false):
			var c := inner as Control
			if c.mouse_filter != Control.MOUSE_FILTER_STOP or not c.is_visible_in_tree() or c.size.y < SMALL or c is Range or c is LineEdit or c is TextEdit:
				continue
			_bad["%s: 밀리지 않는 칸 %s (%s)" % [where, c.get_class(), str(c.get_script().resource_path).get_file() if c.get_script() != null else str(area.get_path_to(c)).get_slice("/", 0)]] = "목록 안에서 손가락을 가로챈다"
