## 세로로 쌓은 목록을 가로 화면에서 두 단으로 나눈다: 앞쪽 몇 개(대표 상품 · 배너)는 왼쪽 단에 고정하고 나머지는 오른쪽 목록에 남는다.
## 세로로 돌아오면 같은 순서로 되돌린다. 새로 만들지 않고 옮기기만 하므로 상태 · 연결이 그대로다.
extends RefCounted

const GAP := 14.0

var lead := VBoxContainer.new()
var _list: VBoxContainer
var _first: Array[Control] = []
var _wide := false


## list = ShopSkin.list_in 이 만든 목록, first = 그 목록의 맨 앞 칸들
func _init(list: VBoxContainer, first: Array[Control]) -> void:
	_list = list
	_first = first
	lead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lead.add_theme_constant_override("separation", list.get_theme_constant("separation"))
	lead.hide()
	ShopSkin.place(_scroll().get_parent_control(), lead, 0, 0, 0, 0, Rect2(0, 0, 0, 1))


func _scroll() -> ScrollContainer:
	return _list.get_parent_control() as ScrollContainer


func arrange(on: bool, share: float, least: float, most: float) -> void:
	if on != _wide:
		_wide = on
		lead.visible = on
		for i: int in _first.size():
			_first[i].reparent(lead if on else _list, false)
			if not on:
				_list.move_child(_first[i], i)
		_scroll().scroll_vertical = 0
	var width := clampf(_scroll().get_parent_control().size.x * share, least, most) if on else 0.0
	lead.offset_right = width
	_scroll().offset_left = width + GAP if on else 0.0
