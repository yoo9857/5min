## 랭킹 창 아래, 내 순위 칸 자리에 바꿔 끼우는 신고 줄 (높이가 같아 목록이 밀리지 않는다): 남의 줄을 누르면 "이 이름을 신고할까요?" → [신고하고 가리기]. App Store 지침 1.2 (남에게 보이는 이름은 신고 · 가리기가 있어야 한다).
## 가리는 일은 서버가 한다 (docs/RANKING.md 3장): 신고한 이름은 나에게 늘 빈 이름으로 온다
extends PanelContainer

signal reported

const Art := preload("res://game/ui/ranking_art.gd")

## 신고했다는 말을 이만큼 보인 뒤 내 순위 칸으로 돌아간다
const THANKS_SEC := 3.0

var yes: Button
var _text: Label
var _no: Button
var _send := Callable()
var _left := 0.0


func _init() -> void:
	var pad := StyleBoxEmpty.new()
	pad.set_content_margin_all(13.)
	add_theme_stylebox_override("panel", pad)
	draw.connect(Art.inset.bind(self, Art.GOLD))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	add_child(line)
	_text = UiTheme.label("", 21, Art.WHITE)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.custom_minimum_size.y = 69.
	line.add_child(_text)
	_no = _key("account.cancel", 136.)
	_no.pressed.connect(hide)
	line.add_child(_no)
	yes = _key("ranking.report.yes", 196.)
	yes.pressed.connect(_confirm)
	line.add_child(yes)
	hide()


func _ready() -> void:
	set_process(false)


func _key(id: String, width: float) -> Button:
	var key := Art.Selector.new(T.t(id), 66.)
	key.custom_minimum_size.x = width
	key.size_flags_horizontal = Control.SIZE_FILL
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return key


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		set_process(false)
		hide()


## send = 신고를 보내는 일 (끝나면 done({ ok, error }))
func ask(nickname: String, send: Callable) -> void:
	_send = send
	set_process(false)
	yes.disabled = false
	yes.show()
	_no.show()
	_text.text = T.t("ranking.report.ask", [nickname])
	show()


func text() -> String:
	return _text.text if visible else ""


func _confirm() -> void:
	yes.disabled = true
	_send.call(_answered)


func _answered(result: Dictionary) -> void:
	if not visible:
		return
	if bool(result.get("ok", false)):
		yes.hide()
		_no.hide()
		_text.text = T.t("ranking.report.done")
		_left = THANKS_SEC
		set_process(true)
		reported.emit()
		return
	yes.disabled = false
	var error := str(result.get("error", ""))
	_text.text = T.t("ranking.report.many") if error == "too_many_tries" else NetText.error(error)
