## 보스와 싸우는 동안의 약점 쪽지: 말과 그 보스를 이기는 속성 메달들. 「보스 등장!」을 사이에 두고 「다음 적」 쪽지(next_tag.gd)와 같은 폭으로 마주 선다.
extends Control

const RIM := Color("e2bb72")

var word: Label
var medals: Array[ElementMedal] = []
var font_px := 16


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	word = HudKit.plain("", font_px, Color("ffe9bd"))
	add_child(word)
	resized.connect(_seat)


func of(foe: Dictionary) -> void:
	for medal: ElementMedal in medals:
		medal.queue_free()
	medals.clear()
	for id: String in Affinity.losses(str(foe.get("element", ""))):
		var medal := ElementMedal.new(id)
		if medal.visible:
			medals.append(medal)
			add_child(medal)
		else:
			medal.free()
	word.text = T.t("battle.boss_weak")
	_seat()


func any() -> bool:
	return not medals.is_empty()


func _seat() -> void:
	if size.x < 40.0:
		return
	var px := size.y - 16.0
	var hold := medals.size() * (px + 4.0)
	var room := size.x - 34.0 - hold
	var points := font_px
	word.add_theme_font_size_override("font_size", points)
	while points > HudKit.MIN_FONT and HudKit.text_width(word) > room:
		points -= 1
		word.add_theme_font_size_override("font_size", points)
	var wide := minf(HudKit.text_width(word) + 10.0, room)
	var x := (size.x - wide - hold) * 0.5
	word.position = Vector2(x, 0.0)
	word.size = Vector2(wide, size.y)
	for i: int in medals.size():
		medals[i].size = Vector2.ONE * px
		medals[i].position = Vector2(x + wide + 2.0 + i * (px + 4.0), (size.y - px) * 0.5)
	queue_redraw()


func _draw() -> void:
	HudPlate.paint(self, "navy", Rect2(Vector2.ZERO, size), 0.72)
	for medal: ElementMedal in medals:
		draw_circle(medal.get_rect().get_center(), medal.size.x * 0.5 + 1.0, Color("0d1226"), true, -1.0, true)
