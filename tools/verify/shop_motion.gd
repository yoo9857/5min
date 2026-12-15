## 실제 로비의 클릭, 탭 전환 및 구매 직전 화면. 실제 결제나 뽑기를 실행하지 않는다.
## godot --path . --resolution 720x1280 --fixed-fps 60 --audio-driver Dummy res://tools/verify/shop_motion.tscn -- after
## 작은 화면은 --resolution 720x1080 과 -- after compact 로 실행한다.
extends Node

const TEST_SEED := 5213
const DAY := "2026-12-15"
var _lobby: Lobby
var _shop: ShopPage
var _folder := ""
var _shots: Array[String] = []
var _issues: Array[String] = []
var _scrolls := {}
var _nav_states := {}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var phase := "before" if args.has("before") else "after"
	_folder = "res://evidence/shop_motion/" + phase + "/"
	if args.has("compact"):
		get_window().content_scale_size = Vector2i(720, 1080)
		_folder += "compact/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_folder))
	Backend.use_mode(Backend.MODE_LOCAL)
	seed(TEST_SEED)
	Gacha.date_override = DAY
	var path := "user://shop_motion_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	Profile.open(path)
	Profile.data["wallet"] = { "coins": 6400, "gems": 1500 }
	Profile.set_setting("language", "ko")
	_lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	_lobby.enter({ "tab": "battle", "cleared": "" })
	add_child(_lobby)
	_shop = _lobby._shop_page
	await _shot("battle", 30)
	var pos := _center(_lobby._nav["gacha"]["cell"])
	_button(pos, true)
	await _shot("nav_press", 5)
	var target: Dictionary = _lobby._nav["gacha"]
	_expect(target.get("held", (target["cell"] as BaseButton).button_pressed), "상점 버튼 누름 상태")
	_button(pos, false)
	await _shot("nav_switch_01", 1)
	await _shot("nav_switch_04", 3)
	await _shot("nav_switch_08", 4)
	await _shot("nav_switch_13", 5)
	await _shot("gacha", 22)
	_expect(_lobby.current_tab() == "gacha" and _shop.section() == "gacha", "상점 진입")
	_click(_shop.gacha.home.rows["character"])
	await _shot("gacha_detail", 26)
	_expect(not _shop.gacha.is_home() and _shop.gacha.pool() == "character", "캐릭터 뽑기 상세 진입")
	_click(_shop.gacha.back_button)
	await _frames(20)
	_expect(_shop.gacha.is_home(), "뽑기 홈 복귀")
	await _bottom("gacha")
	for section: String in ["special", "packages", "currency"]:
		_click(_shop._chips[section])
		await _shot(section, 26)
		_expect(_shop.section() == section, "상점 탭 " + section)
		if section == "packages":
			await _confirmation()
		await _bottom(section)
	for id: String in ["battle", "weapon", "tower", "character", "gacha"]:
		_click(_lobby._nav[id]["cell"])
		await _frames(2)
		_expect(_lobby.current_tab() == id, "연속 전환 " + id)
	await _shot("rapid_switch", 36)
	for key: String in _lobby._pages:
		var page: Control = _lobby._pages[key]
		_expect(page.visible == (key == "gacha"), "전환 후 페이지 표시 " + key)
	_expect(is_zero_approx(_shop.position.x) and is_equal_approx(_shop.modulate.a, 1.0), "전환 후 위치·투명도")
	_expect(Profile.currency("coins") == 6400 and Profile.currency("gems") == 1500 and Profile.bought("vip") == 0, "결제 없음")
	for suffix: String in ["", SaveStore.BACKUP_SUFFIX, SaveStore.TEMP_SUFFIX]:
		if FileAccess.file_exists(path + suffix):
			_expect(DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix)) == OK, "임시 세이브 정리 실패")
	var report := { "shots": _shots, "seed": TEST_SEED, "date": DAY, "issues": _issues, "scroll": _scrolls,
			"size": str(get_viewport().get_texture().get_size()), "errors_logged": GameLog.error_count,
			"gpu": RenderingServer.get_video_adapter_name(), "user_dir": OS.get_user_data_dir(), "nav": _nav_states }
	var err := JsonIO.write(_folder + "summary.json", report, false)
	_expect(err.is_empty(), err)
	GameLog.info("Verify", "%s %s" % [_folder, JSON.stringify(report)])
	get_tree().quit(0 if _issues.is_empty() and GameLog.error_count == 0 else 1)


func _confirmation() -> void:
	_click(_shop.buy_buttons["vip"])
	await _shot("confirmation", 20)
	_expect(_shop.confirm_open(), "구매 전 확인창 열기")
	if not _shop.confirm_open():
		return
	for button: Button in _shop._confirm.find_children("*", "Button", true, false):
		if button.text == T.t("shop.cancel"):
			_click(button)
			break
	await _frames(14)
	_expect(not _shop.confirm_open(), "구매 취소")


func _bottom(section: String) -> void:
	var host: Control = _shop._hosts[section]
	if section == "gacha":
		host = _shop.gacha.home
	var containers := host.find_children("*", "ScrollContainer", true, false)
	if containers.is_empty():
		if section != "gacha":
			_issues.append("스크롤 없음 " + section)
		return
	var scroll: ScrollContainer = containers[0]
	var bar := scroll.get_v_scroll_bar()
	scroll.scroll_vertical = ceili(bar.max_value)
	await _frames(4)
	_scrolls[section] = { "offset": scroll.scroll_vertical, "extent": bar.max_value, "page": bar.page }
	_expect(absf(scroll.scroll_vertical - maxf(0.0, bar.max_value - bar.page)) <= 1.0, "끝까지 스크롤 " + section)
	if section == "currency":
		var last: Control = _shop.buy_buttons["coins_120k"]
		_expect(scroll.get_global_rect().grow(1.0).encloses(last.get_global_rect()), "마지막 코인 가격 노출")
	if section == "gacha":
		var part: Control = _shop.gacha.home.rows["part"]
		_expect(scroll.get_global_rect().grow(1.0).encloses(part.get_global_rect()), "재료 발굴 버튼 노출")
	if scroll.scroll_vertical > 0 or section == "currency":
		await _shot(section + "_bottom", 6)
	if section == "gacha":
		scroll.scroll_vertical = 0


func _center(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


func _button(pos: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = pos
	event.global_position = pos
	event.pressed = down
	get_viewport().push_input(event, true)


func _click(control: Control) -> void:
	var pos := _center(control)
	_button(pos, true)
	_button(pos, false)


func _expect(ok: bool, message: String) -> void:
	if not ok:
		_issues.append(message)


func _frames(count: int) -> void:
	for i: int in count:
		await RenderingServer.frame_post_draw


func _shot(label: String, count: int) -> void:
	await _frames(count)
	if label.begins_with("nav_") or label in ["battle", "gacha", "rapid_switch"]:
		var icon: Control = _lobby._nav["gacha"]["icon"]
		_nav_states[label] = { "tab": _lobby.current_tab(), "scale": icon.scale.x, "alpha": _shop.modulate.a,
				"icon_turn": icon.rotation_degrees, "icon_top": icon.position.y, "x": _shop.position.x,
				"y": _shop.position.y, "frame": Engine.get_process_frames() }
	var img := get_viewport().get_texture().get_image()
	if img != null and img.save_png(_folder + label + ".png") == OK:
		_shots.append(label)
	else:
		_issues.append("촬영 실패 " + label)
