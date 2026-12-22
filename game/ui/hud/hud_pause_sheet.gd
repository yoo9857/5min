## 일시정지 중 전투 상황과 재개를 먼저 표시한다. 소리 · 진동 · 스킬 타이머는 로비와 같은 조작부를 쓴다.
class_name HudPauseSheet
extends RefCounted

signal raid_quit_requested

const Opt := preload("res://game/ui/option_skin.gd")
var _modal: HudModal


func _init(modal: HudModal) -> void:
	_modal = modal


func show(time_text: String, circle_text: String, endless: bool, ring: int, raid := false) -> void:
	_modal.open_pause(T.t("boss.hud.pause"))
	var status := HBoxContainer.new()
	status.add_theme_constant_override("separation",12)
	_modal.content.add_child(status)
	var clock := T.t("result.time") if endless else T.t("battle.time_left",[""]).strip_edges()
	if endless:
		clock += " · " + T.t("endless.ring",[ring])
	_metric(status, Opt.Mark.TIMER, clock, time_text, Opt.GOLD)
	var health := circle_text.trim_suffix("%").to_float()
	_metric(status, Opt.Mark.STONE, T.t("battle.stone"), circle_text, Color("ff9980") if health <= 25. else Opt.SKY)
	var resume := _command("boss.hud.resume", 96, true, Opt.Mark.PLAY)
	resume.pressed.connect(_modal.resume_requested.emit)
	_modal.content.add_child(resume)
	if raid:
		var retreat := _command("boss.hud.quit", 68)
		retreat.danger = true
		retreat.pressed.connect(_confirm_retreat.bind(time_text, circle_text))
		_modal.content.add_child(retreat)
	else:
		var exits := HBoxContainer.new()
		exits.add_theme_constant_override("separation", 12)
		var retry := _command("result.retry", 76, false, Opt.Mark.RETRY)
		retry.pressed.connect(_modal.restart_requested.emit)
		var lobby := _command("result.lobby", 76, false, Opt.Mark.HOME)
		lobby.pressed.connect(_modal.lobby_requested.emit)
		exits.add_child(retry)
		exits.add_child(lobby)
		_modal.content.add_child(exits)
	var settings := Opt.group(_modal.content, "settings.title")
	Opt.audio(settings)
	if not raid:
		Opt.toggle(settings, "skill_timer", Opt.Mark.TIMER)


static func _command(key: String, height: float, primary := false, icon := -1) -> Opt.Action:
	var action := Opt.action(T.t(key), height, primary, icon)
	action.pressed.connect(func() -> void: Sfx.play("click"))
	return action


static func _metric(row: HBoxContainer, symbol: int, caption: String, value: String, color: Color) -> void:
	var tile := Opt.Plate.new(12)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(tile)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	tile.add_child(line)
	line.add_child(Opt.icon(symbol, 62))
	var numbers := VBoxContainer.new()
	numbers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	numbers.add_theme_constant_override("separation", -3)
	line.add_child(numbers)
	var hint := Opt.ink(caption, 20)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hint.clip_text = true
	numbers.add_child(hint)
	ShopSkin.fit(hint, 20, 15)
	var amount := Opt.ink(value, 35)
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	amount.add_theme_color_override("font_color",color)
	amount.clip_text = true
	numbers.add_child(amount)
	ShopSkin.fit(amount, 35, 21)


func _confirm_retreat(time_text: String, circle_text: String) -> void:
	_modal.open_pause(T.t("boss.hud.quit"))
	var warning := Opt.Plate.new(26)
	_modal.content.add_child(warning)
	var prompt := Opt.ink(T.t("boss.hud.confirm"), 27, true)
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt.custom_minimum_size.y = 80
	warning.add_child(prompt)
	var cancel := _command("boss.hud.cancel", 84, true, Opt.Mark.PLAY)
	cancel.pressed.connect(show.bind(time_text, circle_text, false, 1, true))
	_modal.content.add_child(cancel)
	var accept := _command("boss.hud.quit", 68)
	accept.danger = true
	accept.pressed.connect(raid_quit_requested.emit, Object.CONNECT_ONE_SHOT)
	_modal.content.add_child(accept)
