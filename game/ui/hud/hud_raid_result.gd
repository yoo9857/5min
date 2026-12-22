## 전투 종료 신호와 정산 응답의 순서는 로컬과 서버에서 다르다.
## 전투 기록은 즉시 표시하고, 코인과 신기록은 이 판의 정산 결과로만 채운다.
extends RefCounted

signal ready_requested

const Art := preload("res://game/ui/hud/result_art.gd")
const GOLD := Color("ffe198")
const MINT := Color("83ffe1")
const WARM := Color("ffb591")
const TEXT := Color("f6eee2")
const TIPS := {
	"hero": "boss.result.tip_hero", "stone": "boss.result.tip_stone",
	"timeout": "boss.result.tip_timeout", "exhausted": "boss.result.tip_exhausted",
}

var _modal: HudModal
var _receipt: Dictionary = {}
var _victory := false
var _payment: Label
var _record: Label
var _coin: Control


func _init(modal: HudModal) -> void:
	_modal = modal


func settle(receipt: Dictionary) -> void:
	_receipt = receipt.duplicate()
	if is_instance_valid(_payment) and _payment.is_inside_tree():
		_show_payment()


func show(victory: bool, summary: Dictionary) -> void:
	_victory = victory
	var outcome := str(summary.get("outcome", "victory" if victory else "timeout"))
	var heading := "boss.result.win" if victory else ("boss.result.quit" if outcome == "quit" else "boss.result.loss")
	_modal.open_result(T.t(heading),MINT if victory else WARM)
	_modal.content.add_child(_overview(summary, outcome))
	if TIPS.has(outcome):
		_modal.content.add_child(_line(T.t(TIPS[outcome]), 22, TEXT))
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 10)
	stats.add_child(HudModal.stat(T.t("boss.result.time"), EndlessPlan.clock(float(summary.get("survived_sec", 0)))))
	var ratio := clampf(float(summary.get("circle_ratio", 0)), 0.0, 1.0)
	stats.add_child(HudModal.stat(T.t("battle.stone"), "%d%%" % roundi(100.0 * ratio)))
	stats.add_child(HudModal.stat(T.t("boss.result.echoes"), "%d / %d" % [int(summary.get("echoes", 0)), int(summary.get("attempts", 0))], 31))
	_modal.content.add_child(stats)
	var pay := PanelContainer.new()
	Art.mount(pay,GOLD,true)
	pay.add_child(_payment_panel())
	_modal.content.add_child(pay)
	var again := HudModal.button(T.t("boss.result.retry"), "retry", true)
	Art.action(again,true,GOLD)
	again.pressed.connect(_modal.restart_requested.emit)
	_modal.content.add_child(again)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	var prepare := HudModal.button(T.t("boss.result.ready"))
	Art.action(prepare,false,Art.BLUE,true)
	prepare.pressed.connect(ready_requested.emit)
	actions.add_child(prepare)
	var camp := HudModal.button(T.t("boss.result.camp"))
	Art.action(camp,false,Art.BLUE,true)
	camp.pressed.connect(_modal.lobby_requested.emit)
	actions.add_child(camp)
	_modal.content.add_child(actions)
	_show_payment()


static func _line(text: String, px: int, color: Color) -> Label:
	var label := HudKit.label(text, px)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 3)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _overview(summary: Dictionary, outcome: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var portrait := TextureRect.new()
	portrait.texture = RaidDragonView.picture()
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.custom_minimum_size = Vector2(116, 116)
	row.add_child(portrait)
	var lines := VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.add_theme_constant_override("separation", 6)
	row.add_child(lines)
	var cause := T.t("boss.end." + outcome)
	var phase := clampi(int(summary.get("phase", 1)), 1, 3)
	var health := HudHeader.format_gold(ceili(maxf(0.0, float(summary.get("boss_hp", 0)))))
	var first := _line(T.t("boss.name"), 22, GOLD)
	var reason := _line(cause, 28, MINT if _victory else WARM)
	var remaining := _line(T.t("boss.result.phase", [phase, health]), 21, UiTheme.TEXT_DIM)
	for line: Label in [first, reason, remaining]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		lines.add_child(line)
	return row


func _payment_panel() -> VBoxContainer:
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", 4)
	group.custom_minimum_size.y = 82.
	group.alignment = BoxContainer.ALIGNMENT_CENTER
	_record = _line(T.t("boss.result.record"), 24, MINT)
	group.add_child(_record)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 9)
	group.add_child(row)
	_coin = IconView.create("coin", 36, GOLD)
	_coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_coin)
	_payment = _line("", 25, GOLD)
	row.add_child(_payment)
	return group


func _show_payment() -> void:
	var confirmed := bool(_receipt.get("ok", false))
	var reward := maxi(0, int(_receipt.get("reward", 0))) if confirmed else 0
	_record.visible = confirmed and _victory and bool(_receipt.get("new_record", false))
	var newly_paid := reward > 0 and (_payment.text.is_empty() or not _coin.visible)
	_coin.visible = reward > 0
	if newly_paid:
		Art.glint(_coin,30.)
	_payment.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if reward > 0 else Control.SIZE_EXPAND_FILL
	_payment.autowrap_mode = TextServer.AUTOWRAP_OFF if reward > 0 else TextServer.AUTOWRAP_WORD_SMART
	var color := UiTheme.TEXT_DIM
	if _receipt.is_empty():
		_payment.text = T.t("boss.result.pending")
	elif not confirmed:
		color = WARM
		var error := str(_receipt.get("error", ""))
		_payment.text = T.t("net.implausible") if error == "implausible" else T.t("boss.result.unconfirmed")
	elif reward > 0:
		color = GOLD
		_payment.text = T.t("boss.result.coins", [HudHeader.format_gold(reward)])
	else:
		_payment.text = T.t("boss.result.free" if _victory else "boss.result.none")
	_payment.add_theme_color_override("font_color", color)
