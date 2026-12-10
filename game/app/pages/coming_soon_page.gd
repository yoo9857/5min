## 아직 열리지 않은 로비 탭 (상점 · 타워 조합 · 무기 · 뽑기): 무엇이 들어올지 미리 보여 준다. 가짜 기능은 두지 않는다.
class_name ComingSoonPage
extends Control

const ICON_SIZE := 140.0

var tab_id := ""
var _title := ""
var _desc := ""
var _points: PackedStringArray = []


static func create(p_tab_id: String, title: String, desc: String, points: PackedStringArray) -> ComingSoonPage:
	var page := ComingSoonPage.new()
	page.tab_id = p_tab_id
	page._title = title
	page._desc = desc
	page._points = points
	return page


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(600, 0)
	center.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	card.add_child(box)
	var icon := IconView.create(tab_id, ICON_SIZE, UiTheme.GOLD)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(icon)
	box.add_child(UiTheme.panel_label(_title, UiTheme.HEADING_SIZE + 4))
	var badge := UiTheme.label(" 곧 열려요 ", UiTheme.SMALL_SIZE, UiTheme.INK)
	badge.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.GOLD, UiTheme.GOLD, 0, 6, 10))
	badge.add_theme_constant_override("outline_size", 0)
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(badge)
	var desc := UiTheme.panel_label(_desc, UiTheme.FONT_SIZE)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(desc)
	for point: String in _points:
		var l := UiTheme.panel_label("·  " + point, UiTheme.SMALL_SIZE, "dim")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(l)
