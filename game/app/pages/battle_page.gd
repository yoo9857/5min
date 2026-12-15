## 로비 [전투] 탭 = 이야기 화면: 챕터 머리(좌우로 넘김) · 챕터 지도(스테이지 마디 · 용사 말 · 별 보상 상자) · 고른 스테이지의 시나리오 · 출전!
## 진행(별 · 열린 스테이지 · 받은 상자)은 Profile, 내용은 chapters.csv · stages.csv. 출전은 신호로 로비에 맡긴다 (장면 전환은 로비 → Router).
## 스테이지를 깨고 돌아오면 celebrate() 로 지도 위 연출(도장 → 별 → 길 → 다음 마디 열림)을 보여 준다.
## 그림: art/story/<챕터 art>.jpg|png (없으면 로비 배경), 마디는 StageMap 참고. 용사 바꾸기는 [캐릭터] 탭 (여기는 지도 위 용사 말만).
class_name BattlePage
extends Control

signal start_requested
signal notice_requested(text: String)
## 왼쪽 바로 가기 [랭킹]
signal ranking_requested
## 왼쪽 바로 가기 [출석 체크]
signal attendance_requested
## 오른쪽 바로 가기 [일일 미션]
signal daily_requested
## 왼쪽 바로 가기 [이벤트]
signal event_requested
## 왼쪽 바로 가기 [친구 초대] · 오른쪽 [우편함] · [무한 모드]
signal invite_requested
signal mail_requested
signal endless_requested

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
const THREAT_SIZE := 104.0
## 시나리오 카드 높이(고정) · 글자 크기 후보(큰 것부터, 칸에 들어가는 가장 큰 것을 쓴다)
const CARD_HEIGHT := 276.0
const NAME_SIZES: Array[int] = [32, 28, 24, 21]
const NOTE_SIZES: Array[int] = [UiTheme.SMALL_SIZE, 19, 18, 17, 16, 15, 14, 13]
const TEXT_SIZES: Array[int] = [22, 20, 18, 16, 15, 14]
const TITLE_SIZES: Array[int] = [44, 38, 32, 27, 23]
const SUBTITLE_SIZES: Array[int] = [24, 21, 18]
const TITLE_HEIGHT := 50.0
const SUBTITLE_HEIGHT := 30.0
const HEAD_GAP := 12.0
## 줄거리 단추: 가장 짧은 너비 · 글자 양옆 여백 (언어마다 글자 길이가 다르다)
const STORY_BUTTON_WIDTH := 118.0
const STORY_BUTTON_PAD := 34.0
const PIPS := 5
const PIP_SIZE := 18.0
## 위협 칸 수를 정하는 체력 배수 범위 (이 값에서 다 찬다)
const PIP_FULL_HP := 2.0
const SPRITE_DIR := "res://art/sprites/"
## 지도 양옆의 바로 가기 (왼쪽 4 · 오른쪽 3)
const ShortcutButton := preload("res://game/app/pages/story_shortcut.gd")
const SIDE_LEFT: Array[String] = ["attendance", "invite", "event", "ranking"]
const SIDE_RIGHT: Array[String] = ["daily", "endless", "mail"]
const SIDE_GAP := 14

var start_button: Button
var chapter_id := ""
var stage_id := ""
var stage_map: StageMap
## 지도 양옆 바로 가기 단추 (id → Button)
var side_buttons: Dictionary = {}
var _card_skin: StyleBox
var _hero_name := ""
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
var _pips: Array[Panel] = []
var _story_button: Button
var _story_open := false
var _text_box: Control
var _card: Control
## 글자 크기를 맞추는 중 (크기를 바꾸면 다시 크기 변경 신호가 와서 끝없이 도는 것을 막는다)
var _fitting := false
var _head_box: Control
var _foe: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := VBoxContainer.new()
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
	var map_row := HBoxContainer.new()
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
	start_button.pressed.connect(func() -> void: start_requested.emit())
	col.add_child(start_button)
	_card_skin = _card.get_theme_stylebox("panel").duplicate()
	_card.add_theme_stylebox_override("panel", _card_skin)
	resized.connect(_fit_page.bind(col))
	_fit_page(col)
	refresh()


## 짧은 화면에서는 시나리오 본문 높이를 유지하면서 양피지 위아래 여백부터 접는다.
func _fit_page(col: VBoxContainer) -> void:
	var t := clampf((size.y - 838) / 200.0, 0.0, 1.0)
	var inset := roundf(20 * (1.0 - t))
	var margin := col.get_theme_stylebox("panel", "PanelContainer").get_margin(SIDE_TOP)
	_card_skin.content_margin_top = maxf(0, margin - inset)
	_card_skin.content_margin_bottom = _card_skin.content_margin_top
	_card.custom_minimum_size.y = CARD_HEIGHT - inset * 2
	start_button.custom_minimum_size.y = roundf(lerpf(88, START_HEIGHT, t))
	col.add_theme_constant_override("separation", roundi(lerpf(6, GAP, t)))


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
	return stage_map.celebrate(cleared_id)


## 그 챕터를 펼친다 (닫힌 챕터는 예고만: 어두운 지도 · 안내 · 줄거리)
func show_chapter(id: String) -> void:
	if not GameDB.chapters.has(id):
		return
	chapter_id = id
	var chapter: Dictionary = GameDB.chapters[id]
	var ids := GameDB.chapter_ids()
	var at := ids.find(id)
	var open := Profile.chapter_open(id)
	var stages := GameDB.stage_ids(id)
	_tag.text = " CHAPTER %d " % int(chapter["order"])
	_title.text = T.data("chapter", id, "name", str(chapter["name"]))
	_subtitle.text = T.data("chapter", id, "title", str(chapter["title"]))
	_fit_card_text()
	_prev.disabled = at <= 0
	_next.disabled = at < 0 or at >= ids.size() - 1
	stage_map.show_chapter(stages, _chapter_art(str(chapter.get("art", ""))), open,
			T.t("story.chapter_soon" if stages.is_empty() else "story.chapter_locked"), StoryArt.trails(str(chapter.get("art", ""))))
	_track.show_chapter(id)
	var own := Profile.current_stage()
	if open and str((GameDB.stages.get(own, {}) as Dictionary).get("chapter", "")) == id:
		_show_stage(own)
	elif open and not stages.is_empty():
		_show_stage(_last_open(stages))
	else:
		_show_stage("")


## 스테이지를 고른다 (열린 것만). 고르면 시나리오가 바뀌고 다음 출전이 그 스테이지가 된다
func select_stage(id: String) -> void:
	if not Profile.stage_open(id):
		return
	Profile.select_stage(id)
	_show_stage(id)


func hero_text() -> String:
	return _hero_name


## 지도 위 용사 말을 바꾼다 (로비가 선택이 바뀔 때마다 부른다)
func show_hero(class_id: String) -> void:
	_hero_name = str((GameDB.classes.get(class_id, {}) as Dictionary).get("name", "-"))
	stage_map.show_hero(class_id)


func _show_stage(id: String) -> void:
	stage_id = id
	_story_open = id == ""
	stage_map.set_selected(id)
	var known := GameDB.stages.has(id)
	start_button.disabled = not known
	start_button.text = T.t("story.start", [GameDB.stage_code(id)]) if known else T.t("story.preparing")
	_fill_card()


## 시나리오 카드 내용: 스테이지 시나리오, 또는 (줄거리 단추 · 닫힌 챕터) 챕터 줄거리
func _fill_card() -> void:
	var stage: Dictionary = GameDB.stages.get(stage_id, {})
	var chapter: Dictionary = GameDB.chapters.get(chapter_id, {})
	var known := not stage.is_empty()
	var story := _story_open or not known
	_story_button.visible = known
	_foe.visible = known and not story
	_story_button.text = T.t("story.stage" if story else "story.plot")
	var button_text := _story_button.get_theme_font("font").get_string_size(_story_button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.SMALL_SIZE).x
	_story_button.custom_minimum_size.x = maxf(STORY_BUTTON_WIDTH, button_text + STORY_BUTTON_PAD * 2.0)
	_stage_code.text = T.t("story.chapter_tag", [int(chapter.get("order", 0))]) if story else (" %s " % GameDB.stage_code(stage_id))
	_stage_name.text = T.data("chapter", chapter_id, "title", str(chapter.get("title", ""))) if story else T.data("stage", stage_id, "name", str(stage["name"]))
	_stage_text.text = T.data("chapter", chapter_id, "synopsis", str(chapter.get("synopsis", ""))) if story \
			else T.data("stage", stage_id, "synopsis", str(stage["synopsis"]))
	var stars := Profile.stage_stars(stage_id) if known else 0
	_stage_stars.visible = known and not story
	_stage_stars.set_stars(stars)
	if story:
		_stage_note.text = T.t("story.stars_total", [Profile.total_stars(chapter_id), GameDB.stage_ids(chapter_id).size() * 3]) if known else ""
	else:
		_stage_note.text = T.t("story.retry_stars") if stars in [1, 2] else (T.t("story.perfect") if stars == 3 else T.t("story.first_reward", [int(stage["reward"])]))
	var monster_id := str(stage.get("threat", ""))
	var monster: Dictionary = GameDB.monsters.get(monster_id, {})
	_threat_name.text = T.data("monster", monster_id, "name", str(monster.get("name", T.t("story.unknown_foe"))))
	_threat.texture = _monster_art(monster_id)
	var filled := threat_pips(float(stage.get("hp_mul", 0.0))) if known else 0
	for i: int in _pips.size():
		_pips[i].add_theme_stylebox_override("panel", UiTheme.box(UiTheme.DANGER if i < filled else Color(0, 0, 0, 0.18), UiTheme.PAPER_DIM, 2, 0, 5))
	_fit_card_text()


## 글이 길어도 칸 크기는 그대로: 들어가는 가장 큰 글자 크기를 고른다 (언어마다 글 길이가 달라도 배치가 움직이지 않게)
func _fit_card_text() -> void:
	if _fitting or _text_box == null or _head_box == null or _title == null or _subtitle == null or _stage_name == null or _stage_text == null:
		return
	_fitting = true
	fit_font(_threat_name, NOTE_SIZES, Vector2(THREAT_SIZE, 0))
	fit_font(_stage_note, NOTE_SIZES, Vector2(_stage_note.size.x, 0))
	fit_font(_stage_name, NAME_SIZES, Vector2(_stage_name.size.x, 0.0))
	fit_font(_stage_text, TEXT_SIZES, _text_box.size)
	fit_font(_title, TITLE_SIZES, Vector2(_title_room(), 0.0))
	fit_font(_subtitle, SUBTITLE_SIZES, Vector2(_subtitle.size.x, 0.0))
	_fitting = false


## 챕터 이름이 쓸 수 있는 너비: 머리 가운데 칸에서 CHAPTER 꼬리표를 뺀 만큼
func _title_room() -> float:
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


## 체력 배수 → 위협 칸 수 (1 ~ PIPS)
static func threat_pips(hp_mul: float) -> int:
	return clampi(ceili(PIPS * (hp_mul - 1.0) / (PIP_FULL_HP - 1.0)), 1, PIPS) if hp_mul > 0.0 else 0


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
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", -4)
	holder.add_child(box)
	var line := HBoxContainer.new()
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
	var cell := UiTheme.skin_or("tab_cell", UiTheme.box(Color(MAP_SHADE, 0.7), MAP_EDGE, 2, 4, 14))
	for state: String in ["normal", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, cell)
	b.add_theme_stylebox_override("hover", UiTheme.skin_or("tab_cell", cell, UiTheme.HOVER_TINT))
	b.add_theme_stylebox_override("pressed", UiTheme.skin_or("tab_cell", cell, UiTheme.PRESSED_TINT))
	b.custom_minimum_size = ARROW_SIZE
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var mark := ArrowMark.new()
	mark.points_left = text == "<"
	mark.host = b
	mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(mark)
	return b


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
	stage_map.celebrate_finished.connect(func() -> void: _track.refresh())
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


## 시나리오 카드 (고른 스테이지): 번호 · 이름 · 별 / 이야기 / 얼굴 몬스터 · 위협 칸 · 보상(또는 기록)
func _stage_card() -> Control:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, CARD_HEIGHT)
	card.size_flags_vertical = Control.SIZE_SHRINK_END
	_card = card
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	var foe := VBoxContainer.new()
	foe.add_theme_constant_override("separation", 2)
	row.add_child(foe)
	_foe = foe
	_threat = TextureRect.new()
	_threat.custom_minimum_size = Vector2(THREAT_SIZE, THREAT_SIZE)
	_threat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_threat.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_threat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foe.add_child(_threat)
	_threat_name = UiTheme.panel_label("", UiTheme.SMALL_SIZE, "accent")
	_threat_name.clip_text = true
	foe.add_child(_threat_name)
	var pips := HBoxContainer.new()
	pips.alignment = BoxContainer.ALIGNMENT_CENTER
	pips.add_theme_constant_override("separation", 4)
	foe.add_child(pips)
	for i: int in PIPS:
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(PIP_SIZE, PIP_SIZE)
		pips.add_child(pip)
		_pips.append(pip)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	row.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	box.add_child(head)
	_stage_code = UiTheme.label("", UiTheme.SMALL_SIZE, UiTheme.INK)
	_stage_code.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.ACCENT, UiTheme.ACCENT, 0, 4, 8))
	_stage_code.add_theme_constant_override("outline_size", 0)
	head.add_child(_stage_code)
	_stage_name = UiTheme.panel_label("", NAME_SIZES[0])
	_stage_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_stage_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_name.clip_text = true
	_stage_name.resized.connect(_fit_card_text)
	head.add_child(_stage_name)
	_text_box = Control.new()
	_text_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text_box.clip_contents = true
	_text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_box.resized.connect(_fit_card_text)
	box.add_child(_text_box)
	_stage_text = UiTheme.panel_label("", TEXT_SIZES[0])
	_stage_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_stage_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_stage_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stage_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_text_box.add_child(_stage_text)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	box.add_child(foot)
	_stage_stars = StarRow.new(0, 26.0)
	foot.add_child(_stage_stars)
	_stage_note = UiTheme.panel_label("", UiTheme.SMALL_SIZE, "accent")
	_stage_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_stage_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_note.clip_text = true
	_stage_note.resized.connect(_fit_card_text)
	foot.add_child(_stage_note)
	_story_button = UiTheme.button(T.t("story.plot"), 46)
	_story_button.custom_minimum_size = Vector2(118, 46)
	_story_button.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE)
	_story_button.pressed.connect(func() -> void:
		_story_open = not _story_open
		Sfx.play("click")
		_fill_card())
	foot.add_child(_story_button)
	return card


## 지도에 남은 높이를 좌우 같은 간격으로 나눈다. 바로 가기가 지도나 출전 단추를 밀지 않는다.
func _side_column(ids: Array[String]) -> Control:
	var column := Control.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.custom_minimum_size.x = ShortcutButton.WIDTH
	column.resized.connect(_place_shortcuts.bind(column))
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
		else:
			b.pressed.connect(func() -> void: notice_requested.emit(T.t("side.soon", [T.t("side.%s" % id)])))
		column.add_child(b)
		side_buttons[id] = b
	return column


func _place_shortcuts(column: Control) -> void:
	var step := minf(ShortcutButton.MAX_HEIGHT, floorf(column.size.y / SIDE_LEFT.size()))
	for i: int in column.get_child_count():
		var b := column.get_child(i) as Button
		b.size = Vector2(column.size.x, step)
		b.position = Vector2(0, i * step)


func set_side_dot(id: String, on: bool) -> void:
	if side_buttons.has(id):
		(side_buttons[id] as ShortcutButton).has_reward = on


func side_dot(id: String) -> bool:
	return side_buttons.has(id) and (side_buttons[id] as ShortcutButton).has_reward

