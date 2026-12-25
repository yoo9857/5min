## 실제 공개 시간표의 같은 순간을 비교한다. -- movie 는 Godot Movie Maker 녹화용이다.
extends Node

const PICKS := {
	"character": ["swordsman", "mage", "lancer", "knight", "priest", "berserker", "druid", "pyromancer", "swordsman", "knight"],
	"weapon": ["training_sword", "royal_blade", "starlight_staff", "hand_axe", "world_tree", "iron_spear", "obsidian_greatsword", "oak_staff", "dawn_saber", "sun_hammer"],
	"part": ["base_oak", "body_briar", "weapon_stargazer", "rune_comet", "rune_wing", "base_crystal", "weapon_sunprism", "body_fire", "body_storm", "rune_hourglass"],
}
var _dir := ""
var _prefix := ""
var _checks := 0
var _shots := 0
var _errors: Array[String] = []
var _screen := SubViewport.new()
var _view: GachaReveal
var _elapsed := 0.0
var _movie: FileAccess
var _frames := 0


func _ready() -> void:
	set_process(false)
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://reveal_gallery.json")
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.set_setting("language", "ko")
	Profile.data.wallet = { "gems": 3000, "coins": 6400 }
	Gacha.date_override = "2026-12-17"
	var args := OS.get_cmdline_user_args()
	_screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_screen)
	if "movie" in args:
		_screen.size = Vector2i(720, 1280)
		var output := "res://evidence/reveal/"
		if args.size() > 2 and args[2].is_valid_filename():
			output += args[2] + "/"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
		var lead := "archivist" if "archivist" in args else "pyromancer"
		var movie_name := "archivist.mjpeg" if lead == "archivist" else "reveal.mjpeg"
		_movie = FileAccess.open(output + movie_name, FileAccess.WRITE)
		RenderingServer.frame_post_draw.connect(_record)
		var display := TextureRect.new()
		display.texture = _screen.get_texture()
		display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		add_child(display)
		display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_view = GachaReveal.new()
		_screen.add_child(_view)
		_view.play("character", _picks("character", lead))
		print("legend ", _view.plan.reveal_at[7] + 0.55, " / result ", _view.length() + 0.55)
		set_process(true)
		return
	var folder := args[0] if not args.is_empty() and args[0].is_valid_filename() else "gallery"
	_dir = "res://evidence/reveal/" + folder + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	if "perf" in args:
		_measure.call_deferred()
		return
	_run.call_deferred("quick" in args)


## 게임 내 뽑기 뷰포트만 측정한다. 녹화와 픽셀 읽기 비용을 포함하지 않는다.
func _measure() -> void:
	if DisplayServer.get_name() == "headless":
		get_tree().quit(1)
		return
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_screen.size = Vector2i(720, 1280)
	var rid := _screen.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	_view = GachaReveal.new()
	_screen.add_child(_view)
	_view.set_process(false)
	var report := { "gpu": RenderingServer.get_video_adapter_name(), "size": str(_screen.size) }
	for stage: String in ["character", "archivist", "weapon", "part"]:
		if stage == "archivist":
			_view.inspect_card(7)
		else:
			_view.play(stage, _picks(stage, "archivist"))
			_view.skip()
		var gpu := PackedFloat64Array()
		var frame := PackedFloat64Array()
		for tick: int in 300:
			var start := Time.get_ticks_usec()
			_view._process(1.0 / 60.0)
			await get_tree().process_frame
			if tick < 120:
				continue
			frame.append((Time.get_ticks_usec() - start) * 0.001)
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		var calls := _screen.get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var snapshot := _screen.get_texture().get_image()
		_check(snapshot.save_png(_dir + "perf_" + stage + ".png") == OK, stage + " capture")
		_check(_view._regalia.visible == (stage == "archivist"), stage + " state")
		gpu.sort()
		frame.sort()
		_check(calls > 0 and gpu[90] > 0, stage + " render")
		report[stage] = { "n": gpu.size(), "gpu_p50_ms": gpu[90], "gpu_p95_ms": gpu[170],
			"frame_p50_ms": frame[90], "frame_p95_ms": frame[170], "draw_calls": calls }
		if stage != "character":
			_view.close()
	_view.queue_free()
	Gacha.date_override = ""
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	report.issues = _errors
	var file := FileAccess.open(_dir + "timing.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print("reveal_gallery ", report)
	get_tree().quit(0 if _errors.is_empty() else 1)


## 프로젝트 창 크기와 관계없이 720×1280 프레임을 기록한다. 소리는 Movie Maker 녹음을 쓴다.
func _record() -> void:
	_movie.store_buffer(_screen.get_texture().get_image().save_jpg_to_buffer(0.97))
	_frames += 1


func _exit_tree() -> void:
	if _movie != null:
		RenderingServer.frame_post_draw.disconnect(_record)
		_movie.close()
		print("recorded ", _frames)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= 0.55 and _view.is_waiting():
		_view.open()
	if _view.is_done() and _elapsed > _view.length() + 3.15:
		get_tree().quit()


func _picks(pool: String, lead := "pyromancer") -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	var counts := { "swordsman": 1, "training_sword": 135, "base_oak": 36 }
	for choice: String in PICKS[pool]:
		var id := lead if choice == "pyromancer" else choice
		for entry: Dictionary in Gacha.rows(pool):
			if entry.item != id:
				continue
			var n := int(counts.get(id, 0)) + 1
			counts[id] = n
			items.append({ "item": id, "rarity": entry.rarity, "new": n == 1, "count": n, "pickup": entry.pickup })
	_check(items.size() == 10, pool + " data")
	return items


func _run(quick: bool) -> void:
	var sigils := preload("res://game/app/pages/summon_trim.gd").SIGILS
	var width := 0
	for gem: Texture2D in sigils:
		_check(gem.get_width() > width and gem.get_height() > 0, "grade silhouette")
		width = gem.get_width()
	for lang: String in (["ko"] if quick else ["ko", "en", "ja", "zh"]):
		Profile.set_setting("language", lang)
		for h: int in ([1280] if quick else [960, 1280, 1560]):
			_screen.size = Vector2i(720, h)
			_view = GachaReveal.new()
			_screen.add_child(_view)
			_view.set_process(false)
			for pool: String in Gacha.POOLS:
				_prefix = "%s_%d_%s_" % [lang, h, pool]
				var items := _picks(pool)
				_view.play(pool, items)
				_view.open()
				if lang == "ko" and h == 1280:
					await _sequence(pool)
				_view.skip()
				_view._process(0.84)
				await _capture("result")
				_check(_view.is_done() and _view.flipped_count() == 10 and _view._buttons.visible, "summary")
				_check(_view._slot(9).end.y < _view._buttons.position.y, "footer")
				for i: int in 10:
					var card := _view._slot(i)
					_check(Rect2(Vector2.ZERO, _view.size).encloses(card), "bounds")
					_check(_view._faces[i]._mount._mesh.get_surface_count() == 1, "one frame")
					_check(_view._faces[i]._mount._grade == Gacha.rank(items[i].rarity), "grade")
					_check_icon_clearance(i, 21.0)
					_check_marks(i)
					if i > 0:
						_check(not card.intersects(_view._slot(i - 1)), "overlap")
					_check(_view._titles[items[i].item].px >= 10, "size " + str(items[i].item))
				var saved: Dictionary = Profile.data.duplicate(true)
				var index := 7 if pool == "character" else 4 if pool == "weapon" else 2
				_tap(_view._slot(index).get_center())
				_view._process(1.26)
				await _capture("inspect")
				_check(_view._inspect == index and not _view._buttons.visible, "inspect")
				_check(_view._regalia.visible == (items[index].rarity == "legend"), "legend frame")
				_tap(_view.size * 0.5)
				await RenderingServer.frame_post_draw
				_check(_view._inspect == -1 and _view._buttons.visible and _view.is_done(), "return")
				_check(not _view._regalia.visible, "frame dismissed")
				_check(Profile.data == saved and items == _view._items, "no charges")
				if pool == "character":
					if lang == "ko":
						for id: String in ["bellkeeper", "archivist"]:
							_view.play(pool, [{ "item": id, "rarity": "legend", "new": true }])
							_view.skip()
							_view.inspect_card(0)
							for frame: int in 75:
								if _view._portraits._requests.is_empty():
									break
								await get_tree().process_frame
								_view._portraits.poll()
							_view._process(1.31)
							await _capture(id)
					_view.play(pool, [items[7]])
					_view.skip()
					_view._process(0.82)
					await _capture("solo")
					var card := _view._slot(0)
					var voice := preload("res://game/app/pages/summon_card.gd").voice_baseline(card, _view.size.y)
					_check(card.end.y + 44 < voice and voice + 22 < _view._hint.position.y, "solo voice")
					_check_icon_clearance(0, 40.0)
					_check_marks(0)
				if pool == "weapon" and h == 960:
					var sample := items.duplicate(true)
					for i: int in [2, 6]:
						sample[i].merge({ "new": false, "count": 136 if i == 2 else 123456, "pickup": true }, true)
					_view.play(pool, sample)
					_view.skip()
					_view._process(0.82)
					await _capture("marks")
					_check_marks(2)
					_check_marks(6)
					_view.play(pool, [sample[2]])
					_view.skip()
					_view._process(0.82)
					await _capture("owned_pickup")
					_check_marks(0)
				_view.close()
			_view.queue_free()
			await get_tree().process_frame
	Gacha.date_override = ""
	await preload("res://tools/verify/shot_audio.gd").drain(get_tree())
	var summary := { "checks": _checks, "captures": _shots, "issues": _errors }
	var file := FileAccess.open(_dir + "summary.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(summary, "\t"))
	file.close()
	print("reveal_gallery ", _dir, " ", summary)
	get_tree().quit(0 if _errors.is_empty() else 1)


func _check_marks(index: int) -> void:
	var face := _view._faces[index]
	var got := _view._items[index]
	var pos := 1 if face._solo else 0
	var badge := face._marks[pos]
	var expected := int(got.count)
	for i: int in _view.flipped_count():
		if _view._items[i].item == got.item:
			expected = int(_view._items[i].count)
	_check(face._mark_span <= face._rail.size.x - 4 and face._mark_size >= 11, "mark fit " + str(index))
	_check(face._rail.end.y <= face._icon.position.y + face._icon.get_rect().position.y * face._icon.scale.y, "mark over art")
	_check(badge.text == T.t("gacha.new") if got.new else badge.text.contains(str(expected)), "disclosed count")
	_check(face._marks.size() == pos + 1 + int(got.pickup), "pickup")


func _check_icon_clearance(index: int, gap: float) -> void:
	var face := _view._faces[index]
	var icon := face._icon
	var bottom := icon.position.y + icon.get_rect().end.y * icon.scale.y
	_check(icon.texture != null and bottom + gap < face._line, "gem clearance " + str(index))


func _sequence(pool: String) -> void:
	await _seek("deal", _view.plan.deal_at + 0.48)
	await _seek("flip", _view.plan.reveal_at[0] + 0.11)
	_check_marks(0)
	if pool == "part":
		await _seek("epic", _view.plan.reveal_at[2] + _view.plan.teases[2] + 0.86)
		return
	var i := 7 if pool == "character" else 4
	var at := _view.plan.reveal_at[i] + _view.plan.teases[i]
	await _seek("seal", at - 0.43)
	_check(_view.seal_index() == i and _view.flipped_count() == i, "seal")
	await _seek("focus", at - 0.053)
	for ms: int in [24, 90, 165, 300, 490, 680, 845, 1040, 1520]:
		await _seek("cut_%04d" % ms, at + ms * 0.001)
		_check(_view.cutin_index() == i, "spotlight")
	var end := _view.plan.reveal_at[i] + _view.plan.cuts[i]
	await _seek("return", end - 0.19)
	await _seek("touchdown", end + 0.085)
	await _seek("settle", _view.length() + 0.12)


func _seek(label: String, t: float) -> void:
	_check(t >= _view._t, "order")
	_view._process(t - _view._t)
	await _capture(label)


func _capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := _screen.get_texture().get_image()
	_check(image.save_png(_dir + _prefix + label + ".png") == OK, label)
	_shots += 1


func _tap(point: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = down
		_screen.push_input(event, true)


func _check(passed: bool, reason: String) -> void:
	_checks += 1
	if not passed:
		_errors.append(_prefix + reason)
