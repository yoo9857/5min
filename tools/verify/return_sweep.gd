## 창에 다녀온 뒤에도 로비가 그대로인가: 탭마다 창을 하나씩 열었다 닫고 화면도 돌렸다 되돌린 뒤, 앞뒤 화면에서 하얗게 빈 곳이 늘었는지 잰다.
## 사용: godot --path . res://tools/verify/return_sweep.tscn [-- wide] [탭 ...]   창이 필요하다 (--headless 는 그리지 않는다)
## 창을 닫으며 다른 화면도 쓰는 그림을 놓아 버리면 그 자리가 흰 판이 된다 (2026-12-27 세로 책: 설정을 닫으면 용사 · 무기 · 타워의 종이가 하얘졌다).
## 어긋나면 evidence/return_sweep/<방향>_<탭>_<창>.jpg 를 남긴다. 종료 코드 = 어긋난 수
extends Node

const TABS: Array[String] = ["character", "weapon", "tower", "battle", "gacha"]
## 하얀 점이 화면의 이만큼 넘게 늘면 어긋난 것
const SLACK := 0.02
const DIR := "res://evidence/return_sweep/"

var _bad := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var wide := "wide" in args
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.open("user://return_sweep_%d.json" % OS.get_process_id())
	Profile.data = Profile.DEFAULTS.duplicate(true)
	Profile.unlock_all = true
	Profile.set_setting("language", "ko")
	Profile.set_setting("landscape", wide)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	get_tree().root.size = Vector2i(1707, 960) if wide else Vector2i(540, 960)
	var lobby := (load(Routes.LOBBY) as PackedScene).instantiate() as Lobby
	lobby.enter({ "tab": "battle" })
	add_child(lobby)
	await _wait(1.6)
	lobby._attendance.hide()
	lobby.consent.hide()
	var count := 0
	for tab: String in TABS:
		if TABS.any(func(each: String) -> bool: return each in args) and not tab in args:
			continue
		lobby.select_tab(tab, false)
		await _wait(0.7)
		var visits := _visits(lobby)
		for id: String in visits:
			var before := _white()
			(visits[id][0] as Callable).call()
			await _wait(0.25)
			(visits[id][1] as Callable).call()
			await _wait(0.3)
			var after := _white()
			count += 1
			if after - before > SLACK:
				_bad += 1
				var label := "%s_%s_%s" % ["wide" if wide else "tall", tab, id]
				get_viewport().get_texture().get_image().save_jpg(DIR + label + ".jpg", 0.85)
				print("✗ %s: 하얀 곳 %.1f%% → %.1f%%" % [label, before * 100.0, after * 100.0])
				lobby.select_tab("battle" if tab != "battle" else "gacha", false)
				await _wait(0.2)
				lobby.select_tab(tab, false)
				await _wait(0.5)
	print("return_sweep: 창 다녀오기 %d번, 어긋난 것 %d" % [count, _bad])
	get_tree().quit(_bad if count > 0 else 1)


## 창 이름 → [여는 법, 닫는 법]
func _visits(lobby: Lobby) -> Dictionary[String, Array]:
	var shut := lobby._close_side_menu
	var guide := lobby.entry.guide
	return {
		"settings": [func() -> void: lobby._settings.visible = true, lobby._settings.close_sheet],
		"guidebook": [func() -> void: guide.open_book(), func() -> void: guide.book.shut()],
		"attendance": [lobby.open_attendance, shut], "daily": [lobby.open_daily, shut], "events": [lobby.open_events, shut], "mail": [lobby.open_mail, shut],
		"community": [lobby.open_community, shut], "elements": [lobby.open_elements, shut], "wings": [lobby.open_wings, shut], "invite": [lobby.open_invite, shut],
		"account": [lobby.open_account, shut], "ranking": [lobby._ranking.open, shut], "boss": [lobby._boss.open, shut],
		"turn": [_turn, _turn], "turn_settings": [_turn_reading.bind(lobby), _turn],
	}


## 화면을 돌린다 (폭과 높이를 바꾼다)
func _turn() -> void:
	var root := get_tree().root
	root.size = Vector2i(root.size.y, root.size.x)


## 설정을 펴 둔 채 화면을 돌리고 닫는다 (설정의 「가로 화면」 스위치)
func _turn_reading(lobby: Lobby) -> void:
	lobby._settings.visible = true
	_turn()
	lobby._settings.close_sheet()


func _white() -> float:
	var picture := get_viewport().get_texture().get_image()
	picture.resize(180, roundi(180.0 * picture.get_height() / picture.get_width()), Image.INTERPOLATE_NEAREST)
	var count := 0
	for y: int in picture.get_height():
		for x: int in picture.get_width():
			var tone := picture.get_pixel(x, y)
			count += int(minf(tone.r, minf(tone.g, tone.b)) > 0.97)
	return float(count) / (picture.get_width() * picture.get_height())


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout
	await RenderingServer.frame_post_draw
