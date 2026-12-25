## 챕터 별 진행 막대 (지도 밖, 챕터 머리 아래): 별 그림 + "모은 별 / 전체" + 진행 막대, 막대 위 기준 자리마다 보상 상자가 놓인다.
## 닫힌 챕터에서는 보이지 않지만 자리는 그대로 차지한다 (챕터를 넘길 때 아래 지도가 위아래로 움직이지 않게).
## 상자: 별이 모자라면 닫힌 상자(+ 필요한 별 수), 다 모았으면 빛나는 상자가 통통 뛴다(누르면 받기 → chest_claimed), 받았으면 열린 상자.
## 기준 · 보상은 balance.json story.chests, 그림은 StoryArt(star_on · chest_closed · chest_ready · chest_open, 없으면 도형).
class_name StarTrack
extends Control

signal chest_claimed(coins: int)

const CHEST_ART := { "open": "chest_open", "ready": "chest_ready", "closed": "chest_closed" }
const HEIGHT := 60.0
const STAR := 38.0
const COUNT_WIDTH := 96.0
const BAR_HEIGHT := 14.0
const BAR_BACK := Color(0.05, 0.04, 0.12, 0.85)
const BAR_EDGE := Color(0.83, 0.66, 0.3)
const BAR_FILL := Color(1.0, 0.8, 0.28)
const CHEST := 52.0
const CHEST_END_PAD := 30.0
const NEED_FONT := 18
const BOUNCE_SEC := 0.9
const BOUNCE := 6.0
const DONE_TINT := Color(0.72, 0.72, 0.78)
const LOCK_TINT := Color(0.86, 0.86, 0.9)

var chapter_id := ""
## 판 안에 놓일 때의 여백: x = 좌우, y = 아래 (battle_layout)
var pad := Vector2.ZERO:
	set(value):
		pad = value
		if _count != null:
			refresh()
var _count: Label
var _buttons: Array[Button] = []
var _t := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(0, HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count = UiTheme.label("", UiTheme.FONT_SIZE, UiTheme.GOLD)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	add_child(_count)
	for i: int in chests().size():
		var hit := Button.new()
		hit.flat = true
		hit.focus_mode = Control.FOCUS_NONE
		for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			hit.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		hit.pressed.connect(_claim.bind(i))
		add_child(hit)
		_buttons.append(hit)
	resized.connect(refresh)


func show_chapter(id: String) -> void:
	chapter_id = id
	refresh()


static func chests() -> Array:
	return GameDB.bal("story.chests", [])


## 그 챕터에서 모을 수 있는 별 수
func total() -> int:
	return GameDB.stage_ids(chapter_id).size() * 3


## 상자의 상태: "open"(받음) · "ready"(받을 수 있음) · "closed"
func chest_state(index: int) -> String:
	if Profile.chest_claimed(chapter_id, index):
		return "open"
	return "ready" if Profile.total_stars(chapter_id) >= int((chests()[index] as Dictionary).get("stars", 0)) else "closed"


## 막대의 왼쪽 끝 · 오른쪽 끝 x, 가운데 y
func bar_span() -> Vector3:
	return Vector3(pad.x + STAR + COUNT_WIDTH + 8.0, size.x - CHEST_END_PAD - pad.x, (size.y - pad.y) * 0.5)


## 상자가 놓이는 자리 (막대 위, 기준 별 수 ÷ 전체)
func chest_at(index: int) -> Vector2:
	var span := bar_span()
	var need := float((chests()[index] as Dictionary).get("stars", 0))
	return Vector2(lerpf(span.x, span.y, clampf(need / maxf(1.0, float(total())), 0.0, 1.0)), span.z)


func refresh() -> void:
	modulate.a = 1.0 if chapter_id != "" and Profile.chapter_open(chapter_id) and total() > 0 else 0.0
	_count.text = "%d / %d" % [Profile.total_stars(chapter_id), total()]
	_count.position = Vector2(pad.x + STAR + 6.0, 0.0)
	_count.size = Vector2(COUNT_WIDTH, size.y - pad.y)
	for i: int in _buttons.size():
		var at := chest_at(i)
		_buttons[i].position = at - Vector2(CHEST, CHEST) * 0.5
		_buttons[i].size = Vector2(CHEST, CHEST)
		_buttons[i].disabled = modulate.a < 1.0 or chest_state(i) != "ready"
	queue_redraw()


func _claim(index: int) -> void:
	_buttons[index].disabled = true
	Backend.claim_chest(chapter_id, index, func(result: Dictionary) -> void:
		refresh()
		var coins := int(result.get("coins", 0))
		if not bool(result["ok"]) or coins <= 0:
			return
		Sfx.play("supply")
		chest_claimed.emit(coins))


func _process(delta: float) -> void:
	if is_visible_in_tree() and _bouncing():
		_t = fmod(_t + delta, BOUNCE_SEC)
		queue_redraw()


## 받을 상자가 있을 때만 튀어 오른다 (없으면 가만히 있는 그림이라 다시 그리지 않는다)
func _bouncing() -> bool:
	for i: int in chests().size():
		if chest_state(i) == "ready":
			return true
	return false


func _draw() -> void:
	var span := bar_span()
	var star := StoryArt.tex("star_on")
	var star_box := Rect2(Vector2(pad.x, span.z - STAR * 0.5), Vector2(STAR, STAR))
	if star != null:
		draw_texture_rect(star, star_box, false)
	else:
		draw_colored_polygon(StarRow.star_points(star_box.get_center(), STAR * 0.5), UiTheme.GOLD)
	var back := StyleBoxFlat.new()
	back.bg_color = BAR_BACK
	back.border_color = BAR_EDGE
	back.set_border_width_all(2)
	back.set_corner_radius_all(int(BAR_HEIGHT * 0.5))
	draw_style_box(back, Rect2(span.x, span.z - BAR_HEIGHT * 0.5, span.y - span.x, BAR_HEIGHT))
	var ratio := clampf(float(Profile.total_stars(chapter_id)) / maxf(1.0, float(total())), 0.0, 1.0)
	if ratio > 0.0:
		var fill := StyleBoxFlat.new()
		fill.bg_color = BAR_FILL
		fill.set_corner_radius_all(int(BAR_HEIGHT * 0.5) - 2)
		draw_style_box(fill, Rect2(span.x + 3.0, span.z - BAR_HEIGHT * 0.5 + 3.0, maxf(BAR_HEIGHT - 6.0, (span.y - span.x - 6.0) * ratio), BAR_HEIGHT - 6.0))
	var font := get_theme_default_font()
	for i: int in chests().size():
		var state := chest_state(i)
		var at := chest_at(i)
		var lift := -absf(sin(PI * _t / BOUNCE_SEC)) * BOUNCE if state == "ready" else 0.0
		var box := Rect2(at + Vector2(-CHEST * 0.5, -CHEST * 0.5 + lift), Vector2(CHEST, CHEST))
		var chest_name: String = CHEST_ART[state]
		var art := StoryArt.tex(chest_name)
		if art != null:
			draw_texture_rect(art, box, false, DONE_TINT if state == "open" else (LOCK_TINT if state == "closed" else Color.WHITE))
		else:
			draw_rect(box.grow(-8.0), UiTheme.GOLD if state == "ready" else UiTheme.GOLD_DARK)
			draw_rect(box.grow(-8.0), UiTheme.INK, false, 2.0)
		if state == "closed":
			var need := str(int((chests()[i] as Dictionary).get("stars", 0)))
			var width := font.get_string_size(need, HORIZONTAL_ALIGNMENT_LEFT, -1, NEED_FONT).x
			var text_at := at + Vector2(-width * 0.5, CHEST * 0.5 + 3.0)
			draw_string_outline(font, text_at, need, HORIZONTAL_ALIGNMENT_LEFT, -1, NEED_FONT, 6, UiTheme.INK)
			draw_string(font, text_at, need, HORIZONTAL_ALIGNMENT_LEFT, -1, NEED_FONT, UiTheme.TEXT)
