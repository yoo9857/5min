## 설정의 쿠폰 탭: 홈페이지 등에서 받은 코드를 서버에 등록하면 보상이 우편함으로 온다 (docs/SERVER.md "쿠폰").
## 코드는 사람이 옮겨 적으니 너그럽게 받는다 — 규칙은 서버 server/src/coupon.ts normalizeCoupon 과 같다 (둘을 함께 고친다).
## 쿠폰과 보상은 서버 DB 에만 있다: local 모드(개발 · 테스트)는 등록하지 않고 안내만 한다.
extends VBoxContainer

## 등록에 성공했다 (로비가 우편함 점을 다시 그린다)
signal redeemed
## [우편함] 을 눌렀다
signal mail_requested

const TypeLine := preload("res://game/ui/type_line.gd")
const TAG := "Coupon"
const SideSkin := preload("res://game/ui/side_skin.gd")
const Paper := preload("res://game/app/pages/paper_form.gd")
const Kit := Paper.Kit
const Trim := preload("res://game/ui/side_trim.gd")
const CHEST := preload("res://art/gacha/free.jpg")
## 그림의 왼쪽은 상점에서 글을 얹는 어두운 자리다. 책에서는 상자만 쓴다
const EMPTY_SIDE := 0.28
## 줄표처럼 보이는 글자 → '-' (‐ ‑ ‒ – — ― − ー ｰ ﹣)
const DASHES: Array[int] = [0x2010, 0x2011, 0x2012, 0x2013, 0x2014, 0x2015, 0x2212, 0x30fc, 0xff70, 0xfe63]
## 빼는 글자: 띄어쓰기 종류 · 보이지 않는 글자 (zero-width · BOM · soft hyphen)
const INVISIBLE: Array[int] = [0x85, 0xa0, 0xad, 0x1680, 0x200b, 0x200c, 0x200d, 0x2028, 0x2029, 0x202f, 0x205f, 0x2060, 0x3000, 0xfeff]
## 서버 오류 코드 → 안내 (나머지는 NetText: offline · net.failed)
const ERRORS := {
	"format": "coupon.format",
	"not_found": "coupon.err.not_found",
	"already": "coupon.err.already",
	"not_started": "coupon.err.not_started",
	"expired": "coupon.err.expired",
	"sold_out": "coupon.err.sold_out",
	"closed": "coupon.err.closed",
	"too_many_tries": "coupon.err.too_many",
	"rate_limited": "coupon.err.too_many",
}
## check() 결과
const READY := ""
const EMPTY := "empty"
const FORMAT := "format"
const SHORT := "short"
const TONE_NOTE := Kit.FAINT
const TONE_ERROR := Kit.RED
const TONE_DONE := Kit.GREEN

var code_edit: TypeLine
var paste: Button
var website: Button
var redeem_button: Button
var mail_button: Button
var status: Label
## 등록 요청 (테스트가 가짜로 바꿔 기다림 · 결과를 흉내 낸다). (code, done(result))
var submit: Callable
## 보상 편지가 날아가 닿는 우편 그림
var letterbox: Control
## 보상 편지가 날아가는 연출을 그릴 창 (설정 창이 넣어 준다). 없으면 연출 없이
var host: Control
## 맨 위의 띠 (설정 책이 가로 · 세로에 맞춰 크기를 정한다)
var band: VBoxContainer
var _waiting := false
var _spark: TextureRect
var _shine: Tween


func _init() -> void:
	submit = Backend.redeem_coupon


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	_banner()
	_input_card()


static func site_url(language: String) -> String:
	var route := language + "/" if language in ["en", "ja", "zh"] else ""
	return str(GameDB.bal("legal.site", "")).trim_suffix("/") + "/" + route + "#launch"


## 이 기기에서 게임 안 입력 칸을 보이나: iOS 는 App Store 지침 3.1.1 (앱 자체 코드로 콘텐츠 열기 금지) 때문에 coupon.ios_in_game 을 켜야만
static func available() -> bool:
	return available_on(OS.has_feature("ios"))


static func available_on(ios: bool) -> bool:
	return not ios or bool(GameDB.bal("coupon.ios_in_game", false))


## 사람이 친 코드 → 보내는 모양: 전각 → 반각, 줄표 → '-', 띄어쓰기 · 보이지 않는 글자 빼기, 대문자 (검사는 check)
static func normalize(raw: String) -> String:
	var out := ""
	for i: int in raw.length():
		var point := raw.unicode_at(i)
		if point >= 0xff01 and point <= 0xff5e:
			point -= 0xfee0
		if point in DASHES:
			point = 0x2d
		if point <= 0x20 or point == 0x7f or (point >= 0x2000 and point <= 0x200a) or point in INVISIBLE:
			continue
		out += String.chr(point)
	return out.to_upper()


## 정리한 코드를 보낼 수 있나 → READY · EMPTY · FORMAT(영문 · 숫자 · 하이픈 밖의 글자, 너무 김) · SHORT(하이픈 빼고 min_length 글자 미만)
static func check(code: String) -> String:
	if code.is_empty():
		return EMPTY
	for c: String in code:
		if not ((c >= "A" and c <= "Z") or (c >= "0" and c <= "9") or c == "-"):
			return FORMAT
	if code.length() > max_length():
		return FORMAT
	if code.replace("-", "").length() < int(GameDB.bal("coupon.min_length", 4)):
		return SHORT
	return READY


static func max_length() -> int:
	return int(GameDB.bal("coupon.max_length", 24))


func is_waiting() -> bool:
	return _waiting


## 창을 닫을 때: 칸과 안내를 비운다 (보내는 중이면 결과는 그대로 받아 보인다)
func clear_code() -> void:
	code_edit.release_focus()
	code_edit.clear()
	mail_button.hide()
	_changed("")


## 탭을 열 때: 서버 연결 여부가 바뀌었을 수 있다
func refresh() -> void:
	_changed(code_edit.text)


func _banner() -> void:
	var chest := AtlasTexture.new()
	chest.atlas = CHEST
	chest.region = Rect2(CHEST.get_width() * EMPTY_SIDE, 0, CHEST.get_width() * (1.0 - EMPTY_SIDE), CHEST.get_height())
	band = Paper.band(self, chest)
	website = Paper.press(T.t("coupon.website"), Paper.Tone.QUIET, Paper.FIELD, 210)
	website.pressed.connect(_open_site)
	Paper.lead(band, T.t("coupon.title"), T.t("coupon.delivery"), website)
	_spark = TextureRect.new()
	_spark.texture = Trim.STAR
	_spark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_spark.pivot_offset = Vector2(44, 44)
	_spark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spark.modulate.a = 0.0
	ShopSkin.place(band.get_meta("art"), _spark, -44, -44, 44, 44, Rect2(0.52, 0.36, 0, 0))


func play_highlight() -> void:
	if _shine != null:
		_shine.kill()
	if not is_visible_in_tree():
		return
	_spark.modulate.a = 0
	_shine = create_tween()
	_shine.tween_property(_spark, "modulate:a", 1.0, 0.28)
	_shine.parallel().tween_property(_spark, "rotation", 1.2, 0.92).from(0.0)
	_shine.parallel().tween_property(_spark, "modulate:a", 0.0, 0.64).set_delay(0.28)


func _input_card() -> void:
	var box := Paper.group(self, "coupon.code")
	box.add_theme_constant_override("separation", 10)
	var row := Kit.row(10, box)
	code_edit = TypeLine.new()
	code_edit.max_length = max_length()
	code_edit.placeholder_text = T.t("coupon.placeholder")
	code_edit.accessibility_name = T.t("coupon.code")
	code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Paper.input(code_edit)
	code_edit.typed.connect(func(whole: String) -> void: redeem_button.disabled = _barred(normalize(TypeLine.keys(whole))))
	code_edit.text_changed.connect(_changed)
	code_edit.text_submitted.connect(func(_text: String) -> void: redeem())
	row.add_child(code_edit)
	paste = Paper.press(T.t("invite.paste"), Paper.Tone.QUIET, Paper.FIELD, 150)
	paste.pressed.connect(func() -> void: _paste(DisplayServer.clipboard_get()))
	row.add_child(paste)
	redeem_button = Paper.press(T.t("coupon.redeem"), Paper.Tone.NAVY, 64)
	redeem_button.pressed.connect(redeem)
	box.add_child(redeem_button)
	var foot := Kit.row(12, box)
	letterbox = SideSkin.icon("mail", 62)
	foot.add_child(letterbox)
	status = Kit.text("", 20)
	status.custom_minimum_size.y = 62
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	foot.add_child(status)
	mail_button = Paper.press(T.t("mail.title"), Paper.Tone.NAVY, Paper.FIELD, 170)
	mail_button.visible = false
	mail_button.pressed.connect(func() -> void: mail_requested.emit())
	foot.add_child(mail_button)
	_changed("")


func _open_site() -> void:
	if OS.shell_open(site_url(Profile.language())) != OK:
		_hint("coupon.link_error", TONE_ERROR)


func _paste(raw: String) -> void:
	if _waiting:
		return
	var code := normalize(raw)
	var why := check(code)
	if why != READY:
		_hint(str({ EMPTY: "coupon.empty", SHORT: "coupon.short" }.get(why, "coupon.format")), TONE_ERROR)
		return
	code_edit.text = code
	code_edit.caret_column = code.length()
	_changed(code)


func _barred(code: String) -> bool:
	return _waiting or check(code) != READY or not Backend.is_online()


## 칠 때마다 정리한 모양으로 (한글 자판인 채로 친 글은 영문으로) 바꿔 보이고 (커서는 같은 글자 뒤에), 등록 단추 · 안내를 고친다
func _changed(raw: String) -> void:
	var code := normalize(TypeLine.keys(raw))
	if raw != code:
		var caret := normalize(TypeLine.keys(raw.substr(0, code_edit.caret_column))).length()
		code_edit.text = code
		code_edit.caret_column = mini(caret, code.length())
	if raw != "":
		mail_button.hide()
	var why := check(code)
	redeem_button.disabled = _barred(code)
	redeem_button.text = T.t("coupon.sending") if _waiting else T.t("coupon.redeem")
	code_edit.editable = not _waiting
	if _waiting:
		_hint("coupon.sending")
	elif not Backend.is_online():
		_hint("coupon.offline")
	elif why == FORMAT:
		_hint("coupon.format", TONE_ERROR)
	elif why == READY:
		_hint("coupon.ready")
	elif raw == "" and mail_button.visible:
		return
	else:
		_hint("coupon.hint")


func redeem() -> void:
	if _waiting:
		return
	var code := normalize(code_edit.settle())
	var why := check(code)
	if why != READY:
		_hint(str({ EMPTY: "coupon.hint", SHORT: "coupon.short" }.get(why, "coupon.format")), TONE_ERROR if why != EMPTY else TONE_NOTE)
		return
	if not Backend.is_online():
		_hint("coupon.offline", TONE_ERROR)
		return
	_waiting = true
	mail_button.hide()
	_changed(code)
	submit.call(code, _on_result.bind(code))


func _on_result(result: Dictionary, code: String) -> void:
	_waiting = false
	var error := str(result.get("error", ""))
	GameLog.info(TAG, "쿠폰 %s → %s" % [code, error if error != "" else "ok"])
	if error == "":
		Sfx.play("supply")
		if host != null:
			SideSkin.celebrate(host, redeem_button, {}, false, true)
		code_edit.clear()
		mail_button.show()
		_changed("")
		_hint("coupon.done", TONE_DONE)
		redeemed.emit()
		return
	Sfx.play("deny")
	_changed(code_edit.text)
	mail_button.visible = error == "already"
	_hint(str(ERRORS[error]) if ERRORS.has(error) else "", TONE_ERROR, NetText.error(error))


func _hint(key: String, tone := TONE_NOTE, fallback := "") -> void:
	status.text = Guide.keep(T.t(key) if key != "" else fallback)
	status.add_theme_color_override("font_color", tone)
