## 글자를 칸에 맞추는 자. 언어마다 글 길이가 달라도 칸은 그대로 두고 글자 크기를 줄인다 (docs/TEXT_SYSTEM.md)
class_name FitText
extends RefCounted


## label 의 글이 room 에 들어가는 가장 큰 글자 크기를 sizes(큰 것부터)에서 고른다. room.y 가 0 이면 한 줄의 너비만 본다.
## 여러 줄은 라벨이 실제로 나눈 줄 수로 잰다 (글꼴로 따로 계산하면 줄 간격 · 줄바꿈 규칙이 달라 넘치는 것을 놓친다)
static func pick(label: Label, sizes: Array[int], room: Vector2) -> int:
	var picked: int = sizes[sizes.size() - 1]
	for font_size: int in sizes:
		label.add_theme_font_size_override("font_size", font_size)
		if room.x <= 0.0 or need(label, room.y > 0.0) <= (room.y if room.y > 0.0 else room.x):
			picked = font_size
			break
	label.add_theme_font_size_override("font_size", picked)
	return picked


## 지금 글자 크기에서 글이 차지하는 크기: 여러 줄이면 높이(줄 수 × 줄 높이 + 줄 간격), 한 줄이면 너비
static func need(label: Label, lines: bool) -> float:
	if not lines:
		return label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
	var count := label.get_line_count()
	return count * label.get_line_height() + maxi(0, count - 1) * label.get_theme_constant("line_spacing")


## 한 줄이 room 에 들어갈 때까지 px 에서 1씩 줄인 글자 크기 (least 아래로는 줄이지 않는다)
static func size(font: Font, text: String, px: int, least: int, room: float) -> int:
	while px > least and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	return px
