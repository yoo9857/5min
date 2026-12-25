## 문이 닫혔을 때의 창 (로비, 다른 모든 창보다 위): 서버 점검 중 · 새 버전으로 올려야 함. 서버가 문을 열면 저절로 닫힌다.
## 언제 닫혔는지는 서버가 정한다 (server/src/gate.ts → HttpBackend 가 응답을 보고 Backend.gate 에 적는다). 닫기 단추는 없다.
## 싸우던 판은 끊지 않는다: 결과는 기기에 남아 있다가 문이 열리면 다시 간다 (HttpBackend._pending_reports).
class_name GateSheet
extends ColorRect

const Opt := preload("res://game/ui/option_skin.gd")
const BUTTON_HEIGHT := 84.0

var again: Button
var update: Button
var _body: Label
var _until: Label
var _title: Label
var _wait := 0.0


## 로비에 붙인다: 로비에 들어올 때 이미 닫혀 있거나, 있는 동안 닫히면 보인다
static func attach(lobby: Lobby) -> GateSheet:
	var sheet := GateSheet.new()
	sheet.hide()
	sheet.z_index = Lobby.OVERLAY_Z
	lobby.add_child(sheet)
	return sheet


## 새 버전을 받는 곳 (balance app.update_url). 그 기기의 주소가 아직 없으면 홈페이지
static func update_url() -> String:
	var at := str((GameDB.bal("app.update_url", {}) as Dictionary).get(OS.get_name(), ""))
	return at if at != "" else str(GameDB.bal("legal.site", ""))


## 예상 끝 시각 → 이 기기의 시각으로 "14:30", 오늘이 아니면 "12/24 14:30" (모르거나 이미 지났으면 "")
static func clock(until: int, now: int, bias_min: int) -> String:
	if until <= now:
		return ""
	var at := Time.get_datetime_dict_from_unix_time(until + bias_min * 60)
	var today := Time.get_datetime_dict_from_unix_time(now + bias_min * 60)
	var time := "%02d:%02d" % [at["hour"], at["minute"]]
	return time if at["day"] == today["day"] and at["month"] == today["month"] else "%d/%d %s" % [at["month"], at["day"], time]


func _ready() -> void:
	var outer := Opt.mount(self, "consent", T.t("gate.maintenance.title"))
	_title = (get_meta("side_frame") as Object).get("caption")
	var panel := Opt.Plate.new(24)
	outer.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	var stone := Opt.icon(Opt.Mark.STONE, 96)
	stone.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(stone)
	_body = _line(27, Opt.IVORY)
	box.add_child(_body)
	_until = _line(25, Opt.GOLD)
	box.add_child(_until)
	update = Opt.action(T.t("gate.update.go"), BUTTON_HEIGHT, true)
	update.pressed.connect(func() -> void:
		Sfx.play("click")
		OS.shell_open(update_url()))
	outer.add_child(update)
	again = Opt.action(T.t("gate.again"), BUTTON_HEIGHT, true)
	again.pressed.connect(func() -> void:
		Sfx.play("click")
		ask())
	outer.add_child(again)
	Backend.gate_changed.connect(refresh)
	Backend.busy_changed.connect(func(on: bool) -> void: again.disabled = on)
	refresh()


func refresh() -> void:
	visible = not Backend.gate.is_empty()
	if not visible:
		return
	var old := str(Backend.gate["kind"]) == Backend.GATE_UPDATE
	var words := "gate.update." if old else "gate.maintenance."
	_title.text = T.t(words + "title")
	_body.text = T.t(words + "body")
	var bias := int(Time.get_time_zone_from_system()["bias"])
	var at := "" if old else clock(int(Backend.gate["until"]), int(Time.get_unix_time_from_system()), bias)
	_until.text = T.t("gate.until", [at]) if at != "" else ""
	_until.visible = at != ""
	update.visible = old
	again.visible = not old
	_wait = float(GameDB.bal("backend.resync_sec", 60.0))


## 문이 열렸는지 서버에 묻는다. 열렸으면 응답이 Backend.gate 를 비워 창이 닫힌다
func ask() -> void:
	_wait = float(GameDB.bal("backend.resync_sec", 60.0))
	if not Backend.busy():
		Backend.sync()


## 점검이 끝나기를 기다리는 동안 이따금 스스로 묻는다
func _process(delta: float) -> void:
	if not visible or not again.visible:
		return
	_wait -= delta
	if _wait <= 0.0:
		ask()


func _line(px: int, ink: Color) -> Label:
	var label := UiTheme.label("", px, ink)
	label.add_theme_constant_override("outline_size", 0)
	label.add_theme_constant_override("line_spacing", 6)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label
