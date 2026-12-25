## 일시정지 중 전투 상황과 재개를 먼저 표시한다. 소리 · 진동 · 스킬 타이머는 로비와 같은 조작부를 쓴다.
## 테 · 버튼 · 숫자 칸은 결과 창과 같은 손그림이다 (gilt_plate.gd).
## 가로 화면은 왼쪽 = 상황 · 재개 · 나가기, 오른쪽 = 설정.
class_name HudPauseSheet
extends RefCounted

signal raid_quit_requested

const Opt := preload("res://game/ui/option_skin.gd")
const Plate := preload("res://game/ui/gilt_plate.gd")
const LEFT := 520.0
const RIGHT := 540.0
const FONTS: Array[int] = [30, 25, 19]
const DANGER := Color("ff9980")
const CYAN := Color("9df1ff")
var _modal: HudModal


func _init(modal: HudModal) -> void:
	_modal = modal


func show(time_text: String, circle_text: String, endless: bool, ring: int, raid := false) -> void:
	_modal.open_pause(T.t("boss.hud.pause"))
	var sides := _modal.sides(LEFT, RIGHT)
	var clock := T.t("result.time") if endless else T.t("battle.time_left",[""]).strip_edges()
	if endless:
		clock += " · " + T.t("endless.ring",[ring])
	var health := circle_text.trim_suffix("%").to_float()
	sides[0].add_child(Plate.tiles(LEFT if _modal.is_wide() else sides[0].custom_minimum_size.x, [
		{ "icon": "time", "title": clock, "value": time_text },
		{ "icon": "stone", "title": T.t("battle.stone"), "value": circle_text, "ink": DANGER if health <= 25.0 else CYAN },
	]))
	var resume := _solo(Plate.key(T.t("boss.hud.resume"), true, "play", 104))
	resume.pressed.connect(_modal.resume_requested.emit)
	sides[0].add_child(resume)
	if raid:
		var retreat := _solo(Plate.warn(T.t("boss.hud.quit"), 80))
		retreat.pressed.connect(_confirm_retreat.bind(time_text, circle_text))
		sides[0].add_child(retreat)
	else:
		var exits := HBoxContainer.new()
		exits.add_theme_constant_override("separation", 12)
		var retry := Plate.key(T.t("result.retry"), false, "retry", 80)
		retry.pressed.connect(_modal.restart_requested.emit)
		var lobby := Plate.key(T.t("result.lobby"), false, "home", 80)
		lobby.pressed.connect(_modal.lobby_requested.emit)
		exits.add_child(retry)
		exits.add_child(lobby)
		var pair: Array[Button] = [retry, lobby]
		exits.sort_children.connect(Plate.even.bind(pair, FONTS[0], FONTS[1], FONTS[2]))
		sides[0].add_child(exits)
	sides[1].add_child(Plate.heading(T.t("settings.title")))
	var settings := VBoxContainer.new()
	settings.add_theme_constant_override("separation", 12)
	sides[1].add_child(settings)
	Opt.audio(settings)
	if not raid:
		Opt.toggle(settings, "skill_timer", Opt.Mark.TIMER)


## 혼자 한 줄을 쓰는 단추: 칸에 들어가는 가장 큰 글로
static func _solo(key: Button) -> Button:
	var keys: Array[Button] = [key]
	key.resized.connect(Plate.even.bind(keys, FONTS[0], FONTS[1], FONTS[2]))
	return key


func _confirm_retreat(time_text: String, circle_text: String) -> void:
	_modal.open_pause(T.t("boss.hud.quit"))
	var warning := Plate.board("stat", Vector2(34, 26))
	_modal.content.add_child(warning)
	var prompt := Opt.ink(T.t("boss.hud.confirm"), 27, true)
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt.custom_minimum_size.y = 80
	warning.add_child(prompt)
	var cancel := _solo(Plate.key(T.t("boss.hud.cancel"), true, "play", 96))
	cancel.pressed.connect(show.bind(time_text, circle_text, false, 1, true))
	_modal.content.add_child(cancel)
	var accept := _solo(Plate.warn(T.t("boss.hud.quit"), 80))
	accept.pressed.connect(raid_quit_requested.emit, Object.CONNECT_ONE_SHOT)
	_modal.content.add_child(accept)
