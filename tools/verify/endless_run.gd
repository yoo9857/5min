## 무한 모드 「긴 밤」 실제 한 판을 빨리 감아(time_scale) 찍는다 → evidence/endless_<시각>/: 고리 1 · 고리 2 띠 · 고리 3 진행 중 · 결과 화면 + summary.json
## 용사는 가만히 서 있다 (마법진이 버티는 동안 고리가 바뀌고 몬스터 · 보급 카드가 도는지 본다). 보급 카드는 저절로 골라진다 (supply.auto_pick_sec).
extends Node

const SPEED := 6.0
const SHOTS := { 20.0: "ring1", 62.0: "ring2_banner", 140.0: "ring3" }

var _dir := ""
var _battle: Battle
var _taken: Array = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_dir = "res://evidence/endless_%s/" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	Profile.unlock_all = true
	Profile.open("user://verify_endless.json")
	_battle = (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	_battle.enter({ "class_id": "swordsman", "mode": EndlessPlan.MODE })
	add_child(_battle)
	await get_tree().process_frame
	Engine.time_scale = SPEED
	var rings: Array[int] = []
	Events.ring_started.connect(func(r: int) -> void: rings.append(r))
	var real := 0.0
	while _battle.state != Battle.State.ENDED and _battle.elapsed < 150.0 and real < 60.0:
		await get_tree().process_frame
		real += get_process_delta_time() / SPEED
		for at: float in SHOTS:
			if not _taken.has(at) and _battle.elapsed >= at:
				_taken.append(at)
				await _shot(SHOTS[at])
	var reached := _battle.ring
	var sec := _battle.elapsed
	var alive := _battle._spawner.alive_count()
	if _battle.state != Battle.State.ENDED:
		_battle._end(false, T.t("battle.stone_lost"))
	await get_tree().process_frame
	await _shot("result")
	Engine.time_scale = 1.0
	var summary := { "elapsed": sec, "ring": reached, "rings_started": rings, "monsters_alive": alive, "kills": _battle.kills,
			"result_title": _battle._hud.modal.title_label.text, "best_sec": Profile.endless_best_sec() }
	JsonIO.write(_dir + "summary.json", summary, false)
	print("endless: ", ProjectSettings.globalize_path(_dir), " ", JSON.stringify(summary))
	get_tree().paused = false
	get_tree().quit(0)


func _shot(label: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(_dir + label + ".png")
