## 보스와 싸우는 동안의 「다음 적」 쪽지 (평소에는 오른쪽 날개가 그 자리다): 얼굴 · 말 · 남은 시간. 마지막 결전에는 할 일 한 줄만 적는다.
extends Control

const IVORY := Color("fff5de")
const NAME_TONE := Color("ffe9bd")
const FACE := 29.0
const PAD := 17.0

var word: Label
var time: Label
var face: Texture2D
var font_px := 16


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	word = HudKit.plain("", font_px, NAME_TONE)
	time = HudKit.plain("", font_px, IVORY)
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(word)
	add_child(time)
	resized.connect(_letter)


func say(words: String, left: String, picture: Texture2D, hot: bool) -> void:
	word.text = words
	time.text = left
	face = picture
	time.add_theme_color_override("font_color", HudKit.NOTICE_COLOR if hot else IVORY)
	_letter()
	queue_redraw()


## 얼굴 오른쪽 남은 폭에 두 글이 들어가는 가장 큰 크기로. 얼굴이 없으면 말만 가운데에
func _letter() -> void:
	if size.x < 40.0:
		return
	var from := PAD - 3.0 + FACE + 7.0 if face != null else PAD
	var room := size.x - PAD - from
	var px := font_px
	while true:
		word.add_theme_font_size_override("font_size", px)
		time.add_theme_font_size_override("font_size", px + 1)
		if px <= HudKit.MIN_FONT or HudKit.text_width(word) + (HudKit.text_width(time) + 8.0 if time.text != "" else 0.0) <= room:
			break
		px -= 1
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if time.text != "" else HORIZONTAL_ALIGNMENT_CENTER
	for line: Label in [word, time]:
		line.position = Vector2(from, 0.0)
		line.size = Vector2(room, size.y)


func _draw() -> void:
	HudPlate.paint(self, "navy", Rect2(Vector2.ZERO, size), 0.72)
	if face != null:
		draw_texture_rect(face, Rect2(PAD - 3.0, (size.y - FACE) * 0.5, FACE, FACE), false)
