## 숲의 마지막 전투부터 얼어붙은 고개를 넘어갈 때 저장·출전·보상을 함께 확인한다.
extends RefCounted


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
		check.call(ordered and golems.size() == 1 and golems[0].once and golems[0].start < golems[0].end
				and golems[0].start == GameDB.bal("pass_golem_sec." + id, 0) and header.stage_id == id
				and header.story_waves == schedule and GameDB.waves == base, "2장 %s: 서리 골렘 1회·다음 적 예고와 관문 시간표 일치" % id)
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
	page.show_chapter("castle")
	check.call(Profile.current_stage() == "pass_10" and GameDB.next_stage("pass_10") == "" and not Profile.chapter_open("castle")
			and page.start_button.disabled and page.prepare_stage() == "" and Profile.current_stage() == "pass_10",
			"2장: 2-10 뒤 잿빛 성은 예고만 보이고 출전 선택은 2-10에 유지")
	page.queue_free()
	Profile.data = saved
	Profile.save_now()
	await root.get_tree().process_frame


func _forest(check: Callable, header: HudHeader, base: Array) -> void:
	var actors := {}
	for stage: String in GameDB.stage_ids("forest"):
		var waves := header.use_stage(stage)
		var ids := GameDB.wave_ids(stage)
		var valid: bool = waves.size()==base.size() and GameDB.stages[stage].threat in ids
		var bosses := 0
		for k: int in waves.size():
			var wave: Dictionary = waves[k]
			var spec := GameDB.get_monster(wave.monster)
			var old := GameDB.get_monster(base[k].monster)
			bosses += int(spec.get("is_boss",false))
			valid = valid and wave.monster in ids and spec.gold==old.gold and spec.target==old.target
			valid = valid and spec.get("is_boss",false)==old.get("is_boss",false) and spec.get("is_elite",false)==old.get("is_elite",false)
			valid = valid and wave.start==base[k].start and wave.count==base[k].count and wave.interval==base[k].interval
			actors[wave.monster] = true
		check.call(valid and bosses==1 and GameDB.waves==base and header.story_waves==waves,
				"1장 %s 마물 교대 후 전투·예고·대표종 일치, 시간·처치 보상·보스 한 자리 유지" % stage)
	check.call(actors.size()==10 and GameDB.wave_ids("forest_1")==GameDB.wave_ids(""),"1장 숲의 열 종과 입문 전장 구성")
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
					pages[tex.atlas.resource_path] = true
			ok = ok and cells.size()==6 and frames.has_animation("load_"+dir) and frames.has_animation("attack_"+dir)
		check.call(ok,"숲 마물 %s 보행 여섯 자세와 준비·타격" % id)
	check.call(pages.size()==actors.size(),"숲 마물 간 시트 공유 없음")
