## 시작 화면의 [Apple 로 계속하기] · [Google 로 계속하기]: 같은 흰 단추에 제 로고. 모양은 두 회사가 정해 둔 것만 쓸 수 있다 (HIG 「Sign in with Apple」 · Google 「Sign in with Google」 브랜드 지침).
## 어두운 바탕에는 흰 단추 · 검은 로고와 글 (검은 단추는 밝은 바탕에만). 모서리는 다른 단추에 맞춰도 되고 가는 테와 그림자도 된다. 바탕 · 로고 · 글에 다른 색은 안 된다. Google 은 네 가지 색 G 로고를 흰 바탕에 그대로 둔다.
## 다른 로그인 단추보다 작지 않게, 글자 크기 = 높이 ÷ 2.33. Apple 로고는 Apple 기기의 글꼴에 든 글자라 아이폰 · 맥에서만 보인다 (그 단추도 거기에만 나온다)
## 로고와 글은 직접 그린다: 함께 놓인 단추끼리 로고 줄 · 글 줄이 맞고(captions 가운데 가장 긴 글을 기준으로 가운데), 글은 대문자 높이의 한가운데가 단추의 한가운데다
extends Button

const APPLE_LOGO := "\uf8ff"
const GOOGLE_LOGO := preload("res://art/ui/login/google_g.svg")
const SHARE := 0.43
## 글자 크기의 몇 배: 로고가 서는 칸 · 글과의 사이 · 대문자 높이의 절반 · Google 로고 · Apple 로고 글자의 한가운데(밑줄에서 위로)
const MARK := 1.0
const MARK_GAP := 0.4
const HALF_CAP := 0.355
const GOOGLE_SIDE := 0.95
const APPLE_SIZE := 1.12
const APPLE_MIDDLE := 0.375
const WEIGHT := 600
const THICKEN := 0.7
const EDGE := Color("d9a954")
const EDGE_WIDE := 3

var caption := ""
var _google := false
var _face: SystemFont
var _px := 0
var _widest := 0.0


func _init(provider: String, words: String, height: float, captions: Array[String]) -> void:
	_google = provider == SignIn.GOOGLE
	caption = words
	accessibility_name = words
	custom_minimum_size.y = height
	_px = roundi(height * SHARE)
	_face = _font([".AppleSystemUIFont", "SF Pro Text", "Roboto", "Helvetica Neue"])
	_face.fallbacks = [_thick(["Apple SD Gothic Neo", "Noto Sans CJK KR"]), _font(["Hiragino Sans", "Noto Sans CJK JP"]), _thick(["PingFang SC", "Noto Sans CJK SC"])]
	for one: String in captions:
		_widest = maxf(_widest, _reach(one))
	var fills := { "normal": Color.WHITE, "hover": Color.WHITE, "pressed": Color(0.86, 0.86, 0.86), "disabled": Color(1.0, 1.0, 1.0, 0.45) }
	for state: String in fills:
		var plate := UiTheme.box(fills[state], EDGE if state != "disabled" else Color(EDGE, 0.45), EDGE_WIDE, 0, roundi(height * 0.5))
		if state != "disabled":
			plate.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
			plate.shadow_size = 5
			plate.shadow_offset = Vector2(0, 3)
		add_theme_stylebox_override(state, plate)


## 한글 · 가나 · 한자도 라틴 글자와 같은 굵기로 (기기가 알아서 고르게 두면 가는 것이 섞인다)
static func _font(names: Array[String]) -> SystemFont:
	var face := SystemFont.new()
	face.font_names = PackedStringArray(names)
	face.font_weight = WEIGHT
	return face


## 여러 굵기가 한 파일에 든 글꼴은 엔진이 늘 보통 굵기를 꺼낸다 → 그만큼 두껍게 그린다
static func _thick(names: Array[String]) -> FontVariation:
	var face := FontVariation.new()
	face.base_font = _font(names)
	face.variation_embolden = THICKEN
	return face


func _reach(words: String) -> float:
	return _face.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, _px).x


func _draw() -> void:
	var tone := Color(0.0, 0.0, 0.0, 0.6 if disabled else 1.0)
	var middle := size.y * 0.5
	var column := _px * MARK
	var left := (size.x - column - _px * MARK_GAP - _widest) * 0.5
	if _google:
		var side := Vector2.ONE * _px * GOOGLE_SIDE
		draw_texture_rect(GOOGLE_LOGO, Rect2(Vector2(left + column * 0.5, middle) - side * 0.5, side), false, Color(1.0, 1.0, 1.0, 0.5 if disabled else 1.0))
	else:
		var px := roundi(_px * APPLE_SIZE)
		var wide := _face.get_string_size(APPLE_LOGO, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(_face, Vector2(left + (column - wide) * 0.5, middle + px * APPLE_MIDDLE), APPLE_LOGO, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tone)
	draw_string(_face, Vector2(left + column + _px * MARK_GAP, middle + _px * HALF_CAP), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, _px, tone)
