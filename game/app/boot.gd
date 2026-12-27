## 부팅 화면 (첫 장면). 필수 데이터를 검사하고 로비로 보낸다. 장면 전환기(Router)도 여기서 한 번 설정한다.
## 필수 데이터(직업·몬스터·웨이브·타워·맵·장면 파일)가 없으면 로비로 가지 않고 오류 화면 + [다시 시도].
## 일부 항목만 깨진 경우(GameDB.load_errors)는 그 항목만 빼고 진행한다 (ARCHITECTURE 3장 "런타임 데이터는 관대하게").
class_name Boot
extends Control

const TAG := "Boot"
const SHOW_PROBLEMS := 4
const Arrival := preload("res://game/app/arrival.gd")
const StartStill := preload("res://game/app/start_picture.gd")
## 화면이 돌아가지 않는 기기(분할 화면 등)는 이만큼만 기다린다
const TURN_SEC := 1.2

## 엔진이 띄운 시작 그림을 그대로 이어받는다 (움직이는 별자리가 준비되는 동안 빈 화면이 끼지 않게)
var _still := TextureRect.new()
var _status: Label
var _retry: Button
var _turning := 0.0


func _ready() -> void:
	set_process(false)
	GameLog.info(TAG, "첫 장면 %.2f초 (엔진 %.2f · 자동 로드와 첫 스크립트 %.2f)" % [Time.get_ticks_msec() / 1000.0, GameLog.born_ms / 1000.0, (Time.get_ticks_msec() - GameLog.born_ms) / 1000.0])
	theme = UiTheme.get_theme()
	var opened := DisplayServer.window_get_size()
	ScreenMode.first_launch()
	if DisplayServer.window_get_size() != opened:
		StartStill.cover(DisplayServer.window_get_size())
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Arrival.INK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_still.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_still.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_still)
	_show_still()
	resized.connect(_show_still)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.anchor_left = 0.08
	box.anchor_right = 0.92
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 24)
	add_child(box)
	_status = UiTheme.label("", UiTheme.SMALL_SIZE, UiTheme.TEXT_DIM)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)
	_retry = UiTheme.button(_boot_text("launch.retry", "다시 시도"))
	_retry.visible = false
	_retry.pressed.connect(_on_retry)
	box.add_child(_retry)
	var tips := PackedStringArray()
	for t: Variant in GameDB.bal("app.tips", []):
		tips.append(str(t))
	Router.configure(Routes.LOBBY, float(GameDB.bal("app.fade_sec", 0.25)), float(GameDB.bal("app.min_loading_sec", 0.0)), tips, theme)
	Router.trouble_key = "launch.trouble"
	DevReload.before_reenter = _on_dev_reload
	_check_and_go.call_deferred()


## 창을 돌렸으면 그 모양의 그림으로
func _show_still() -> void:
	var path := StartStill.path_for(size)
	if size.x <= 0.0 or size.y <= 0.0 or str(_still.get_meta("path", "")) == path:
		return
	var image := StartStill.load_image(path)
	if image != null:
		_still.texture = ImageTexture.create_from_image(image)
		_still.set_meta("path", path)


func _boot_text(key: String, backup: String) -> String:
	var line := str(TranslationServer.translate(key))
	return backup if line == key else line


func _check_and_go() -> void:
	var problems := fatal_problems()
	if not problems.is_empty():
		_still.hide()
		GameLog.error(TAG, "필수 데이터 문제 %d건: %s" % [problems.size(), " / ".join(problems)])
		_status.text = _boot_text("launch.error", "게임 데이터를 불러오지 못했어요.") + "\n\n" + "\n".join(problems.slice(0, SHOW_PROBLEMS))
		_status.add_theme_color_override("font_color", UiTheme.DANGER)
		_retry.visible = true
		return
	if not GameDB.load_errors.is_empty():
		GameLog.warn(TAG, "데이터 일부(%d건)를 빼고 시작" % GameDB.load_errors.size())
	if ScreenMode.settled(self):
		_depart()
	else:
		set_process(true)


func _process(delta: float) -> void:
	_turning += delta
	if ScreenMode.settled(self) or _turning >= TURN_SEC:
		set_process(false)
		_depart()


func _depart() -> void:
	Router.install_loading(Arrival.new())
	Router.goto(Routes.LOBBY)


## 개발용 자동 갱신: 데이터·설정이 바뀌었으면 다시 읽고, 그림(스프라이트 · 부품 · UI 테두리 · 아이콘)이 바뀌었으면 그 캐시를 비운다 (화면 다시 들어가기 전에)
static func _on_dev_reload(paths: PackedStringArray) -> void:
	var data_changed := false
	for p: String in paths:
		if p.begins_with("res://art/sprites/") or p.begins_with("res://art/weapons/"):
			SpriteVisual.clear_cache()
			HeroLook.clear_cache()
			WeaponHalo.clear_cache()
		if p.begins_with("res://art/parts/"):
			TowerArt.clear_cache()
		if p.begins_with("res://art/ui/"):
			UiTheme.clear_cache()
			IconView.clear_cache()
		if p.begins_with("res://art/skills/"):
			SkillArt.clear_cache()
		if p.begins_with("res://data/"):
			data_changed = true
	if data_changed:
		GameDB.reload()


func _on_retry() -> void:
	_retry.visible = false
	_status.text = ""
	_status.remove_theme_color_override("font_color")
	GameDB.reload()
	_check_and_go()


## 이게 하나라도 있으면 게임을 시작할 수 없다
static func fatal_problems() -> PackedStringArray:
	var out := PackedStringArray()
	if GameDB.classes.is_empty():
		out.append("직업 데이터가 없음")
	if GameDB.monsters.is_empty():
		out.append("몬스터 데이터가 없음")
	if GameDB.waves.is_empty():
		out.append("웨이브 데이터가 없음")
	if GameDB.towers.is_empty():
		out.append("타워 데이터가 없음")
	if not GameDB.map_layout.is_valid():
		out.append("전투 맵을 쓸 수 없음")
	for path: String in Routes.ALL:
		if not ResourceLoader.exists(path):
			out.append("장면 파일 없음: %s" % path)
	return out
