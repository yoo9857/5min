## 첫 판 안내 (이야기 첫 스테이지를 아직 못 깼고 이 안내를 끝까지 본 적이 없을 때): 움직이기 → 싸워서 골드 모으기 → 타워 짓기 → 수호석 지키기.
## 전투를 멈추거나 막지 않는다: 안내 띠 아래 한 줄과 손가락 · 고리 그림뿐이고, 시킨 일을 하면 바로 다음 말로 넘어간다. 이미 할 줄 알면 건너뛴다(타워부터 지으면 바로 끝말).
## 말은 지금 쓰는 조작(손가락 · 키보드 · 패드)에 맞춘다. 실제로 노는 실행에서만 뜬다 (Legal.live — 테스트 · 증거 도구의 화면이 바뀌지 않게).
class_name FirstSteps
extends Control

enum Step { MOVE, FIGHT, BUILD, GUARD }

const Frame := preload("res://game/ui/hud/hud_frame.gd")
const SEEN := "guided"
## 이만큼(월드) 걸으면 움직일 줄 아는 것으로 본다
const WALKED := 1.6
const GUARD_SEC := 6.0
const WIDTH := 640.0
## 친구의 키 · 띠 위로 보이는 만큼
const FRIEND := Vector2(118, 66)
const FONT := 25
## 띠의 높이는 글의 길이와 상관없이 같다 (두 줄 자리, 넘치면 글자를 줄인다)
const TEXT := 68.0
const PAD := 13
const GOLD := Color("ffd873")
const FINGER := Vector2(26, 90)

var step := Step.MOVE
var words: Label
var _tag: Label
var _friend: TextureRect
## 손가락으로 하는 기기인가 (증거 도구가 PC 에서 폰의 모습을 찍을 때 바꾼다)
var touch := not OS.has_feature("pc")
var _battle: Battle
var _start := Vector2.ZERO
var _age := 0.0


static func due(battle: Battle) -> bool:
	return battle.raid == null and not battle.endless() and battle.stage_id == GameDB.stage_ids()[0] and Profile.stage_stars(battle.stage_id) == 0 \
			and not bool(Profile.setting(SEEN))


static func attach(battle: Battle) -> FirstSteps:
	if not Guide.live() or not due(battle):
		return null
	return show_on(battle)


static func show_on(battle: Battle) -> FirstSteps:
	var guide := FirstSteps.new()
	guide._battle = battle
	battle._hud.add_guide(guide)
	return guide


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_friend = friend()
	add_child(_friend)
	words = line()
	add_child(words)
	_tag = GuideNote.chip()
	add_child(_tag)
	_start = _hero()
	Events.tower_built.connect(func(_id: String, _site: int) -> void: _go(Step.GUARD))
	Events.battle_ended.connect(func(_won: bool, _why: String, _sum: Dictionary) -> void: queue_free())
	_say()


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_age += delta
	match step:
		Step.MOVE:
			if _hero().distance_to(_start) >= WALKED:
				_go(Step.FIGHT)
		Step.FIGHT:
			if _battle._hud.has_affordable_tower():
				_go(Step.BUILD)
		Step.GUARD:
			words.modulate.a = smoothstep(0.0, 0.6, GUARD_SEC - _age)
			if _age >= GUARD_SEC:
				queue_free()
	_say()
	queue_redraw()


func _go(next: Step) -> void:
	if next <= step:
		return
	step = next
	_age = 0.0
	if step >= Step.BUILD:
		Guide.learn("fight")
	if step == Step.GUARD:
		Guide.learn("build")
		Profile.set_setting(SEEN, true)


func _hero() -> Vector2:
	var at := _battle._players[0].global_position
	return Vector2(at.x, at.z)


func _line() -> String:
	match step:
		Step.MOVE:
			return "guide.move_pad" if Pad.active else "guide.move" if touch else "guide.move_keys"
		Step.FIGHT:
			return "guide.fight"
		Step.BUILD:
			if not _battle._hud.is_build_ready():
				return "guide.build_off"
			if Pad.active:
				return "guide.build_pad"
			return "guide.build" if _battle._hud.selected_tower() == "" else "guide.build_again"
	return "guide.guard"


## 안내 띠(관문 예고)가 놓이는 줄 바로 아래
func _say() -> void:
	var text := Guide.keep(T.t(_line()))
	if words.text != text:
		GuideNote.fit(words, text, Vector2(minf(WIDTH, size.x - 40.0) - PAD * 2.0, TEXT), Vector2i(FONT, 17))
	place(words, size, _battle._hud.banner_bottom() + _tag.size.y * 0.5)
	var lesson := "fight" if step < Step.BUILD else "build"
	_tag.text = Guide.title(lesson)
	_tag.modulate.a = words.modulate.a
	_tag.reset_size()
	stand(_friend, Rect2(words.position, words.size), _age)
	_friend.modulate.a = words.modulate.a
	_tag.position = words.position + Vector2(16.0, -_tag.size.y * 0.72)


## 띠 뒤에 선 친구 (Guide.mentor): 머리와 어깨만 띠 위로 보인다
static func friend() -> TextureRect:
	var look := TextureRect.new()
	look.texture = HeroLook.portrait(Guide.mentor())
	look.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	look.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	look.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	look.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return look


static func stand(look: TextureRect, band: Rect2, age: float) -> void:
	var rise := 1.0 - pow(1.0 - clampf(age / 0.34, 0.0, 1.0), 3.0)
	look.size = Vector2(FRIEND.x, FRIEND.x)
	look.position = Vector2(band.end.x - FRIEND.x, band.position.y - FRIEND.y * rise - absf(sin(age * (8.0 if age < 1.6 else 2.2))) * 3.0)


## 안내 한 줄의 띠
static func line() -> Label:
	var label := HudKit.label("", FONT)
	label.add_theme_stylebox_override("normal", UiTheme.box(Color("0e1935ee"), Color("edba6d"), 2, PAD, 12))
	label.add_theme_color_override("font_color", Color("fff2b0"))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


static func place(label: Label, area: Vector2, banner_bottom: float) -> void:
	var width := minf(WIDTH, area.x - 40.0)
	label.size = Vector2(width, 0.0)
	label.position = Vector2((area.x - width) * 0.5, banner_bottom + 14.0)


func _draw() -> void:
	if step == Step.MOVE and not Pad.active and touch:
		_draw_finger()
	elif step == Step.BUILD and _battle._hud.is_build_ready():
		ring(self, _battle._hud.first_affordable(), _age, _battle._hud.selected_tower() == "")


## 손가락이 화면을 끄는 모습 (조이스틱은 어디를 끌어도 나타난다)
func _draw_finger() -> void:
	var wide := size.x > size.y
	var from := Vector2(size.x * (0.2 if wide else 0.5), size.y * (0.62 if wide else 0.66))
	var turn := fposmod(_age, 2.4) / 2.4
	var slide := smoothstep(0.12, 0.62, turn)
	var alpha := smoothstep(0.0, 0.1, turn) * (1.0 - smoothstep(0.78, 0.98, turn))
	var at := from + Vector2(FINGER.y * slide, -FINGER.y * 0.35 * slide)
	draw_arc(from, FINGER.y * 0.72, 0.0, TAU, 48, Color(1, 1, 1, 0.3 * alpha), 3.0, true)
	draw_line(from, at, Color(GOLD, 0.7 * alpha), 6.0, true)
	draw_circle(at, FINGER.x, Color(1, 1, 1, 0.85 * alpha), true, -1.0, true)
	draw_arc(at, FINGER.x, 0.0, TAU, 40, Color(GOLD, alpha), 4.0, true)


## 지을 수 있는 첫 타워 칸을 두르는 고리와 내려찍는 화살표 (고르면 그 자리에 타워 설명이 나오므로 화살표는 뺀다)
static func ring(canvas: Control, slot: Control, age: float, arrow: bool) -> void:
	if slot == null:
		return
	var from := Frame.local(canvas, slot.get_global_rect().position)
	var area := trace(canvas, Rect2(from, Frame.local(canvas, slot.get_global_rect().end) - from), age)
	if not arrow:
		return
	var tip := Vector2(area.get_center().x, area.position.y - 10.0 - 12.0 * (0.5 + 0.5 * sin(age * 5.0)))
	canvas.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-19, -25), tip + Vector2(19, -25)]), GOLD)


## 숨 쉬는 금빛 네모. 그린 자리를 돌려준다
static func trace(canvas: Control, spot: Rect2, age: float) -> Rect2:
	var beat := 0.5 + 0.5 * sin(age * 5.0)
	var area := spot.grow(3.0 + 5.0 * beat)
	canvas.draw_rect(area, Color(GOLD, 0.55 + 0.45 * beat), false, 5.0, true)
	return area
