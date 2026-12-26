## 쿠폰 탭을 실제 로비 · 실제 게임 서버로 조작해 찍는다. python tools/verify/coupon_shots.py --godot <godot> 가 서버(메모리 DB)를 띄우고
## 운영자 API 로 쿠폰(5MIN-HEROES · SOON-GIFT)을 만든 뒤 BACKEND_URL 을 넘겨 이 장면을 창으로 돌린다 (그림이 필요해 --headless 아님).
## 언어마다 새 게스트: 빈 칸 → 붙여넣기(전각 · 띄어쓰기) → 등록 중 → 완료 → 같은 코드 다시(already + [우편함]) → 없는 코드 → 시작 전 → 우편함의 쿠폰 보상.
## 결과: evidence/coupon/<폴더>/<언어>_<순서>_<장면>.png + summary.json. 종료 코드 = 어긋난 수. 인자: [폴더] [quick = 한국어만]
extends Node

const LANGS := ["ko", "en", "ja", "zh"]
const CODE := "5MIN-HEROES"
const WAIT_SEC := 15.0
## '등록 중' 화면을 찍으려고 이만큼 늦춰 보낸다 (로컬 서버는 너무 빨라 찍기 전에 답이 온다)
const SEND_DELAY_SEC := 1.2

var _screen := SubViewport.new()
var _lobby: Lobby
var _dir := ""
var _prefix := ""
var _issues: Array[String] = []
var _captures := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var url := OS.get_environment("BACKEND_URL")
	if url == "":
		print("BACKEND_URL 이 없다 — python tools/verify/coupon_shots.py 로 돌린다")
		get_tree().quit(1)
		return
	var args := OS.get_cmdline_user_args()
	var folder := "check_" + Time.get_datetime_string_from_system().replace(":", "")
	if not args.is_empty() and args[0].is_valid_filename() and args[0] != "quick":
		folder = args[0]
	_dir = "res://evidence/coupon/%s/" % folder
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_screen.size = Vector2i(720, 1280)
	_screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_screen)
	Profile.open("user://coupon_shots_profile.json")
	var languages := ["ko"] if "quick" in args else LANGS
	for lang: String in languages:
		_prefix = lang + "_"
		var session := "user://coupon_shots_%s_session.json" % lang
		if FileAccess.file_exists(session):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(session))
		Profile.data = Profile.DEFAULTS.duplicate(true)
		Profile.set_setting("language", lang)
		Backend.use_mode(Backend.MODE_HTTP, url, session)
		await _scenario()
	Backend.use_mode(Backend.MODE_LOCAL)
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	var summary := { "url": url, "languages": languages, "captures": _captures, "issues": _issues }
	var file := FileAccess.open(_dir + "summary.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(summary, "\t"))
	file.close()
	print("coupon: ", ProjectSettings.globalize_path(_dir), " ", summary)
	get_tree().quit(_issues.size())


func _scenario() -> void:
	var box := {}
	Backend.sync(func(r: Dictionary) -> void: box["r"] = r)
	await _until(func() -> bool: return box.has("r"))
	_expect(bool((box.get("r", {}) as Dictionary).get("ok", false)), "login")
	_lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
	_lobby.enter({})
	_screen.add_child(_lobby)
	await _settle()
	var sheet := _lobby._settings
	sheet.show()
	await _settle()
	_tap(sheet._tabs[SettingsSheet.Page.COUPON])
	await _settle()
	var coupon := sheet.coupon
	coupon.submit = func(code: String, done: Callable) -> void:
		get_tree().create_timer(SEND_DELAY_SEC).timeout.connect(func() -> void: Backend.redeem_coupon(code, done))
	_expect(sheet._page == SettingsSheet.Page.COUPON and coupon.status.text.replace("\u2060", "") == T.t("coupon.hint") and coupon.redeem_button.disabled, "empty")
	await _capture("1_empty")
	coupon._paste(" ５min－heroes ")
	_expect(coupon.code_edit.text == CODE and not coupon.redeem_button.disabled and coupon.status.text.replace("\u2060", "") == T.t("coupon.ready"), "ready")
	await _capture("2_ready")
	_tap(coupon.redeem_button)
	_expect(coupon.is_waiting() and coupon.redeem_button.disabled and coupon.status.text.replace("\u2060", "") == T.t("coupon.sending"), "sending")
	await _capture("3_sending", 4)
	await _until(func() -> bool: return not coupon.is_waiting())
	_expect(coupon.status.text.replace("\u2060", "") == T.t("coupon.done") and coupon.mail_button.visible and coupon.code_edit.text.is_empty() and Profile.mail_unclaimed() >= 1, "done")
	await _capture("4_done")
	await _redeem(coupon, CODE, "coupon.err.already", "5_already")
	_expect(coupon.mail_button.visible, "already mail button")
	await _redeem(coupon, "NOPE-1234", "coupon.err.not_found", "6_not_found")
	await _redeem(coupon, "SOON-GIFT", "coupon.err.not_started", "7_not_started")
	await _redeem(coupon, CODE, "coupon.err.already", "")
	_tap(coupon.mail_button)
	var mail := _lobby._mail
	await _until(func() -> bool: return mail.visible and mail.mails().size() > 0)
	var titles := mail.mails().map(func(m: Dictionary) -> String: return MailSheet.render(m["title"]))
	_expect(_lobby.mail_open() and titles.has(T.t("mail.coupon.title")), "mail " + str(titles))
	await _capture("8_mail", 24, mail)
	mail.hide()
	sheet.close_sheet()
	_lobby.queue_free()
	await get_tree().process_frame


func _redeem(coupon: SettingsSheet.Coupon, code: String, key: String, label: String) -> void:
	coupon._paste(code)
	_tap(coupon.redeem_button)
	await _until(func() -> bool: return not coupon.is_waiting())
	_expect(coupon.status.text.replace("\u2060", "") == T.t(key), label + " " + coupon.status.text)
	if label != "":
		await _capture(label)


func _until(done: Callable) -> void:
	var waited := 0.0
	while not bool(done.call()) and waited < WAIT_SEC:
		await get_tree().process_frame
		waited += get_process_delta_time()


func _press(button: Control, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = button.get_global_rect().get_center()
	event.global_position = event.position
	event.pressed = down
	_screen.push_input(event, true)


func _tap(button: Control) -> void:
	_press(button, true)
	_press(button, false)


func _settle() -> void:
	await get_tree().create_timer(0.26).timeout
	for i: int in 4:
		await get_tree().process_frame


func _expect(ok: bool, where: String) -> void:
	if not ok:
		_issues.append(_prefix + where)
		printerr("  어긋남: ", _prefix, where)


func _capture(label: String, frames := 24, current: Control = null) -> void:
	for i: int in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var sheet: Control = current if current != null else _lobby._settings
	var frame: Control = (sheet as SettingsSheet).scroll if sheet is SettingsSheet else sheet.get_meta("side_frame")
	_expect(sheet.visible and Rect2(Vector2.ZERO, _screen.size).grow(1).encloses(frame.get_global_rect()), label + " frame")
	for label_node: Label in sheet.find_children("*", "Label", true, false):
		if label_node.is_visible_in_tree() and label_node.autowrap_mode == TextServer.AUTOWRAP_OFF and label_node.clip_text == false:
			var font := label_node.get_theme_font("font")
			var width := font.get_string_size(label_node.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label_node.get_theme_font_size("font_size")).x
			_expect(width <= label_node.size.x + 2 or label_node.text.is_empty() or label_node.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING
					or label_node.size.x == 0, label + " text fits: " + label_node.text.left(24))
	for b: Button in sheet.find_children("*", "Button", true, false):
		if b.is_visible_in_tree():
			_expect(b.size.y >= 50 and b.global_position.x >= 0 and b.global_position.x + b.size.x <= 720, label + " button " + b.text)
	_expect(_screen.get_texture().get_image().save_png(_dir + _prefix + label + ".png") == OK, label + " save")
	_captures += 1
