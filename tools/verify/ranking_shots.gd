## 랭킹 창 증거 (docs/RANKING.md): 실제 로비 위 랭킹 창을 언어 4개로 찍는다. 화면이 필요하므로 --headless 없이:
##   godot --path . res://tools/verify/ranking_shots.tscn [-- quick]   (quick = 한국어만)
## 순위는 서버 답 모양 그대로 꾸민 가짜 처리기로 채운다 (가장 긴 닉네임 8글자 · 네 글자 체계 · 50위 밖 내 주변 · 이번 주 판의 지난주 정산 줄). 마지막 장면은 연결되지 않은 local.
## 장면: 보스 이번 주 · 보스 역대(아래로 내려 내 주변) · 무한 모드 이번 주 · 무한 모드 역대 · 이야기 별 · 순위 밖 · 확인 중 · 연결 안 됨.
## 글자 넘침(한 줄 글이 칸보다 김 · 단추 글이 단추보다 김 · 창이 화면 밖)을 검사해 summary.json 의 issues 에 적고, 종료 코드 = 어긋난 수.
extends Node

const LANGS: Array[String] = ["ko", "en", "ja", "zh"]
var _screen := Vector2(720,1280)
const BUTTON_TEXT_PAD := 16.0
## 닉네임은 8글자까지: 언어마다 가장 넓은 글자로
const NAMES: Array[String] = ["가나다라마바사아", "WWWWWWWW", "ああああああああ", "龍龍龍龍龍龍龍龍", "별빛용사", "Dawnstar", "ゆうしゃ", "勇者小龙", "", "모험가"]


## 서버 답처럼 꾸민 순위 (board 마다 50줄 · 나는 57위)
class FakeBoard extends LocalBackend:
	var me_state := "ranked"
	var names: Array[String] = NAMES.duplicate()

	func ranking(board: String, period: String, done: Callable) -> void:
		var heroes: Array = GameDB.classes.keys()
		var top: Array[Dictionary] = []
		for i: int in 50:
			top.append(_line(board, i + 1, names[i % names.size()], str(heroes[i % heroes.size()]), false))
		var me: Variant = _line(board, 57, "나의용사", "swordsman", true)
		var around: Array[Dictionary] = []
		for place: int in [55, 56, 57, 58, 59]:
			around.append(me if place == 57 else _line(board,place,NAMES[place%NAMES.size()],str(heroes[place%heroes.size()]),false))
		if me_state=="error":
			done.call({"error":"server"})
			return
		if me_state=="empty":
			top.clear()
			me = null
			around.clear()
		elif me_state=="short":
			top.resize(2)
			me = null
			around.clear()
		elif me_state=="mid":
			me = _line(board,24,"나의용사","swordsman",true)
			top[23] = me
			around.clear()
		elif me_state == "unranked":
			me = null
			around = []
		elif me_state == "hidden":
			me = { "rank": 0, "score": 1.0, "tiebreak": 0.0, "class_id": "", "me": true, "hidden": true }
			around = []
		elif board == "stars":
			me = _line(board, 3, "나의용사", "swordsman", true)
			top[2] = me
			around = []
		done.call({ "error": "", "board": board + ":" + period, "total": 1284, "ends_in": 2 * 86400 + 5 * 3600 if period == "week" else 0,
				"top": top, "me": me, "around": around,
				"last_week": { "rank": 12, "total": 1284, "tier": "top1", "mailed": true } if period == "week" else {} })

	static func _line(board: String, place: int, nickname: String, hero: String, mine: bool) -> Dictionary:
		var score := 0.0
		var tiebreak := 0.0
		match board:
			"boss":
				score = 75400.0 + place * 830.0
				tiebreak = clampf(1.0 - place * 0.013, 0.05, 1.0)
			"endless":
				score = 4000.0 - place * 61.5
				tiebreak = 900 - place * 7
			_:
				score = maxf(1.0, 90.0 - place)
		return { "rank": place, "nickname": nickname, "score": score, "tiebreak": tiebreak, "class_id": hero, "me": mine, "ref": "" if mine else "r%d" % place }


var _dir := ""
var _prefix := ""
var _shots: Array[String] = []
var _issues: Array[String] = []
## 칸보다 길어 줄임표로 줄인 닉네임 (넘침은 아니지만 보이게 적는다)
var _trimmed: Array[String] = []
var _sheet: RankingSheet


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_dir = "res://evidence/ranking_%s/" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var errors_before := GameLog.error_count
	Backend.use_mode(Backend.MODE_LOCAL)
	Profile.unlock_all = true
	Profile.open("user://verify_ranking.json")
	var window := get_window()
	if "low" in OS.get_cmdline_user_args():
		_screen.y = 960
	elif "tall" in OS.get_cmdline_user_args():
		_screen.y = 1560
	window.content_scale_size = Vector2i(_screen)
	window.size = Vector2i(_screen)
	var languages: Array[String] = LANGS.duplicate()
	if "quick" in OS.get_cmdline_user_args():
		languages = ["ko"]
	for code: String in languages:
		_prefix = code + "_"
		Profile.data = Profile.DEFAULTS.duplicate(true)
		Profile.set_setting("language", code)
		Profile.set_nickname("나의용사")
		Profile.data["raid"] = { "records": { str(int(GameDB.bal("boss.rules_version", 1))): { "best_ms": 117420, "best_ratio": 0.82, "plays": 14, "wins": 9, "kills": 1204 } } }
		Profile.data["story"] = { "stage": "forest_10", "stars": { "forest_1": 3, "forest_2": 3, "forest_10": 2 } }
		var lobby: Lobby = (load(Routes.LOBBY) as PackedScene).instantiate()
		lobby.enter({})
		add_child(lobby)
		await _wait(0.4)
		var fake := FakeBoard.new()
		Backend._impl = fake
		_sheet = lobby._ranking
		_sheet.open()
		_sheet._period = "week"
		if "replay" in OS.get_cmdline_user_args():
			fake.names = ["여명","은빛화살","별의기록관","잿불","새벽이슬","백야","고요한종","달빛날개","아르카","빈터"]
			_sheet.show_mode("boss")
			await _replay()
			lobby.queue_free()
			await get_tree().process_frame
			break
		_sheet.show_mode("boss")
		await _shot("boss_week")
		_expect(_sheet._jump.visible and _sheet._board.podium,"podium and pinned jump")
		var atlas := (_sheet._avatars["swordsman"] as AtlasTexture).atlas
		for id: String in GameDB.classes:
			var face := _sheet._avatars.get(id) as AtlasTexture
			_expect(face!=null and face.atlas==atlas and face.get_width()>=180,"portrait "+id)
		for k: int in 3:
			var plate := _sheet._board.get_child(k).get_child(1) as TextureRect
			_expect(plate!=null and (plate.material as ShaderMaterial).get_shader_parameter("phase")==float(k),"medal %d"%k)
		_tap(_sheet._jump)
		await _shot("jump")
		_expect(_sheet._jump.to_top and _sheet._scroll.get_global_rect().encloses(_sheet._target.get_global_rect()),"57 is visible")
		_tap(_sheet._jump)
		await _wait(0.1)
		_expect(_sheet._scroll.scroll_vertical==0 and not _sheet._jump.to_top,"back to top")
		_tap(_sheet._records_button)
		await _shot("records")
		_expect(_sheet._stats.visible and not _sheet._dock.visible,"local records")
		_sheet._records_button.pressed.emit()
		await _wait(0.1)
		_expect(not _sheet._stats.visible and _sheet._dock.visible,"back to board")
		(_sheet._pills["all"] as Button).pressed.emit()
		await _shot("boss_all")
		_sheet._scroll.scroll_vertical = 100000
		await _shot("boss_around")
		_tap(_sheet._around.get_child(1))
		await _shot("report")
		_expect(_sheet.report.visible, "신고 줄: 남의 줄을 누르면 묻는다")
		(_sheet._pills["week"] as Button).pressed.emit()
		_expect(not _sheet.report.visible, "신고 줄: 다른 판으로 가면 닫힌다")
		(_sheet._chips["endless"] as Button).pressed.emit()
		await _shot("endless_week")
		_sheet._scroll.scroll_vertical = 100000
		await _shot("endless_around")
		(_sheet._pills["all"] as Button).pressed.emit()
		await _shot("endless_all")
		(_sheet._chips["story"] as Button).pressed.emit()
		await _shot("story")
		fake.me_state = "unranked"
		_sheet.show_mode("boss")
		await _shot("boss_unranked")
		fake.me_state = "hidden"
		_sheet.show_mode("endless")
		await _shot("endless_hidden")
		for state: String in ["mid","short","empty","error"]:
			fake.me_state = state
			_sheet.show_mode("boss")
			await _wait(0.14)
			if state=="mid":
				_sheet._jump.pressed.emit()
			await _shot(state)
			if state=="mid":
				_expect(_sheet._jump.to_top and _sheet._scroll.get_global_rect().encloses(_sheet._target.get_global_rect()),"24 is visible")
			elif state=="short":
				_expect(not _sheet._board.podium and _sheet.board_rows().size()==2,"two entries")
			elif state=="error":
				fake.me_state = "ranked"
				_sheet._retry.pressed.emit()
				await _wait(0.14)
				_expect(_sheet._dock.visible and _sheet.board_rows().size()==50,"retry")
		if code=="ko":
			fake.names = ["여명","은빛화살","별의기록관","잿불","새벽이슬","백야","고요한종","달빛날개","아르카","빈터"]
			_sheet._period = "week"
			_sheet.show_mode("boss")
			await _shot("podium")
			_sheet.show_mode("endless")
			await _shot("survival")
			_sheet.show_mode("story")
			await _shot("stars")
		Backend.use_mode(Backend.MODE_LOCAL)
		_sheet.show_mode("boss")
		await _shot("offline")
		_tap(_sheet.get_meta("side_close") as Control)
		await _wait(0.10)
		_expect(not _sheet.visible,"close with pointer")
		lobby.queue_free()
		await get_tree().process_frame
	var summary := { "height":_screen.y,"languages": languages, "shots": _shots, "issues": _issues, "trimmed_names": _trimmed, "errors_logged": GameLog.error_count - errors_before }
	JsonIO.write(_dir + "summary.json", summary, false)
	print("랭킹 증거: %s (장면 %d, 어긋남 %d)" % [ProjectSettings.globalize_path(_dir), _shots.size(), _issues.size()])
	get_tree().quit(_issues.size())


func _shot(label: String) -> void:
	await _wait(0.35)
	_check(label)
	var img := get_viewport().get_texture().get_image()
	if img == null:
		_expect(false, label + " 스크린샷 실패 (--headless 로 실행했나요?)")
		return
	_expect(img.save_png(_dir + _prefix + label + ".png") == OK, label + " save")
	_shots.append(_prefix + label)


## 글자 넘침: 창이 화면 안 · 한 줄 글이 칸 안(줄임표로 자르는 닉네임 · 글이 넘치면 자르는 칸 제외) · 단추 글이 단추 안
func _check(label: String) -> void:
	var screen := Rect2(Vector2.ZERO,_screen).grow(1.0)
	var frame := _sheet.get_meta("side_frame") as Control
	if label in ["boss_week","podium","stars","survival"]:
		for row: Control in _sheet._board.get_children():
			var list := _sheet._scroll.get_global_rect().grow(1.)
			var rect := row.get_global_rect()
			if rect.position.y < list.end.y-1.:
				_expect(list.encloses(rect),label+" clipped row "+row.accessibility_name)
	if _sheet._dock.visible:
		_expect(_sheet._scroll.get_global_rect().end.y<=_sheet._dock.global_position.y,label+" sticky footer")
	if _sheet._records_button.visible and _sheet._last_week.visible:
		_expect(not _sheet._records_button.get_global_rect().intersects(_sheet._last_week.get_global_rect()),label+" season note")
	_expect(screen.encloses(frame.get_global_rect()), label + " 창이 화면 안")
	for node: Node in _sheet.find_children("*", "Label", true, false):
		var text := node as Label
		if not text.is_visible_in_tree() or text.text.is_empty() or text.autowrap_mode != TextServer.AUTOWRAP_OFF:
			continue
		var width := text.get_theme_font("font").get_string_size(text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, text.get_theme_font_size("font_size")).x
		if text.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS:
			if width > text.size.x + 2.0 and not _trimmed.has(text.text):
				_trimmed.append(text.text)
			continue
		_expect(width <= text.size.x + 2.0, "%s 글 넘침: %s (%d > %d)" % [label, text.text.left(30), roundi(width), roundi(text.size.x)])
	for node: Node in _sheet.find_children("*", "Button", true, false):
		var b := node as Button
		if not b.is_visible_in_tree() or b.text.is_empty():
			continue
		var width := b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
		_expect(width <= b.size.x - BUTTON_TEXT_PAD, "%s 단추 글 넘침: %s (%d > %d)" % [label, b.text, roundi(width), roundi(b.size.x - BUTTON_TEXT_PAD)])


func _expect(ok: bool, where: String) -> void:
	if not ok:
		_issues.append(_prefix + where)
		printerr("  어긋남: ", _prefix, where)


func _replay() -> void:
	await _wait(0.32)
	for index: int in 372:
		if index in [180,246]:
			_tap(_sheet._jump)
		elif index==302:
			_tap(_sheet._chips["story"])
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		_expect(image.save_jpg(_dir+"frame%04d.jpg"%index,0.98)==OK,"replay")


func _tap(control: Control) -> void:
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = control.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = down
		get_viewport().push_input(event,true)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout
