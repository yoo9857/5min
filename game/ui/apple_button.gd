## [Apple 로 계속하기]: 모양은 Apple 이 정해 둔 것만 쓸 수 있다 (검은 바탕 · 흰 글과 로고 · 다른 로그인 단추보다 작지 않게, HIG 「Sign in with Apple」).
## 게임의 금테 단추로 그리면 심사에서 걸린다. 로고는 Apple 기기의 글꼴에 든 글자라 아이폰 · 맥에서만 보인다 (이 단추도 거기에만 나온다)
extends Button

const LOGO := "\uf8ff"
const ROUND := 12
const SHARE := 0.40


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
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var plate := UiTheme.box(Color.BLACK if state != "pressed" else Color(0.22, 0.22, 0.22), Color.BLACK, 0, 0, ROUND)
		add_theme_stylebox_override(state, plate)
	for tone: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		add_theme_color_override(tone, Color.WHITE)
	add_theme_color_override("font_disabled_color", Color(1.0, 1.0, 1.0, 0.5))
