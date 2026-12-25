## 이야기가 스테이지마다 나아가는가 (tale.<id>.scene · after · diary): 판마다 다른 글 · 깨면 뒷이야기 · 읽던 탭을 그대로 · 언어 4개가 칸에 들어감
extends RefCounted


func run(check: Callable, host: Node) -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	var stars := {}
	for id: String in GameDB.stage_ids():
		stars[id] = 3
	Profile.data["story"] = { "stars": stars, "chests": {}, "stage": "forest_1" }
	var page := BattlePage.new()
	page.size = Vector2(720, 1040)
	host.add_child(page)
	await host.get_tree().process_frame
	for section: int in [1, 2]:
		page._change_section(section)
		var seen := {}
		for id: String in GameDB.stage_ids():
			page.select_stage(id)
			seen[page._card.synopsis] = id
		check.call(page._section == section and seen.size() == GameDB.stage_ids().size(),
				"이야기: 탭 %d 의 글이 스테이지마다 다르고, 스테이지를 바꿔도 읽던 탭 그대로 (%d가지)" % [section, seen.size()])
	page._change_section(1)
	page.select_stage("forest_3")
	var after := page._card.synopsis
	check.call(page._stage_note.text.contains("1-4"), "이야기: 깬 판은 다음 이야기의 번호를 알려 줌 (%s)" % page._stage_note.text)
	stars.erase("forest_3")
	page.show_chapter("forest")
	page.select_stage("forest_3")
	check.call(page._card.synopsis != after and page._stage_note.text == T.t("story.scene_open"), "이야기: 깨기 전에는 앞 장면")
	page.queue_free()
	Profile.data = saved
	var heroes := {}
	var gaps: Array[String] = []
	for id: String in GameDB.stage_ids():
		heroes[str(GameDB.stages[id]["hero"])] = true
		for part: String in ["scene", "after", "diary"]:
			var key := "tale.%s.%s" % [id, part]
			if T.t(key) == key or (part != "diary" and T.t(key).count("|") != 1):
				gaps.append(key)
	check.call(gaps.is_empty(), "이야기: 모든 스테이지에 앞 · 뒤 장면(두 줄)과 용사 이야기가 있음 %s" % [gaps])
	check.call(heroes.size() == GameDB.classes.size(), "이야기: 용사 모두가 한 번은 주인공 (%d / %d)" % [heroes.size(), GameDB.classes.size()])
