## 로비 [전투] 탭 = 이야기 화면: 챕터 머리(좌우로 넘김) · 챕터 지도(스테이지 마디 · 용사 말 · 별 보상 상자) · 고른 스테이지의 시나리오 · 출전!
## 진행(별 · 열린 스테이지 · 받은 상자)은 Profile, 내용은 chapters.csv · stages.csv. 출전은 신호로 로비에 맡긴다 (장면 전환은 로비 → Router).
## 스테이지를 깨고 돌아오면 celebrate() 로 지도 위 연출(도장 → 별 → 길 → 다음 마디 열림)을 보여 준다.
## 세로와 가로의 배치는 battle_layout.gd (같은 부품을 옮겨 쓴다).
## 그림: art/story/<챕터 art>.jpg|png (없으면 로비 배경), 마디는 StageMap 참고. [캐릭터]에서 선택한 용사를 지도와 용사 이야기에 함께 표시한다.
class_name BattlePage
extends Control

signal start_requested
signal notice_requested(text: String)
## 오른쪽 바로 가기 [랭킹]
signal ranking_requested
## 왼쪽 바로 가기 [출석 체크]
signal attendance_requested
## 왼쪽 바로 가기 [일일 미션]
signal daily_requested
## 왼쪽 바로 가기 [이벤트]
signal event_requested
## 왼쪽 [우편함] · 오른쪽 [친구 초대] · [무한 모드]
signal invite_requested
signal mail_requested
signal endless_requested
signal boss_requested
## 스테이지 카드의 약점 메달을 눌렀다
signal elements_requested(element: String)

const FALLBACK_ART := "res://art/ui/lobby_bg.jpg"
const START_HEIGHT := 108.0
const SIDE := 20.0
const GAP := 10
const HEAD_HEIGHT := 84.0
const MAP_RADIUS := 22
const MAP_EDGE := Color(0.83, 0.66, 0.3)
const MAP_SHADE := Color(0.04, 0.03, 0.1)
const ARROW_SIZE := Vector2(84, 84)
## 지도 테두리 그림: 화면에서의 테두리 두께(px) · 지도가 테두리 안쪽으로 들어가는 비율(테두리 두께 배수)
const FRAME_SHOWN := 22.0
const FRAME_INSET := 0.6
const Brief := preload("res://game/app/pages/stage_brief.gd")
const WidePage := preload("res://game/app/wide_page.gd")
const Layout := preload("res://game/app/pages/battle_layout.gd")
## 시나리오 카드 높이(고정) · 글자 크기 후보(큰 것부터, 칸에 들어가는 가장 큰 것을 쓴다)
const CARD_HEIGHT := 276.0
const NAME_SIZES: Array[int] = [32, 28, 24, 21]
const SHORT_NAME_SIZES: Array[int] = [26, 24, 22, 20, 18]
const NOTE_SIZES: Array[int] = [UiTheme.SMALL_SIZE, 19, 18, 17, 16, 15, 14, 13]
const FOE_SIZES: Array[int] = [25, 23, 21, 19, 17, 15]
const TEXT_SIZES: Array[int] = [22, 20, 18, 16, 15, 14]
const COMPACT_SIZES: Array[int] = [18, 17, 16, 15, 14, 13]
## 가로 화면의 키 큰 카드 · 출전 단추
const TALL_SIZES: Array[int] = [25, 23, 22, 20, 18, 16, 15, 14]
const START_SIZES: Array[int] = [44, 40, 36, 32, 28, 24, 21]
const TITLE_SIZES: Array[int] = [44, 38, 32, 27, 23]
const SUBTITLE_SIZES: Array[int] = [24, 21, 18]
const TITLE_HEIGHT := 50.0
const SUBTITLE_HEIGHT := 30.0
const HEAD_GAP := 12.0
const PIPS := 5
## 위협 칸 수를 정하는 체력 배수 범위 (이 값에서 다 찬다)
const PIP_FULL_HP := 2.0
const SPRITE_DIR := "res://art/sprites/"
## 지도 양옆의 바로 가기 (양쪽 4칸)
const ShortcutButton := preload("res://game/app/pages/story_shortcut.gd")
const SIDE_LEFT: Array[String] = ["attendance", "daily", "event", "mail"]
const SIDE_RIGHT: Array[String] = ["invite", "ranking", "endless", "boss"]
const SIDE_GAP := 14

var start_button: Button
var chapter_id := ""
var stage_id := ""
var stage_map: StageMap
## 방금 깬 판이 긴 밤 · 보스 모드를 열었다 (도장 연출이 끝나면 알린다)
var _opens_modes := false
var _next_chapter := ""
var _chapter_hp := Vector2(1.0, PIP_FULL_HP)
## 지도 양옆 바로 가기 단추 (id → Button)
var side_buttons: Dictionary = {}
var wide := false
## 배치가 옮기는 부품: 세로로 쌓는 단 · 지도 줄 · 바로 가기 두 줄 · (가로) 바로 가기가 서는 오른쪽 막대
var column := VBoxContainer.new()
var map_row := HBoxContainer.new()
var sides: Array[Control] = []
var wings := Control.new()
## (가로) 지도 아래 도전 배너 줄
var modes := HBoxContainer.new()
## 지금 챕터의 지도 그림 (가로 화면의 바탕)
var scenery: Texture2D
var _hero_name := ""
var _head_row: Control
var _head_text: Control
var _headline: BoxContainer
var _tag: Label
var _title: Label
var _subtitle: Label
var _prev: Button
var _next: Button
var _track: StarTrack
var _stage_code: Label
var _stage_name: Label
var _stage_text: Label
var _stage_note: Label
var _stage_stars: StarRow
var _threat: TextureRect
var _threat_name: Label
var _hero_button: Button
var _story_button: Button
var _section := Brief.Page.STAGE
## 읽던 탭: 다른 스테이지를 눌러도 그대로 이어 읽는다
var _reading := Brief.Page.STAGE
var _text_box: Control
var _card: Brief
## 글자 크기를 맞추는 중 (크기를 바꾸면 다시 크기 변경 신호가 와서 끝없이 도는 것을 막는다)
var _fitting := false
var _head_box: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := column
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_left = SIDE
	col.offset_right = -SIDE
	col.offset_bottom = -10
	col.add_theme_constant_override("separation", GAP)
	add_child(col)
	col.add_child(_head())
	_track = StarTrack.new()
	_track.chest_claimed.connect(_on_chest_claimed)
	col.add_child(_track)
	map_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_row.add_theme_constant_override("separation", SIDE_GAP)
	map_row.add_child(_side_column(SIDE_LEFT))
	var map := _map_frame()
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_row.add_child(map)
	map_row.add_child(_side_column(SIDE_RIGHT))
	col.add_child(map_row)
	col.add_child(_stage_card())
	start_button = UiTheme.button("", START_HEIGHT)
	start_button.add_theme_font_size_override("font_size", UiTheme.HEADING_SIZE + 6)
	UiTheme.primary(start_button)
	start_button.pressed.connect(_on_start_pressed)
	col.add_child(start_button)
	wings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wings.hide()
	add_child(wings)
	modes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modes.add_theme_constant_override("separation", 10)
	modes.hide()
	add_child(modes)
	draw.connect(func() -> void:
		if wide:
			Layout.backdrop(self))
	column.draw.connect(func() -> void:
		if wide:
			Layout.plaque(self))
	column.sort_children.connect(column.queue_redraw)
	wings.draw.connect(func() -> void: Layout.rail(self))
	resized.connect(_fit_page)
	refresh()
	WidePage.follow(self, _fit_screen)


func _fit_screen() -> void:
	if not is_inside_tree():
		return
	var on := WidePage.suits(self)
	if on != wide:
		wide = on
		Layout.arrange(self, on)
	WidePage.place(self, on)
	_fit_page()


## 짧은 화면에서는 여백과 위협 그림을 줄여 지도 양옆 단추의 터치 영역을 확보한다.
func _fit_page() -> void:
	if wide:
		Layout.fit(self)
		return
	var t := clampf((size.y - 838) / 200.0, 0.0, 1.0)
	var compact := clampf((838 - size.y) / 120.0, 0.0, 1.0)
	var inset := roundf(20 * (1.0 - t) + 26 * compact)
	_card.custom_minimum_size.y = CARD_HEIGHT - inset * 2
	start_button.add_theme_font_size_override("font_size", roundi(lerpf(32, UiTheme.HEADING_SIZE + 6, t) - 3 * compact))
	start_button.custom_minimum_size.y = roundf(lerpf(88, START_HEIGHT, t) - 10 * compact)
	column.offset_bottom = -10 + roundf(6 * compact)
	column.add_theme_constant_override("separation", roundi(lerpf(6, GAP, t) - 2 * compact))


## 저장된 진행에 맞춰 다시 그린다: 출전할 스테이지와 그 챕터를 보여 준다
func refresh() -> void:
	var current := Profile.current_stage()
	var stage: Dictionary = GameDB.stages.get(current, {})
	var ids := GameDB.chapter_ids()
	show_chapter(str(stage.get("chapter", ids[0] if not ids.is_empty() else "")))


## 방금 깬 스테이지의 연출: 그 챕터를 펼치고 지도 위에서 도장 → 별 → 길 → 다음 마디 열림
func celebrate(cleared_id: String) -> bool:
	var stage: Dictionary = GameDB.stages.get(cleared_id, {})
	if stage.is_empty():
		return false
	show_chapter(str(stage["chapter"]))
	if not stage_map.celebrate(cleared_id):
		return false
	## 새 챕터에 도착하더라도 마지막 깃발에 도장이 찍히는 동안은 원래 지도를 유지한다.
	var next := GameDB.next_stage(cleared_id)
	_opens_modes = cleared_id == str(GameDB.bal("endless.unlock_stage", ""))
	if next != "" and next == Profile.current_stage() and (GameDB.stages[next] as Dictionary)["chapter"] != chapter_id:
		_next_chapter = str(GameDB.stages[next]["chapter"])
		start_button.disabled = true
	return true


func _after_clear() -> void:
	if _next_chapter != "":
		show_chapter(_next_chapter)
	else:
		_track.refresh()
	if _opens_modes:
		_opens_modes = false
		notice_requested.emit(T.t("story.modes_open"))


## 그 챕터를 펼친다 (닫힌 챕터는 예고만: 어두운 지도 · 안내 · 줄거리)
func show_chapter(id: String) -> void:
	if not GameDB.chapters.has(id):
		return
	_next_chapter = ""
	chapter_id = id
	var chapter: Dictionary = GameDB.chapters[id]
	var ids := GameDB.chapter_ids()
	var at := ids.find(id)
	var open := Profile.chapter_open(id)
	var stages := GameDB.stage_ids(id)
	if not stages.is_empty():
		_chapter_hp = Vector2(float(GameDB.stages[stages[0]]["hp_mul"]), float(GameDB.stages[stages.back()]["hp_mul"]))
	_tag.text = " CHAPTER %d " % int(chapter["order"])
	_title.text = T.data("chapter", id, "name", str(chapter["name"]))
	_subtitle.text = T.data("chapter", id, "title", str(chapter["title"]))
	_fit_card_text()
	_prev.disabled = at <= 0
	_next.disabled = at < 0 or at >= ids.size() - 1
	var art := str(chapter.get("art", ""))
	scenery = _chapter_art(art)
	queue_redraw()
	stage_map.show_chapter(stages, scenery, open,
			T.t("story.chapter_soon" if stages.is_empty() else "demo.chapter" if not Edition.has_chapter(id) else "story.chapter_locked"), StoryArt.trails(art), art == "ch_pass")
	_track.show_chapter(id)
	if wide:
		Layout.seat(self)
	var own := Profile.current_stage()
	if open and str((GameDB.stages.get(own, {}) as Dictionary).get("chapter", "")) == id:
		_show_stage(own)
	elif open and not stages.is_empty():
		_show_stage(_last_open(stages))
	else:
		_show_stage("")
		if not Edition.has_chapter(id):
			start_button.text = T.t("demo.full")
			start_button.disabled = Edition.store_url() == ""
			fit_start()
		elif not stages.is_empty() and at > 0:
			var previous := GameDB.stage_ids(ids[at - 1])
			if not previous.is_empty():
				start_button.text = T.t("story.unlock_after", [GameDB.stage_code(previous.back())])
				fit_start()


## 체험판에 없는 챕터를 보고 있으면 출전 대신 정식판 상점을 연다
func _on_start_pressed() -> void:
	if Edition.has_chapter(chapter_id):
		start_requested.emit()
	else:
		OS.shell_open(Edition.store_url())


## 스테이지를 고른다 (열린 것만). 고르면 시나리오가 바뀌고 다음 출전이 그 스테이지가 된다
func select_stage(id: String) -> void:
	if not Profile.select_stage(id):
		return
	var chapter := str(GameDB.stages[id]["chapter"])
	if chapter != chapter_id:
		show_chapter(chapter)
		return
	_show_stage(id)


## 챕터 화살표로 둘러보기만 할 때는 저장하지 않는다. 출전할 때 버튼이 가리키는 스테이지를 확정한다.
func prepare_stage() -> String:
	if start_button.disabled or stage_id == "" or not Profile.stage_open(stage_id):
		return ""
	if Profile.current_stage() != stage_id and not Profile.select_stage(stage_id):
		return ""
	return stage_id


func hero_text() -> String:
	return _hero_name


## 지도 위에 출전할 용사를 세운다 (「용사 이야기」의 주인공은 스테이지가 정한다)
func show_hero(class_id: String) -> void:
	_hero_name = str((GameDB.classes.get(class_id, {}) as Dictionary).get("name", "-"))
	stage_map.show_hero(class_id)


func _show_stage(id: String) -> void:
	stage_id = id
	_section = Brief.Page.PLOT if id == "" else _reading
	stage_map.set_selected(id)
	var known := GameDB.stages.has(id)
	start_button.disabled = not known
	start_button.text = T.t("story.start", [GameDB.stage_code(id)]) if known else T.t("story.preparing")
	fit_start()
	_fill_card()


## 가로 화면의 출전 단추는 폭이 정해져 있어 글이 길면 글자를 줄인다
func fit_start() -> void:
	if not wide:
		return
	var font := start_button.get_theme_font("font")
	for px: int in START_SIZES:
		start_button.add_theme_font_size_override("font_size", px)
		if font.get_string_size(start_button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= start_button.size.x - 76.0:
			return


## 탭은 선택한 스테이지와 무관하다. 잠긴 장에서는 예고만 읽을 수 있다.
func _fill_card() -> void:
	var stage: Dictionary = GameDB.stages.get(stage_id, {})
	var chapter: Dictionary = GameDB.chapters.get(chapter_id, {})
	var known := not stage.is_empty()
	var art := _chapter_art(str(chapter.get("art", "")))
	var focus := Vector2(float(stage.get("x", 0.5)), float(stage.get("y", 0.5)))
	var medal: Texture2D
	var filled := 0
	var earned := Profile.stage_stars(stage_id) if known else 0
	_stage_stars.set_stars(earned)
	match _section:
		Brief.Page.HERO:
			var id := str(stage.get("hero", Profile.selected_class()))
			_stage_code.text = T.data("class", id, "name", "")
			_stage_name.text = T.t("class." + id + ".hero")
			_card.synopsis = T.t("tale.%s.diary" % stage_id)
			_stage_note.text = "“%s”" % T.t("gacha.voice." + id)
			art = Brief.Paint.portrait(id)
			focus = _card.portrait_focus(id)
		Brief.Page.PLOT:
			if known:
				_fill_scene(earned > 0)
			else:
				_stage_code.text = T.t("story.chapter_tag", [int(chapter.get("order", 0))]).strip_edges()
				_stage_name.text = T.data("chapter", chapter_id, "title", str(chapter.get("title", "")))
				_card.synopsis = T.data("chapter", chapter_id, "synopsis", str(chapter.get("synopsis", "")))
				_stage_note.text = ""
		Brief.Page.STAGE:
			_stage_code.text = GameDB.stage_code(stage_id)
			_stage_name.text = T.data("stage", stage_id, "name", str(stage["name"]))
			_card.synopsis = T.data("stage", stage_id, "synopsis", str(stage["synopsis"]))
			if earned == 0:
				_stage_note.text = T.t("story.first_reward", [int(stage["reward"])])
				if GameDB.must_beat_boss(stage_id) and not wide:
					_stage_note.text = "%s   ·   %s" % [T.t("story.win_boss"), _stage_note.text]
				medal = Brief.COIN
			else:
				_stage_note.text = T.t("story.perfect" if earned == 3 else "story.retry_stars")
				medal = StoryArt.tex("star_on")
			_card.goal.text = T.t("story.win_boss") if GameDB.must_beat_boss(stage_id) and earned == 0 else ""
			var monster_id := GameDB.FROST.featured_role(stage_id, str(stage.get("threat", "")))
			_threat_name.text = T.foe(stage_id, monster_id) if monster_id != "" else T.t("story.unknown_foe")
			_threat.texture = _monster_art(GameDB.FROST.sprite(stage_id, monster_id))
			var foe: Dictionary = GameDB.foe_def(stage_id, monster_id) if monster_id != "" else {}
			_card.weak.of(foe)
			_card.girth = float(foe.get("radius", Brief.GIANT))
			_card.flying = str(foe.get("hide", "")) == "air"
			filled = threat_pips(float(stage.get("hp_mul", 0.0)), _chapter_hp.x, _chapter_hp.y)
	_card.display(_section, known, art, focus, filled, PIPS, medal)
	_fit_card_text()


## 줄거리: 스테이지마다 다른 장면. 깨기 전에는 지금 벌어지는 일, 깬 뒤에는 그 다음에 일어난 일과 이어질 스테이지
func _fill_scene(cleared: bool) -> void:
	var next := GameDB.next_stage(stage_id)
	_stage_code.text = GameDB.stage_code(stage_id)
	_stage_name.text = T.data("stage", stage_id, "name", "")
	_card.synopsis = T.t("tale.%s.%s" % [stage_id, "after" if cleared else "scene"]).replace("|", "\n")
	if not cleared:
		_stage_note.text = T.t("story.scene_open")
	else:
		_stage_note.text = T.t("story.scene_end") if next == "" else T.t("story.scene_next", [GameDB.stage_code(next)])


## 글이 길어도 칸 크기는 그대로: 들어가는 가장 큰 글자 크기를 고른다 (언어마다 글 길이가 달라도 배치가 움직이지 않게)
func _fit_card_text() -> void:
	if _fitting or _text_box == null or _head_box == null or _title == null or _subtitle == null or _stage_name == null or _stage_text == null:
		return
	_fitting = true
	fit_font(_threat_name, FOE_SIZES if wide else NOTE_SIZES, Vector2(_threat_name.size.x, 0))
	fit_font(_stage_code, NOTE_SIZES, Vector2(_stage_code.size.x - 13, 0))
	fit_font(_stage_note, NOTE_SIZES, Vector2(_stage_note.size.x, 0))
	fit_font(_card.goal, NOTE_SIZES, Vector2(_card.goal.size.x, 0))
	fit_font(_stage_name, SHORT_NAME_SIZES if _card.size.y < 218 else NAME_SIZES, Vector2(_stage_name.size.x, 0.0))
	_stage_text.text = _card.synopsis
	if wide:
		_fit_story()
	else:
		fit_font(_stage_text, COMPACT_SIZES if _card.size.y < 218 else TEXT_SIZES, _text_box.size)
	_card.balance_lines()
	fit_font(_title, TITLE_SIZES, Vector2(_title_room(), 0.0))
	fit_font(_subtitle, SUBTITLE_SIZES, Vector2(_subtitle.size.x, 0.0))
	_fitting = false


func _fit_story() -> void:
	_stage_text.offset_right = 0
	for px: int in TALL_SIZES:
		_stage_text.text = _card.phrased(px)
		_stage_text.add_theme_font_size_override("font_size", px)
		if text_need(_stage_text, true) <= _text_box.size.y:
			break
	_card.even_out(_stage_text.get_theme_font_size("font_size"))


## 챕터 이름이 쓸 수 있는 너비: 머리 가운데 칸에서 CHAPTER 꼬리표를 뺀 만큼 (가로에서는 꼬리표가 위에 있다)
func _title_room() -> float:
	if wide:
		return _head_box.size.x
	return maxf(0.0, _head_box.size.x - _tag.size.x - HEAD_GAP)


## label 의 글이 room 에 들어가는 가장 큰 글자 크기를 sizes(큰 것부터)에서 고른다. room.y 가 0 이면 한 줄의 너비만 본다.
## 여러 줄은 라벨이 실제로 나눈 줄 수로 잰다 (글꼴로 따로 계산하면 줄 간격 · 줄바꿈 규칙이 달라 넘치는 것을 놓친다)
static func fit_font(label: Label, sizes: Array[int], room: Vector2) -> int:
	var picked: int = sizes[sizes.size() - 1]
	for font_size: int in sizes:
		label.add_theme_font_size_override("font_size", font_size)
		if room.x <= 0.0 or text_need(label, room.y > 0.0) <= (room.y if room.y > 0.0 else room.x):
			picked = font_size
			break
	label.add_theme_font_size_override("font_size", picked)
	return picked


## 지금 글자 크기에서 글이 차지하는 크기: 여러 줄이면 높이(줄 수 × 줄 높이 + 줄 간격), 한 줄이면 너비
static func text_need(label: Label, lines: bool) -> float:
	if not lines:
		return label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
	var count := label.get_line_count()
	return count * label.get_line_height() + maxi(0, count - 1) * label.get_theme_constant("line_spacing")


## 같은 장의 첫 전투부터 보스까지 위협 칸을 나눈다. 다음 장의 첫 전투부터 모두 만점이 되는 것을 막는다.
static func threat_pips(hp_mul: float, first: float = 1.0, last: float = PIP_FULL_HP) -> int:
	var span := maxf(0.001, last - first)
	return clampi(ceili(PIPS * (hp_mul - first) / span), 1, PIPS) if hp_mul > 0.0 else 0


func _last_open(stages: Array[String]) -> String:
	var pick := stages[0]
	for id: String in stages:
		if Profile.stage_open(id):
			pick = id
	return pick


func _step_chapter(by: int) -> void:
	var ids := GameDB.chapter_ids()
	var at := clampi(ids.find(chapter_id) + by, 0, ids.size() - 1)
	Sfx.play("click")
	show_chapter(ids[at])


func _chapter_art(art: String) -> Texture2D:
	var tex := StoryArt.tex(art)
	if tex == null and ResourceLoader.exists(FALLBACK_ART):
		tex = load(FALLBACK_ART) as Texture2D
	return tex


func _monster_art(monster_id: String) -> Texture2D:
	var path := "%s%s/frame_00.png" % [SPRITE_DIR, monster_id]
	return load(path) as Texture2D if monster_id != "" and ResourceLoader.exists(path) else null


func _on_chest_claimed(coins: int) -> void:
	notice_requested.emit(T.t("story.chest_notice", [coins]))


## 챕터 머리: [<] CHAPTER n · 이름 · 부제 [>]. 가운데 글은 높이가 고정된 틀 안에 둔다 (글꼴이 큰 언어에서도 아래 배치를 밀지 않게)
func _head() -> Control:
	var row := HBoxContainer.new()
	_head_row = row
	row.custom_minimum_size = Vector2(0, HEAD_HEIGHT)
	row.add_theme_constant_override("separation", 10)
	_prev = _arrow("<")
	_prev.pressed.connect(_step_chapter.bind(-1))
	row.add_child(_prev)
	var holder := Control.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.custom_minimum_size = Vector2(0, HEAD_HEIGHT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.resized.connect(_fit_card_text)
	row.add_child(holder)
	_head_box = holder
	var box := VBoxContainer.new()
	_head_text = box
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", -4)
	holder.add_child(box)
	var line := BoxContainer.new()
	_headline = line
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", int(HEAD_GAP))
	box.add_child(line)
	_tag = UiTheme.label("", UiTheme.SMALL_SIZE, UiTheme.INK)
	_tag.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.GOLD, UiTheme.GOLD, 0, 4, 8))
	_tag.add_theme_constant_override("outline_size", 0)
	_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(_tag)
	_title = UiTheme.label("", TITLE_SIZES[0], UiTheme.GOLD)
	_title.custom_minimum_size = Vector2(0, TITLE_HEIGHT)
	line.add_child(_title)
	_subtitle = UiTheme.label("", SUBTITLE_SIZES[0], UiTheme.ACCENT)
	_subtitle.clip_text = true
	_subtitle.custom_minimum_size = Vector2(0, SUBTITLE_HEIGHT)
	box.add_child(_subtitle)
	_next = _arrow(">")
	_next.pressed.connect(_step_chapter.bind(1))
	row.add_child(_next)
	return row


## 챕터 넘김 단추: 로비 세트의 탭 칸 그림 + 화살촉 (글꼴에 기대지 않고 도형으로)
func _arrow(text: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	dress_arrow(b, false)
	b.custom_minimum_size = ARROW_SIZE
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var mark := ArrowMark.new()
	mark.points_left = text == "<"
	mark.host = b
	mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(mark)
	return b


## bare = 챕터 판이 받침을 그리므로 단추는 화살촉만 (가로 화면)
func dress_arrow(b: Button, bare: bool) -> void:
	var cell := UiTheme.skin_or("tab_cell", UiTheme.box(Color(MAP_SHADE, 0.7), MAP_EDGE, 2, 4, 14))
	var tints := { "normal": Color.WHITE, "focus": Color.WHITE, "disabled": Color.WHITE, "hover": UiTheme.HOVER_TINT, "pressed": UiTheme.PRESSED_TINT }
	for state: String in tints:
		var look := cell
		if bare:
			look = StyleBoxEmpty.new()
		elif tints[state] != Color.WHITE:
			look = UiTheme.skin_or("tab_cell", cell, tints[state])
		b.add_theme_stylebox_override(state, look)


## 지도 틀: 챕터 지도(위아래로 넘김) + 둘레 테두리 그림(StoryArt frame_map, 없으면 둥근 금테). 지도 위에는 아무것도 덮지 않는다
func _map_frame() -> Control:
	var frame := PanelContainer.new()
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame.add_theme_stylebox_override("panel", UiTheme.box(MAP_SHADE, MAP_EDGE, 0, 0, MAP_RADIUS))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	frame.add_child(scroll)
	stage_map = StageMap.new()
	stage_map.scroll = scroll
	stage_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_map.stage_picked.connect(select_stage)
	stage_map.celebrate_finished.connect(_after_clear)
	scroll.add_child(stage_map)
	var art := StoryArt.tex("frame_map")
	var info := StoryArt.meta("frame_map")
	if art == null or not info.has("margin"):
		var rim := Panel.new()
		rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rim.add_theme_stylebox_override("panel", UiTheme.box(Color.TRANSPARENT, MAP_EDGE, 4, 0, MAP_RADIUS))
		frame.add_child(rim)
		return frame
	var holder := Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shown := FRAME_SHOWN / maxf(1.0, float((info["margin"] as Array).max()))
	var inset := FRAME_SHOWN * FRAME_INSET
	frame.offset_left = inset
	frame.offset_top = inset
	frame.offset_right = -inset
	frame.offset_bottom = -inset
	var border := NinePatchRect.new()
	border.texture = art
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var corner := int(info.get("corner", 0))
	border.patch_margin_left = corner
	border.patch_margin_top = corner
	border.patch_margin_right = corner
	border.patch_margin_bottom = corner
	border.scale = Vector2(shown, shown)
	holder.add_child(border)
	holder.resized.connect(func() -> void: border.size = holder.size / shown)
	return holder


func _stage_card() -> Control:
	_card = Brief.new()
	_card.weak.listen(elements_requested.emit)
	_card.custom_minimum_size = Vector2(0, CARD_HEIGHT)
	_stage_code = _card.code
	_stage_name = _card.title
	_text_box = _card.text_box
	_stage_text = _card.body
	_stage_note = _card.note
	_stage_stars = _card.stars
	_threat = _card.foe
	_threat_name = _card.foe_name
	_story_button = _card.tabs[Brief.Page.PLOT]
	_hero_button = _card.tabs[Brief.Page.HERO]
	_card.selected.connect(_change_section)
	_card.resized.connect(_fit_card_text)
	return _card


func _change_section(index: int) -> void:
	_section = index as Brief.Page
	_reading = _section
	Sfx.play("click")
	_fill_card()


## 지도에 남은 높이를 좌우 같은 간격으로 나눈다. 바로 가기가 지도나 출전 단추를 밀지 않는다.
func _side_column(ids: Array[String]) -> Control:
	var strip := Control.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.custom_minimum_size.x = ShortcutButton.WIDTH
	strip.resized.connect(_place_shortcuts.bind(strip))
	sides.append(strip)
	for id: String in ids:
		var b := ShortcutButton.new(id)
		if id == "ranking":
			b.pressed.connect(func() -> void: ranking_requested.emit())
		elif id == "attendance":
			b.pressed.connect(func() -> void: attendance_requested.emit())
		elif id == "daily":
			b.pressed.connect(func() -> void: daily_requested.emit())
		elif id == "event":
			b.pressed.connect(func() -> void: event_requested.emit())
		elif id == "invite":
			b.pressed.connect(func() -> void: invite_requested.emit())
		elif id == "mail":
			b.pressed.connect(func() -> void: mail_requested.emit())
		elif id == "endless":
			b.pressed.connect(func() -> void: endless_requested.emit())
		elif id == "boss":
			b.pressed.connect(func() -> void: boss_requested.emit())
		else:
			b.pressed.connect(func() -> void: notice_requested.emit(T.t("side.soon", [T.t("side.%s" % id)])))
		strip.add_child(b)
		side_buttons[id] = b
	return strip


func _place_shortcuts(strip: Control) -> void:
	var step := minf(ShortcutButton.MAX_HEIGHT, floorf(strip.size.y / SIDE_LEFT.size()))
	for i: int in strip.get_child_count():
		var b := strip.get_child(i) as Button
		b.size = Vector2(strip.size.x, step)
		b.position = Vector2(0, floorf((strip.size.y - strip.get_child_count() * step) * 0.5) + i * step)


func refresh_badges() -> void:
	var daily := 0
	for id: String in GameDB.mission_ids():
		if Profile.daily_done(id) and not Profile.daily_claimed(id):
			daily += 1
	for i: int in (GameDB.bal("missions.chests", []) as Array).size():
		if Profile.daily_chest_ready(i):
			daily += 1
	var events := 0
	for id: String in Profile.events_open():
		if Profile.event_login_ready(id):
			events += 1
		for row: Dictionary in GameDB.event_missions.get(id, []):
			var mission_id := str(row["id"])
			if Profile.event_mission_done(id, mission_id) and not Profile.event_mission_claimed(id, mission_id):
				events += 1
	var can_claim := Profile.attendance_ready()
	(side_buttons["attendance"] as ShortcutButton).update_badge(1 if can_claim else 0, "" if can_claim else "done")
	(side_buttons["daily"] as ShortcutButton).update_badge(daily)
	(side_buttons["event"] as ShortcutButton).update_badge(events)
	(side_buttons["mail"] as ShortcutButton).update_badge(Profile.mail_unclaimed())
	(side_buttons["endless"] as ShortcutButton).update_badge(0, "" if EndlessPlan.unlocked() else "locked")
	(side_buttons["boss"] as ShortcutButton).update_badge(0, "" if ShortcutButton.boss_unlocked() else "locked")
	Layout.tell(self)


func side_dot(id: String) -> bool:
	return side_buttons.has(id) and (side_buttons[id] as ShortcutButton).has_reward

