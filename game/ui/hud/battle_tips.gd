## 전투 안의 수업과 도움말: 움직이는 작은 그림과 한 줄. 전투를 멈추지 않고, 처음 겪는 그 순간에 한 번만.
## 수업(guide.battle)은 공책 순서대로 나온다. 도움말(guide.moments)은 겪는 대로, 한 판에 moments_max 개까지. 사이는 battle_gap_sec 초.
## 첫 판의 기본 안내(FirstSteps)가 끝난 뒤에만 나오고, guide.battle_until 스테이지를 깬 사람에게는 나오지 않는다.
class_name BattleTips
extends Control

const LateArt := preload("res://game/ui/late_art.gd")
const FRESH_SEC := 6.0
const PICTURE := Vector2(236, 108)
const WIDTH := 648.0
## 띠의 크기는 글의 길이와 상관없이 같다: 글은 늘 이 높이 안에서 글자를 줄인다
const TEXT := 96.0
const TEXT_PX := Vector2i(24, 16)
const PAD := 12
## 타워 고르기를 말하기 전에 지어 봤어야 할 수
const BUILT := 2

var tip := ""
var words: Label
var told := 0
var _battle: Battle
var _steps: FirstSteps
var _band := PanelContainer.new()
var _scene := LessonScene.new(PICTURE)
var _tag: Label
var _friend: TextureRect
var _age := 0.0
var _rest := 0.0
## 방금 겪은 일 { 도움말 이름: 남은 초 } — 때를 놓치면 다음에
var _cues := {}
var _built := 0
## 아직 뒤에서 읽는 그림
var _coming := LessonScene.BATTLE_ART.duplicate()


static func due(battle: Battle) -> bool:
	return battle.raid == null and _all().any(func(id: String) -> bool: return _wanted(id, battle))


## 아직 배우지 않았고, 이 판에서 말할 만한가. 도움말마다 끝나는 스테이지가 다르다 (guide.until)
static func _wanted(id: String, battle: Battle) -> bool:
	if Guide.learned(id) or (id == "endless") != battle.endless():
		return false
	var last := str((GameDB.bal("guide.until", {}) as Dictionary).get(id, GameDB.bal("guide.battle_until", "")))
	return last == "" or Profile.stage_stars(last) == 0


static func attach(battle: Battle, first: FirstSteps) -> BattleTips:
	return show_on(battle, first) if Guide.live() and due(battle) else null


static func show_on(battle: Battle, first: FirstSteps = null) -> BattleTips:
	var tips := BattleTips.new()
	tips._battle = battle
	tips._steps = first
	battle._hud.add_guide(tips)
	return tips


static func _all() -> Array:
	return (GameDB.bal("guide.battle", []) as Array) + (GameDB.bal("guide.moments", []) as Array)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	Events.gate_warning.connect(func(_gates: Array[Dictionary], _lead: float) -> void: _cue("gate"))
	Events.hero_skill_fired.connect(func(_id: String, _at: Vector3, _reach: float) -> void: _cue("skill"))
	Events.player_hurt.connect(func(_hero: Node3D, _loss: float, _push: Vector3) -> void: _cue("hunted"))
	Events.boss_spawned.connect(func(_id: String) -> void: _cue("finish" if GameDB.must_beat_boss(_battle.stage_id) else "boss"))
	Events.tower_built.connect(_on_built)
	Events.battle_ended.connect(func(_won: bool, _why: String, _sum: Dictionary) -> void: queue_free())
	_battle._hud.upgrade_chosen.connect(func(_card: Dictionary) -> void: _cue("supply"))


func _build() -> void:
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_band.add_theme_stylebox_override("panel", UiTheme.box(Color("0e1935ee"), Color("edba6d"), 2, PAD, 14))
	_friend = FirstSteps.friend()
	_friend.hide()
	add_child(_friend)
	add_child(_band)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	_band.add_child(row)
	_scene.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_scene)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	row.add_child(col)
	_tag = GuideNote.chip()
	_tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(_tag)
	words = HudKit.label("", 24)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	words.add_theme_color_override("font_color", Color("fff2b0"))
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(words)
	_band.hide()


func _exit_tree() -> void:
	if not _coming.is_empty():
		LateArt.drop(_coming[0])


## 그림을 한 장씩 뒤에서 읽어 둔다
func _fetch() -> void:
	if _coming.is_empty():
		return
	var tex := LateArt.take(_coming[0])
	if tex != null:
		_scene.hold(_coming[0], tex)
	if tex != null or not LateArt.waiting(_coming[0]):
		_coming.remove_at(0)


func band_rect() -> Rect2:
	return _band.get_global_rect()


func _cue(id: String) -> void:
	_cues[id] = FRESH_SEC


func _on_built(id: String, _site: int) -> void:
	_built += 1
	if _built == BUILT and OS.has_feature("pc") and not Pad.active and not DisplayServer.is_touchscreen_available():
		_cue("keys")
	if tip == "special" and not GameDB.towers.has(id):
		_age = INF


func _process(delta: float) -> void:
	_fetch()
	if get_tree().paused:
		return
	for id: String in _cues.keys():
		_cues[id] -= delta
		if _cues[id] <= 0.0:
			_cues.erase(id)
	if tip != "":
		_age += delta
		var left := float(GameDB.bal("guide.tip_sec", 8.0)) - _age
		_band.modulate.a = clampf(minf(_age / 0.25, left / 0.5), 0.0, 1.0)
		_friend.modulate.a = _band.modulate.a
		if left <= 0.0:
			_close()
		else:
			_place()
			queue_redraw()
		return
	_rest -= delta
	if _rest > 0.0 or (is_instance_valid(_steps) and not _steps.is_queued_for_deletion()):
		return
	var next := _next()
	if next != "":
		_open(next)


## 지금 말할 것: 순서가 된 수업 먼저, 그다음 방금 겪은 일의 도움말
func _next() -> String:
	for id: String in GameDB.bal("guide.battle", []):
		if not Guide.learned(id):
			if _wanted(id, _battle) and Guide.reached(id) and (_cues.has(id) or (id == "mix" and _built >= BUILT)):
				return id
			break
	if told < int(GameDB.bal("guide.moments_max", 2)):
		for id: String in GameDB.bal("guide.moments", []):
			if _wanted(id, _battle) and (_cues.has(id) or id == "endless" or (id == "special" and _can_special()) or (id == "match" and _shows_match())):
				return id
	return ""


func _open(id: String) -> void:
	tip = id
	_age = 0.0
	told += int(Guide.number(id) == 0)
	Guide.learn(id)
	_tag.text = Guide.title(id) if Guide.number(id) > 0 else T.t("guide.tip")
	GuideNote.fit(words, Guide.keep(T.t("guide.tip." + id)), Vector2(minf(WIDTH, size.x - 40.0) - PICTURE.x - PAD * 2.0 - 14.0, TEXT), TEXT_PX)
	_scene.play(id)
	_band.modulate.a = 0.0
	_band.show()
	_friend.modulate.a = 0.0
	_friend.show()
	_place()


func _close() -> void:
	tip = ""
	_rest = float(GameDB.bal("guide.battle_gap_sec", 25.0))
	_band.hide()
	_friend.hide()
	queue_redraw()


## 특별 타워를 살 골드가 모였는데 아직 일반 타워 묶음을 보고 있다
func _can_special() -> bool:
	var bar := _battle._hud.build_bar
	return not bar.is_special_deck() and bar.is_build_ready() and bar.swap_button.is_visible_in_tree() \
			and _battle._hero_defs.values().any(func(def: Dictionary) -> bool: return _battle._wallet.gold >= int(def.get("cost", 0)))


## 설치 칸에 상성 화살표가 떠 있다. 타워 고르기 수업을 마친 다음의 이야기다
func _shows_match() -> bool:
	return Guide.learned("mix") and _built >= BUILT and _battle._hud.build_bar.has_arrow()


func _place() -> void:
	var width := minf(WIDTH, size.x - 40.0)
	_band.size = Vector2(width, 0.0)
	_band.position = Vector2((size.x - width) * 0.5, _battle._hud.banner_bottom() + 14.0)
	FirstSteps.stand(_friend, Rect2(_band.position, _band.size), _age)


func _draw() -> void:
	if tip == "special":
		FirstSteps.ring(self, _battle._hud.build_bar.swap_button, _age, true)
	elif tip == "skill":
		var area := _battle._hud.skill_rect(0)
		if area.has_area():
			var from := FirstSteps.Frame.local(self, area.position)
			FirstSteps.trace(self, Rect2(from, FirstSteps.Frame.local(self, area.end) - from), _age)
