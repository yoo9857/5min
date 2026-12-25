## 로비 창을 가로 화면에서 넓은 두 칸으로: 왼쪽 = 요약(점수 · 배너)과 주요 단추, 오른쪽 = 목록. 목록 위의 탭은 두 칸에 걸쳐 그대로 있다.
## 새로 만들지 않고 옮기기만 하므로 받는 중 · 고른 탭 · 연결이 그대로이고, 세로로 돌아오면 같은 순서로 되돌린다.
extends HBoxContainer

## 배치가 바뀌었다 (창은 안쪽 칸들의 방향 · 크기를 맞춘다)
signal turned(on: bool)

const SideSkin := preload("res://game/ui/side_skin.gd")
## 창의 가장 넓은 폭 · 이보다 좁은 자리는 한 칸 그대로 · 창 양옆에 남기는 자리 · 왼쪽 칸의 폭
const MOST := 1180.0
const LEAST := 1080.0
const BESIDE := 24.0
const LEAD := 400.0
const GAP := 20

var wide := false
var _box: VBoxContainer
var _body: SideSkin.Body
var _space: SideSkin.Space
var _frame: Control
var _first: Array[Control] = []
var _order: Array[Node] = []
var _lead := VBoxContainer.new()


## box = SideSkin.mount 이 준 칸(내용을 모두 넣은 뒤), first = 왼쪽으로 갈 것들 (위에서 아래로)
func _init(sheet: Control, box: VBoxContainer, body: SideSkin.Body, first: Array[Control]) -> void:
	_box = box
	_body = body
	_first = first
	_space = box.get_meta("space")
	_frame = sheet.get_meta("side_frame")
	_order = box.get_children()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", GAP)
	_lead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lead.custom_minimum_size.x = LEAD
	_lead.add_theme_constant_override("separation", box.get_theme_constant("separation"))
	add_child(_lead)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hide()
	box.add_child(self)


## 바뀜을 들을 준비가 끝난 뒤 한 번 부른다
func follow() -> void:
	_space.fitted.connect(_fit)
	_fit()


func _fit() -> void:
	var on := ScreenMode.landscape(self) and _space.room.x >= LEAST
	_frame.custom_minimum_size.x = minf(MOST, _space.room.x - BESIDE * 2.0) if on else SideSkin.WIDTH
	if on == wide:
		return
	wide = on
	visible = on
	for part: Control in _first:
		part.reparent(_lead if on else _box, false)
	var home: Container = _box
	if on:
		home = self
	_body.reparent(home, false)
	if not on:
		for i: int in _order.size():
			_box.move_child(_order[i], i)
	_body.aside = _lead if on else null
	turned.emit(on)
	_body.adjust.call_deferred()
