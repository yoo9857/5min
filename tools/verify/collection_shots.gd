## 실제 로비에서 용사 12명과 스킬, 일러스트, 잠금, 강화, 언어별 화면을 촬영한다.
## python evidence/collection/shots.py          또는  --quick (한국어 기본 14장)
extends Node

const DAY := "2026-12-15"
const SEED := 5213
const LANGS := ["ko", "en", "ja", "zh"]
const HEIGHTS := { "compact": 1080, "standard": 1280, "tall": 1560 }
const HEROES := ["swordsman", "mage", "knight", "berserker", "lancer", "paladin",
		"assassin", "priest", "warlock", "frost_witch", "druid", "pyromancer", "bellkeeper"]
var _folder := ""
var _shots: Array[String] = []
var _issues: Array[String] = []
var _measurements := {}
var _longest := {}
var _lobby: Lobby
var _page: CharacterPage
var _render_parent: Node
var _save := ""
var _viewport_size := Vector2i.ZERO
var _extended := true


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var phase := "probe" if args.has("probe") else ("before" if args.has("before") else "after")
	var size_id := "compact" if args.has("compact") else ("tall" if args.has("tall") else "standard")
	_extended = phase == "after" and not args.has("quick")
	_viewport_size = Vector2i(720, int(HEIGHTS[size_id]))
	_render_parent = self
	if get_window().size == _viewport_size:
		get_window().content_scale_size = _viewport_size
	else:
		var target := SubViewport.new()
		target.size = _viewport_size
		target.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(target)
		_render_parent = target
		var preview := TextureRect.new()
		preview.texture = target.get_texture()
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(preview)
	_folder = "res://evidence/collection/" + phase + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_folder))
	Backend.use_mode(Backend.MODE_LOCAL)
	seed(SEED)
	Gacha.date_override = DAY
	GameDB.balance["gacha"]["own_everything"] = false
	Profile.unlock_all = false
	if size_id == "standard":
		await _roster()
	if not args.has("quick"):
		for code: String in LANGS:
			await _open_lobby(code)
			var id := _longest_copy()
			_longest[code] = id
			await _capture_hero(id, size_id + "/" + code + "/")
	await _close_lobby()
	var report := { "shots": _shots, "seed": SEED, "date": DAY, "issues": _issues,
			"offscreen": _render_parent is SubViewport,
			"longest": _longest, "size": str(_viewport_size), "errors_logged": GameLog.error_count,
			"gpu": RenderingServer.get_video_adapter_name(), "measurements": _measurements }
	var path := _folder + ("" if size_id == "standard" else size_id + "/") + "summary.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var err := JsonIO.write(path, report, false)
	GameLog.info("Verify", "%s : %d shots, %s, %s" % [path, _shots.size(), _issues, err])
	get_tree().quit(0 if _issues.is_empty() and err == "" and GameLog.error_count == 0 else 1)


func _open_lobby(code: String, locked := "", enhanced := "") -> void:
	await _close_lobby()
	_save = "user://collection_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	Profile.open(_save)
	Profile.data["wallet"] = { "coins": 6400, "gems": 1500 }
	for id: String in HEROES:
		if id != locked:
			Profile.gain("character", id)
	if enhanced != "":
		Profile.set_enhance_level("character", enhanced, 7)
	Profile.set_setting("language", code)
	_lobby = (load(Routes.LOBBY) as PackedScene).instantiate() as Lobby
	_lobby.enter({ "tab": "character", "cleared": "" })
	_render_parent.add_child(_lobby)
	_page = _lobby._character_page
	await _frames(8)
	_expect(TranslationServer.get_locale().begins_with(code), "언어 적용 " + code)
	_expect(_lobby.current_tab() == "character" and _page.is_visible_in_tree(), "캐릭터 탭 표시")
	_expect(_page.class_buttons.size() == HEROES.size(), "목록 %d명" % HEROES.size())
	var columns := {}
	for id: String in HEROES:
		var card: BaseButton = _page.class_buttons.get(id)
		_expect(card != null, "용사 카드 누락 " + id)
		if card != null:
			columns[roundi(card.get_global_rect().get_center().x)] = true
			var art: Control = card.get_meta("art")
			_expect(art.get("hero") == id and art.get("texture") != null, "카드 원화 누락 " + id)
	_expect(columns.size() >= 4, "카드가 줄을 맞춰 선다 " + str(columns.keys()))
	_expect(not _page._scroll.get_global_rect().intersects(_page.select_button.get_global_rect()), "도감과 출전 버튼 분리")
	_expect(_page.select_button.get_global_rect().end.y <= _page._scroll.get_global_rect().position.y, "출전 버튼 아래 도감")


func _close_lobby() -> void:
	if is_instance_valid(_lobby):
		_lobby.queue_free()
		await _frames(2)
	if _save.is_empty():
		return
	for suffix: String in ["", SaveStore.TEMP_SUFFIX, SaveStore.BACKUP_SUFFIX]:
		if FileAccess.file_exists(_save + suffix):
			_expect(DirAccess.remove_absolute(ProjectSettings.globalize_path(_save + suffix)) == OK, "임시 파일 정리")
	_save = ""


func _roster() -> void:
	await _open_lobby("ko")
	for id: String in HEROES:
		await _capture_hero(id, "")
	await _open_lobby("ko", "pyromancer")
	await _view("pyromancer")
	await _shot("locked")
	_expect(not Profile.has("character", "pyromancer") and _page.select_button.disabled, "미보유 용사 출전 잠금")
	await _open_lobby("ko", "", "knight")
	await _view("knight")
	await _shot("enhanced")
	_expect(Enhance.level("character", "knight") == 7 and not _page.select_button.disabled, "강화 +7 기사 출전 가능")


func _longest_copy() -> String:
	var font := _page.get_theme_default_font()
	var longest := ""
	var width := -1.0
	for id: String in HEROES:
		var text := ""
		for key: String in ["name", "hero", "bio"]:
			var part := T.data("class", id, key, "")
			_expect(not part.is_empty(), "용사 소개 번역 누락 " + id + "/" + key)
			text += part + " "
		var px := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 24).x
		if px > width:
			longest = id
			width = px
	return longest


func _view(id: String) -> void:
	_page.view(id)
	await _frames(2)
	var card: Control = _page.class_buttons.get(id)
	if card == null:
		return
	for scroll: ScrollContainer in _page.find_children("*", "ScrollContainer", true, false):
		if scroll.is_ancestor_of(card) and scroll.is_visible_in_tree():
			scroll.ensure_control_visible(card)
	if _page.has_method("viewing"):
		_expect(_page.call("viewing") == id, "용사 보기 " + id)


func _capture_hero(id: String, prefix: String) -> void:
	var detail := id if prefix.is_empty() else prefix + "detail"
	await _view(id)
	var base := await _shot(detail)
	_expect(_page.select_button.disabled == (Profile.selected_class() == id), "출전 상태 " + detail)
	if not _extended:
		return
	for action: String in ["open_art", "close_art", "show_skills"]:
		if not _page.has_method(action):
			_issues.append("캐릭터 화면 API 누락 " + action)
			_extended = false
			return
	var stem := id + "_" if prefix.is_empty() else prefix
	_page.call("show_skills", true)
	await _shot(stem + "skills", base)
	_page.call("show_skills", false)
	await _frames(18)
	_page.call("open_art")
	await _shot(stem + "art", base)
	_page.call("close_art")
	await _frames(19)


func _frames(count: int) -> void:
	for i: int in count:
		await RenderingServer.frame_post_draw


func _expect(ok: bool, message: String) -> void:
	if not ok:
		_issues.append(message)


func _shot(label: String, base: Image = null) -> Image:
	await _frames(32)
	var img := _page.get_viewport().get_texture().get_image()
	var path := _folder + label + ".png"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	if img == null or img.get_size() != _viewport_size or img.save_png(path) != OK:
		_issues.append("촬영 실패 " + label)
		return null
	_shots.append(label)
	var metrics := { "locale": TranslationServer.get_locale(), "layout": _text_fit() }
	if base != null:
		var change := _difference(base, img)
		metrics["changed"] = change
		_expect(change > 0.002, "화면 전환 없음 " + label)
	_measurements[label] = metrics
	return img


func _difference(left: Image, right: Image) -> float:
	var samples := 0
	var changed := 0
	for y: int in range(96, _viewport_size.y - 150, 12):
		for x: int in range(4, _viewport_size.x, 12):
			var a := left.get_pixel(x, y)
			var b := right.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.18:
				changed += 1
			samples += 1
	return float(changed) / samples


## 잘릴 가능성이 있는 문구는 검토용으로 기록한다. 실제 줄바꿈은 PNG에서 확인한다.
func _text_fit() -> Array:
	var flags := []
	for c: Control in _page.find_children("*", "Control", true, false):
		if not (c is Button or c is Label) or not c.is_visible_in_tree():
			continue
		var text := str(c.get("text")).strip_edges()
		var rect := c.get_global_rect()
		if text.is_empty() or not _page.get_global_rect().intersects(rect):
			continue
		var face := c.get_theme_font("font")
		var px := c.get_theme_font_size("font_size")
		var wrap: bool = c is Label and c.autowrap_mode != TextServer.AUTOWRAP_OFF
		var width := face.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
		var height: float = float(c.get_line_height() * c.get_line_count()) if c is Label else face.get_height(px)
		if (not wrap and width > rect.size.x + 2.0) or height > rect.size.y + 4.0:
			flags.append({ "text": text, "size": str(rect.size), "needed": str(Vector2(width, height)) })
	return flags
