## 장면 전환 (autoload Router). 게임 내용을 모르고 경로와 params 만 다룬다.
## goto(path, params): 화면을 어둡게 → 백그라운드 스레드로 장면 로드(진행률 막대 + 팁) → 새 장면에 params 전달 → 바꿔 끼움 → 밝게.
## 진입 규약: 새 장면에 enter(params) 가 있으면 트리에 넣기 "전에" 부른다 → 장면은 _ready 에서 params 를 쓴다.
## 안전장치: 전환 중 같은 곳으로 또 goto 하면 거절(연타 방지), 다른 곳이면 하나만 예약했다가 지금 전환이 끝나면 이어서 간다
## (예: 새로 들어온 장면이 _ready 에서 바로 다음 장면으로 보낼 때. 예약은 마지막 것만 남음). 로드·생성 실패면 transition_failed 후 fallback_path 로, 그것도 실패하면
## 화면에 오류 문구를 남기고, 누르면 다시 시도한다 (검은 화면에 갇히지 않음). 전환은 항상 일시정지를 푼 상태에서 끝난다.
## stage 가 있으면 current_scene 대신 그 노드의 자식을 바꿔 끼운다 (테스트 러너가 지워지지 않게).
extends CanvasLayer

## F11 · Alt+Enter: 전체 화면으로 · 창으로 바꾸라 (게임이 바꾸고 설정에 적는다)
signal window_filled(on: bool)
signal transition_started(path: String)
signal transition_finished(path: String)
signal transition_failed(path: String, reason: String)
signal progress_changed(ratio: float)

const OVERLAY_LAYER := 100
const OVERLAY_COLOR := Color(0.04, 0.03, 0.1)
const PROGRESS_SHOW_DELAY := 0.15
## 장면을 이만큼 읽고도 못 끝냈으면 기록에 남긴다
const SLOW_LOAD_SEC := 20.0
const LoadingView := preload("res://core/loading_view.gd")
const Background := preload("res://core/background.gd")
const Slices := preload("res://core/slices.gd")
## 로딩 화면이 도는 동안 한 화면에 앞 장면을 지우는 시간
const SWEEP_USEC := 4000

var busy := false
## 덮는 연출이 도는 동안 이미 읽기 시작했다 (_load 가 한 번 쓰고 끈다)
var _ahead := false
var current_path := ""
## 지금 장면에 들어올 때 받은 params (set_param 으로 갱신 가능). 같은 장면에 다시 들어갈 때(개발용 자동 갱신 등) 그대로 쓴다.
var current_params: Dictionary = {}
var fallback_path := ""
## 대체 화면도 못 열었을 때 보일 글의 이름 (번역 키, 게임이 정한다)
var trouble_key := ""
var fade_sec := 0.25
var min_loading_sec := 0.0
var tips: PackedStringArray = []
## 테스트처럼 current_scene 을 건드리면 안 될 때 장면을 넣을 부모
var stage: Node = null
var last_error := ""
var _broken := ""
## 이번 전환에서 장면 파일을 읽는 데 든 시간 (ms)
var _read_ms := 0
## 전환 중 들어온 다른 목적지 [path, params] (없으면 빈 배열)
var _pending: Array = []
var _target := ""

var _overlay: ColorRect
var _loading_box: VBoxContainer
var _bar: ProgressBar
var _tip: Label
var _status: Label
var _rng := RandomNumberGenerator.new()
var _view: LoadingView
var _screen_min := 0.0
var _held: Node
## 로딩 화면 뒤에서 쉬는 앞 장면 (_rest)
var _asleep: Node
var _asleep_mode := Node.PROCESS_MODE_INHERIT
var _hidden: Array[Node] = []
## 치우는 중인 앞 장면: 맨 위 칸부터 지금 지우는 칸까지의 줄
var _remains: Array[Node] = []
var _resume_mode := Node.PROCESS_MODE_INHERIT


func _ready() -> void:
	layer = OVERLAY_LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_overlay = ColorRect.new()
	_overlay.color = OVERLAY_COLOR
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.modulate.a = 0.0
	add_child(_overlay)
	_loading_box = VBoxContainer.new()
	_loading_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_loading_box.anchor_left = 0.12
	_loading_box.anchor_right = 0.88
	_loading_box.offset_top = -220
	_loading_box.offset_bottom = -120
	_loading_box.add_theme_constant_override("separation", 14)
	_loading_box.visible = false
	_overlay.add_child(_loading_box)
	_tip = Label.new()
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loading_box.add_child(_tip)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 16)
	_loading_box.add_child(_bar)
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.set_anchors_preset(Control.PRESET_CENTER)
	_status.anchor_left = 0.1
	_status.anchor_right = 0.9
	_status.visible = false
	_overlay.add_child(_status)
	_overlay.gui_input.connect(_on_overlay_input)


## 오류 문구가 떠 있을 때 아무 데나 누르면 대체 화면부터 다시
func _on_overlay_input(event: InputEvent) -> void:
	var press := event as InputEventMouseButton
	if _status.visible and not busy and press != null and press.pressed and press.button_index == MOUSE_BUTTON_LEFT:
		goto(fallback_path if fallback_path != "" else _broken)


## 게임이 꺼질 때 자동 로드가 사라지기 전에 온다: 뒤에서 읽던 장면 · 그림을 마무리하고 나간다 (Background 머리말).
## 로딩 첫머리면 2초쯤 걸리므로 PC 에서는 창을 먼저 내린다 (닫기를 눌렀는데 멈춘 창이 남아 보이지 않게)
func _exit_tree() -> void:
	_sweep()
	if OS.has_feature("pc") and Background.waiting():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
	Background.settle()


## 게임이 부팅 때 한 번 정한다: 실패하면 돌아갈 곳, 페이드·최소 로딩 시간, 팁, 화면 테마
## PC: F11 · Alt+Enter = 전체 화면 ↔ 창 (어느 장면에서나)
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or not OS.has_feature("pc"):
		return
	if key.keycode == KEY_F11 or (key.keycode == KEY_ENTER and key.alt_pressed):
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		window_filled.emit(not full)
		get_viewport().set_input_as_handled()


func configure(p_fallback: String, p_fade_sec: float, p_min_loading_sec: float, p_tips: PackedStringArray, theme: Theme = null) -> void:
	fallback_path = p_fallback
	fade_sec = maxf(0.0, p_fade_sec)
	min_loading_sec = maxf(0.0, p_min_loading_sec)
	tips = p_tips
	if theme != null:
		_overlay.theme = theme


func install_loading(view: LoadingView) -> void:
	if is_instance_valid(_view):
		_view.hide()
		_view.queue_free()
	_view = view
	_view.hide()
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_view)
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## 장면 전환. 끝까지 기다리려면 await. 전환 중이면 false, 대상이 실패해 대체 화면으로 갔어도 false.
func goto(path: String, params: Dictionary = {}) -> bool:
	if busy:
		if path == _target:
			GameLog.warn("Router", "이미 '%s' 로 가는 중이라 무시" % path)
		else:
			_pending = [path, params]
			GameLog.info("Router", "전환 중 → '%s' 예약" % path)
		return false
	busy = true
	_target = path
	last_error = ""
	var asked := Time.get_ticks_msec()
	transition_started.emit(path)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_status.visible = false
	_screen_min = min_loading_sec
	_ahead = ResourceLoader.exists(path) and Background.read(path, "PackedScene", true) == OK
	if is_instance_valid(_view):
		_view.load_ratio = 0.0
		_view.mounted = false
		_screen_min = maxf(_screen_min, _view.begin(current_path, path, params))
		_view.show()
	if current_path.is_empty() and is_instance_valid(_view):
		_overlay.modulate.a = 1.0
		await get_tree().process_frame
	else:
		await _fade_to(1.0)
	_rest()
	var ok := await _load_and_swap(path, params)
	if not ok:
		var recovered := false
		if fallback_path != "" and fallback_path != path:
			if is_instance_valid(_view):
				_view.load_ratio = 0.0
				_view.begin(path, fallback_path, {})
			recovered = await _load_and_swap(fallback_path, {})
		if not recovered:
			if is_instance_valid(_view):
				_view.finish()
			_wake()
			Slices.start(false)
			_broken = path
			_show_status(tr(trouble_key) if trouble_key != "" else last_error)
			busy = false
			_target = ""
			_pending = []
			return false
	_asleep = null
	_hidden.clear()
	_loading_box.visible = false
	if is_instance_valid(_view):
		await get_tree().process_frame
		_view.mounted = true
		await get_tree().process_frame
	await _fade_to(0.0)
	if is_instance_valid(_held):
		_held.process_mode = _resume_mode
	_held = null
	if is_instance_valid(_view):
		_view.finish()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	busy = false
	_target = ""
	if ok:
		var now := Time.get_ticks_msec()
		GameLog.info("Router", "%s 열림 %.2f초 (읽기 %.2f · 켠 뒤 %.2f)" % [path.get_file(), (now - asked) / 1000.0, _read_ms / 1000.0, now / 1000.0])
		transition_finished.emit(path)
	_run_pending()
	return ok


## 앞 장면을 떠난다: 로딩 화면이 다 덮은 뒤에도 가려진 채로 그려지고 움직이므로(로비의 지도 · 전장의 3D) 다음 장면을 짓는 동안 쉬게 하고 멈춤을 푼다.
## 멈춰 둔 전투를 그냥 풀면 읽는 사이에 전투가 이어져 용사가 쓰러지고, 그 끝이 다시 멈춤을 걸어 새 화면이 얼어붙은 채로 열린다.
## 숨긴 것을 적어 두어, 어디로도 가지 못했으면 되살린다 (멈춰 둔 전투는 보이기만 하고 계속 멈춰 있다)
func _rest() -> void:
	var old := _shown()
	var still := get_tree().paused
	get_tree().paused = false
	if old == null:
		return
	_asleep = old
	_asleep_mode = Node.PROCESS_MODE_DISABLED if still else old.process_mode
	old.process_mode = Node.PROCESS_MODE_DISABLED
	_hidden.clear()
	for piece: Node in [old] + old.get_children():
		if (piece == old or piece is CanvasLayer) and piece.get("visible") == true:
			_hidden.append(piece)
			piece.set("visible", false)


func _wake() -> void:
	if is_instance_valid(_asleep):
		_asleep.process_mode = _asleep_mode
		for piece: Variant in _hidden:
			if is_instance_valid(piece):
				(piece as Node).set("visible", true)
	_hidden.clear()
	_asleep = null


## 지금 보이는 장면 (없으면 null)
func _shown() -> Node:
	if not is_instance_valid(stage):
		return get_tree().current_scene
	return stage.get_child(stage.get_child_count() - 1) if stage.get_child_count() > 0 else null


## 지금 장면의 상태 중 다시 들어올 때 살릴 것을 적어 둔다 (예: 로비가 보던 탭)
func set_param(key: String, value: Variant) -> void:
	current_params[key] = value


func has_pending() -> bool:
	return not _pending.is_empty()


func _run_pending() -> void:
	if _pending.is_empty():
		return
	var next := _pending
	_pending = []
	goto.call_deferred(next[0], next[1])


func _load_and_swap(path: String, params: Dictionary) -> bool:
	var started := Time.get_ticks_msec()
	var packed := await _load(path)
	_read_ms = Time.get_ticks_msec() - started
	if packed == null:
		return _fail(path, last_error)
	var scene := packed.instantiate()
	if scene == null:
		return _fail(path, "장면 생성 실패")
	if scene.has_method("enter"):
		scene.call("enter", params)
	if is_instance_valid(_view):
		var prepare := _view.prepare(scene)
		if prepare.is_valid():
			var job := Background.run(prepare)
			while not WorkerThreadPool.is_task_completed(job):
				await get_tree().process_frame
			Background.join(job)
	var lead := _view.mount_lead if is_instance_valid(_view) else 0.0
	var wait := _screen_min - lead - (Time.get_ticks_msec() - started) / 1000.0
	if wait > 0.0:
		await get_tree().create_timer(wait, true, false, true).timeout
	_swap(scene)
	if is_instance_valid(_view) and _view.suspend_target:
		_held = scene
		_resume_mode = scene.process_mode
		scene.process_mode = Node.PROCESS_MODE_DISABLED
		while true:
			await get_tree().process_frame
			_sweep(SWEEP_USEC)
			if _view.mount_step(scene):
				break
		_sweep()
		if lead > 0.0:
			var rest := _screen_min - (Time.get_ticks_msec() - started) / 1000.0
			if rest > 0.0:
				await get_tree().create_timer(rest,true,false,true).timeout
	current_path = path
	current_params = params.duplicate(true)
	return true


func _load(path: String) -> PackedScene:
	if not ResourceLoader.exists(path):
		last_error = "장면 파일 없음: %s" % path
		return null
	var err := OK if _ahead and path == _target else Background.read(path, "PackedScene", true)
	_ahead = false
	if err != OK:
		last_error = "로드 요청 실패 (%s): %s" % [error_string(err), path]
		return null
	var progress := []
	var waited := 0.0
	var told := false
	while true:
		var status := ResourceLoader.load_threaded_get_status(path, progress)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			break
		if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			Background.take(path)
			last_error = "로드 실패 (상태 %d): %s" % [status, path]
			return null
		waited += get_process_delta_time()
		if waited >= SLOW_LOAD_SEC and not told:
			told = true
			GameLog.warn("Router", "'%s' 를 %d초째 읽는 중 (%d%%)" % [path, int(waited), roundi(float(progress[0]) * 100.0) if not progress.is_empty() else 0])
		if not is_instance_valid(_view) and waited >= PROGRESS_SHOW_DELAY and not _loading_box.visible:
			_show_loading()
		_set_progress(float(progress[0]) if not progress.is_empty() else 0.0)
		await get_tree().process_frame
	_set_progress(1.0)
	var res := ResourceLoader.load_threaded_get(path) as PackedScene
	if res == null:
		last_error = "PackedScene 이 아님: %s" % path
	return res


## 앞 장면을 치운다. 로비는 2천 칸이라 한 번에 지우면 0.05초(폰은 0.2초) 멈춘다 → 트리에서 먼저 빼고, 로딩 화면이 도는 동안 조금씩 지운다 (_sweep).
## 지우는 사이에 바깥(자동 로드 · 엔진)의 신호가 반쯤 지워진 화면을 부르지 않게 바깥에서 오는 연결부터 끊는다
func _retire(old: Node, parent: Node) -> void:
	parent.remove_child(old)
	_remains.append(old)
	var pieces: Array[Node] = [old]
	while not pieces.is_empty():
		var piece: Node = pieces.pop_back()
		pieces.append_array(piece.get_children(true))
		for link: Dictionary in piece.get_incoming_connections():
			var from: Signal = link["signal"]
			var source := from.get_object()
			if source is Resource or source == old or (source is Node and old.is_ancestor_of(source as Node)):
				continue
			if from.is_connected(link["callable"]):
				from.disconnect(link["callable"])


## 치울 것을 맨 아래 칸부터 usec 만큼 지운다 (0 = 끝까지)
func _sweep(usec: int = 0) -> void:
	var began := Time.get_ticks_usec()
	while not _remains.is_empty() and (usec == 0 or Time.get_ticks_usec() - began < usec):
		if is_instance_valid(_remains.back()) and (_remains.back() as Node).get_child_count() > 0:
			_remains.append((_remains.back() as Node).get_child(-1))
			continue
		var last: Variant = _remains.pop_back()
		if is_instance_valid(last):
			(last as Node).free()


func _swap(scene: Node) -> void:
	var parent: Node = stage if is_instance_valid(stage) else get_tree().root
	var old := _shown()
	if old != null:
		if is_instance_valid(_view) and _view.suspend_target:
			_retire(old, parent)
		else:
			old.queue_free()
	parent.add_child(scene)
	if not is_instance_valid(stage):
		get_tree().current_scene = scene


func _fail(path: String, reason: String) -> bool:
	last_error = reason
	GameLog.error("Router", "'%s' 전환 실패: %s" % [path, reason])
	transition_failed.emit(path, reason)
	return false


func _show_loading() -> void:
	_loading_box.visible = true
	_tip.text = tips[_rng.randi_range(0, tips.size() - 1)] if not tips.is_empty() else ""


func _show_status(text: String) -> void:
	_loading_box.visible = false
	_status.text = text
	_status.visible = true
	_overlay.modulate.a = 1.0


func _set_progress(ratio: float) -> void:
	_bar.value = clampf(ratio, 0.0, 1.0) * 100.0
	if is_instance_valid(_view):
		_view.load_ratio = maxf(_view.load_ratio, clampf(ratio, 0.0, 1.0))
	progress_changed.emit(ratio)


func _fade_to(alpha: float) -> void:
	if fade_sec <= 0.0:
		_overlay.modulate.a = alpha
		return
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_ignore_time_scale(true)
	tw.tween_property(_overlay, "modulate:a", alpha, fade_sec)
	await tw.finished
