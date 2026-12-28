## 설정 책의 「게임」 · 「소리」 장과 지원 단추 (settings_sheet.gd 가 부른다). 한 줄 = 그림표 · 이름 · 조작부. 줄을 더할 때:
## Profile.DEFAULTS 의 settings 에 처음 값, 글자 표 settings.<이름>, 그리고 그 값을 실제로 읽는 곳. 읽는 곳이 없는 줄은 만들지 않는다.
extends RefCounted

const Paper := preload("res://game/app/pages/paper_form.gd")
const Choice := preload("res://game/app/pages/paper_choice.gd")
const Opt := Paper.Opt
const Kit := Paper.Kit
const SOUND_ART := "res://art/ui/settings/sound.jpg"
## [처음으로]: 이만큼 안에 한 번 더 누르면 되돌린다
const SURE_SEC := 3.0
## 문의에 붙이는 마지막 경고 · 오류의 줄 수
const REPORT_LINES := 6
## [처음으로] 가 건드리지 않는 것: 고른 것이 아니라 겪은 것 · 화면을 통째로 바꾸는 것
const KEPT: Array[String] = ["language", "guided", "lessons", "screen_picked", "dev_mode", "terms_agreed", "review_asked", "news_seen", "news_update", "news_shut", "landscape", "fullscreen"]


static func on_pc() -> bool:
	return OS.has_feature("pc")


static func game(sheet: SettingsSheet, sides: Array[VBoxContainer]) -> void:
	var screen := Paper.group(sides[0], "settings.screen")
	Paper.toggle(screen, "landscape", Opt.Mark.ROTATE).toggled.connect(ScreenMode.apply)
	if on_pc():
		sheet.full = Paper.toggle(screen, "fullscreen", Opt.Mark.FULL)
		sheet.full.toggled.connect(ScreenMode.fill)
	var note := Kit.text("", 17, Kit.FAINT)
	var tell := func() -> void:
		var picked := str(Profile.setting("fps"))
		var most := FrameRate.short_of(picked)
		note.text = Guide.keep(T.t("settings.fps_note", [most]) if most > 0 else T.t("settings.fps_high") if FrameRate.cap(picked) > FrameRate.SMOOTH else T.t("settings.auto_note"))
	var rate := choice(sheet, screen, "fps", Opt.Mark.FRAMES, FrameRate.CHOICES)
	rate.chosen.connect(func(_id: String) -> void: tell.call())
	choice(sheet, screen, "graphics", Opt.Mark.PAINT, FrameRate.GRADES)
	tell.call()
	screen.add_child(Kit.space(5))
	screen.add_child(note)
	var battle := Paper.group(sides[1], "settings.battle")
	Paper.toggle(battle, "damage_numbers", Opt.Mark.DAMAGE)
	Paper.toggle(battle, "skill_timer", Opt.Mark.TIMER)
	Paper.toggle(battle, "calm_fx", Opt.Mark.STONE)
	Paper.toggle(battle, "hints", Opt.Mark.BOOK)
	if on_pc():
		Paper.toggle(battle, "auto_pause", Opt.Mark.CAMP)
	sheet.battle_box = battle


static func sound(sheet: SettingsSheet, box: VBoxContainer, pair: Callable) -> Control:
	var words := Paper.band(box, load(SOUND_ART) as Texture2D)
	var listen := Paper.press(T.t("settings.play"), Paper.Tone.NAVY, 56, 210)
	listen.pressed.connect(func() -> void:
		Sfx.play("skill_holy_light")
		Sfx.play("vo_skill_" + Profile.selected_class()))
	Paper.lead(words, T.t("settings.listen"), T.t("settings.listen_note"), listen)
	var halves: Array[VBoxContainer] = pair.call(box)
	var levels := Paper.group(halves[0], "settings.levels")
	Paper.level(levels, "volume", Opt.Mark.SOUND)
	Paper.level(levels, "music_volume", Opt.Mark.MUSIC)
	Paper.level(levels, "effects_volume", Opt.Mark.EFFECTS)
	Paper.level(levels, "voice_volume", Opt.Mark.VOICE)
	var more := Paper.group(halves[1], "settings.feel")
	Paper.toggle(more, "vibration", Opt.Mark.VIBE)
	if on_pc():
		Paper.toggle(more, "mute_away", Opt.Mark.HUSH)
	return words


static func choice(sheet: SettingsSheet, parent: Control, key: String, mark: int, ids: Array[String]) -> Choice:
	var pick := Choice.new("settings." + key, ids, str(Profile.setting(key)))
	Paper.row(parent, key, mark).add_child(pick.button)
	sheet.add_child(pick)
	pick.chosen.connect(func(id: String) -> void: Profile.set_setting(key, id))
	sheet.choices[key] = pick
	return pick


## 문의할 때 붙여 넣을 것: 버전 · 기기 · 고른 설정 · 마지막 경고와 오류. 이름이나 계정은 넣지 않는다
static func report() -> String:
	var window := DisplayServer.window_get_size()
	return "\n".join(PackedStringArray([
		"%s (%s)" % [SettingsSheet.version_text(), "server" if Backend.is_online() else "local"],
		"%s %s · %s" % [OS.get_name(), OS.get_version(), OS.get_model_name()],
		"%s · %s · %d×%d · %dHz" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method(), window.x, window.y, roundi(DisplayServer.screen_get_refresh_rate())],
		"fps %s · graphics %s · %s · %s" % [Profile.setting("fps"), Profile.setting("graphics"), "landscape" if bool(Profile.setting("landscape")) else "portrait", Profile.language()],
		"plays %d · stars %d%s" % [int(Profile.stat("plays")), Profile.total_stars(), " · crashed last time" if GameLog.broke_last else ""],
	]) + GameLog.troubles(REPORT_LINES))


static func support(sheet: SettingsSheet, grid: GridContainer) -> void:
	var copy := Paper.press(T.t("settings.report"))
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(report())
		sheet.notice_requested.emit(T.t("settings.report_done")))
	grid.add_child(copy)
	var back := Paper.press(T.t("settings.restore"))
	back.pressed.connect(_restore_asked.bind(sheet, back))
	grid.add_child(back)


static func _restore_asked(sheet: SettingsSheet, back: Paper.Press) -> void:
	if back.tone == Paper.Tone.DANGER:
		restore()
		sheet.language_changed.emit()
		sheet.notice_requested.emit(T.t("settings.restore_done"))
		return
	back.text = T.t("settings.restore_sure")
	back.tone = Paper.Tone.DANGER
	var calm := back.create_tween()
	calm.tween_interval(SURE_SEC)
	calm.tween_callback(func() -> void:
		back.text = T.t("settings.restore")
		back.tone = Paper.Tone.QUIET)


static func restore() -> void:
	var first: Dictionary = Profile.DEFAULTS["settings"]
	for key: String in first:
		if key not in KEPT:
			(Profile.data["settings"] as Dictionary)[key] = first[key]
	Profile.set_setting("volume", first["volume"])
