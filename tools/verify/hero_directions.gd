## godot --path . res://tools/verify/hero_directions.tscn
## 실제 전투 리그를 같은 배율로 정지 촬영한다. 각 줄은 대기 · 달리기 · 공격의 모든 장을 순서대로 담는다(금색 밑줄 = 타격).
## evidence/hero_directions_<시각>/ 에 직업마다 한 장과 실제 동작 이름 · 반전 · 프레임 번호를 남긴다.
## -- --strips 를 붙이면 방향별 투명 PNG와 재생 정보, 오프라인 미리보기와 ZIP도 저장한다.
extends Node

const DIRECTIONS := { "아래": Vector2.DOWN, "왼쪽 아래": Vector2(-1, 1), "왼쪽": Vector2.LEFT,
		"왼쪽 위": Vector2(-1, -1), "위": Vector2.UP, "오른쪽 위": Vector2(1, -1),
		"오른쪽": Vector2.RIGHT, "오른쪽 아래": Vector2(1, 1) }
## 긴 창과 지팡이가 이웃 프레임에 걸치지 않게 한다.
const COLUMN_WIDTH := { &"idle": 144, &"run": 156, &"attack": 218 }
const TITLES := { &"idle": "대기", &"run": "달리기", &"attack": "공격" }
const ROW_HEIGHT := 154
const HEADER := Vector2i(124, 60)
const HEIGHT := 109.0
const LINE := Color("3f506b")
const CELL := 512
const COLUMNS := 8
const ATTACK_SAMPLES := 31
## 8×8 안에 대기 1 · 걸음 8 · 제자리 공격 31 · 달리며 공격 24칸을 담는다.
const MOVING_SAMPLES := 24
const TRACKS: Array[StringName] = [&"idle", &"run", &"attack", &"moving"]
const FOOT := Vector2i(256, 380)
const EXPORT_HEIGHT := 264.0
const MOTIONS: Array[StringName] = [&"idle", &"run", &"attack"]

var _dir := ""
var _issues: Array[String] = []
var _records: Dictionary = {}


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		GameLog.error("Verify", "방향 촬영은 --headless 없이 실행하세요.")
		get_tree().quit(1)
		return
	var before := GameLog.error_count
	_dir = "res://evidence/hero_directions_%s/" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	for id: String in GameDB.classes:
		await _sheet(id)
	if "--strips" in OS.get_cmdline_user_args() and _issues.is_empty():
		await _strips()
	var result := { "sheets": _records, "issues": _issues, "errors_logged": GameLog.error_count - before }
	var err := JsonIO.write(_dir + "summary.json", result, false)
	if err != "":
		GameLog.error("Verify", err)
	GameLog.info("Verify", "방향 촬영 %s %s" % [ProjectSettings.globalize_path(_dir), str(_issues)])
	get_tree().quit(0 if err == "" and _issues.is_empty() and result["errors_logged"] == 0 else 1)


func _viewport(size: Vector2i, transparent := false) -> SubViewport:
	var view := SubViewport.new()
	view.size = size
	view.transparent_bg = transparent
	view.use_hdr_2d = transparent
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var camera := Camera3D.new()
	camera.set_orthogonal(float(view.size.y), 0.1, 100.0)
	camera.position = Vector3(view.size.x * 0.5, view.size.y * -0.5, 10.0)
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color(0, 0, 0, 0) if transparent else Color("233149")
	view.add_child(camera)
	return view


func _sheet(id: String) -> void:
	var indices: Dictionary = SpriteVisual.frames_of(HeroLook.body_id(id)).get("indices", {})
	if HeroLook.resolve(id, "").is_empty():
		_issues.append(id + " 리그 없음")
		return
	# 방향마다 장수가 달라도 같은 동작은 같은 열에서 시작한다.
	var starts := {}
	var counts := {}
	var width := HEADER.x
	for motion: StringName in MOTIONS:
		var count := 0
		for anim: String in indices:
			if HeroRig._same_motion(StringName(anim), motion):
				count = maxi(count, (indices[anim] as Array).size())
		if count == 0:
			_issues.append("%s %s 그림 없음" % [id, motion])
			return
		starts[motion] = width
		counts[motion] = count
		width += count * int(COLUMN_WIDTH[motion])
	var view := _viewport(Vector2i(width, HEADER.y + ROW_HEIGHT * DIRECTIONS.size()))
	_label(view, GameDB.get_class_def(id)["name"], Vector2i.ZERO, HEADER, UiTheme.GOLD)
	for motion: StringName in MOTIONS:
		var start: int = starts[motion]
		var step: int = COLUMN_WIDTH[motion]
		var color := UiTheme.TEXT if motion == &"attack" else UiTheme.ACCENT
		_line(view, Vector2i(start, 0), Vector2i(1, view.size.y), LINE)
		for i: int in counts[motion]:
			var title: String = TITLES[motion]
			if counts[motion] > 1:
				title += " %d" % (i + 1)
			_label(view, title, Vector2i(start + i * step, 0), Vector2i(step, HEADER.y), color)
	var rows := {}
	for row: int in DIRECTIONS.size():
		var direction: String = DIRECTIONS.keys()[row]
		var y := HEADER.y + ROW_HEIGHT * row
		_line(view, Vector2i(0, y), Vector2i(view.size.x, 1), LINE)
		_label(view, direction, Vector2i(0, y), Vector2i(HEADER.x, ROW_HEIGHT), UiTheme.TEXT)
		var poses := {}
		for motion: StringName in MOTIONS:
			poses[motion] = _poses(view, id, direction, motion, starts[motion], y)
		rows[direction] = poses
	await RenderingServer.frame_post_draw
	var img := view.get_texture().get_image()
	if img == null or img.is_empty() or img.save_png(_dir + id + ".png") != OK:
		_issues.append(id + " 촬영 실패")
	else:
		_records[id] = rows
	view.queue_free()


## 리그의 시간 경과를 막아 숨쉬기, 공격 테두리, 잔상, 번쩍임이 프레임 그림에 남지 않게 한다.
func _still(view: SubViewport, id: String, facing: Vector2, motion: StringName, height: float) -> HeroRig:
	var rig := HeroRig.create(id, "", height)
	view.add_child(rig)
	rig.set_process(false)
	rig.face_dir(facing)
	if motion == &"attack" or motion == &"moving":
		rig.set_base_anim(&"run" if motion == &"moving" else &"idle")
		if motion == &"moving":
			rig._body.set_frame_and_progress(0, 0.5)
			rig._update_layers()
		rig.attack(1.0)
	else:
		rig.set_base_anim(motion)
	rig._body.pause()
	if view.transparent_bg:
		rig.grade = Color.WHITE
		rig.set_tint(Color.WHITE)
	return rig


## 시간 간격으로 찍으면 짧은 장이 빠지거나 긴 장이 중복된다. 동작은 리그가 고르고, 그 안의 순서를 따라 멈춘다.
func _poses(view: SubViewport, id: String, direction: String, motion: StringName, start: int, y: int) -> Dictionary:
	var facing: Vector2 = DIRECTIONS[direction]
	var first := _still(view, id, facing, motion, HEIGHT)
	var body := first._body
	var views := HeroRig.dir_anims(motion, facing)
	if body.animation != views["anim"] or body.flip_h:
		_issues.append("%s %s %s 방향 그림 없음" % [id, direction, motion])
		return {}
	var frames: Array = first._indices[body.animation]
	if frames.is_empty():
		_issues.append("%s %s %s 프레임 없음" % [id, direction, motion])
		return {}
	var samples := range(frames.size())
	var result := { "anim": body.animation, "flip": body.flip_h, "frames": frames, "samples": samples }
	var step: int = COLUMN_WIDTH[motion]
	for i: int in samples:
		var rig := first if i == 0 else _still(view, id, facing, motion, HEIGHT)
		rig.position = Vector3(start + (i + 0.5) * step, -y - ROW_HEIGHT * 0.85, 0.0)
		rig._body.set_frame_and_progress(i, 0.5 if motion == &"attack" and i == 0 else 0.0)
		rig._update_layers()
		# 칸마다 별개인 리그는 타격 이후에도 첫 take_hit()이 참이므로, 처음 참인 한 칸만 표시한다.
		if motion == &"attack" and not result.has("hit") and rig.take_hit():
			result["hit"] = i
			_line(view, Vector2i(int(rig.position.x) - 35, y + ROW_HEIGHT - 9), Vector2i(70, 4), UiTheme.GOLD)
	if motion == &"attack" and not result.has("hit"):
		_issues.append("%s %s 타격 누락" % [id, direction])
	return result


func _strips() -> void:
	var folder := _dir + "strips/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var files := {}
	var classes := {}
	for id: String in _records:
		classes[id] = GameDB.get_class_def(id)["name"]
		for direction: String in DIRECTIONS:
			var anim := str(HeroRig.dir_anims(&"idle", DIRECTIONS[direction])["anim"])
			var suffix := "down_right" if anim == "idle" else anim.trim_prefix("idle_")
			var file := "%s_%s.png" % [id, suffix]
			files[file] = await _strip(folder + file, id, direction)
	var index := { "cell_px": [CELL, CELL], "columns": COLUMNS, "pivot_px": [FOOT.x, FOOT.y], "index_base": 0, "heroes": classes,
			"height_px": EXPORT_HEIGHT, "files": files }
	var err := JsonIO.write(folder + "index.json", index, false)
	if err != "":
		_issues.append(err)
	if _issues.is_empty():
		_preview(index)


## file:// 로 열어도 동작하도록 재생 정보를 HTML에 넣는다. PNG는 같은 폴더의 strips/를 공유한다.
func _preview(index: Dictionary) -> void:
	var html := FileAccess.get_file_as_string("res://tools/verify/hero_directions.html")
	var token := "/*STRIP_INDEX*/null"
	if not html.contains(token):
		_issues.append("미리보기 서식에 재생 정보를 넣을 수 없음")
		return
	var page := FileAccess.open(_dir + "preview.html", FileAccess.WRITE)
	if page == null or not page.store_string(html.replace(token, JSON.stringify(index))):
		_issues.append("미리보기 저장 실패")
		return
	page.close()
	var paths := PackedStringArray(["preview.html", "strips/index.json"])
	for id: String in _records:
		paths.append(id + ".png")
	for file: String in index["files"]:
		paths.append("strips/" + file)
	var zip := ZIPPacker.new()
	if zip.open(_dir + "hero_frames.zip") != OK:
		_issues.append("미리보기 ZIP 생성 실패")
		return
	for path: String in paths:
		var data := FileAccess.get_file_as_bytes(_dir + path)
		if data.is_empty() or zip.start_file(path) != OK or zip.write_file(data) != OK or zip.close_file() != OK:
			_issues.append("미리보기 ZIP에 추가 실패 " + path)
			break
	if zip.close() != OK:
		_issues.append("미리보기 ZIP 저장 실패")


## 키의 시작점(타격 포함)을 먼저 확보하고 남는 칸은 표본 간격이 긴 키부터 채운다.
func _samples(motion: StringName, seconds: Array[float]) -> Array[int]:
	var counts: Array[int] = []
	counts.resize(seconds.size())
	counts.fill(1)
	if motion in [&"attack", &"moving"] and not seconds.is_empty():
		var limit := ATTACK_SAMPLES if motion == &"attack" else MOVING_SAMPLES
		var minimum := 6 if motion == &"attack" else 4
		counts.fill(minimum)
		for extra: int in maxi(0, limit - minimum * counts.size()):
			var longest := 0
			for i: int in range(1, counts.size()):
				if seconds[i] / counts[i] > seconds[longest] / counts[longest]:
					longest = i
			counts[longest] += 1
	return counts


func _cell_origin(cell: int) -> Vector2i:
	return Vector2i(cell % COLUMNS, floori(float(cell) / COLUMNS)) * CELL


## PNG는 왼쪽 위부터 가로로 채운다. hit는 원본 키 번호, hit_cell은 중간 동작을 포함한 절대 칸 번호다.
func _strip(path: String, id: String, direction: String) -> Dictionary:
	var poses: Dictionary = _records[id][direction]
	var frames: SpriteFrames = SpriteVisual.frames_of(HeroLook.body_id(id))["frames"]
	var metadata := {}
	var total := 0
	for motion: StringName in TRACKS:
		var source: StringName = &"attack" if motion == &"moving" else motion
		if (poses[source] as Dictionary).is_empty():
			return {}
		var anim: StringName = poses[source]["anim"]
		var seconds: Array[float] = []
		for i: int in frames.get_frame_count(anim):
			seconds.append(snappedf(frames.get_frame_duration(anim, i) / frames.get_animation_speed(anim), 0.000001))
		var counts := _samples(motion, seconds)
		metadata[motion] = { "start": total, "duration_sec": seconds, "samples": counts, "loop": frames.get_animation_loop(anim) }
		for i: int in counts.size():
			if poses[source].get("hit", -1) == i:
				metadata[motion]["hit"] = i
				metadata[motion]["hit_cell"] = total
			total += counts[i]
	var size := Vector2i(COLUMNS, ceili(float(total) / COLUMNS)) * CELL
	var view := _viewport(size, true)
	for motion: StringName in TRACKS:
		var cell: int = metadata[motion]["start"]
		var counts: Array[int] = metadata[motion]["samples"]
		for i: int in counts.size():
			for j: int in counts[i]:
				var rig := _still(view, id, DIRECTIONS[direction], motion, EXPORT_HEIGHT)
				var foot := _cell_origin(cell) + FOOT
				rig.position = Vector3(foot.x, -foot.y, 0)
				rig._body.set_frame_and_progress(i, float(j) / counts[i])
				rig._update_layers()
				if rig._glow != null:
					rig._glow.hide()
				cell += 1
	await RenderingServer.frame_post_draw
	var img := view.get_texture().get_image()
	view.queue_free()
	if img == null or img.is_empty():
		_issues.append(path + " 촬영 실패")
		return {}
	var out := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for i: int in total:
		var origin := _cell_origin(i)
		var cell := img.get_region(Rect2i(origin, Vector2i(CELL, CELL)))
		if cell.get_format() != Image.FORMAT_RGBA8:
			_straight_alpha(cell)
		var ink := cell.get_used_rect()
		if not ink.has_area() or not Rect2i(1, 1, CELL - 2, CELL - 2).encloses(ink):
			_issues.append("%s %d번 칸이 비거나 잘림" % [path.get_file(), i])
		out.blit_rect(cell, ink, origin + ink.position)
	if out.save_png(path) != OK:
		_issues.append(path + " 저장 실패")
		return {}
	return metadata


## Mobile의 일반 뷰포트는 알파가 4단계뿐이라 HDR로 찍는다. 검은 배경에 합성된 선형 RGB를 PNG용 색으로 복원한다.
func _straight_alpha(img: Image) -> void:
	var bounds := img.get_used_rect()
	for y: int in range(bounds.position.y, bounds.end.y):
		for x: int in range(bounds.position.x, bounds.end.x):
			var c := img.get_pixel(x, y)
			if c.a > 0.0:
				img.set_pixel(x, y, Color(c.r / c.a, c.g / c.a, c.b / c.a, c.a).linear_to_srgb())
	img.convert(Image.FORMAT_RGBA8)


func _label(view: SubViewport, caption: String, pos: Vector2i, extent: Vector2i, color: Color) -> void:
	var label := Label.new()
	label.position = pos
	label.size = extent
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", preload(UiTheme.FONT_PATH))
	label.add_theme_font_size_override("font_size", 23)
	label.modulate = color
	label.text = caption
	view.add_child(label)


func _line(view: SubViewport, pos: Vector2i, extent: Vector2i, color: Color) -> void:
	var line := ColorRect.new()
	line.color = color
	line.position = pos
	line.size = extent
	view.add_child(line)
