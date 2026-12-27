## 설정 책의 조작부가 저마다 맡은 일을 실제로 하는지: 소리 네 갈래 · 프레임과 이어 그리기 · 그래픽 · 드롭박스 · 보석 확인 · 도움말 · 처음으로
extends "res://tests/suite.gd"

const Rows := preload("res://game/app/settings_rows.gd")
const Paper := preload("res://game/app/pages/paper_form.gd")

## 시험은 고정 프레임(한 화면에 한 틱)으로 돈다 → 틱을 드물게 해서 틱 사이의 화면을 만든다 (한 틱에 화면 셋)
const TICKS := 20


## 한 틱에 정해진 만큼 걷는 것 (용사 자리에 선다)
class Walker extends Node3D:
	var pace := 0.05
	var ticks := 0
	## 틱이 시작할 때의 자리가 제자리에서 벗어난 적
	var strayed := 0

	func _ready() -> void:
		add_to_group("players")

	func _physics_process(_delta: float) -> void:
		if not is_equal_approx(global_position.x, pace * ticks):
			strayed += 1
		ticks += 1
		global_position.x = pace * ticks


func _sheet() -> SettingsSheet:
	var view := SubViewport.new()
	view.size = Vector2i(720, 1280)
	add_child(view)
	var sheet := SettingsSheet.new()
	view.add_child(sheet)
	sheet.show()
	await pass_time(0.1)
	return sheet


func _db(bus: StringName) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))


func _mute(bus: StringName) -> bool:
	return AudioServer.is_bus_mute(AudioServer.get_bus_index(bus))


func test_sound_channels() -> void:
	open_fresh_profile()
	var wrong: Array[String] = []
	for key: String in SoundMix.LEVELS:
		var bus: StringName = SoundMix.LEVELS[key]
		Profile.set_setting(key, 0.5)
		if not is_equal_approx(_db(bus), linear_to_db(0.5)) or _mute(bus):
			wrong.append(key + " 크기")
		Profile.set_setting(key + "_on", false)
		if not _mute(bus):
			wrong.append(key + " 끔")
		for other: String in SoundMix.LEVELS:
			if other != key and _mute(SoundMix.LEVELS[other]):
				wrong.append("%s 를 끄니 %s 도 꺼짐" % [key, other])
		Profile.set_setting(key + "_on", true)
		if _mute(bus) or not is_equal_approx(_db(bus), linear_to_db(0.5)):
			wrong.append(key + " 다시 켬")
	check(wrong.is_empty(), "소리: 전체 · 배경음악 · 효과음 · 목소리가 저마다 제 갈래만 바꾸고, 껐다 켜면 고른 크기 그대로 %s" % str(wrong))
	SoundMix.soften(12.0)
	check(is_equal_approx(_db(SoundMix.MUSIC), linear_to_db(0.5) - 12.0), "소리: 뽑기 연출은 고른 음악 크기에서 더 낮춘다")
	Profile.set_setting("music_volume_on", false)
	SoundMix.soften(0.0)
	check(_mute(SoundMix.MUSIC), "소리: 연출이 끝나도 꺼 둔 음악이 되살아나지 않는다")
	open_fresh_profile()
	Profile._apply_settings()


func test_sound_buses() -> void:
	open_fresh_profile()
	for bus: StringName in [SoundMix.MUSIC, SoundMix.EFFECTS, SoundMix.VOICE]:
		check(AudioServer.get_bus_index(bus) > 0 and AudioServer.get_bus_send(AudioServer.get_bus_index(bus)) == &"Master", "소리: %s 갈래가 Master 아래에 있다" % bus)
	for i: int in AudioServer.bus_count:
		if AudioServer.get_bus_name(i).begins_with("Battle"):
			check(AudioServer.get_bus_send(i) == SoundMix.EFFECTS, "소리: 좌우로 나뉜 전투 소리(%s)도 효과음 크기를 따른다" % AudioServer.get_bus_name(i))
	var spoken := Sfx.Voice.new()
	Sfx._position(spoken, Vector3.INF, true)
	var struck := Sfx.Voice.new()
	Sfx._position(struck, Vector3.INF, false)
	check(spoken.bus == SoundMix.VOICE and struck.bus == SoundMix.EFFECTS, "소리: 용사의 말은 목소리 갈래로, 나머지는 효과음 갈래로 (%s · %s)" % [spoken.bus, struck.bus])
	spoken.free()
	struck.free()


func test_away() -> void:
	open_fresh_profile()
	SoundMix.leave(true)
	check(not _mute(&"Master"), "소리: 「다른 창을 볼 때 끄기」가 꺼져 있으면 창을 떠나도 들린다")
	Profile.set_setting("mute_away", true)
	SoundMix.leave(true)
	var quiet := _mute(&"Master")
	SoundMix.leave(false)
	check(quiet and not _mute(&"Master"), "소리: 켜 두면 떠난 동안 조용하고 돌아오면 다시 들린다")
	var read := Profile.data
	Profile.data = {}
	SoundMix.leave(true)
	Profile.data = read
	var early := _mute(&"Master")
	SoundMix.apply()
	check(not early and _mute(&"Master"), "소리: 프로필을 읽기 전에 창을 떠나면 기억했다가 읽은 뒤에 조용해진다")
	SoundMix.leave(false)
	var was := DevReload.enabled
	DevReload.enabled = true
	var stops := ScreenMode.stops_away()
	var tips := Guide.live()
	Profile.set_setting("auto_pause", false)
	Profile.set_setting("hints", false)
	var still := not ScreenMode.stops_away()
	var silent := not Guide.live()
	DevReload.enabled = was
	check(stops == OS.has_feature("pc") and still, "설정: 「창을 벗어나면 전투 멈추기」를 끄면 멈추지 않는다")
	check(tips and silent, "설정: 「도움말 보기」를 끄면 공책 · 전투 도움말이 저절로 뜨지 않는다")
	open_fresh_profile()


func test_frame_rate() -> void:
	open_fresh_profile()
	for choice: String in FrameRate.CHOICES:
		Profile.set_setting("fps", choice)
		var want := FrameRate.SMOOTH if choice == FrameRate.AUTO else choice.to_int()
		check(Engine.max_fps == want, "프레임: '%s' 을 고르면 %d (지금 %d)" % [choice, want, Engine.max_fps])
	check(FrameRate.cap("240") == FrameRate.MOST and FrameRate.MOST == 120, "프레임: 가장 높은 것은 120")
	var was := FrameRate.apple
	FrameRate.apple = true
	Profile.set_setting("fps", "40")
	check(Engine.max_fps == 0 and OS.get_environment(FrameRate.PACE) == "40", "프레임: 아이폰은 기다리는 상한을 겹치지 않고 화면 신호를 그 프레임으로 받는다")
	FrameRate.apple = was
	Profile.set_setting("fps", FrameRate.AUTO)


## 90 · 120 에서만 이어 그리고, 틱의 자리는 그대로다
func test_glide() -> void:
	open_fresh_profile()
	var room := Node3D.new()
	add_child(room)
	Profile.set_setting("fps", "60")
	Glide.attach(room, null)
	check(room.get_child_count() == 0, "이어 그리기: 60 이하에서는 아예 없다")
	Profile.set_setting("fps", "120")
	var ticks := Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = TICKS
	Glide.attach(room, null)
	var walker := Walker.new()
	room.add_child(walker)
	await pass_time(0.2)
	var seen: Array[float] = []
	var between := 0
	var back := 0
	for i: int in 60:
		await get_tree().process_frame
		var x := walker.global_position.x
		if not is_equal_approx(fposmod(x + 0.0001, walker.pace), 0.0001):
			between += 1
		if not seen.is_empty() and x < seen[-1] - 0.0001:
			back += 1
		seen.append(x)
	var distinct := {}
	for x: float in seen:
		distinct[snappedf(x, 0.0001)] = true
	check(between >= 30 and distinct.size() >= 55, "이어 그리기: 틱 사이의 화면마다 새 자리에 선다 (60장 가운데 서로 다른 자리 %d · 틱 사이 %d)" % [distinct.size(), between])
	check(back == 0, "이어 그리기: 뒤로 물러나 보이는 장면이 없다 (%d)" % back)
	check(walker.strayed == 0, "이어 그리기: 걷기 시작할 때는 늘 제자리 — 판정은 60 과 같다 (어긋난 틱 %d)" % walker.strayed)
	walker.pace = 3.0
	walker.ticks = 0
	walker.global_position.x = 0.0
	await pass_time(0.1)
	var smeared := 0
	for i: int in 20:
		await get_tree().process_frame
		if not is_equal_approx(fposmod(walker.global_position.x + 0.001, 3.0), 0.001):
			smeared += 1
	check(smeared == 0, "이어 그리기: 순간 이동(풀에서 다시 나옴)은 잇지 않는다 (%d)" % smeared)
	room.queue_free()
	Engine.physics_ticks_per_second = ticks
	await get_tree().process_frame
	check(Engine.physics_jitter_fix > 0.0, "이어 그리기: 전투가 끝나면 엔진 설정을 되돌린다")
	Profile.set_setting("fps", FrameRate.AUTO)


func test_graphics() -> void:
	open_fresh_profile()
	var seen := {}
	for grade: String in FrameRate.GRADES:
		Profile.set_setting("graphics", grade)
		var view := SubViewport.new()
		add_child(view)
		var scaler := RenderScale.new()
		view.add_child(scaler)
		seen[grade] = [scaler.adaptive, RenderScale.light]
		view.queue_free()
		await get_tree().process_frame
	RenderScale.light = false
	check(seen[FrameRate.SHARP] == [false, false], "그래픽: 선명하게 = 낮추지도 가볍게 하지도 않는다 %s" % str(seen[FrameRate.SHARP]))
	check(seen[FrameRate.PLAIN] == [true, true], "그래픽: 가볍게 = 처음부터 가벼운 화면 %s" % str(seen[FrameRate.PLAIN]))
	check(seen[FrameRate.AUTO][0], "그래픽: 자동 = 기기를 재며 맞춘다")
	var heavy := RenderScale.heavy_checks(0, 9.0, 0.5, 0.5, mini(120, FrameRate.SMOOTH), 1.0)
	check(heavy == RenderScale.heavy_checks(0, 9.0, 0.5, 0.5, 60, 1.0), "그래픽: 120 을 골랐다고 가벼운 화면으로 떨어지지 않는다")
	Profile.set_setting("graphics", FrameRate.AUTO)


func test_dropdown() -> void:
	open_fresh_profile()
	var sheet := await _sheet()
	var rate: Control = sheet.choices["fps"]
	var slip: Control = rate.slip
	(rate.button as Button).pressed.emit()
	await pass_time(0.3)
	var rows := slip.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.visible)
	check(slip.is_visible_in_tree() and rows.size() == FrameRate.CHOICES.size(), "드롭박스: 누르면 고를 것 %d줄이 펴진다" % rows.size())
	check(Rect2(Vector2.ZERO, Vector2(720, 1280)).encloses(slip.get_global_rect()), "드롭박스: 쪽지가 화면 안 %s" % slip.get_global_rect())
	(rows[-1] as Button).pressed.emit()
	check(Profile.setting("fps") == "120" and Engine.max_fps == 120 and not slip.is_visible_in_tree(), "드롭박스: 120 을 고르면 바로 적용되고 접힌다")
	(rate.button as Button).pressed.emit()
	sheet.close_sheet()
	var folded := not slip.is_visible_in_tree() and sheet.visible
	sheet.close_sheet()
	check(folded and not sheet.visible, "드롭박스: 뒤로 가기는 쪽지부터 접고, 그 다음에 설정을 닫는다")
	sheet.get_viewport().queue_free()
	Profile.set_setting("fps", FrameRate.AUTO)


## 모든 스위치가 제 설정을 뒤집고, 다시 열면 그 값으로 보인다. 처음 값이 없는 설정 이름은 오타다
func test_switches() -> void:
	open_fresh_profile()
	var sheet := await _sheet()
	var first: Dictionary = Profile.DEFAULTS["settings"]
	var told := {}
	for key: String in first:
		if first[key] is bool:
			told[T.t("settings." + key.trim_suffix("_on"))] = key
	var turned: Array[String] = []
	var dead: Array[String] = []
	for page: int in SettingsSheet.IDS.size():
		sheet._show_page(page as SettingsSheet.Page)
		for node: Node in sheet.find_children("*", "Control", true, false):
			var toggle := node as ToggleSwitch
			if toggle == null or not told.has(toggle.accessibility_name) or toggle.accessibility_name in [T.t("settings.dev_mode"), T.t("settings.landscape"), T.t("settings.fullscreen")]:
				continue
			var key: String = told[toggle.accessibility_name]
			if key in turned:
				continue
			var was := bool(Profile.setting(key))
			toggle.set_on(not was)
			(turned if bool(Profile.setting(key)) != was else dead).append(key)
	check(dead.is_empty() and turned.size() >= 12, "설정: 스위치 %d개가 모두 제 값을 바꾼다 %s" % [turned.size(), str(dead)])
	sheet.get_viewport().queue_free()
	var again := await _sheet()
	var stale: Array[String] = []
	for page: int in SettingsSheet.IDS.size():
		again._show_page(page as SettingsSheet.Page)
	for node: Node in again.find_children("*", "Control", true, false):
		var toggle := node as ToggleSwitch
		if toggle != null and told.get(toggle.accessibility_name, "") in turned and toggle.on != bool(Profile.setting(told[toggle.accessibility_name])):
			stale.append(toggle.accessibility_name)
	check(stale.is_empty(), "설정: 다시 열면 바꾼 값 그대로 보인다 %s" % str(stale))
	Rows.restore()
	var left := turned.filter(func(key: String) -> bool: return key not in Rows.KEPT and Profile.setting(key) != first[key])
	check(left.is_empty() and Profile.language() == TEST_LANGUAGE, "설정: 「설정 처음으로」는 고른 것을 모두 되돌리고 언어는 남긴다 %s" % str(left))
	again.get_viewport().queue_free()


## 꺼진 소리를 밀면 다시 켜진다
func test_level_wakes() -> void:
	open_fresh_profile()
	Profile.set_setting("music_volume_on", false)
	var box := VBoxContainer.new()
	add_child(box)
	var slider := Paper.level(box, "music_volume", Paper.Opt.Mark.MUSIC)
	slider.value = 0.3
	check(bool(Profile.setting("music_volume_on")) and is_equal_approx(float(Profile.setting("music_volume")), 0.3), "소리: 꺼 둔 배경음악의 밀대를 움직이면 켜진다")
	box.queue_free()


func test_gem_guard() -> void:
	open_fresh_profile()
	Gacha.date_override = "2026-12-14"
	Profile.data["wallet"]["gems"] = 5000
	var page := GachaPage.new()
	page.size = Vector2(720, 1100)
	add_child(page)
	await get_tree().process_frame
	page.select_pool("character")
	Profile.set_setting("ask_gems", true)
	var before := Profile.currency("gems")
	page.ten_button.pressed.emit()
	check(Profile.currency("gems") == before and not page.waiting() and not page.reveal.is_playing(), "보석 확인: 처음 누르면 묻기만 하고 쓰지 않는다")
	check(page._ten_face.caption == T.t("gacha.pull.sure"), "보석 확인: 단추의 글이 묻는 말로 바뀐다 (%s)" % page._ten_face.caption)
	page.ten_button.pressed.emit()
	await pass_time(0.1)
	check(Profile.currency("gems") < before, "보석 확인: 한 번 더 누르면 뽑는다")
	page.reveal.close()
	Profile.set_setting("ask_gems", false)
	page.select_pool("character")
	before = Profile.currency("gems")
	page.ten_button.pressed.emit()
	await pass_time(0.1)
	check(Profile.currency("gems") < before, "보석 확인: 꺼 두면 바로 뽑는다")
	page.reveal.close()
	Gacha.date_override = ""
	page.queue_free()


func test_back_button() -> void:
	var kept: Dictionary = Profile.data.duplicate(true)
	var screen := SubViewport.new()
	screen.size = Vector2i(720, 1280)
	add_child(screen)
	var lobby := (load(Routes.LOBBY) as PackedScene).instantiate() as Lobby
	lobby.enter({ "tab": "character" })
	screen.add_child(lobby)
	await get_tree().process_frame
	await get_tree().process_frame
	lobby._attendance.hide()
	lobby.consent.hide()
	var heroes := lobby._character_page
	heroes.open_art()
	heroes.gallery.side.hide()
	lobby.go_back()
	check(not heroes.art_open() and lobby.current_tab() == "character", "뒤로 가기: 원화만 덮고 용사 책에 남는다")
	heroes.open_art()
	check(heroes.gallery.side.visible, "원화 보기: 단추를 숨긴 채 나왔어도 다시 열면 단추가 보인다")
	lobby.go_back()
	heroes._order.open()
	lobby.go_back()
	check(not heroes._order.visible and lobby.current_tab() == "character", "뒤로 가기: 정렬 목록만 접는다")
	lobby.select_tab("weapon", false)
	await get_tree().process_frame
	await get_tree().process_frame
	var arms := lobby._weapon_page
	arms.shelf.more.pressed.emit()
	arms._open_menu()
	lobby.go_back()
	check(not arms._menu.visible and arms.shelf.expanded, "뒤로 가기: 펼친 도감 위의 정렬 목록부터 접는다")
	lobby.go_back()
	check(not arms.shelf.expanded and lobby.current_tab() == "weapon", "뒤로 가기: 펼친 무기 도감을 접고 무기 책에 남는다")
	lobby.go_back()
	check(lobby.current_tab() == Lobby.HOME_TAB, "뒤로 가기: 접을 것이 없으면 전투 탭으로")
	screen.queue_free()
	await get_tree().process_frame
	Profile.data = kept


## 설정 · 가이드북은 로비의 책과 같은 그림을 쓴다: 닫을 때 놓아 버리면 뒤에 펴 둔 용사 · 무기 · 타워의 종이가 하얘진다 (화면으로 보는 검사 = tools/verify/return_sweep)
func test_shared_book() -> void:
	const BookArt := preload("res://game/app/pages/book_art.gd")
	var kept: Dictionary = Profile.data.duplicate(true)
	for shape: Vector2i in [Vector2i(720, 1280), Vector2i(2276, 1280)]:
		var screen := SubViewport.new()
		screen.size = shape
		add_child(screen)
		var lobby := (load(Routes.LOBBY) as PackedScene).instantiate() as Lobby
		lobby.enter({ "tab": "character" })
		screen.add_child(lobby)
		await get_tree().process_frame
		await get_tree().process_frame
		var paper: Texture2D = BookArt.tex(BookArt.BOOK)
		lobby._settings.visible = true
		await get_tree().process_frame
		lobby._settings.close_sheet()
		await get_tree().process_frame
		check(BookArt._held.get(BookArt.BOOK) == paper, "책 그림 %d: 설정을 닫아도 뒤에 펴 둔 책의 종이를 놓지 않는다" % shape.x)
		var guide := lobby.entry.guide
		guide.open_book()
		await get_tree().process_frame
		guide.book.shut()
		await get_tree().process_frame
		check(BookArt._held.get(BookArt.BOOK) == paper, "책 그림 %d: 가이드북을 닫아도 뒤에 펴 둔 책의 종이를 놓지 않는다" % shape.x)
		screen.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
		check(BookArt._held.is_empty(), "책 그림 %d: 로비를 떠나면 모두 놓는다" % shape.x)
		var alone := SettingsSheet.new()
		add_child(alone)
		alone.show()
		alone.hide()
		check(BookArt._held.is_empty(), "책 그림 %d: 뒤에 책이 없으면(전투) 설정을 닫을 때 바로 놓는다" % shape.x)
		alone.queue_free()
		await get_tree().process_frame
	Profile.data = kept


func test_report() -> void:
	open_fresh_profile()
	Profile.data["nickname"] = "비밀이름"
	GameLog._on_engine_error("시험용 오류 (a.gd:1 f)")
	var words := Rows.report()
	var lines := words.split("\n")
	check(lines.size() in range(6, 6 + Rows.REPORT_LINES) and "fps auto" in lines[3] and "시험용 오류" in lines[-1] and not "비밀이름" in words,
			"문의용 정보: 버전 · 기기 · 설정 다섯 줄 + 마지막 경고와 오류, 닉네임은 넣지 않는다")
