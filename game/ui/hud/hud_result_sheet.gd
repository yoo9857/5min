## 결과 창 (HudModal 안, Events.battle_ended 에서). 이유 한 줄 → 기록 두 칸(버틴 시간 · 처치) → 이번 판 보상(HudRewardPanel: 하나씩 · 숫자 올라감 ·
## 광고 보고 2배 / 잭팟 3배) → [로비로] [다시 하기(주요)] 한 줄. 광고 보상 제안은 결과 기록이 끝나면 ad_offer 로 온다 (docs/ADS.md).
## 이야기 스테이지를 깨면 별 · 첫 클리어 보상(보상 줄) · 다음 이야기 예고 · [다시 하기] [이야기 계속(주요)]. 무한 모드는 고리 · 신기록 · 내 최고.
class_name HudResultSheet
extends RefCounted

signal raid_ready_requested

const Art := preload("res://game/ui/hud/result_art.gd")
const RaidResult := preload("res://game/ui/hud/hud_raid_result.gd")
const RewardPanel := preload("res://game/ui/hud/hud_reward_panel.gd")
const RESULT_STAR := 54.0
const EXIT_GAP := 14
const EXIT_FONTS: Array[int] = [30, 28, 26, 24, 22]
const EXIT_TEXT_PAD := 36.0

## 지금 결과 창의 보상 묶음 (없거나 이미 닫힌 창이면 null — is_instance_valid 로 본다)
var rewards: RewardPanel
var _modal: HudModal
var _raid: RaidResult
var _offer := {}
var _record := ""
var _exits: Array[Button] = []


func _init(modal: HudModal) -> void:
	_modal = modal


func show(victory: bool, reason: String, summary: Dictionary) -> void:
	rewards = null
	_exits = []
	if str(summary.get("mode", "")) == "boss":
		_raid_result().show(victory, summary)
		return
	if str(summary.get("mode", "")) == EndlessPlan.MODE:
		_endless_result(reason, summary)
		return
	var stage_id := str(summary.get("stage", ""))
	var stage: Dictionary = GameDB.stages.get(stage_id, {})
	var story_win := victory and not stage.is_empty()
	var heading := T.t("result.clear",[GameDB.stage_code(stage_id)]) if story_win else T.t("result.victory" if victory else "result.defeat")
	var accent := Color("75ffdf") if victory else Art.CORAL
	_modal.open_result(heading,accent)
	if story_win:
		_add_result_stars(summary)
	var place := T.data("stage",stage_id,"name",str(stage.get("name","")))
	var status := Art.label(place+"  ·  "+T.t("battle.stone_ready") if story_win else reason,25,accent)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_modal.content.add_child(status)
	var t := int(summary.get("survived_sec", 0))
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 12)
	stats.add_child(HudModal.stat(T.t("result.time"), "%02d:%02d" % [t / 60, t % 60]))
	stats.add_child(HudModal.stat(T.t("result.kills"), str(summary.get("kills", 0))))
	_modal.content.add_child(stats)
	_add_rewards(summary)
	if story_win:
		_add_story_result(summary)
		return
	_add_exit_row(T.t("result.lobby"), _modal.lobby_requested, T.t("result.retry"), _modal.restart_requested)


## 결과 기록이 끝났다: 광고 보상 제안 (http 는 결과 창이 열린 뒤에 올 수 있다)
func ad_offer(offer: Variant) -> void:
	_offer = offer if offer is Dictionary else {}
	if is_instance_valid(rewards) and not _offer.is_empty():
		rewards.set_offer(_offer)


## 결과 기록의 답 (local 은 결과 창보다 먼저, http 는 뒤에 올 수 있다): 기록됨 → 광고 보상 제안, 끊겨서 대기열 → "연결되면 기록",
## 거절 · 못 보냄 → 보상이 들어오지 않았다 (RewardPanel.set_record)
func reported(r: Dictionary) -> void:
	_record = "" if bool(r.get("ok", false)) else (RewardPanel.RECORD_PENDING if bool(r.get("pending", false)) else RewardPanel.RECORD_FAILED)
	ad_offer(r.get("ad_offer", {}))
	if is_instance_valid(rewards) and _record != "":
		rewards.set_record(_record)


## 이번 판 보상: 번 골드 · 첫 클리어 보상 (결과를 적을 때 실제로 지갑에 들어가는 것과 같은 값)
func _add_rewards(summary: Dictionary) -> void:
	var list: Array[Dictionary] = [{ "title": T.t("result.gold"), "amount": int(summary.get("gold_earned", summary.get("gold", 0))) }]
	if int(summary.get("reward", 0)) > 0:
		list.append({ "title": T.t("reward.first_clear"), "amount": int(summary["reward"]) })
	rewards = RewardPanel.new(list)
	rewards.busy_changed.connect(_on_busy)
	_modal.content.add_child(rewards)
	if not _offer.is_empty():
		rewards.set_offer(_offer)
	if _record != "":
		rewards.set_record(_record)


## 광고 · 받기 요청 중에는 나가는 단추를 막는다 (받기 전에 장면이 바뀌지 않게)
func _on_busy(on: bool) -> void:
	for b: Button in _exits:
		if is_instance_valid(b):
			b.disabled = on


## 결과 창 아래 단추 한 줄: [다른 것(돌)] [주요(금)]. 글이 길면 글자를 줄여 한 줄에 (언어마다 단추 크기는 그대로)
func _add_exit_row(other_text: String, other: Signal, main_text: String, main: Signal) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", EXIT_GAP)
	_modal.content.add_child(row)
	_exits = []
	for pair: Array in [[other_text, other, false], [main_text, main, true]]:
		var b := HudModal.button(str(pair[0]), "", bool(pair[2]))
		Art.action(b,bool(pair[2]),Art.BLUE)
		var go: Signal = pair[1]
		b.pressed.connect(func() -> void: go.emit())
		row.add_child(b)
		_exits.append(b)
		var font := b.get_theme_font("font")
		var room := (Art.WIDTH - EXIT_GAP) * 0.5 - EXIT_TEXT_PAD-12.
		var picked: int = EXIT_FONTS[EXIT_FONTS.size() - 1]
		for size: int in EXIT_FONTS:
			if font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= room:
				picked = size
				break
		b.add_theme_font_size_override("font_size", picked)


func _raid_result() -> RaidResult:
	if _raid == null:
		_raid = RaidResult.new(_modal)
		_raid.ready_requested.connect(raid_ready_requested.emit)
	return _raid


func raid_receipt(receipt: Dictionary) -> void:
	_raid_result().settle(receipt)


## 무한 모드 결과: "긴 밤 · 고리 n" · 끝난 까닭 · 버틴 시간 · 처치 · 번 골드 · 신기록이면 금색 띠, 아니면 내 최고 · [다시] [로비]
func _endless_result(reason: String, summary: Dictionary) -> void:
	_modal.open_result(T.t("endless.result_title", [int(summary.get("ring", 1))]),Color("bd9bff"))
	_modal.content.add_child(HudKit.label(reason, 24))
	if bool(summary.get("new_record", false)):
		var record := HudKit.label(T.t("endless.new_record"), 30)
		record.add_theme_color_override("font_color", HudKit.GOLD_COLOR)
		_modal.content.add_child(record)
	elif float(summary.get("best_before", 0.0)) > 0.0:
		var best := HudKit.label(T.t("endless.best", [EndlessPlan.clock(float(summary["best_before"])), EndlessPlan.ring_at(float(summary["best_before"]))]), HudModal.MODAL_NOTE_FONT)
		best.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
		_modal.content.add_child(best)
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 12)
	stats.add_child(HudModal.stat(T.t("result.time"), EndlessPlan.clock(float(summary.get("survived_sec", 0.0)))))
	stats.add_child(HudModal.stat(T.t("result.kills"), str(summary.get("kills", 0))))
	_modal.content.add_child(stats)
	_add_rewards(summary)
	_add_exit_row(T.t("result.lobby"), _modal.lobby_requested, T.t("result.retry"), _modal.restart_requested)


## 보유 최고 기록 대신 이번 판의 별과 체력을 표시한다. 모두 얻었으면 마지막 별의 기준을 남긴다.
func _add_result_stars(summary: Dictionary) -> void:
	var stars := int(summary.get("stars", 1))
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", 4)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",18)
	group.add_child(row)
	for i: int in 3:
		var star := StarRow.new(0,RESULT_STAR+10. if i==1 else RESULT_STAR,1)
		row.add_child(star)
		if i<stars:
			var tw := star.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale()
			tw.tween_interval(.08+.135*i)
			tw.tween_callback(_ignite.bind(star))
	_modal.content.add_child(group)
	var thresholds: Array = GameDB.bal("story.star_circle", []).duplicate()
	if thresholds.is_empty() or not summary.has("circle_ratio"):
		return
	thresholds.sort()
	var index := clampi(stars - 1, 0, thresholds.size() - 1)
	## HUD와 같은 반올림을 쓰되, 기준에 못 미친 체력이 목표치에 도달해 보이지 않게 한다.
	var percent := roundi(float(summary["circle_ratio"]) * 100.0)
	var goal := ceili(float(thresholds[index]) * 100.0)
	if stars < index + 2:
		percent = mini(percent, goal - 1)
	var note := HudKit.label(T.t("result.star_goal", [percent, index + 2, goal]), HudModal.MODAL_NOTE_FONT)
	note.add_theme_color_override("font_color",Color("c3d3e6"))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	group.add_child(note)


static func _ignite(star: StarRow) -> void:
	star.set_stars(1)
	Art.glint(star,32.)
	star.pivot_offset = star.size*.5
	star.scale = Vector2.ONE*1.36
	var tween := star.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale()
	tween.tween_property(star,"scale",Vector2.ONE,.29).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 이야기 스테이지를 깬 결과: 다음 이야기 예고 · [다시 하기] + [이야기 계속](주요). 첫 클리어 보상은 보상 줄에 있다
func _add_story_result(summary: Dictionary) -> void:
	var next: Dictionary = GameDB.stages.get(str(summary.get("next", "")), {})
	if not next.is_empty():
		var next_id := str(next["id"])
		var story := PanelContainer.new()
		Art.mount(story,Color("7385ad"))
		_modal.content.add_child(story)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",14)
		story.add_child(row)
		var path := "res://art/story/ch_%s.jpg" % next.get("chapter","")
		if ResourceLoader.exists(path):
			var picture := TextureRect.new()
			picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			picture.custom_minimum_size = Vector2(86,70)
			picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			picture.texture = load(path)
			row.add_child(picture)
		var lines := VBoxContainer.new()
		lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lines.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(lines)
		var title := Art.label(T.t("result.next",[GameDB.stage_code(next_id),T.data("stage",next_id,"name",str(next["name"]))]),22,Art.GOLD)
		var teaser := Art.label(T.data("stage",next_id,"synopsis",str(next["synopsis"])),20,Color("c7d5e9"))
		for line: Label in [title,teaser]:
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			lines.add_child(line)
	_add_exit_row(T.t("result.retry"), _modal.restart_requested, T.t("result.continue"), _modal.lobby_requested)
