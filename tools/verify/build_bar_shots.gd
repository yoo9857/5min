## 실제 전투에서 타워 선택, 덱 교체, 설치와 골드 차감을 검증한다. --headless 없이 실행한다.
## godot --path . --fixed-fps 60 --resolution 720x1280 res://tools/verify/build_bar_shots.tscn
## 높이 1080 · 1560에서는 한국어와 안전 여백을, 1280에서는 네 언어를 확인한다.
extends Node

const SHOT_AUDIO := preload("res://tools/verify/shot_audio.gd")

var _dir := ""
var _lang := ""
var _height := 0
var _checks := 0
var _problems: Array[String] = []
var _shots: Array[String] = []
var _records: Array[Dictionary] = []
var _battle: Battle
var _bar: HudBuildBar


func _ready() -> void:
	var run := OS.get_environment("BUILD_BAR_RUN")
	if run == "":
		run = Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	_height = int(OS.get_environment("BUILD_BAR_HEIGHT")) if OS.has_environment("BUILD_BAR_HEIGHT") else get_window().size.y
	if DisplayServer.get_name() == "headless" or Backend.mode() != Backend.MODE_LOCAL or not run.is_valid_filename() \
			or not _height in [1080, 1280, 1560]:
		GameLog.error("Verify", "로컬 실행과 720×1080, 720×1280 또는 720×1560 화면이 필요합니다.")
		get_tree().quit(1)
		return
	var errors_before := GameLog.error_count
	get_window().content_scale_size = Vector2i(720, _height)
	if get_window().size != Vector2i(720, _height):
		await _wait(2)
		get_window().size = Vector2i(720, _height)
		await _wait(3)
	GameLog.info("Verify", "window %s, viewport %s" % [get_window().size, get_viewport().get_visible_rect()])
	_dir = "res://evidence/build_bar/%s/%d/" % [run, _height]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	for code: String in (["ko", "en", "ja", "zh"] if _height == 1280 else ["ko"]):
		_lang = code
		Profile.open("user://verify_build_bar_%s.json" % code)
		Profile.set_setting("language", code)
		await _run()
		_battle.queue_free()
		await _wait(2)
	await SHOT_AUDIO.drain(get_tree())
	var result := { "shots": _shots, "records": _records, "checks": _checks,
			"errors_logged": GameLog.error_count - errors_before, "problems": _problems }
	var message := JsonIO.write(_dir + "summary.json", result, false)
	GameLog.info("Verify", "%s %d장, %d개 검사 %s %s" % [_dir, _shots.size(), _checks, str(_problems), message])
	get_tree().quit(0 if message == "" and _problems.is_empty() and result["errors_logged"] == 0 else 1)


func _run() -> void:
	_battle = (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	_battle.enter({ "class_id": "swordsman" })
	add_child(_battle)
	await _wait(14)
	_battle.set_process(false)
	_bar = _battle._hud.build_bar
	var full := _height == 1280 and _lang == "ko"
	var wallet := _battle._wallet
	var spots := _battle._layout.build_spots(Vector2.ZERO, 2, 4.0, 4.0)
	_check(_battle.state == Battle.State.RUNNING and spots.size() == 2, "전투 진입")
	if spots.size() < 2:
		return
	if _height == 1560:
		_battle._hud.apply_safe_margins({ "top": 64.0, "bottom": 40.0 })
	if full:
		_shot("start")
	_move(spots[0])
	wallet.add(22)
	await _wait(14)
	_check(_bar.is_build_ready() and not _button("arrow").disabled and _button("cannon").disabled, "가격별 활성화")
	await _tap(_button("cannon"))
	_check(_bar.selected_tower() == "" and wallet.gold == 22, "골드 부족 차단")
	if full or _height == 1080:
		_shot("short")
	wallet.add(98)
	_battle._update_build_preview()
	await _wait(16)
	_check(not _button("cannon").disabled and not _bar.is_special_deck(), "일반 덱 활성화")
	_shot("basic")
	await _tap(_button("arrow"), "pressed" if full else "")
	_check(_bar.selected_tower() == "arrow" and _battle._ghost.range_shown > 0.0 and wallet.gold == 120, "첫 선택")
	if full:
		_shot("arrow")
	await _tap(_button("cannon"))
	_check(_bar.selected_tower() == "cannon" and _battle._towers.is_empty() and _bar.hint.visible, "선택 변경")
	_shot("selected")
	await _tap(_bar.swap_button, "", true)
	_check(_bar.is_special_deck() and _bar.selected_tower() == "" and is_zero_approx(_battle._ghost.range_shown), "교체 시 선택 해제")
	_shot("special")
	var empty := _bar.hero_row.get_child(1) as Button
	_check(empty != null and empty.disabled, "빈 칸 잠금")
	if empty != null:
		await _tap(empty)
		_check(_bar.selected_tower() == "" and wallet.gold == 120, "빈 칸 입력 차단")
	await _tap(_button("guardian"))
	_check(_bar.selected_tower() == "guardian" and _bar.hint.visible, "특별 타워 선택")
	if full or _lang != "ko":
		_shot("guardian")
	await _tap(_bar.swap_button, "", true)
	_check(not _bar.is_special_deck() and _bar.selected_tower() == "", "일반 덱 복귀")
	await _tap(_button("cannon"))
	await _tap(_button("cannon"))
	_check(_battle._towers.size() == 1 and _bar.selected_tower() == "" and wallet.gold == 120 - int(GameDB.towers["cannon"]["cost"]), "일반 타워 설치와 비용")
	_check_built("tower", "cannon")
	_check(not _bar.is_build_ready() and _bar.hint.visible and _button("arrow").disabled, "중복 설치 차단")
	await _tap(_button("arrow"))
	_check(_battle._towers.size() == 1 and _bar.selected_tower() == "", "막힌 땅 입력")
	if full or _height == 1560:
		_shot("blocked")
	_move(spots[1])
	await _tap(_bar.swap_button, "", true)
	var gold := wallet.gold
	await _tap(_button("guardian"))
	await _tap(_button("guardian"))
	_check(_battle._towers.size() == 2 and wallet.gold == gold - int(_battle._hero_defs["guardian"]["cost"]), "특별 타워 설치와 비용")
	_check_built("hero_tower", "guardian")
	if full:
		_shot("built")


func _check_built(table: String, id: String) -> void:
	var title := T.data(table, id, "name", "")
	var banner := _battle._hud.notices.banner
	_check(not title.is_empty() and banner.is_visible_in_tree() and banner.text == T.t("build.done", [title]),
			id + " 설치 완료 번역 " + banner.text)


func _button(id: String) -> Button:
	return _bar.buttons[id] as Button


func _move(point: Vector2) -> void:
	_battle._players[0].global_position = Vector3(point.x, _battle._layout.height_at(point), point.y)
	_battle._cam.position = _battle._camera_goal(point)
	_battle._update_build_preview()


func _tap(button: Button, capture := "", swap := false) -> void:
	var point := button.get_global_rect().get_center()
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		get_viewport().push_input(event, true)
		_battle._update_build_preview()
		await _wait(4 if down else 32 if swap else 17)
		if down and not button.disabled:
			_check(button.get_draw_mode() == BaseButton.DRAW_PRESSED, "버튼 눌림")
		if down and capture != "":
			_shot(capture)


func _shot(state: String) -> void:
	var file := _lang + "_" + state + ".png"
	var screen := Rect2(0, 0, 720, _height - (40 if _height == 1560 else 0))
	var rects: Array[Rect2] = [_bar.swap_button.get_global_rect()]
	var row := _bar.hero_row if _bar.is_special_deck() else _bar.basic_row
	var row_bounds := row.get_global_rect()
	var span := Rect2()
	for cell: Control in row.get_children():
		var rect := cell.get_global_rect()
		span = span.merge(rect) if span.has_area() else rect
		_check(rect.size.x >= 94 and rect.size.y >= 160, file + " 터치 크기")
		for other: Rect2 in rects:
			_check(not rect.intersects(other), file + " 칸 겹침")
		rects.append(rect)
		var slot := cell as HudBuildBar.SLOT
		var title := slot.title
		_check(HudKit.text_width(title) <= title.size.x + 0.5, file + " 타워 이름 잘림")
		if slot.price != null:
			_check(slot.price.is_visible_in_tree() and HudKit.text_width(slot.price) <= slot.price.size.x + 0.5, file + " 가격 잘림")
			var name_y := title.get_global_rect().get_center().y
			var price_y := slot.price.get_global_rect().get_center().y
			_check(price_y - name_y >= 24.0, file + " 가격과 이름 간격")
			_check(rect.grow(0.5).encloses(slot.price.get_global_rect()), file + " 가격 영역")
	_check(row_bounds.grow(0.5).encloses(span) and span.grow(0.5).encloses(row_bounds), file + " 양끝 정렬")
	for rect: Rect2 in rects:
		_check(screen.grow(0.5).encloses(rect), file + " 안전 영역")
	if _bar.hint.visible:
		_check(screen.grow(0.5).encloses(_bar.hint.get_global_rect()), file + " 안내문")
	var image := get_viewport().get_texture().get_image()
	if image == null or image.get_size() != Vector2i(720, _height) or image.save_png(_dir + file) != OK:
		_problems.append(file + " 저장 오류")
		return
	_shots.append(file)
	_records.append({ "file": file, "gold": _battle._wallet.gold, "selected": _bar.selected_tower(),
			"special": _bar.is_special_deck(), "hint": _bar.hint.text, "buttons": str(rects) })


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_problems.append(_lang + " " + label)


func _wait(frames: int) -> void:
	for i: int in frames:
		await RenderingServer.frame_post_draw
