## 결과 창 (HudModal 안, Events.battle_ended 에서). 이유 한 줄 → 기록 세 칸(버틴 시간 · 처치 · 번 골드) → 다시 하기(주요) · 로비로.
## 이야기 스테이지를 깨면 별 · 첫 클리어 보상 · 다음 이야기 예고 · [이야기 계속]. 무한 모드는 고리 · 신기록 · 내 최고.
class_name HudResultSheet
extends RefCounted

const RESULT_STAR := 54.0

var _modal: HudModal


func _init(modal: HudModal) -> void:
	_modal = modal


func show(victory: bool, reason: String, summary: Dictionary) -> void:
	if str(summary.get("mode", "")) == EndlessPlan.MODE:
		_endless_result(reason, summary)
		return
	var stage_id := str(summary.get("stage", ""))
	var stage: Dictionary = GameDB.stages.get(stage_id, {})
	var story_win := victory and not stage.is_empty()
	_modal.open(T.t("result.clear", [GameDB.stage_code(stage_id)]) if story_win else ("승리!" if victory else "패배..."))
	if story_win:
		_add_result_stars(summary)
		var notice := HudKit.label(T.t("battle.stone_ready"), 22)
		notice.add_theme_color_override("font_color", Color("83f4e7"))
		_modal.content.add_child(notice)
	_modal.content.add_child(HudKit.label(T.data("stage", stage_id, "name", str(stage["name"])) if story_win else reason, 26))
	var t := int(summary.get("survived_sec", 0))
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 12)
	stats.add_child(HudModal.stat(T.t("result.time"), "%02d:%02d" % [t / 60, t % 60]))
	stats.add_child(HudModal.stat(T.t("result.kills"), str(summary.get("kills", 0))))
	stats.add_child(HudModal.stat(T.t("result.gold"), "%s G" % HudHeader.format_gold(int(summary.get("gold_earned", summary.get("gold", 0))))))
	_modal.content.add_child(stats)
	if story_win:
		_add_story_result(summary)
		return
	_modal.add_exit_buttons(true)


## 무한 모드 결과: "긴 밤 · 고리 n" · 끝난 까닭 · 버틴 시간 · 처치 · 번 골드 · 신기록이면 금색 띠, 아니면 내 최고 · [다시] [로비]
func _endless_result(reason: String, summary: Dictionary) -> void:
	_modal.open(T.t("endless.result_title", [int(summary.get("ring", 1))]))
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
	stats.add_child(HudModal.stat(T.t("result.gold"), "%s G" % HudHeader.format_gold(int(summary.get("gold_earned", summary.get("gold", 0))))))
	_modal.content.add_child(stats)
	_modal.add_exit_buttons(true)


## 보유 최고 기록 대신 이번 판의 별과 체력을 표시한다. 모두 얻었으면 마지막 별의 기준을 남긴다.
func _add_result_stars(summary: Dictionary) -> void:
	var stars := int(summary.get("stars", 1))
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", 4)
	group.add_child(StarRow.new(stars, RESULT_STAR))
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
	note.add_theme_color_override("font_color", UiTheme.ACCENT)
	group.add_child(note)


## 이야기 스테이지를 깬 결과: 첫 클리어 보상 · 다음 이야기 예고 · [이야기 계속](주요) + [다시 하기]
func _add_story_result(summary: Dictionary) -> void:
	if int(summary.get("reward", 0)) > 0:
		var reward := HudKit.label(T.t("result.first_reward", [HudHeader.format_gold(int(summary["reward"]))]), 24)
		reward.add_theme_color_override("font_color", HudKit.GOLD_COLOR)
		_modal.content.add_child(reward)
	var next: Dictionary = GameDB.stages.get(str(summary.get("next", "")), {})
	if not next.is_empty():
		var next_id := str(next["id"])
		var teaser := HudKit.label("%s\n%s" % [T.t("result.next", [GameDB.stage_code(next_id), T.data("stage", next_id, "name", str(next["name"]))]),
				T.data("stage", next_id, "synopsis", str(next["synopsis"]))], 22)
		teaser.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		teaser.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
		_modal.content.add_child(teaser)
	var go := HudModal.button(T.t("result.continue"), "home", true)
	go.pressed.connect(func() -> void: _modal.lobby_requested.emit())
	_modal.content.add_child(go)
	var again := HudModal.button(T.t("result.retry"), "retry")
	again.pressed.connect(func() -> void: _modal.restart_requested.emit())
	_modal.content.add_child(again)
