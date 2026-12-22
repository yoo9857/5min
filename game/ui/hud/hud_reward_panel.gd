## 결과 창의 "이번 판 보상" (HudResultSheet 가 끼운다, docs/ADS.md).
## 보상 줄(번 골드 · 첫 클리어 보상 · 둘 이상이면 합계)이 하나씩 나타나며 숫자가 0 에서 올라간다 → 다 올라가고
## 광고 보상 제안(Backend.report_battle 의 ad_offer)이 와 있고 광고를 띄울 수 있으면 [광고 보고 2배 받기] (잭팟이면 빛이 지나가는 [잭팟 3배]).
## 광고를 끝까지 보면 Backend.claim_ad_bonus 로 한 번 받고 숫자가 배수만큼 다시 올라간다. 광고를 안 보면 기본 보상뿐 (결과를 적을 때 이미 받았다).
## 광고 · 받기 요청 중에는 busy_changed(true) → 결과 창의 다른 단추를 막는다. 두 번 받기는 상태(AdState)로 막고, 서버도 한 판에 한 번만 준다.
extends VBoxContainer

signal busy_changed(on: bool)

enum AdState { NONE, READY, WATCHING, CLAIMING, DONE, CLOSED }

const Art := preload("res://game/ui/hud/result_art.gd")
const AdRewardRules := preload("res://game/net/ad_reward_rules.gd")
const SWEEP := preload("res://game/ui/hud/reward_sweep.gdshader")
const ROW_HEIGHT := 43.0
const ROW_FONT := 24
const AMOUNT_FONT := 30
const TOTAL_FONT := 40
const ROW_ICON := 30.0
const ROW_PAD := 16
const BUTTON_HEIGHT := 88.0
const BUTTON_TITLE_FONTS: Array[int] = [30, 28, 26, 24, 22]
const BUTTON_SUB_FONT := 22
const BUTTON_ICON := 40.0
const BUTTON_ICON_LEFT := 26.0
const BUTTON_TEXT_LEFT := 66.0
const BUTTON_RADIUS := 17
const NOTE_FONT := 20
const ROW_IN_SEC := 0.22
const ROW_GAP_SEC := 0.18
const COUNT_SEC := 0.60
const BONUS_COUNT_SEC := 0.9
const BUTTON_IN_SEC := 0.3
const TAG_POP_SEC := 0.45
const LOG_TAG := "RewardPanel"
const RECORD_PENDING := "pending"
const RECORD_FAILED := "failed"
const UNSAVED_ALPHA := 0.4
var ad_button: Button
var note: Label
var state := AdState.NONE
## 결과 기록 상태: "" = 기록됨 (또는 아직 답이 없음) · RECORD_PENDING · RECORD_FAILED (set_record)
var record := ""
## 보상 줄: { amount, label, box }. 합계 줄은 _total
var _rows: Array[Dictionary] = []
var _total := {}
var _tag: Label
var _offer := {}
var _revealed := false
## 광고를 끝까지 봤다 (받기가 실패해 다시 누르면 광고 없이 다시 받기만)
var _watched := false
var _ad_title: Label
var _ad_sub: Label
var _ad_icon: IconView
var _action := VBoxContainer.new()
var _tw: Tween
var _single := false
var _chest := TextureRect.new()


## rewards = [{ title, amount }] (0 인 것은 빼고 준다)
func _init(rewards: Array[Dictionary]) -> void:
	_single = rewards.size()==1
	add_theme_constant_override("separation", 7)
	var head := HudModal.divider(T.t("reward.heading"))
	add_child(head)
	_tag = HudKit.label("", HudModal.MODAL_NOTE_FONT)
	_tag.add_theme_color_override("font_color", HudKit.GOLD_COLOR)
	_tag.visible = false
	_tag.add_theme_stylebox_override("normal",UiTheme.box(Color("58370d"),Art.GOLD,1,4,8))
	head.add_child(_tag)
	head.move_child(_tag, 2)
	head.custom_minimum_size.y = 40
	for reward: Dictionary in rewards:
		_rows.append(_row(str(reward["title"]), int(reward["amount"]), false))
	if _rows.size() >= 2:
		var sum := 0
		for row: Dictionary in _rows:
			sum += int(row["amount"])
		_total = _row(T.t("reward.total"), sum, true)
	note = HudKit.label("", NOTE_FONT)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	note.visible = false


func _ready() -> void:
	_action.alignment = BoxContainer.ALIGNMENT_CENTER
	_action.add_theme_constant_override("separation",6)
	_action.custom_minimum_size.y = 154.
	_action.visible = shown_total() > 0
	add_child(_action)
	_chest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_chest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_chest.custom_minimum_size = Vector2(89,77)
	_chest.texture = StoryArt.tex("chest_closed")
	_action.add_child(_chest)
	Art.chest_trim(_chest)
	_build_ad_button()
	_action.add_child(note)
	_reveal()
	if record != "":
		_apply_record()


func _row(title: String, amount: int, total: bool) -> Dictionary:
	var box := PanelContainer.new()
	var big := total or _single
	box.custom_minimum_size = Vector2(0,78.0 if big else ROW_HEIGHT)
	if big:
		Art.mount(box,Art.GOLD,true)
	else:
		var skin := StyleBoxEmpty.new()
		skin.content_margin_left = ROW_PAD
		skin.content_margin_right = ROW_PAD
		box.add_theme_stylebox_override("panel",skin)
	box.modulate.a = 0.0
	add_child(box)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	box.add_child(line)
	var icon_px := 44. if big else ROW_ICON
	var icon := IconView.create("coin",icon_px,HudKit.GOLD_COLOR,big)
	icon.custom_minimum_size = Vector2.ONE*icon_px
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(icon)
	var name_label := Art.label(title,28 if big else ROW_FONT,Art.IVORY if big else Color("d4e0f4"))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.clip_text = true
	line.add_child(name_label)
	var value := Art.label(_amount_text(0,total),TOTAL_FONT if big else AMOUNT_FONT)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.add_theme_color_override("font_color", HudKit.GOLD_COLOR)
	line.add_child(value)
	return { "amount": amount, "label": value, "box": box, "line": line, "total": total }


static func _amount_text(value: int, total: bool) -> String:
	return ("%s G" if total else "+%s") % HudHeader.format_gold(value)


func _count(value: float, row: Dictionary) -> void:
	if row.total:
		return
	row["current"] = roundi(value)
	(row["label"] as Label).text = _amount_text(row.current,false)
	if not _total.is_empty():
		var amount := 0
		for part: Dictionary in _rows:
			amount += int(part.get("current",0))
		(_total.label as Label).text = _amount_text(amount,true)


func _all_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	rows.assign(_rows)
	if not _total.is_empty():
		rows.append(_total)
	return rows


## 줄마다 ROW_GAP_SEC 간격으로 나타나며 0 → 받은 양
func _reveal() -> void:
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale().set_parallel()
	_tw = tw
	var rows := _all_rows()
	for i: int in rows.size():
		var row: Dictionary = rows[i]
		tw.tween_property(row["box"], "modulate:a", 1.0, ROW_IN_SEC).set_delay(i * ROW_GAP_SEC)
		if row.total:
			continue
		tw.tween_method(_count.bind(row), 0.0, float(row["amount"]), COUNT_SEC).set_delay(i * ROW_GAP_SEC) \
				.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.chain().tween_callback(_on_revealed)


func _on_revealed() -> void:
	_revealed = true
	_refresh_ad()
	if _action.visible and _chest.visible and record.is_empty():
		_open_chest()


## 숫자 연출을 건너뛴다 (테스트 · 증거 도구)
func finish_reveal() -> void:
	if is_instance_valid(_tw):
		_tw.kill()
	for row: Dictionary in _all_rows():
		(row["box"] as Control).modulate.a = 1.0
		_count(float(row["amount"]), row)
	if not _revealed:
		_on_revealed()


## 광고 보상 제안 (결과 기록이 끝나면, http 는 결과 창보다 늦게 올 수 있다). 한 판에 한 번만
func set_offer(raw: Dictionary) -> void:
	if not _offer.is_empty() or state != AdState.NONE or record == RECORD_FAILED:
		return
	var offer := AdRewardRules.clean_offer(raw)
	if not offer.is_empty() and int(offer["base"]) != shown_total():
		GameLog.warn(LOG_TAG, "광고 제안의 기본 보상(%d)이 화면의 보상 합(%d)과 달라 단추를 띄우지 않는다" % [int(offer["base"]), shown_total()])
		return
	_offer = offer
	_refresh_ad()


## 결과 기록의 답이 기록됨이 아니다. pending = 끊겨서 다음 연결 때 기록 (보상 줄은 그대로, 안내 한 줄).
## failed = 서버가 거절했거나 보내지 못했다 → 이번 판 보상은 들어오지 않았다: 줄을 흐리게 · 제목 옆 [기록 실패] · 상자 · 광고 없음
func set_record(status: String) -> void:
	if status == record or state in [AdState.WATCHING, AdState.CLAIMING, AdState.DONE]:
		return
	record = status
	if ad_button != null:
		_apply_record()


func _apply_record() -> void:
	if not _action.visible:
		_chest.hide()
		_action.custom_minimum_size.y = 0.0
		_action.show()
	note.modulate.a = 1.0
	if record == RECORD_PENDING:
		_chest.texture = StoryArt.tex("chest_closed")
		_say(T.t("reward.pending"), UiTheme.TEXT_DIM)
		return
	_offer = {}
	state = AdState.CLOSED
	ad_button.visible = false
	_chest.hide()
	_action.custom_minimum_size.y = 0.0
	finish_reveal()
	for row: Dictionary in _all_rows():
		(row["line"] as Control).modulate.a = UNSAVED_ALPHA
	_tag.text = T.t("reward.unsaved_tag")
	_tag.add_theme_color_override("font_color", Art.CORAL)
	_tag.add_theme_stylebox_override("normal", UiTheme.box(Color("3a1913"), Art.CORAL, 1, 4, 8))
	_tag.visible = true
	_say(T.t("reward.unsaved"), Art.CORAL)


static func vip_free() -> bool:
	return bool(GameDB.bal("ad_reward.vip_free", true)) and Profile.has_perk("no_ads")


func _refresh_ad() -> void:
	if not _revealed or _offer.is_empty() or state != AdState.NONE or ad_button == null:
		return
	if not vip_free() and not AdService.available():
		return
	state = AdState.READY
	var mult := int(_offer["mult"])
	var jackpot := AdRewardRules.is_jackpot(mult)
	var vip := vip_free()
	_ad_title.text = T.t("ad.vip", [mult]) if vip else (T.t("ad.jackpot", [mult]) if jackpot else T.t("ad.double", [mult]))
	_fit(_ad_title, BUTTON_TITLE_FONTS, Art.WIDTH - BUTTON_TEXT_LEFT * 2.0)
	_ad_sub.text = T.t("ad.bonus", [HudHeader.format_gold(AdRewardRules.bonus(int(_offer["base"]), mult))])
	_style_button(jackpot)
	var parts: Array[String] = [T.t("ad.vip_note") if vip else T.t("ad.note")]
	if bool(GameDB.bal("ad_reward.show_odds", true)):
		parts.append(T.t("ad.odds", [int(GameDB.bal("ad_reward.jackpot_mult", 3)), percent(float(GameDB.bal("ad_reward.jackpot_chance", 0.0)))]))
	_say(" · ".join(parts), UiTheme.TEXT_DIM)
	_place_icon("gift" if vip else "play", UiTheme.GOLD if jackpot else UiTheme.TEXT)
	_chest.hide()
	_action.show()
	ad_button.visible = true
	ad_button.modulate.a = 0.0
	note.modulate.a = 0.0
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(ad_button, "modulate:a", 1.0, BUTTON_IN_SEC)
	tw.parallel().tween_property(note, "modulate:a", 1.0, BUTTON_IN_SEC)


func _build_ad_button() -> void:
	ad_button = Button.new()
	ad_button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	ad_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ad_button.focus_mode = Control.FOCUS_NONE
	ad_button.clip_contents = true
	ad_button.visible = false
	ad_button.pressed.connect(func() -> void: Sfx.play("click"))
	ad_button.pressed.connect(_on_ad_pressed)
	_action.add_child(ad_button)
	var lines := VBoxContainer.new()
	lines.set_anchors_preset(Control.PRESET_FULL_RECT)
	lines.offset_left = BUTTON_TEXT_LEFT
	lines.offset_right = -BUTTON_TEXT_LEFT
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", 0)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ad_button.add_child(lines)
	_ad_title = HudKit.label("", BUTTON_TITLE_FONTS[0])
	lines.add_child(_ad_title)
	_ad_sub = HudKit.label("", BUTTON_SUB_FONT)
	_ad_sub.add_theme_color_override("font_color", HudKit.GOLD_COLOR)
	lines.add_child(_ad_sub)


## 단추 왼쪽 그림: 광고 = 재생, VIP(광고 없음) = 선물
func _place_icon(kind: String, tint: Color) -> void:
	if _ad_icon != null:
		_ad_icon.queue_free()
	_ad_icon = IconView.create(kind, BUTTON_ICON, tint, false)
	_ad_icon.anchor_top = 0.5
	_ad_icon.anchor_bottom = 0.5
	_ad_icon.offset_left = BUTTON_ICON_LEFT
	_ad_icon.offset_right = BUTTON_ICON_LEFT + BUTTON_ICON
	_ad_icon.offset_top = -BUTTON_ICON * 0.5
	_ad_icon.offset_bottom = BUTTON_ICON * 0.5
	ad_button.add_child(_ad_icon)


func _style_button(jackpot: bool) -> void:
	for key: String in ["normal","hover","pressed","disabled","focus"]:
		ad_button.add_theme_stylebox_override(key,StyleBoxEmpty.new())
	Art.offer(ad_button,jackpot)
	if jackpot:
		_ad_title.add_theme_color_override("font_color", UiTheme.GOLD)
		var sweep := ColorRect.new()
		sweep.set_anchors_preset(Control.PRESET_FULL_RECT)
		sweep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		mat.shader = SWEEP
		mat.set_shader_parameter("box_size", Vector2(Art.WIDTH, BUTTON_HEIGHT))
		mat.set_shader_parameter("radius", float(BUTTON_RADIUS))
		sweep.material = mat
		ad_button.add_child(sweep)


## 확률 → 퍼센트 글자: 0.1 → "10", 0.025 → "2.5"
static func percent(chance: float) -> String:
	var value := chance * 100.0
	return str(roundi(value)) if is_equal_approx(value, roundf(value)) else String.num(value, 1)


## 한 줄에 들어가는 가장 큰 글자 (언어마다 글 길이가 달라도 단추 높이는 그대로)
static func _fit(label: Label, sizes: Array[int], width: float) -> void:
	var font := label.get_theme_font("font")
	var picked: int = sizes[sizes.size() - 1]
	for font_size: int in sizes:
		if font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width:
			picked = font_size
			break
	label.add_theme_font_size_override("font_size", picked)


func _say(text: String, color: Color) -> void:
	note.text = text
	note.add_theme_color_override("font_color", color)
	note.visible = text != ""


func _on_ad_pressed() -> void:
	if state != AdState.READY:
		return
	if _watched or vip_free():
		_claim()
		return
	state = AdState.WATCHING
	ad_button.disabled = true
	busy_changed.emit(true)
	AdService.show_rewarded(self, AdService.PLACEMENT_RESULT, _on_ad_done)


func _on_ad_done(outcome: String) -> void:
	if is_queued_for_deletion() or state != AdState.WATCHING:
		return
	if outcome == AdService.COMPLETED:
		_watched = true
		_claim()
		return
	state = AdState.READY
	ad_button.disabled = false
	busy_changed.emit(false)
	_say(T.t("ad.skipped") if outcome == AdService.SKIPPED else T.t("ad.failed"), UiTheme.DANGER)


func _claim() -> void:
	state = AdState.CLAIMING
	_say(T.t("daily.collecting"), Art.GOLD)
	ad_button.disabled = true
	busy_changed.emit(true)
	Backend.claim_ad_bonus(str(_offer["id"]), _on_claimed)


func _on_claimed(result: Dictionary) -> void:
	if is_queued_for_deletion() or state != AdState.CLAIMING:
		return
	busy_changed.emit(false)
	var error := str(result.get("error", ""))
	if error == "":
		state = AdState.DONE
		_apply_bonus(int(result.get("mult", _offer["mult"])))
		return
	var message := {
		AdRewardRules.ERR_LIMIT: "ad.limit", AdRewardRules.ERR_CLAIMED: "ad.claimed", "not_found": "ad.claimed", Backend.ERR_OFFLINE: "ad.pending",
	}
	if message.has(error):
		state = AdState.CLOSED
		ad_button.visible = false
		_say(T.t(str(message[error])), UiTheme.TEXT_DIM)
		return
	state = AdState.READY
	ad_button.disabled = false
	_say(T.t("ad.failed"), UiTheme.DANGER)


## 받았다: 단추 대신 안내 한 줄, 제목 옆에 배수 꼬리표가 살짝 커졌다 돌아오고 숫자가 배수만큼 올라간다
func _apply_bonus(mult: int) -> void:
	ad_button.visible = false
	_open_chest()
	_say(T.t("ad.done", [mult]), HudKit.GOLD_COLOR)
	_tag.text = T.t("reward.mult_tag", [mult])
	_tag.visible = true
	_tag.pivot_offset = _tag.get_combined_minimum_size() * 0.5
	Sfx.play("gacha_rare" if AdRewardRules.is_jackpot(mult) else "heal_chime")
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale().set_parallel()
	_tag.scale = Vector2.ONE * 1.5
	tw.tween_property(_tag, "scale", Vector2.ONE, TAG_POP_SEC).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	for row: Dictionary in _all_rows():
		var from := float(row["amount"])
		row["amount"] = int(row["amount"]) * mult
		tw.tween_method(_count.bind(row), from, float(row["amount"]), BONUS_COUNT_SEC).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


func _open_chest() -> void:
	_chest.texture = StoryArt.tex("chest_open")
	_chest.show()
	Art.glint(_chest,58.)


## 지금 보이는 보상 합 (테스트)
func shown_total() -> int:
	var sum := 0
	for row: Dictionary in _rows:
		sum += int(row["amount"])
	return sum
