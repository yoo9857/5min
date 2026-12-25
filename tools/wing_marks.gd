## 어깨 선 긋기: 용사 그림의 여덟 방향 위에 빨간 선을 그으면 그 두 끝에서 날개가 난다 (game/progression/wing_seats.gd). 그을 때마다 저장한다.
## 사용: godot --path . res://tools/wing_marks.tscn -- [용사 id] · 사진만 찍고 끝내기: -- [용사 id] shot [try | all] (try = 선을 그어 본다, 저장하지 않는다 · all = 용사 모두 한 장에)
extends Control

const DIRS: Array[Vector2] = [Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0), Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1)]
const DIR_NAMES: Array[String] = ["아래 (앞모습)", "왼쪽 아래", "왼쪽", "왼쪽 위", "위 (뒷모습)", "오른쪽 위", "오른쪽", "오른쪽 아래"]
const MOTIONS := { "idle": "서 있기", "run": "달리기", "attack": "공격" }
const SIDE_W := 250.0
const TOP_H := 104.0
const GAP := 10.0
const NOTE := "날개가 나는 어깨 선 (tools/wing_marks.tscn 으로 긋는다). 용사 → 동작/방향 → [왼쪽 끝 x, y, 오른쪽 끝 x, y], 목에서 잰 어깨 자리에서 벗어난 프레임 px. base = 선이 없는 용사가 빌려 쓰는 용사"

var hero := "knight"
var motion := "idle"
var moving := false
var bare := false
## 용사 크기 (마우스 휠)
var zoom := 0.72
## 시험: 파일에 쓰지 않는다
var dry := false
var _cells: Array[Cell] = []
var _undo: Array[String] = []
var _heroes: Dictionary = {}
var _motions: Dictionary = {}
var _status: Label
var _base: Button


func _ready() -> void:
	Profile.open("user://wing_marks_%d.json" % OS.get_process_id())
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.gain(HeroWings.POOL, "golden_wings")
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if GameDB.classes.has(arg):
			hero = arg
	var win := get_window()
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	win.title = "어깨 선 긋기 — 날개 자리"
	var room := DisplayServer.screen_get_usable_rect(win.current_screen)
	win.size = Vector2i(mini(1760, room.size.x - 40), mini(1000, room.size.y - 80))
	win.position = room.position + (room.size - win.size) / 2
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	resized.connect(_layout)
	_layout()
	_show()
	if "frames" in args:
		_frames.call_deferred(args[args.size() - 1])
	elif "shot" in args:
		_shot.call_deferred()


func _exit_tree() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://wing_marks_%d.json" % OS.get_process_id()))


func _build() -> void:
	var back := ColorRect.new()
	back.color = Color("1c2233")
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.z_index = -200
	add_child(back)
	var list := VBoxContainer.new()
	list.position = Vector2(GAP, GAP)
	list.custom_minimum_size.x = SIDE_W - GAP * 2.0
	list.add_theme_constant_override("separation", 5)
	add_child(list)
	list.add_child(_label("어깨 선 긋기", 26))
	for id: String in GameDB.classes:
		_heroes[id] = _button("", func() -> void:
			hero = id
			_show(), list)
	_base = _button("", func() -> void:
		_remember()
		WingSeats.data()["base"] = hero
		_save(), list)
	var bar := HBoxContainer.new()
	bar.position = Vector2(SIDE_W, GAP)
	bar.add_theme_constant_override("separation", 8)
	add_child(bar)
	for id: String in MOTIONS:
		_motions[id] = _button(MOTIONS[id], func() -> void:
			motion = id
			_show(), bar)
	bar.add_child(VSeparator.new())
	_toggle("날개 숨기기", bar, func(on: bool) -> void: bare = on)
	_toggle("움직여 보기", bar, func(on: bool) -> void:
		moving = on
		_show())
	bar.add_child(VSeparator.new())
	_button("되돌리기 (Ctrl+Z)", _back, bar)
	_status = _label("", 17)
	_status.position = Vector2(SIDE_W, 62)
	add_child(_status)
	for i: int in DIRS.size():
		var cell := Cell.new()
		cell.tool = self
		cell.dir = DIRS[i].normalized()
		cell.title = DIR_NAMES[i]
		add_child(cell)
		_cells.append(cell)


func _layout() -> void:
	var area := Vector2(size.x - SIDE_W - GAP, size.y - TOP_H - GAP)
	var cell := Vector2((area.x - GAP * 3.0) / 4.0, (area.y - GAP) / 2.0)
	for i: int in _cells.size():
		_cells[i].position = Vector2(SIDE_W, TOP_H) + Vector2(i % 4, floori(i / 4.0)) * (cell + Vector2(GAP, GAP))
		_cells[i].size = cell


func zoom_by(k: float) -> void:
	zoom = clampf(zoom * k, 0.4, 2.0)
	for cell: Cell in _cells:
		cell._place()


func _show() -> void:
	for cell: Cell in _cells:
		cell.show_hero()
	_refresh()


func _refresh() -> void:
	var base := str(WingSeats.data().get("base", ""))
	for id: String in _heroes:
		var button: Button = _heroes[id]
		var count := ((WingSeats.data()["heroes"] as Dictionary).get(id, {}) as Dictionary).size()
		button.text = "%s%s%s" % [_name(id), "  ·  선 %d" % count if count > 0 else "", "  ★" if id == base else ""]
		button.modulate = Color("ffd34d") if id == hero else Color.WHITE
	for id: String in _motions:
		(_motions[id] as Button).modulate = Color("ffd34d") if id == motion else Color.WHITE
	_base.text = "★ 다른 용사도 이 선으로"
	_base.disabled = hero == base
	_status.text = "마우스로 어깨에서 어깨까지 긋기 = 날개가 두 끝에서 난다  ·  끝점을 잡아 옮기기  ·  오른쪽 단추 = 지우기  ·  휠 = 가까이 / 멀리  ·  흐린 선 = 다른 방향 · 용사에서 빌린 자리  ·  저절로 저장"


## 선을 바꾸기 전에 부른다
func _remember() -> void:
	_undo.append(JSON.stringify(WingSeats.data()))


func _back() -> void:
	if _undo.is_empty():
		return
	WingSeats._data = JSON.parse_string(_undo.pop_back())
	_save()


func write_line(dir: Vector2, ends: Array[Vector2]) -> void:
	_remember()
	var heroes: Dictionary = WingSeats.data()["heroes"]
	var mine: Dictionary = heroes.get_or_add(hero, {})
	var at := WingSeats.key(motion, dir)
	if ends.is_empty():
		mine.erase(at)
		if mine.is_empty():
			heroes.erase(hero)
	else:
		mine[at] = [roundf(ends[0].x), roundf(ends[0].y), roundf(ends[1].x), roundf(ends[1].y)]
		if str(WingSeats.data().get("base", "")) == "":
			WingSeats.data()["base"] = hero
	_save()


func _save() -> void:
	if dry:
		_refresh()
		return
	var out := { "_comment": NOTE, "base": WingSeats.data().get("base", ""), "heroes": WingSeats.data()["heroes"] }
	var file := FileAccess.open(ProjectSettings.globalize_path(WingSeats.PATH), FileAccess.WRITE)
	if file == null:
		_status.text = "저장하지 못했습니다: %s" % error_string(FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify(out, "\t") + "\n")
	file.close()
	_refresh()


func _unhandled_key_input(event: InputEvent) -> void:
	var press := event as InputEventKey
	if press != null and press.pressed and press.ctrl_pressed and press.keycode == KEY_Z:
		_back()


func _name(id: String) -> String:
	return str((GameDB.classes[id] as Dictionary).get("name", id))


func _label(text: String, font_size: int) -> Label:
	var out := Label.new()
	out.text = text
	out.add_theme_font_size_override("font_size", font_size)
	return out


func _button(text: String, action: Callable, parent: Node) -> Button:
	var out := Button.new()
	out.text = text
	out.focus_mode = Control.FOCUS_NONE
	out.add_theme_font_size_override("font_size", 18)
	out.pressed.connect(action)
	parent.add_child(out)
	return out


func _toggle(text: String, parent: Node, action: Callable) -> void:
	var out := CheckButton.new()
	out.text = text
	out.focus_mode = Control.FOCUS_NONE
	out.add_theme_font_size_override("font_size", 18)
	out.toggled.connect(action)
	parent.add_child(out)


func _shot() -> void:
	for i: int in 10:
		await get_tree().process_frame
	if "all" in OS.get_cmdline_user_args():
		await _shot_all()
		return
	if "try" in OS.get_cmdline_user_args():
		dry = true
		for i: int in _cells.size():
			var half := Vector2(30.0 if absf(_cells[i].dir.y) > 0.3 else 8.0, 5.0)
			_cells[i].drag(_cells[i].size * Vector2(0.5, 0.52) - half, _cells[i].size * Vector2(0.5, 0.52) + half)
	for i: int in 40:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://evidence/wing_shots/"))
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://evidence/wing_shots/marks.png"))
	get_tree().quit(0 if GameLog.error_count == 0 else 1)


## tools/art/wing_drift.py 가 쓰는 재료: 용사 × 동작 × 방향의 몸 그림을 프레임째 1/4 크기로 folder 에 낸다 (<용사>__<동작>__<방향>__<장>.png)
func _frames(folder: String) -> void:
	for id: String in GameDB.classes:
		var pack := SpriteVisual.frames_of(str(HeroLook.resolve(id, "")["body"]))
		var frames: SpriteFrames = pack["frames"]
		var whole := Vector2(float(pack["frame_w"]), float(pack["frame_h"]))
		var sheets: Dictionary = {}
		for what: String in MOTIONS:
			for d: Vector2 in DIRS:
				var view := EquipPose.dir_anims(StringName(what), d)
				var direct := frames.has_animation(view["anim"])
				var anim: StringName = view["anim"] if direct else view["alt"]
				if not frames.has_animation(anim):
					continue
				var count := frames.get_frame_count(anim)
				for i: int in count:
					var tex := frames.get_frame_texture(anim, i)
					var part := tex as AtlasTexture
					var source: Texture2D = tex if part == null else part.atlas
					if not sheets.has(source):
						var raw := source.get_image()
						if raw.is_compressed():
							raw.decompress()
						raw.clear_mipmaps()
						raw.convert(Image.FORMAT_RGBA8)
						sheets[source] = raw
					var ink: Image = sheets[source]
					if part != null:
						ink = ink.get_region(Rect2i(part.region))
					var full := Image.create_empty(int(tex.get_size().x), int(tex.get_size().y), false, Image.FORMAT_RGBA8)
					full.blit_rect(ink, Rect2i(Vector2i.ZERO, ink.get_size()), Vector2i.ZERO if part == null else Vector2i(part.margin.position))
					if not direct and bool(view["alt_flip"]):
						full.flip_x()
					full.resize(int(whole.x / 4.0), int(whole.y / 4.0), Image.INTERPOLATE_LANCZOS)
					full.save_png("%s/%s__%s__%s__%02d.png" % [folder, id, what, WingSeats.key(what, d).get_slice("/", 1), i])
	get_tree().quit()


## 용사마다 앞 · 뒤 · 옆 · 사선 네 칸씩, 선이 보이게 한 장으로 (evidence/wing_shots/marks_all.png)
func _shot_all() -> void:
	var picks: Array[int] = [0, 4, 2, 3]
	var part := Vector2i(_cells[0].size)
	var ids := GameDB.classes.keys()
	var sheet := Image.create_empty(part.x * 8, part.y * ceili(ids.size() / 2.0), false, Image.FORMAT_RGBA8)
	for i: int in ids.size():
		hero = ids[i]
		_show()
		for wait: int in 24:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		shot.convert(Image.FORMAT_RGBA8)
		for k: int in picks.size():
			sheet.blit_rect(shot, Rect2i(Vector2i(_cells[picks[k]].position), part), Vector2i(((i % 2) * 4 + k) * part.x, floori(i / 2.0) * part.y))
	sheet.resize(sheet.get_width() * 5 / 8, sheet.get_height() * 5 / 8, Image.INTERPOLATE_LANCZOS)
	sheet.save_png(ProjectSettings.globalize_path("res://evidence/wing_shots/marks_all.png"))
	get_tree().quit(0 if GameLog.error_count == 0 else 1)


## 한 방향: 용사 그림 + 그 위에 긋는 선
class Cell extends Control:
	const GRAB := 16.0
	const RED := Color("ff2436")
	var tool: Control
	var dir := Vector2.DOWN
	var title := ""
	var _hero: HeroPreview
	var _pen: Control
	var _from := Vector2.ZERO
	var _to := Vector2.ZERO
	var _drawing := false

	func _ready() -> void:
		clip_contents = true
		var grass := ColorRect.new()
		grass.color = Color("6f9a4e")
		grass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		grass.z_index = -100
		add_child(grass)
		_hero = HeroPreview.new()
		add_child(_hero)
		_hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pen = Control.new()
		_pen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_pen.z_index = 100
		_pen.mouse_default_cursor_shape = Control.CURSOR_CROSS
		_pen.gui_input.connect(_on_input)
		_pen.draw.connect(_on_draw)
		add_child(_pen)
		resized.connect(_place)

	func _place() -> void:
		_hero.size = size * tool.zoom
		_hero.position = Vector2((size.x - _hero.size.x) * 0.5, size.y * lerpf(0.86, 0.985, clampf((tool.zoom - 0.7) / 0.36, 0.0, 1.0)) - _hero.size.y)

	func show_hero() -> void:
		_drawing = false
		_hero.show_hero(tool.hero, "")
		_pose()

	func _pose() -> void:
		var body := _hero._body
		if body.sprite_frames == null:
			return
		var view := EquipPose.dir_anims(StringName(tool.motion), dir)
		var direct := body.sprite_frames.has_animation(view["anim"])
		var anim: StringName = view["anim"] if direct else view["alt"]
		if not body.sprite_frames.has_animation(anim):
			anim = &"idle"
		_hero._flip = not direct and bool(view["alt_flip"])
		body.flip_h = _hero._flip
		body.play(anim)
		if not tool.moving:
			body.pause()
			body.frame = 0
		if _hero._wings != null:
			_hero._wings._seats.clear()

	func _process(_delta: float) -> void:
		if _hero._wings != null:
			_hero._wings.visible = not tool.bare and not _drawing
		if tool.moving and _hero._body.sprite_frames != null and not _hero._body.is_playing():
			_pose()
		_pen.queue_redraw()

	## 지금 그림의 어깨 자리 (프레임 px): 서 있는 어깨 + 이 장에서 등이 움직인 만큼
	func _shoulder() -> Vector2:
		var depth := HeroWings.shoulder_depth(_hero.class_id, _hero.look["rig"], _hero._body.sprite_frames, _hero._frame_size)
		var y := HeroWings.rest(_hero.class_id, _hero.look["rig"], _hero._body.sprite_frames, _hero._indices, _hero._frame_size, depth, dir)
		return Vector2(_hero._frame_size.x * 0.5, y) + WingSeats.move(_hero.class_id, tool.motion, dir, _hero._body.frame)

	func _to_screen(p: Vector2) -> Vector2:
		return _hero.get_transform() * (_hero._stage.get_transform() * (p + _shoulder()))

	func _to_frame(p: Vector2) -> Vector2:
		return _hero._stage.get_transform().affine_inverse() * (_hero.get_transform().affine_inverse() * p) - _shoulder()

	func _on_input(event: InputEvent) -> void:
		if _hero._body.sprite_frames == null or tool.moving:
			return
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			tool.zoom_by(1.1 if click.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.1)
		elif click != null and click.button_index == MOUSE_BUTTON_RIGHT and click.pressed:
			tool.write_line(dir, [] as Array[Vector2])
			_drawing = false
		elif click != null and click.button_index == MOUSE_BUTTON_LEFT and click.pressed:
			_from = click.position
			_to = click.position
			var ends := WingSeats.own(tool.hero, tool.motion, dir)
			for i: int in ends.size():
				if _to_screen(ends[i]).distance_to(click.position) < GRAB:
					_from = _to_screen(ends[1 - i])
			_drawing = true
		elif click != null and click.button_index == MOUSE_BUTTON_LEFT and _drawing:
			_drawing = false
			tool.write_line(dir, [_to_frame(_from), _to_frame(_to)] as Array[Vector2])
		elif event is InputEventMouseMotion and _drawing:
			_to = (event as InputEventMouseMotion).position

	## 시험용: 마우스로 끄는 것과 같은 길로 선을 긋는다
	func drag(a: Vector2, b: Vector2) -> void:
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		press.position = a
		_on_input(press)
		var move := InputEventMouseMotion.new()
		move.position = b
		_on_input(move)
		var release := press.duplicate() as InputEventMouseButton
		release.pressed = false
		release.position = b
		_on_input(release)

	func _on_draw() -> void:
		var font := get_theme_default_font()
		var own := WingSeats.own(tool.hero, tool.motion, dir) if _hero._body.sprite_frames != null else [] as Array[Vector2]
		_pen.draw_string(font, Vector2(12, 28), title + ("   ✔" if not own.is_empty() else ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
		if _drawing:
			_stroke(_from, _to, RED, 4.0)
		elif not own.is_empty():
			_stroke(_to_screen(own[0]), _to_screen(own[1]), RED, 4.0)
		elif _hero._body.sprite_frames != null:
			var lent := WingSeats.line(tool.hero, tool.motion, dir)
			if not lent.is_empty():
				_stroke(_to_screen(lent[0]), _to_screen(lent[1]), Color(RED, 0.4), 2.0)

	func _stroke(a: Vector2, b: Vector2, color: Color, width: float) -> void:
		_pen.draw_line(a, b, color, width, true)
		for p: Vector2 in [a, b]:
			_pen.draw_circle(p, width + 2.5, Color(1.0, 1.0, 1.0, color.a), true, -1.0, true)
			_pen.draw_circle(p, width + 0.5, color, true, -1.0, true)
