## 「날개」 창: 가진 빛 날개(HeroWings)를 달고 뗀다. 고른 용사가 서고 달리며 날개를 보여 준다. 능력치가 없고 모든 용사가 함께 단다.
## 캐릭터 탭의 날개 단추가 연다. 처음 열 때 만든다 (로비를 여는 시간에 얹지 않는다)
class_name WingSheet
extends ColorRect

const Opt := preload("res://game/ui/option_skin.gd")
const STAGE_HEIGHT := 430.0
const HERO := Vector2(330, 330)
const BUTTON_HEIGHT := 78.0
## 보여 주는 차례: [보는 방향, 달리나]
const TOUR := [[Vector2(0, 1), false], [Vector2(-1, 0), true], [Vector2(1, 0), true], [Vector2(0, -1), false], [Vector2(1, 1), true]]
const TOUR_SEC := 2.2

var buttons: Dictionary[String, Button] = {}
var hero := HeroPreview.new()
var _t := 0.0
var _turn := 0


## 처음 받는 순간: 빛이 모이는 시간 · 터진 뒤 뒷모습을 보여 주는 시간 (초), 어둠 속 용사의 밝기
const GATHER_SEC := 1.5
const ADMIRE_SEC := 2.4
const RING_SEC := 1.1
const SHADE := Color(0.20, 0.22, 0.36)
const SKY := preload("res://game/ui/wing_stage.gdshader")

var _sky := ShaderMaterial.new()
var _tag: PanelContainer
var _clock := 0.0
## 처음 받는 순간의 시간 (초, 아니면 -1)
var _unveil := -1.0
var _opened := false


func _ready() -> void:
	var box := Opt.mount(self, "wings", T.t("wings.title"))
	box.add_theme_constant_override("separation", 14)
	var stage := ColorRect.new()
	stage.custom_minimum_size.y = STAGE_HEIGHT
	stage.clip_contents = true
	stage.material = _sky
	_sky.shader = SKY
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(stage)
	hero.size = HERO
	hero.z_index = -WingLight2D.BEHIND + 1
	stage.add_child(hero)
	_tag = _ribbon(stage)
	stage.add_child(_tag)
	stage.resized.connect(func() -> void:
		hero.position = Vector2((stage.size.x - HERO.x) * 0.5, stage.size.y - HERO.y - 34.0)
		_tag.position = Vector2((stage.size.x - _tag.size.x) * 0.5, 14.0)
		_sky.set_shader_parameter("ratio", stage.size)
		_sky.set_shader_parameter("heart", hero.position + HERO * Vector2(0.5, 0.56)))
	var note := UiTheme.label(T.t("wings.note"), 22, Opt.IVORY)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(note)
	for id: String in HeroWings.owned():
		var b := Opt.action("", BUTTON_HEIGHT)
		b.pressed.connect(func() -> void: HeroWings.wear("" if HeroWings.worn() == id else id))
		box.add_child(b)
		buttons[id] = b
	Events.wings_changed.connect(_refresh)
	visibility_changed.connect(_on_shown)
	_on_shown()


## 「황금 날개 · 얼리 억세스 한정」
func _ribbon(stage: Control) -> PanelContainer:
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", UiTheme.box(Color(0.05, 0.05, 0.14, 0.78), Opt.GOLD, 2, 18, 7))
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.z_index = hero.z_index + 20
	var text := UiTheme.label(T.t("wings.limited", [HeroWings.title(HeroWings.owned()[0])]) if not HeroWings.owned().is_empty() else "", 24, Color("ffe08a"))
	plate.add_child(text)
	plate.resized.connect(func() -> void: plate.position.x = (stage.size.x - plate.size.x) * 0.5)
	return plate


## 처음 받은 순간: 어둠 속 뒷모습 → 빛이 등으로 모인다 → 터지며 날개가 펼쳐진다
func unveil() -> void:
	_unveil = 0.0
	_opened = false
	hero.travel(Vector2.UP)
	hero.travel(Vector2.ZERO)
	hero.modulate = SHADE
	hero.hold_wings(true)
	_tag.modulate.a = 0.0
	Sfx.play("gacha_charge")


func _reveal(delta: float) -> void:
	_unveil += delta
	if not _opened and _unveil >= GATHER_SEC:
		_opened = true
		hero.hold_wings(false)
		Sfx.play("gacha_legend")
	var since := _unveil - GATHER_SEC
	hero.modulate = SHADE.lerp(Color.WHITE, clampf(since / 0.25, 0.0, 1.0))
	_tag.modulate.a = clampf((since - 0.7) / 0.4, 0.0, 1.0)
	if since >= ADMIRE_SEC:
		_unveil = -1.0
		_turn = -1
		_t = 0.0


func _paint(delta: float) -> void:
	_clock += delta
	var since := _unveil - GATHER_SEC if _unveil >= 0.0 else ADMIRE_SEC
	_sky.set_shader_parameter("clock", _clock)
	_sky.set_shader_parameter("gather", _unveil / GATHER_SEC if _unveil >= 0.0 else -1.0)
	_sky.set_shader_parameter("burst", clampf(since / RING_SEC, 0.0, 1.0) if since >= 0.0 else 1.0)
	_sky.set_shader_parameter("flash", (clampf(1.0 - since / 0.35, 0.0, 1.0) * 0.8 if since >= 0.0 else 0.0) * Calm.light())
	_sky.set_shader_parameter("shine", (clampf(since / 0.5, 0.0, 1.0) if since >= 0.0 else 0.0) if HeroWings.worn() != "" else 0.0)


func _on_shown() -> void:
	if not is_visible_in_tree():
		return
	_unveil = -1.0
	hero.modulate = Color.WHITE
	_tag.modulate.a = 1.0
	hero.show_hero(Profile.selected_class(), "")
	_turn = -1
	_t = 0.0
	_refresh()


func _refresh(_id := "") -> void:
	for id: String in buttons:
		buttons[id].text = T.t("wings.take_off" if HeroWings.worn() == id else "wings.wear", [HeroWings.title(id)])


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_paint(delta)
	if _unveil >= 0.0:
		_reveal(delta)
		return
	_t -= delta
	if _t <= 0.0:
		_t = TOUR_SEC
		_turn = (_turn + 1) % TOUR.size()
		var next: Array = TOUR[_turn]
		hero.travel(next[0])
		if not bool(next[1]):
			hero.travel(Vector2.ZERO)
