## 메모리 누수: 화면을 열고 닫기를 되풀이해도 남는 노드 · 늘어나는 객체가 없는가. 무엇이 새는지 이름까지 찾는 도구 = tools/verify/leak_hunt
extends "res://tests/suite.gd"

## 앞의 바퀴는 캐시(그림 · 글꼴 · 셰이더)가 차는 몫이라 재지 않는다
const WARM := 2
const ROUNDS := 3
## 한 바퀴에 이보다 많이 늘면 샌다 (소리 · 시계처럼 스스로 도는 것의 흔들림)
const SLACK := 2.0


func test_lobby_leaves_nothing() -> void:
	open_fresh_profile()
	await _repeat("로비 (탭 모두)", func() -> void:
		var lobby := _lobby("battle")
		await pass_time(0.1)
		for tab: String in ["character", "tower", "weapon", "gacha", "battle"]:
			lobby.select_tab(tab, false)
			await pass_time(0.05)
		lobby.queue_free())


func test_battle_leaves_nothing() -> void:
	open_fresh_profile()
	await _repeat("전투", func() -> void:
		var battle := (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
		battle.enter({ "class_id": "bellkeeper", "stage_id": "forest_3" })
		add_child(battle)
		await pass_time(0.3)
		battle.queue_free())


func test_summon_leaves_nothing() -> void:
	open_fresh_profile()
	Profile.data["wallet"]["gems"] = 900000
	await _repeat("소환 연출", func() -> void:
		var lobby := _lobby("gacha")
		await pass_time(0.1)
		check(lobby._gacha_page.pull(10), "소환 연출: 열 번 뽑는다")
		await pass_time(1.0)
		lobby.queue_free())


func _lobby(tab: String) -> Lobby:
	var lobby := (load(Routes.LOBBY) as PackedScene).instantiate() as Lobby
	lobby.enter({ "tab": tab })
	add_child(lobby)
	return lobby


func _repeat(title: String, act: Callable) -> void:
	var objects := 0.0
	var orphans := 0.0
	for i: int in WARM + ROUNDS:
		await act.call()
		await pass_time(0.15)
		if i == WARM - 1:
			objects = Performance.get_monitor(Performance.OBJECT_COUNT)
			orphans = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var grown := (Performance.get_monitor(Performance.OBJECT_COUNT) - objects) / ROUNDS
	var left := (Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) - orphans) / ROUNDS
	check(left < 1.0, "%s: 닫은 뒤 남는 노드 없음 (한 바퀴에 %.1f개)" % [title, left])
	check(grown <= SLACK, "%s: 객체가 쌓이지 않음 (한 바퀴에 %+.1f개)" % [title, grown])
