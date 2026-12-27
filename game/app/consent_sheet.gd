## 처음 동의 창 (로비, 지금 약관 버전에 아직 동의하지 않았을 때 다른 창보다 먼저): [모두 동의하기] · 필수 두 줄(이용약관 동의 · 개인정보 처리방침 확인, 줄마다 [보기]),
## 만 14세 미만은 보호자와 함께 보라는 안내, [동의하고 시작하기]. 필수 두 줄을 모두 고르기 전에는 시작 단추가 잠긴다. 닫기 단추는 없다 — 동의해야 다른 창(출석 등)이 뜬다.
## 동의하기 전에는 서버에 계정을 만들지 않는다 (Legal.pending) → 동의한 뒤 여기서 서버 상태를 받는다. 동의한 버전 · 시각은 서버에도 남는다 (PUT /v1/consent).
## 처리방침은 "동의"가 아니라 "확인"이다: 게임에 꼭 필요한 정보만 받고 동의를 근거로 처리하는 정보가 없다 (처리방침 9번)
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

const SignButton := preload("res://game/ui/sign_button.gd")
const Opt := preload("res://game/ui/option_skin.gd")
const LINK_HEIGHT := 60.0
const TICK_HEIGHT := 66.0
const VIEW_SIZE := Vector2(104, 52)
## 꼭 골라야 시작할 수 있는 줄 (Legal.PAGES 의 이름 순서대로)
const REQUIRED: Array[String] = ["terms", "privacy"]
const AGREE_HEIGHT := 84.0

var agree_button: Button
var all_tick: ConsentTick
## 필수 줄 (페이지 → ConsentTick)
var ticks := {}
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
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	box.add_child(list)
	all_tick = ConsentTick.new(T.t("legal.agree_all"), TICK_HEIGHT, 27, Opt.GOLD)
	all_tick.pressed.connect(func() -> void: tick_all(all_tick.button_pressed))
	list.add_child(all_tick)
	list.add_child(Opt.Rule.new())
	for page: String in REQUIRED:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		list.add_child(line)
		var tick := ConsentTick.new(T.t("legal.tick." + page), TICK_HEIGHT, 23, Opt.IVORY)
		tick.pressed.connect(_on_ticked)
		ticks[page] = tick
		line.add_child(tick)
		var view := Opt.command(T.t("legal.view"), VIEW_SIZE.y)
		view.custom_minimum_size.x = VIEW_SIZE.x
		view.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		view.pressed.connect(Legal.open.bind(page))
		line.add_child(view)
	box.add_child(_paragraph(T.t("legal.consent_child"), 23, Opt.ICE))
	for provider: String in start_logins():
		var words := T.t("legal.start." + provider)
		var login := _login_button(provider, words)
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
	_refresh()


## 필수 줄을 모두 골랐나
func complete() -> bool:
	return ticks.values().all(func(tick: ConsentTick) -> bool: return tick.button_pressed)


func tick_all(on: bool) -> void:
	for tick: ConsentTick in ticks.values():
		tick.set_pressed_no_signal(on)
		tick.queue_redraw()
	_on_ticked()


func _on_ticked() -> void:
	Sfx.play("click")
	_refresh()


func _refresh() -> void:
	all_tick.set_pressed_no_signal(complete())
	all_tick.queue_redraw()
	for button: Button in login_buttons.values() + [agree_button, load_button]:
		button.disabled = not complete()


## 동의를 남기고 창을 닫는다 (필수 줄을 다 고르지 않았으면 false)
func _accept() -> bool:
	if not complete():
		return false
	Legal.agree()
	visible = false
	Sfx.play("click")
	return true


## [게스트로 시작] · [동의하고 시작하기]: 이제 계정을 만들고 서버 상태를 받은 뒤에 출석 창 (끊겼으면 저절로 띄우지 않는다)
func agree() -> void:
	if _accept():
		Backend.sync(_on_synced)


func _on_synced(result: Dictionary) -> void:
	if bool(result["ok"]):
		agreed.emit()


func _login_button(provider: String, words: String) -> Button:
	var captions: Array[String] = []
	captions.assign(start_logins().map(func(p: String) -> String: return T.t("legal.start." + p)))
	return SignButton.new(provider, words, AGREE_HEIGHT, captions)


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
	if _accept():
		login_requested.emit(provider)


## [이전 계정 불러오기]: 약관 동의는 같고, 출석 창 대신 계정 창
func agree_and_load() -> void:
	if _accept():
		load_requested.emit()
		Backend.sync()


func _paragraph(text: String, px: int, ink: Color) -> Label:
	var label := UiTheme.label(Guide.keep(text), px, ink)
	label.add_theme_constant_override("outline_size", 0)
	label.add_theme_constant_override("line_spacing", 5)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label
