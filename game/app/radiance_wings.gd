## 신의 축복 창의 날개 줄: 단 날개의 이름과 [달기] · [떼기]. 날개가 둘 이상이면 창이 무대에 고르는 칸을 늘어놓는다
extends PanelContainer

const SideSkin := preload("res://game/ui/side_skin.gd")
const Opt := preload("res://game/ui/option_skin.gd")
const Row := preload("res://game/app/aura_row.gd")
const Socket := preload("res://game/app/radiance_socket.gd")

var button: Opt.Action
## 줄이 보여 주는 날개 (떼었어도 다시 달 수 있게 남는다)
var wing := ""
var _badge := Socket.new({ "id": "wings", "kind": Radiance.WINGS }, 84.0)
var _name := UiTheme.label("", 24, Opt.IVORY)
var _note := UiTheme.label("", 18, Color("c1d8f5"))


func _init() -> void:
	var margin := StyleBoxEmpty.new()
	margin.content_margin_left = 16
	margin.content_margin_right = 14
	margin.content_margin_top = 15
	margin.content_margin_bottom = 15
	add_theme_stylebox_override("panel", margin)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	add_child(line)
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(_badge)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(info)
	for label: Label in [_name, _note]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.clip_text = true
		info.add_child(label)
	button = Opt.command("", 66, true)
	button.custom_minimum_size.x = 206
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(func() -> void: HeroWings.wear("" if HeroWings.worn() == wing else wing))
	line.add_child(button)


func tell() -> void:
	if HeroWings.worn() != "":
		wing = HeroWings.worn()
	elif not wing in HeroWings.owned():
		wing = HeroWings.owned()[0] if not HeroWings.owned().is_empty() else ""
	var on := wing != "" and HeroWings.worn() == wing
	_badge.tell({})
	_name.text = HeroWings.title(wing) if wing != "" else ""
	_note.text = T.t("radiance.shared")
	button.text = T.t("radiance.take_off" if on else "radiance.wear")
	button.accessibility_name = "%s, %s" % [_name.text, button.text]
	button.queue_redraw()
	BattlePage.fit_font(_name, [24, 22, 20, 18, 16], Vector2(_name.size.x, 0.0))
	BattlePage.fit_font(_note, [18, 17, 16, 15, 14, 13, 12], Vector2(_note.size.x, 0.0))
	queue_redraw()


func _draw() -> void:
	SideSkin.Trim.panel(self, "navy")
