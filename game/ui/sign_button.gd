## 시작 화면의 [Apple 로 계속하기] · [Google 로 계속하기]: 같은 흰 단추에 제 로고. 모양은 두 회사가 정해 둔 것만 쓸 수 있다 (HIG 「Sign in with Apple」 · Google 「Sign in with Google」 브랜드 지침).
## 어두운 바탕에는 흰 단추 · 검은 로고와 글 (검은 단추는 밝은 바탕에만). 모서리는 다른 단추에 맞춰도 되고 가는 테와 그림자도 된다. 바탕 · 로고 · 글에 다른 색은 안 된다. Google 은 네 가지 색 G 로고를 흰 바탕에 그대로 둔다.
## 다른 로그인 단추보다 작지 않게, 글자 크기 = 높이 ÷ 2.33. Apple 로고는 Apple 기기의 글꼴에 든 글자라 아이폰 · 맥에서만 보인다 (그 단추도 거기에만 나온다)
extends Button

const APPLE_LOGO := "\uf8ff"
const GOOGLE_LOGO := preload("res://art/ui/login/google_g.svg")
## Google 로고의 크기 · 글과의 사이 (글자 크기의 몇 배)
const MARK := 0.95
const MARK_GAP := 0.38
const SHARE := 0.43
const EDGE := Color("d9a954")
const EDGE_WIDE := 3

var _google := false


func _init(provider: String, caption: String, height: float) -> void:
	_google = provider == SignIn.GOOGLE
	var face := SystemFont.new()
	face.font_names = PackedStringArray([".AppleSystemUIFont", "SF Pro Text", "Roboto", "Apple SD Gothic Neo", "Helvetica Neue"])
	face.font_weight = 600
	add_theme_font_override("font", face)
	add_theme_font_size_override("font_size", roundi(height * SHARE))
	add_theme_constant_override("outline_size", 0)
	text = caption if _google else APPLE_LOGO + " " + caption
	custom_minimum_size.y = height
	accessibility_name = caption
	var fills := { "normal": Color.WHITE, "hover": Color.WHITE, "pressed": Color(0.86, 0.86, 0.86), "disabled": Color(1.0, 1.0, 1.0, 0.45) }
	for state: String in fills:
		var plate := UiTheme.box(fills[state], EDGE if state != "disabled" else Color(EDGE, 0.45), EDGE_WIDE, 0, roundi(height * 0.5))
		if state != "disabled":
			plate.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
			plate.shadow_size = 5
			plate.shadow_offset = Vector2(0, 3)
		if _google:
			plate.content_margin_left = height * SHARE * (MARK + MARK_GAP)
		add_theme_stylebox_override(state, plate)
	for tone: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		add_theme_color_override(tone, Color.BLACK)
	add_theme_color_override("font_disabled_color", Color(0.0, 0.0, 0.0, 0.6))


## 글 바로 앞의 Google 로고 (글은 로고 자리만큼 오른쪽으로 밀려 있어 둘을 합쳐 가운데다)
func _draw() -> void:
	if not _google:
		return
	var px := get_theme_font_size("font_size")
	var side := px * MARK
	var shift := px * (MARK + MARK_GAP)
	var words := get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := Vector2((size.x - words - shift) * 0.5, (size.y - side) * 0.5)
	draw_texture_rect(GOOGLE_LOGO, Rect2(at, Vector2.ONE * side), false, Color(1.0, 1.0, 1.0, 0.5 if disabled else 1.0))
