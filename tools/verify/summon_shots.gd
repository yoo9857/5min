## 소환 연출을 고비마다 찍는다: 봉인된 별 → 사슬 셋 → 암전 → 균열 → 터짐 → 카드 → 떠는 카드 → 봉인 → 그림자 → 정체 → 결과. 화면이 필요하므로 --headless 없이:
##   godot --path . res://tools/verify/summon_shots.tscn -- [wide] [lang=ko] [size=1680x720]     (가로: --resolution 1280x720 를 같이)
## 결과: evidence/summon_<시각>_<tall|wide>/ 번호 순서의 PNG + summary.json (그래픽 칩 시간 · 그리기 호출). 글자나 카드가 화면 밖이면 종료 코드로 알린다.
extends Node

const TEN := [["swordsman", "rare"], ["knight", "rare"], ["mage", "epic"], ["lancer", "rare"], ["priest", "rare"],
		["pyromancer", "legend"], ["berserker", "rare"], ["druid", "rare"], ["knight", "rare"], ["lancer", "rare"]]

var _dir := ""
var _shots: Array[String] = []
var _issues: Array[String] = []
var _slow: Array[float] = []
var _calls := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var wide := args.has("wide")
	var language := "ko"
	var window := Vector2i.ZERO
	for arg: String in args:
		if arg.begins_with("lang="):
			language = arg.trim_prefix("lang=")
		elif arg.begins_with("size="):
			var wh := arg.trim_prefix("size=").split("x")
			window = Vector2i(int(wh[0]), int(wh[1]))
	_dir = "res://evidence/summon_%s_%s/" % [Time.get_datetime_string_from_system().replace(":", "").replace("T", "_"), "wide" if wide else "tall"]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	Profile.open("user://verify_summon_%s_%s.json" % [language, wide])
	Profile.data["gacha"] = { "owned": {}, "pity": {}, "free": {} }
	Profile.data["wallet"] = { "coins": 99999, "gems": 99999 }
	Profile.set_setting("language", language)
	Gacha.date_override = "2026-12-15"
	ScreenMode.apply(wide)
	if window != Vector2i.ZERO:
		DisplayServer.window_set_size(window)
	await get_tree().create_timer(0.3).timeout
	var room := ColorRect.new()
	room.theme = UiTheme.get_theme()
	add_child(room)
	room.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var reveal := GachaReveal.new()
	room.add_child(reveal)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	await _ten(reveal)
	await _solo(reveal, "character", "mage", "epic")
	await _solo(reveal, "weapon", "rage_axe", "epic")
	await _solo(reveal, "part", "base_crystal", "epic")
	await _solo(reveal, "weapon", "dawn_saber", "legend")
	await _solo(reveal, "part", "base_oak", "rare")
	reveal.queue_free()
	_slow.sort()
	var result := { "shots": _shots.size(), "issues": _issues, "gpu_ms_middle": snappedf(_slow[_slow.size() >> 1], 0.01), "gpu_ms_top_5pct": snappedf(_slow[floori(_slow.size() * 0.95)], 0.01), "draw_calls_most": _calls }
	JsonIO.write(_dir + "summary.json", result, false)
	print("summon: ", ProjectSettings.globalize_path(_dir), " ", JSON.stringify(result))
	get_tree().quit(_issues.size())


func _item(id: String, rarity: String, fresh := true) -> Dictionary:
	return { "item": id, "rarity": rarity, "new": fresh, "count": 1 if fresh else 2, "pickup": rarity == "epic" }


func _ten(reveal: GachaReveal) -> void:
	var items: Array[Dictionary] = []
	var seen := {}
	for row: Array in TEN:
		items.append(_item(row[0], row[1], not seen.has(row[0])))
		seen[row[0]] = true
	reveal.play("character", items)
	await get_tree().create_timer(0.7).timeout
	await _snap(reveal, "01_wait")
	reveal.open()
	var plan := reveal.plan
	for i: int in 3:
		await _to(reveal, plan.strikes[i] + 0.10)
		await _snap(reveal, "0%d_strike_%d" % [2 + i, i + 1])
	await _to(reveal, plan.hush_at + 0.4)
	await _snap(reveal, "05_hush")
	await _to(reveal, plan.burst_at - 0.08)
	await _snap(reveal, "06_crack")
	await _to(reveal, plan.burst_at + 0.12)
	await _snap(reveal, "07_burst")
	await _to(reveal, plan.deal_at + 0.45)
	await _snap(reveal, "08_deal")
	await _to(reveal, plan.gather_at - 0.1)
	await _snap(reveal, "09_flipped")
	await _to(reveal, plan.gather_at + 0.75)
	await _snap(reveal, "10_gather")
	await _focus(reveal, 2, "11_epic")
	await _focus(reveal, 5, "12_legend")
	await _to(reveal, plan.done_at + 0.6)
	await _snap(reveal, "13_result")
	reveal.close()


func _focus(reveal: GachaReveal, i: int, label: String) -> void:
	var plan := reveal.plan
	var start := plan.reveal_at[i] - plan.seals[i]
	if plan.double_seal(i, true):
		await _to(reveal, start + plan.seals[i] * 0.33)
		await _snap(reveal, label + "_a_shake")
		await _to(reveal, start + plan.seals[i] * 0.5)
		await _snap(reveal, label + "_b_dark")
	await _to(reveal, start + plan.seals[i] * 0.84)
	await _snap(reveal, label + "_c_open")
	await _to(reveal, plan.reveal_at[i] + 0.12)
	await _snap(reveal, label + "_c_torn")
	await _to(reveal, plan.reveal_at[i] + plan.teases[i] * 0.8)
	await _snap(reveal, label + "_d_shadow")
	await _to(reveal, plan.reveal_at[i] + plan.teases[i])
	await _snap(reveal, label + "_d_snap")
	await _to(reveal, plan.reveal_at[i] + plan.teases[i] + 0.15)
	await _snap(reveal, label + "_e_arrive")
	await _to(reveal, plan.reveal_at[i] + plan.teases[i] + 0.28)
	await _snap(reveal, label + "_e_face")
	await _to(reveal, plan.reveal_at[i] + plan.teases[i] + 1.35)
	await _snap(reveal, label + "_f_name")


func _solo(reveal: GachaReveal, pool: String, id: String, rarity: String) -> void:
	reveal.play(pool, [_item(id, rarity)] as Array[Dictionary])
	reveal.open()
	if reveal.plan.seals[0] > 0.0:
		await _focus(reveal, 0, "20_%s_%s" % [pool, rarity])
	await _to(reveal, reveal.plan.done_at + 0.6)
	await _snap(reveal, "20_%s_%s_done" % [pool, rarity])
	reveal.close()


func _to(reveal: GachaReveal, at: float) -> void:
	while reveal.is_playing() and reveal._t < at:
		await get_tree().process_frame
		_slow.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
		_calls = maxi(_calls, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))


func _snap(reveal: GachaReveal, label: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir + label + ".png")
	_shots.append(label)
	var view := get_viewport().get_visible_rect()
	for i: int in reveal.item_count():
		if reveal.is_done() and not view.encloses(reveal._slot(i)):
			_issues.append("%s: %d번 카드가 화면 밖" % [label, i])
	for button: Button in [reveal.skip_button, reveal.ok_button, reveal.again_button]:
		if reveal.scale == Vector2.ONE and button.is_visible_in_tree() and not view.grow(1.0).encloses(button.get_global_rect()):
			_issues.append("%s: 단추가 화면 밖" % label)
