## 결과 창 (HudModal 안, Events.battle_ended 에서). 이유 한 줄 → 기록 두 칸(버틴 시간 · 처치) → 이번 판 보상(HudRewardPanel: 하나씩 · 숫자 올라감 ·
## 광고 보고 2배 / 잭팟 3배) → [로비로] [다시 하기(주요)] 한 줄. 광고 보상 제안은 결과 기록이 끝나면 ad_offer 로 온다 (docs/ADS.md).
## 이야기 스테이지를 깨면 별 · 첫 클리어 보상(보상 줄) · 다음 이야기 예고 · [다시 하기] [이야기 계속(주요)]. 무한 모드는 고리 · 신기록 · 내 최고.
## 왼쪽에 용사의 큰 그림(result_portrait.gd): 세로는 맨 위에 그림과 별 · 기록이 나란히, 그 아래 보상. 가로는 이야기를 깨면 별 · 기록 · 다음 이야기 | 보상 두 칸, 나머지는 한 칸.
class_name HudResultSheet
extends RefCounted

signal raid_ready_requested

const Art := preload("res://game/ui/gilt_frame.gd")
const RaidResult := preload("res://game/ui/hud/hud_raid_result.gd")
const RewardPanel := preload("res://game/ui/hud/hud_reward_panel.gd")
const Plate := preload("res://game/ui/gilt_plate.gd")
const Portrait := preload("res://game/ui/hud/result_portrait.gd")
const RESULT_STAR := 54.0
const EXIT_GAP := 14
## 나가는 단추의 글 크기: 가장 크게 · 그림을 둘 수 있는 가장 작은 크기 · 가장 작게
const EXIT_FONTS: Array[int] = [32, 26, 20]
const WIDE_EXITS := 800.0
## 다음 이야기 그림의 크기 · 챕터 지도 폭에서 오려 낼 만큼
const PLACE_BOX := Vector2(116, 84)
const PLACE_SPAN := 0.34

## 지금 결과 창의 보상 묶음 (없거나 이미 닫힌 창이면 null — is_instance_valid 로 본다)
var rewards: RewardPanel
## 출전한 용사 (Hud 가 Events.hero_spawned 에서 넣는다): 가로 결과 창의 큰 그림
var hero := ""
var _modal: HudModal
var _raid: RaidResult
var _offer := {}
var _record := ""
var _exits: Array[Button] = []
## 결과 창의 두 칸 (HudModal.sides)
var _sides: Array[VBoxContainer] = []


func _init(modal: HudModal) -> void:
	_modal = modal


func show(victory: bool, reason: String, summary: Dictionary) -> void:
	rewards = null
	_exits = []
	if str(summary.get("mode", "")) == "boss":
		_raid_result().show(victory, summary, hero)
		return
	if str(summary.get("mode", "")) == EndlessPlan.MODE:
		_endless_result(reason, summary)
		return
	var stage_id := str(summary.get("stage", ""))
	var stage: Dictionary = GameDB.stages.get(stage_id, {})
	var story_win := victory and not stage.is_empty()
	var heading := T.t("result.clear",[GameDB.stage_code(stage_id)]) if story_win else T.t("result.victory" if victory else "result.defeat")
	var accent := Color("75ffdf") if victory else Art.CORAL
	_open(heading,accent,victory,story_win)
	if story_win:
		_add_result_stars(summary)
	var place := T.data("stage",stage_id,"name",str(stage.get("name","")))
	var status := Art.label(Guide.keep(_break(place+"  ·  "+reason) if story_win else reason),25,accent)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sides[0].add_child(status)
	var t := int(summary.get("finish_sec", summary.get("survived_sec", 0)))
	_add_stats("%02d:%02d" % [t / 60, t % 60], summary)
	_add_rewards(summary)
	if story_win:
		_add_story_result(summary)
		return
	if summary.has("advice"):
		_modal.foot.add_child(DefeatCoach.row(summary["advice"]))
	_add_exit_row(["result.lobby", _modal.lobby_requested, "home"], ["result.retry", _modal.restart_requested, "retry"])


## 기록 두 칸: 버틴 시간 · 처치
func _add_stats(clock: String, summary: Dictionary) -> void:
	_sides[0].add_child(Plate.tiles(_sides[0].custom_minimum_size.x if _is_tall() else _column(), [
		{ "icon": "time", "title": T.t("result.time"), "value": clock },
		{ "icon": "kills", "title": T.t("result.kills"), "value": str(summary.get("kills", 0)) },
	], _is_tall()))


## 세로 화면에서 그림 옆의 좁은 칸에 쓰는 중인지
func _is_tall() -> bool:
	return not _modal.is_wide() and _sides[0] != _sides[1]


## 좁은 칸에서는 가운뎃점 자리에서 줄을 바꾼다
func _break(text: String) -> String:
	return text.replace("  ·  ", "\n") if _is_tall() else text


## 지금 칸 하나의 폭
func _column() -> float:
	return _sides[1].custom_minimum_size.x if _modal.is_wide() else float(Art.WIDTH)


## 결과 창을 열고 칸을 만든다. 짧은 왼쪽 칸은 보상 높이에 맞춰 가운데로
func _open(heading: String, accent: Color, won: bool, pair := false) -> void:
	_modal.open_result(heading, accent)
	_sides = _modal.staged(Portrait.new(hero, won, accent), pair) if hero != "" else _modal.sides(Art.WIDTH, Art.WIDTH)
	if _modal.is_wide():
		_sides[0].alignment = BoxContainer.ALIGNMENT_CENTER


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
	rewards = RewardPanel.new(list, _column())
	rewards.busy_changed.connect(_on_busy)
	_sides[1].add_child(rewards)
	if not _offer.is_empty():
		rewards.set_offer(_offer)
	if _record != "":
		rewards.set_record(_record)


## 광고 · 받기 요청 중에는 나가는 단추를 막는다 (받기 전에 장면이 바뀌지 않게)
func _on_busy(on: bool) -> void:
	for b: Button in _exits:
		if is_instance_valid(b):
			b.disabled = on


## 결과 창 아래 단추 한 줄: [다른 것(남색)] [주요(금)]. 하나 = [글 키, 신호, 그림]. 글 크기는 둘이 같게, 언어마다 단추 크기는 그대로
func _add_exit_row(other: Array, main: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", EXIT_GAP)
	if _modal.is_wide() and _sides[0] != _sides[1]:
		row.custom_minimum_size.x = WIDE_EXITS
		row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_modal.foot.add_child(row)
	_exits = []
	for item: Array in [other, main]:
		var b := Plate.key(T.t(str(item[0])), item == main, str(item[2]))
		var go: Signal = item[1]
		b.pressed.connect(func() -> void: go.emit())
		row.add_child(b)
		_exits.append(b)
	var last := _exits[1]
	last.resized.connect(func() -> void: Plate.even(_exits, EXIT_FONTS[0], EXIT_FONTS[1], EXIT_FONTS[2]))


func _raid_result() -> RaidResult:
	if _raid == null:
		_raid = RaidResult.new(_modal)
		_raid.ready_requested.connect(raid_ready_requested.emit)
	return _raid


func raid_receipt(receipt: Dictionary) -> void:
	_raid_result().settle(receipt)


## 무한 모드 결과: "긴 밤 · 고리 n" · 끝난 까닭 · 버틴 시간 · 처치 · 번 골드 · 신기록이면 금색 띠, 아니면 내 최고 · [다시] [로비]
func _endless_result(reason: String, summary: Dictionary) -> void:
	_open(T.t("endless.result_title", [int(summary.get("ring", 1))]),Color("bd9bff"),bool(summary.get("new_record", false)))
	var why := HudKit.label(Guide.keep(reason), 24)
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sides[0].add_child(why)
	if bool(summary.get("new_record", false)):
		var record := HudKit.label(T.t("endless.new_record"), 30)
		record.add_theme_color_override("font_color", HudKit.GOLD_COLOR)
		_sides[0].add_child(record)
	elif float(summary.get("best_before", 0.0)) > 0.0:
		var best := HudKit.label(T.t("endless.best", [EndlessPlan.clock(float(summary["best_before"])), EndlessPlan.ring_at(float(summary["best_before"]))]), HudModal.MODAL_NOTE_FONT)
		best.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
		_sides[0].add_child(best)
	if int(summary.get("rifts_sealed", 0)) + int(summary.get("rifts_missed", 0)) > 0:
		var rifts := HudKit.label(T.t("night.result", [int(summary["rifts_sealed"]), int(summary["rifts_missed"])]), HudModal.MODAL_NOTE_FONT)
		rifts.add_theme_color_override("font_color", Color("cdb6ff"))
		_sides[0].add_child(rifts)
	_add_stats(EndlessPlan.clock(float(summary.get("survived_sec", 0.0))), summary)
	_add_rewards(summary)
	_add_exit_row(["result.lobby", _modal.lobby_requested, "home"], ["result.retry", _modal.restart_requested, "retry"])


## 보유 최고 기록 대신 이번 판의 별과 체력을 표시한다. 모두 얻었으면 마지막 별의 기준을 남긴다.
func _add_result_stars(summary: Dictionary) -> void:
	var stars := int(summary.get("stars", 1))
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", 16 if _modal.is_wide() else 10)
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
	_sides[0].add_child(group)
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
	var note := HudKit.label(_break(T.t("result.star_goal", [percent, index + 2, goal])), HudModal.MODAL_NOTE_FONT)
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
		var story := Plate.board("stat", Vector2(18, 14))
		_sides[1 if _is_tall() else 0].add_child(story)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",14)
		story.add_child(row)
		var path := "res://art/story/ch_%s.jpg" % next.get("chapter","")
		if ResourceLoader.exists(path):
			row.add_child(_place(load(path) as Texture2D, next))
		var lines := VBoxContainer.new()
		lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lines.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(lines)
		var title := Art.label(T.t("result.next",[GameDB.stage_code(next_id),T.data("stage",next_id,"name",str(next["name"]))]),22,Art.GOLD)
		var teaser := Art.label(Guide.keep(T.data("stage",next_id,"synopsis",str(next["synopsis"]))),20,Color("c7d5e9"))
		for line: Label in [title,teaser]:
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			lines.add_child(line)
	_add_exit_row(["result.retry", _modal.restart_requested, "retry"], ["result.continue", _modal.lobby_requested, "play"])


## 다음 이야기의 그림: 챕터 지도에서 그 자리만 오려 금테를 두른다
static func _place(map: Texture2D, stage: Dictionary) -> TextureRect:
	var span := map.get_size().x * PLACE_SPAN
	var box := Vector2(span, span * PLACE_BOX.y / PLACE_BOX.x)
	var at := Vector2(float(stage.get("x", 0.5)), float(stage.get("y", 0.5))) * map.get_size() - box * Vector2(0.5, 0.62)
	var tile := AtlasTexture.new()
	tile.atlas = map
	tile.region = Rect2(at.clamp(Vector2.ZERO, map.get_size() - box).round(), box)
	var view := Plate.picture(tile, PLACE_BOX)
	view.draw.connect(func() -> void:
		view.draw_rect(Rect2(Vector2.ZERO, view.size), Plate.BROWN, false, 6.0)
		view.draw_rect(Rect2(Vector2.ZERO, view.size), Art.GOLD, false, 2.5))
	return view
