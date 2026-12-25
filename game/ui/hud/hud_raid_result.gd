## 전투 종료 신호와 정산 응답의 순서는 로컬과 서버에서 다르다.
## 전투 기록은 즉시 표시하고, 코인과 신기록은 이 판의 정산 결과로만 채운다.
extends RefCounted

signal ready_requested

const Art := preload("res://game/ui/gilt_frame.gd")
const Plate := preload("res://game/ui/gilt_plate.gd")
const Portrait := preload("res://game/ui/hud/result_portrait.gd")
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
var _loot: RaidLoot
var _all_got: Label
var _record: Label
var _coin: Control


func _init(modal: HudModal) -> void:
	_modal = modal


func settle(receipt: Dictionary) -> void:
	_receipt = receipt.duplicate()
	if is_instance_valid(_payment) and _payment.is_inside_tree():
		_show_payment()


## 왼쪽에 큰 그림: 이기면 용사(hero), 지면 잿불룡
func show(victory: bool, summary: Dictionary, hero := "") -> void:
	_victory = victory
	var outcome := str(summary.get("outcome", "victory" if victory else "timeout"))
	var heading := "boss.result.win" if victory else ("boss.result.quit" if outcome == "quit" else "boss.result.loss")
	_modal.open_result(T.t(heading),MINT if victory else WARM)
	var sides := _modal.staged(Portrait.new(hero if victory else "", victory, MINT if victory else WARM), false)
	sides[0].add_child(_overview(summary, outcome))
	if TIPS.has(outcome):
		sides[0].add_child(_line(T.t(TIPS[outcome]), 22, TEXT))
	var ratio := clampf(float(summary.get("circle_ratio", 0)), 0.0, 1.0)
	var tall := not _modal.is_wide()
	sides[0].add_child(Plate.tiles(sides[0].custom_minimum_size.x if tall else float(Art.WIDTH), [
		{ "icon": "time", "title": T.t("boss.result.time"), "value": EndlessPlan.clock(float(summary.get("survived_sec", 0))) },
		{ "icon": "stone", "title": T.t("battle.stone"), "value": "%d%%" % roundi(100.0 * ratio) },
		{ "icon": "echo", "title": T.t("boss.result.echoes"), "value": "%d/%d" % [int(summary.get("echoes", 0)), int(summary.get("attempts", 0))] },
	], tall))
	var pay := Plate.board("total", Vector2(56, 12))
	pay.add_child(_payment_panel())
	sides[1].add_child(pay)
	_loot = null
	if victory:
		sides[1].add_child(_loot_row())
	var again := Plate.key(T.t("boss.result.retry"), true, "retry")
	again.add_theme_font_size_override("font_size", 32)
	again.pressed.connect(_modal.restart_requested.emit)
	sides[1].add_child(again)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	var prepare := Plate.key(T.t("boss.result.ready"), false, "ready", 78)
	prepare.pressed.connect(ready_requested.emit)
	actions.add_child(prepare)
	var camp := Plate.key(T.t("boss.result.camp"), false, "camp", 78)
	camp.pressed.connect(_modal.lobby_requested.emit)
	actions.add_child(camp)
	camp.resized.connect(func() -> void: Plate.even([prepare, camp] as Array[Button], 28, 25, 18))
	sides[1].add_child(actions)
	_show_payment()


static func _line(text: String, px: int, color: Color) -> Label:
	var label := HudKit.label(text, px)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 3)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _overview(summary: Dictionary, outcome: String) -> VBoxContainer:
	var lines := VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.add_theme_constant_override("separation", 6)
	var cause := T.t("boss.end." + outcome)
	var phase := clampi(int(summary.get("phase", 1)), 1, 3)
	var health := HudHeader.format_gold(ceili(maxf(0.0, float(summary.get("boss_hp", 0)))))
	var first := _line(T.t("boss.name"), 22, GOLD)
	var reason := _line(cause, 28, MINT if _victory else WARM)
	var remaining := _line(T.t("boss.result.phase", [phase, health]), 21, UiTheme.TEXT_DIM)
	for line: Label in [first, reason, remaining]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lines.add_child(line)
	return lines


func _payment_panel() -> VBoxContainer:
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", 0)
	group.custom_minimum_size.y = 76.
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


## 재료 칸: 이기면 처음부터 자리를 잡아 두어, 영수증이 늦게 와도 창이 움직이지 않는다
func _loot_row() -> Control:
	var row := CenterContainer.new()
	row.custom_minimum_size.y = RaidLoot.BIG.y
	_loot = RaidLoot.new(true)
	row.add_child(_loot)
	_all_got = _line(T.t("boss.result.loot_done", [int(GameDB.bal("boss.clears_per_day", 0))]), 20, UiTheme.TEXT_DIM)
	_all_got.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(_all_got)
	return row


## 영수증이 오기 전에는 빈 자리, 오면 하나씩 내려앉는다. 오늘 몫을 다 받았으면 그렇다고 적는다
func _show_loot(confirmed: bool) -> void:
	if not is_instance_valid(_loot):
		return
	if not confirmed:
		_loot.expect()
		_all_got.hide()
		return
	var waiting := _loot.waiting or not _loot.visible
	_loot.tell(_receipt)
	_all_got.visible = not _loot.visible
	if waiting and _loot.visible:
		_loot.land()


func _show_payment() -> void:
	var confirmed := bool(_receipt.get("ok", false))
	var reward := maxi(0, int(_receipt.get("reward", 0))) if confirmed else 0
	_show_loot(confirmed)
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
