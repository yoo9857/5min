## 처음 동의 창 (로비, 지금 약관 버전에 아직 동의하지 않았을 때 다른 창보다 먼저): 이용약관 · 개인정보 처리방침 링크,
## 만 14세 미만은 보호자와 함께 보라는 안내, [동의하고 시작하기]. 닫기 단추는 없다 — 동의해야 다른 창(출석 등)이 뜬다.
## 서버 모드에서는 시작 화면을 겸한다: [Google로 시작] (· [Apple로 시작]) = 동의하고 그 로그인으로 (앱을 다시 깐 사람은 그 계정이 저절로 돌아온다),
## [게스트로 시작] = 동의만, [이전 계정 불러오기] = 동의하고 계정 창 (인계 코드).
class_name ConsentSheet
extends ColorRect

## 동의했다 (로비가 미뤄 둔 출석 창을 연다)
signal agreed
## 동의하고 예전 계정을 불러오겠다 (로비가 계정 창을 연다)
signal load_requested
## 동의하고 그 로그인으로 시작하겠다 (로비가 계정 창의 연결을 창 없이 돌린다)
signal login_requested(provider: String)

const Opt := preload("res://game/ui/option_skin.gd")
const LINK_HEIGHT := 60.0
const AGREE_HEIGHT := 84.0

var agree_button: Button
var load_button: Button
## 시작 로그인 단추 (provider → Button): 서버 모드이고 이 기기에서 되는 것만
var login_buttons := {}


func _ready() -> void:
	var outer := Opt.mount(self, "consent", T.t("legal.consent_title"))
	var body := Opt.scroll(outer, 890)
	var panel := Opt.Plate.new(24)
	body.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 21)
	panel.add_child(box)
	box.add_child(_paragraph(T.t("legal.consent_body"), 27, Opt.IVORY))
	var links := HBoxContainer.new()
	links.add_theme_constant_override("separation", 12)
	box.add_child(links)
	for page: String in ["terms", "privacy"]:
		var button := Opt.action(T.t("legal." + page), 72)
		button.pressed.connect(Legal.open.bind(page))
		links.add_child(button)
	box.add_child(_paragraph(T.t("legal.consent_child"), 23, Opt.ICE))
	for provider: String in start_logins():
		var login := Opt.action(T.t("legal.start." + provider), AGREE_HEIGHT, true)
		login.pressed.connect(agree_and_login.bind(provider))
		login_buttons[provider] = login
		body.add_child(login)
	var guest_only := login_buttons.is_empty()
	agree_button = Opt.action(T.t("legal.agree" if guest_only else "legal.start_guest"),
		AGREE_HEIGHT if guest_only else LINK_HEIGHT, guest_only, Opt.Mark.PLAY if guest_only else -1)
	agree_button.pressed.connect(agree)
	outer.add_child(agree_button)
	load_button = Opt.action(T.t("legal.load_account"), LINK_HEIGHT)
	load_button.pressed.connect(agree_and_load)
	load_button.visible = Backend.is_online()
	outer.add_child(load_button)


func agree() -> void:
	Legal.agree()
	visible = false
	Sfx.play("click")
	agreed.emit()


## 시작 화면에 보일 로그인: 서버 모드이고 이 기기에서 창을 띄울 수 있는 것 (test 는 개발용이라 빼고)
static func start_logins() -> Array[String]:
	var out: Array[String] = []
	if not Backend.is_online():
		return out
	for provider: String in SignIn.ORDER:
		if provider != SignIn.TEST and SignIn.supported(provider):
			out.append(provider)
	return out


## [Google로 시작]: 약관 동의 → 그 로그인 (처음이면 이 게스트에 붙고, 예전 계정이 있으면 그 계정으로 바뀐다)
func agree_and_login(provider: String) -> void:
	Legal.agree()
	visible = false
	Sfx.play("click")
	login_requested.emit(provider)


## [이전 계정 불러오기]: 약관 동의는 같고, 출석 창 대신 계정 창
func agree_and_load() -> void:
	Legal.agree()
	visible = false
	Sfx.play("click")
	load_requested.emit()


func _paragraph(text: String, px: int, ink: Color) -> Label:
	var label := UiTheme.label(text, px, ink)
	label.add_theme_constant_override("outline_size", 0)
	label.add_theme_constant_override("line_spacing", 5)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label
