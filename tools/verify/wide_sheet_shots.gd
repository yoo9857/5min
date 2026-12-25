## 가로 화면의 두 칸 창(일일 미션 · 이벤트)을 화면 비율마다 촬영하고, 창이 화면 안에 있는지 · 칸이 창 안에 있는지 · 탭을 바꿔도 창 크기가 같은지 본다.
## godot --path . res://tools/verify/wide_sheet_shots.tscn -- 폴더이름 [ko,en,ja,zh] [2276x1280]
extends Node

const SIZES: Array[Vector2i] = [Vector2i(2276, 1280), Vector2i(2844, 1280), Vector2i(1707, 1280), Vector2i(1536, 1280), Vector2i(720, 1280)]

var _dir := ""
var _screen := SubViewport.new()
var _lobby: Lobby
var _issues: Array[String] = []
var _count := 0
var _event_frame := Vector2.ZERO


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0] if not args.is_empty() else Time.get_datetime_string_from_system().replace(":", "")
	var langs := args[1].split(",") if args.size() > 1 else PackedStringArray(["ko", "en", "ja", "zh"])
	_dir = "res://evidence/wide_sheets/%s/" % folder
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_screen.size = SIZES[0]
	_screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_screen)
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.unlock_all = true
	Profile.open("user://wide_sheet_preview.json")
	Gacha.date_override = "2026-12-14"
	for code: String in langs:
		for view: Vector2i in SIZES:
			var shape := "%dx%d" % [view.x, view.y]
			if args.size() < 3 or args[2] == shape:
				await _tour(code, view, code + "_" + shape)
	Gacha.date_override = ""
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	print("wide sheets: ", { "captures": _count, "issues": _issues })
	get_tree().quit(0 if _issues.is_empty() else 1)


func _tour(code: String, view: Vector2i, id: String) -> void:
	_screen.size = view
	_event_frame = Vector2.ZERO
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.set_setting("language", code)
	Profile.daily_bump("pull", 3)
	Profile.daily_bump("battle", 3)
	Profile.daily_bump("kills", 300)
	Profile.daily_bump("win", 5)
	_lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	_lobby.enter({})
	_screen.add_child(_lobby)
	_lobby.open_daily()
	await _shot(id + "_daily", _lobby._daily)
	for mission: String in ["pulls", "battles", "kills"]:
		_lobby._daily.claim(mission)
	await get_tree().create_timer(1.4).timeout
	await _shot(id + "_daily_ready", _lobby._daily)
	_lobby._daily.claim_all_button.pressed.emit()
	await get_tree().create_timer(1.0).timeout
	await _shot(id + "_daily_claimed", _lobby._daily)
	_lobby._daily.hide()
	_lobby.open_events("frost_trial")
	await _shot(id + "_event_missions", _lobby._events)
	for tab: String in ["season:frost", "newyear_trial", "winter_login"]:
		_lobby._events.select(tab)
		await _shot(id + "_event_" + tab.get_slice(":", 0), _lobby._events)
	_lobby.queue_free()
	await get_tree().process_frame


func _shot(id: String, sheet: Control) -> void:
	await get_tree().create_timer(0.3).timeout
	for i: int in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var frame: Control = sheet.get_meta("side_frame")
	var window := frame.get_global_rect()
	_inside(id + " window", Rect2(Vector2.ZERO, _screen.size), window)
	_inside(id + " close", window, (sheet.get_meta("side_close") as Control).get_global_rect())
	if id.contains("_event_"):
		if _event_frame != Vector2.ZERO and (_event_frame - window.size).length() > 1.0:
			_issues.append("%s size %s -> %s" % [id, _event_frame, window.size])
		_event_frame = window.size
	for part: Control in sheet.find_children("*", "Control", true, false):
		if part.is_visible_in_tree() and (part is Label or part is BaseButton or part is EventBanner) and not (part.get_parent() is BaseButton):
			_across(id, window, part)
	for scroll: ScrollContainer in sheet.find_children("*", "ScrollContainer", true, false):
		var inner := scroll.get_child(0) as Control
		if inner.size.x > scroll.size.x + 1.0:
			_issues.append(id + " list too wide")
		if scroll.is_visible_in_tree() and scroll.size.y < 300.0:
			_issues.append(id + " list collapsed")
		if _screen.size.x > _screen.size.y and inner.size.y > scroll.size.y + 1.0:
			_issues.append("%s list scrolls %d > %d" % [id, inner.size.y, scroll.size.y])
	_screen.get_texture().get_image().save_png(_dir + id + ".png")
	_count += 1


func _inside(id: String, area: Rect2, box: Rect2) -> void:
	if not area.grow(1.0).encloses(box):
		_issues.append("%s %s" % [id, box])


func _across(id: String, window: Rect2, part: Control) -> void:
	var box := part.get_global_rect()
	if box.position.x < window.position.x - 1.0 or box.end.x > window.end.x + 1.0:
		_issues.append("%s %s sticks out %s" % [id, part.get_class(), box])
	var label := part as Label
	if label != null and label.autowrap_mode == TextServer.AUTOWRAP_OFF and label.clip_text \
			and label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x > label.size.x + 1.0:
		_issues.append("%s clipped: %s" % [id, label.text])
