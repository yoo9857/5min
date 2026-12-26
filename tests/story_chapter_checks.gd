## 숲의 마지막 전투부터 얼어붙은 고개를 넘어갈 때 저장·출전·보상을 함께 확인한다.
extends RefCounted

static var BALANCE_RULES: Dictionary = JsonIO.read("res://tests/balance_targets.json")["data"]["rules"]


func run(check: Callable, root: Node) -> void:
	var ids := GameDB.stage_ids("pass")
	var expected: Array[String] = []
	for i: int in range(1, 11):
		expected.append("pass_%d" % i)
	check.call(ids == expected and GameDB.next_stage("forest_10") == "pass_1" and GameDB.stage_code("pass_10") == "2-10",
			"2장: 숲의 주인에서 2-1부터 2-10까지 순서대로 연결")
	if ids != expected:
		return
	var header := HudHeader.new()
	var base := GameDB.waves.duplicate(true)
	_forest(check,header,base)
	for id: String in ids:
		var schedule := header.use_stage(id)
		var ordered := true
		for i: int in range(1,schedule.size()):
			ordered = ordered and schedule[i-1].start <= schedule[i].start
		var golems := schedule.filter(func(row: Dictionary) -> bool: return row.monster == "golem_boss")
		check.call(ordered and golems.size() == _boss_due(id) and golems.all(func(row: Dictionary) -> bool: return row.once and row.start < row.end)
				and header.stage_id == id
				and header.story_waves == schedule and GameDB.waves == base, "2장 %s: 서리 골렘 %d회·다음 적 예고와 관문 시간표 일치" % [id, _boss_due(id)])
	_boss_arrives(check, GameDB.stage_ids("forest") + ids)
	var saved := Profile.data.duplicate(true)
	var stars := {}
	for id: String in GameDB.stage_ids("forest"):
		if id != "forest_10":
			stars[id] = 3
	Profile.data["story"] = { "stars": stars, "stage": "forest_10" }
	Profile.data["paid"] = []
	var local := LocalBackend.new()
	var summary := { "survived_sec": 300, "circle_ratio": 1.0, "gold_earned": 17 }
	var coins := Profile.currency("coins")
	var plays := Profile.stat("plays")
	var locked := {}
	local.report_battle("pass_1", true, summary, func(r: Dictionary) -> void: locked.merge(r))
	check.call(locked.get("error") == Backend.ERR_LOCKED and not Profile.chapter_open("pass") and not Profile.select_stage("pass_1")
			and Profile.stage_stars("pass_1") == 0 and Profile.currency("coins") == coins and Profile.stat("plays") == plays,
			"2장: 1-10을 깨기 전에는 선택과 정산이 막히고 별·코인·통계도 그대로")
	var finish := Profile.record_stage("forest_10", true, 1)
	check.call(finish["next"] == "pass_1" and Profile.current_stage() == "pass_1" and Profile.chapter_open("pass")
			and not Profile.stage_open("pass_2") and Profile.claim_chest("pass", 0) == 0,
			"2장: 1-10을 별 하나로 깨면 2-1만 열리고 1장 별로 2장 상자를 열 수 없음")
	var page := BattlePage.new()
	page.size = Vector2(720, 1100)
	root.add_child(page)
	await root.get_tree().process_frame
	page.celebrate("forest_10")
	page.stage_map.finish_celebration()
	check.call(page.chapter_id == "pass" and page.stage_id == "pass_1" and not page.start_button.disabled,
			"2장: 1-10을 깬 연출이 끝나면 2-1로 출전 가능")
	Profile.select_stage("forest_10")
	page.show_chapter("pass")
	check.call(page.prepare_stage() == "pass_1" and Profile.current_stage() == "pass_1",
			"2장: 이전 저장에 1-10을 골라 둔 경우에도 새 장의 출전 단추로 2-1 선택")
	coins = Profile.currency("coins")
	var first := {}
	var replay := {}
	local.report_battle("pass_1", true, summary, func(r: Dictionary) -> void: first.merge(r))
	local.report_battle("pass_1", true, summary, func(r: Dictionary) -> void: replay.merge(r))
	var reward := int(GameDB.stages["pass_1"]["reward"])
	check.call(first.get("reward") == reward and replay.get("reward") == 0 and first.get("next") == "pass_2" and replay.get("next") == ""
			and Profile.currency("coins") == coins + reward + 34 and Profile.current_stage() == "pass_2",
			"2장: 2-1 재도전은 전투 코인만 주고 첫 클리어 보상은 한 번만 지급")
	for id: String in ids.slice(1):
		Profile.record_stage(id, true, 3)
	check.call(Profile.total_stars("pass") == 30 and Profile.claim_chest("pass", 0) > 0 and Profile.claim_chest("pass", 0) == 0
			and not Profile.chest_claimed("forest", 0), "2장: 별 30개와 상자 수령 기록은 1장과 별개")
	check.call(GameDB.next_stage("pass_10") == "isle_1" and Profile.chapter_open("isle") and Profile.stage_open("isle_1") and not Profile.stage_open("isle_2"),
			"3장: 2-10 을 깨면 물길 섬마을의 첫 판이 열린다")
	var isle: Array[String] = GameDB.stage_ids("isle")
	var early := {}
	local.report_battle(isle[-1], true, summary, func(r: Dictionary) -> void: early.merge(r))
	check.call(early.get("error") == "locked" and Profile.total_stars("isle") == 0, "3장: 열리지 않은 3-10 의 승리는 기록하지 않는다 %s" % str(early))
	var wrong: Array[String] = []
	for at: int in isle.size():
		var won := {}
		local.report_battle(isle[at], true, summary, func(r: Dictionary) -> void: won.merge(r))
		if won.get("reward") != int(GameDB.stages[isle[at]]["reward"]) or won.get("next") != (isle[at + 1] if at + 1 < isle.size() else "") or won.get("stars") != 3:
			wrong.append("%s %s" % [isle[at], won])
	check.call(isle.size() == 10 and wrong.is_empty() and Profile.total_stars("isle") == 30 and Profile.claim_chest("isle", 2) > 0,
			"3장: 3-1 부터 3-10 까지 이길 때마다 첫 보상 · 별 · 다음 판이 이어지고 별 상자가 열린다 %s" % str(wrong))
	var chosen := Profile.current_stage()
	page.show_chapter("castle")
	check.call(GameDB.next_stage(GameDB.stage_ids("isle").back()) == "" and not Profile.chapter_open("castle")
			and page.start_button.disabled and page.prepare_stage() == "" and Profile.current_stage() == chosen,
			"4장: 스테이지가 없는 잿빛 성은 예고만 보이고 출전 선택은 그대로")
	page.queue_free()
	Profile.data = saved
	Profile.save_now()
	await root.get_tree().process_frame


func _forest(check: Callable, header: HudHeader, base: Array) -> void:
	var actors := {}
	for stage: String in GameDB.stage_ids("forest"):
		var waves := header.use_stage(stage)
		var ids := GameDB.wave_ids(stage)
		var valid: bool = GameDB.stages[stage].threat in ids and waves[0].start == 0.0
		var bosses := 0
		for wave: Dictionary in waves:
			bosses += int(GameDB.get_monster(wave.monster).get("is_boss", false))
			valid = valid and wave.monster in ids and wave.stage == stage
			actors[wave.monster] = true
		check.call(valid and bosses==_boss_due(stage) and GameDB.waves==base and header.story_waves==waves,
				"1장 %s: 자기 시간표의 전투·예고·대표종 일치, 보스 한 자리" % stage)
	check.call(actors.size()==10 and GameDB.wave_ids("forest_1").size() < GameDB.wave_ids("forest_10").size(),"1장: 숲의 열 종이 모두 나오고 첫 전장은 마지막보다 종이 적다")
	var pages := {}
	for id: String in actors:
		var frames: SpriteFrames = SpriteVisual.frames_of(id).frames
		var ok := Monster.FOREST_MOTION.PROFILES.has(id) and T.has("monster."+id+".name")
		for dir: String in ["side","down","up"]:
			var cells := {}
			for i: int in 6:
				var tex := frames.get_frame_texture("walk_"+dir,i) as AtlasTexture
				if tex!=null and tex.atlas!=null:
					cells[tex.region] = true
					pages[tex.atlas.resource_path.get_base_dir()] = true
			ok = ok and cells.size()==6 and frames.has_animation("load_"+dir) and frames.has_animation("attack_"+dir)
		check.call(ok,"숲 마물 %s 보행 여섯 자세와 준비·타격" % id)
	check.call(pages.size()==actors.size(),"숲 마물 간 시트 공유 없음")


## 보스는 first_boss 번째 스테이지부터 한 판에 하나 (docs/BALANCE.md 「보스 배치」)
func _boss_due(id: String) -> int:
	return int(int(GameDB.stages[id].order) >= int(BALANCE_RULES.first_boss))


## 이야기 보스는 5분이 끝나기 전에 수호석까지 온다. 처음 만나는 보스는 더 일찍 와서 맞붙을 틈을 준다 (2026-12-23 까지 1장 보스는 4:00 에 나서 80 ~ 157칸을 걷다가 판이 끝났다).
## 길이 ÷ 걷는 빠르기로 어림한다. 실제 첫 타격 시각은 tools/verify/boss_march.tscn
func _boss_arrives(check: Callable, ids: Array[String]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var late: Array[String] = []
	for id: String in ids:
		var layout := GameDB.layout_for_stage(id, true)
		var bosses := GameDB.stage_waves(id).filter(func(row: Dictionary) -> bool: return GameDB.monsters[row.monster].get("is_boss", false))
		if bosses.size() != _boss_due(id):
			late.append("%s 보스 %d" % [id, bosses.size()])
		if bosses.is_empty():
			continue
		var row: Dictionary = bosses[0]
		for trial: int in 12:
			var path := layout.march(str(row.gate), rng, rng.randf_range(-0.9, 0.9), bool(row.get("main_road", false)))
			var length := 0.0
			for i: int in range(1, path.size()):
				length += path[i].distance_to(path[i - 1])
			var hit := float(row.start) + length / float(GameDB.monsters[row.monster].move_speed)
			var early := int(GameDB.stages[id].order) == int(BALANCE_RULES.first_boss)
			if hit < (235.0 if early else 262.0) or hit > (265.0 if early else 292.0):
				late.append("%s %.0f초" % [id, hit])
				break
	check.call(late.is_empty(), "이야기 보스 %d판: 5분이 끝나기 전에 수호석에 닿음 %s" % [ids.size(), late])
