## [Apple 로 계속하기]: 모양은 Apple 이 정해 둔 것만 쓸 수 있다 (HIG 「Sign in with Apple」).
## 어두운 바탕에는 흰 단추 · 검은 로고와 글 (검은 단추는 밝은 바탕에만). 모서리는 다른 단추에 맞춰도 되고 가는 테와 그림자도 된다. 바탕 · 로고 · 글에 다른 색은 안 된다.
## 다른 로그인 단추보다 작지 않게, 글자 크기 = 높이 ÷ 2.33. 로고는 Apple 기기의 글꼴에 든 글자라 아이폰 · 맥에서만 보인다 (이 단추도 거기에만 나온다)
extends Button

const LOGO := "\uf8ff"
const SHARE := 0.43
const EDGE := Color("d9a954")
const EDGE_WIDE := 3


func _init(caption: String, height: float) -> void:
	var face := SystemFont.new()
	face.font_names = PackedStringArray([".AppleSystemUIFont", "SF Pro Text", "Apple SD Gothic Neo", "Helvetica Neue"])
	face.font_weight = 600
	add_theme_font_override("font", face)
	add_theme_font_size_override("font_size", roundi(height * SHARE))
	add_theme_constant_override("outline_size", 0)
	text = LOGO + " " + caption
	custom_minimum_size.y = height
	accessibility_name = caption
	var fills := { "normal": Color.WHITE, "hover": Color.WHITE, "pressed": Color(0.86, 0.86, 0.86), "disabled": Color(1.0, 1.0, 1.0, 0.45) }
	for state: String in fills:
		var plate := UiTheme.box(fills[state], EDGE if state != "disabled" else Color(EDGE, 0.45), EDGE_WIDE, 0, roundi(height * 0.5))
		if state != "disabled":
			plate.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
			plate.shadow_size = 5
			plate.shadow_offset = Vector2(0, 3)
		add_theme_stylebox_override(state, plate)
	for tone: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		add_theme_color_override(tone, Color.BLACK)
	add_theme_color_override("font_disabled_color", Color(0.0, 0.0, 0.0, 0.6))
