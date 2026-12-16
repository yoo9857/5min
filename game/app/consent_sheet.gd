## 처음 동의 창 (로비, 지금 약관 버전에 아직 동의하지 않았을 때 다른 창보다 먼저): 이용약관 · 개인정보 처리방침 링크,
## 만 14세 미만은 보호자와 함께 보라는 안내, [동의하고 시작하기]. 닫기 단추는 없다 — 동의해야 다른 창(출석 등)이 뜬다.
## 서버 모드에서는 [이전 계정 불러오기]: 동의하고 바로 계정 창으로 (새 폰에서 예전 계정을 이어 가는 사람이 게스트로 한참 하지 않게).
class_name ConsentSheet
extends ColorRect

## 동의했다 (로비가 미뤄 둔 출석 창을 연다)
signal agreed
## 동의하고 예전 계정을 불러오겠다 (로비가 계정 창을 연다)
signal load_requested

const PANEL_WIDTH := 600.0
const LINK_HEIGHT := 60.0
const AGREE_HEIGHT := 84.0

var agree_button: Button
var load_button: Button


func _ready() -> void:
	color = Color(0, 0, 0, 0.7)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	box.add_child(UiTheme.panel_label(T.t("legal.consent_title"), UiTheme.HEADING_SIZE))
	box.add_child(_paragraph(T.t("legal.consent_body"), "text"))
	box.add_child(Legal.links(["terms", "privacy"], LINK_HEIGHT))
	box.add_child(_paragraph(T.t("legal.consent_child"), "dim"))
	agree_button = UiTheme.button(T.t("legal.agree"), AGREE_HEIGHT)
	UiTheme.primary(agree_button)
	agree_button.add_theme_font_size_override("font_size", UiTheme.FONT_SIZE + 2)
	agree_button.pressed.connect(agree)
	box.add_child(agree_button)
	load_button = UiTheme.button(T.t("legal.load_account"), LINK_HEIGHT)
	load_button.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE + 1)
	load_button.pressed.connect(agree_and_load)
	load_button.visible = Backend.is_online()
	box.add_child(load_button)


func agree() -> void:
	Legal.agree()
	visible = false
	Sfx.play("click")
	agreed.emit()


## [이전 계정 불러오기]: 약관 동의는 같고, 출석 창 대신 계정 창
func agree_and_load() -> void:
	Legal.agree()
	visible = false
	Sfx.play("click")
	load_requested.emit()


func _paragraph(text: String, tone: String) -> Label:
	var label := UiTheme.panel_label(text, UiTheme.SMALL_SIZE + 2, tone)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = PANEL_WIDTH - 60.0
	return label
