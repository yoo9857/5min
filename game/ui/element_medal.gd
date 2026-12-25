## 속성 메달 그림 하나 (art/elements/<id>.png, Affinity.medal). 이름표 · 설치 칸 · 다음 적 알약 · 스테이지 카드가 함께 쓴다.
class_name ElementMedal
extends TextureRect

var element := ""


func _init(id := "", px := 0.0) -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(px, px)
	size = custom_minimum_size
	of(id)


func of(id: String) -> void:
	element = id
	texture = Affinity.medal(id)
	visible = texture != null


## 메달을 앞에 단 이름표. label = 글이 이미 적힌 이름표 (왼쪽 여백을 메달만큼 벌린다)
static func pin(label: Label, id: String, px: float) -> Label:
	var medal := ElementMedal.new(id, px)
	if not medal.visible:
		medal.free()
		return label
	var skin := label.get_theme_stylebox("normal").duplicate() as StyleBox
	var left := skin.get_margin(SIDE_LEFT)
	skin.content_margin_left = left + px + 3.0
	label.add_theme_stylebox_override("normal", skin)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.add_child(medal)
	medal.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	medal.offset_left = left - 2.0
	medal.offset_right = medal.offset_left + px
	medal.offset_top = -px * 0.5
	medal.offset_bottom = px * 0.5
	return label
