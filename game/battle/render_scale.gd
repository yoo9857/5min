## 전투 화질 · 프레임 자동 조절 (HUD 글자 · 그림은 화면 해상도 그대로). 폰 그래픽 칩의 일은 3D 로 칠하는 점 수에 거의 비례한다.
## - 큰 화면(FHD+ · QHD+)은 3D 를 render.max_3d_width 점 너비 가까이로 그려 늘린다 (S20 기본 1080×2400 이면 0.75배 = 점 56%). PC 는 화면 그대로 (max_3d_width_pc)
## - 그래픽 칩 시간(check_sec 동안의 중앙값 — 처음 셰이더 준비 같은 한 번의 멈칫에 흔들리지 않게)이 한 프레임 예산
##   (프레임 상한 × gpu_budget)을 넘으면 그만큼 min_scale 까지 낮추고, 한 칸 올려도(점 수 비례로 어림) 예산 안이면 올린다
## - 화면 프레임이 자동(FrameRate)이면: 3D 를 최저로 내려도 60 이 넘치는 판단이 fps_down_checks 번 이어지면 40(120Hz 화면, 60Hz 는 30)으로
##   고정한다 — 60 과 40 이 섞여 끊겨 보이는 것보다 고른 40 이 부드럽고, 예산이 늘어 3D 를 다시 선명하게 올릴 수 있다.
##   최저 3D 로 60 이 여유 있게 들어간다는 판단이 fps_up_checks 번 이어지면 60 으로 돌아간다.
## - 기기마다 마지막에 찾은 프레임 · 배율을 user://device_perf.json 에 기억해 다음 판은 거기서 시작한다 (계정과 함께 옮겨지지 않는 기기 값).
## 바꾸는 것은 check_sec 마다 한 번 (배율을 바꿀 때 렌더 버퍼를 다시 만들어 잠깐 멈칫하므로 자주 흔들지 않는다). 값은 balance.json render.
## - 그래픽 칩 시간을 못 재는 기기(OpenGL ES = Vulkan 이 없는 옛 폰, 일부 드라이버)는 늘 0 이 온다 → 화면에 나온 간격으로 어림한다 (from_interval).
##   제때 나온다는 것만 알고 얼마나 남는지는 모르므로, 오래 여유로우면 한 칸 올려 보고 넘치면 되돌린다 (_try_more)
## - 프레임을 낮추고 3D 를 최저로 해도 그 프레임조차 못 지키면 가벼운 화면(light): 바닥을 가벼운 셰이더로, 빛 번짐 · 가장자리 다듬기를 끄고
##   3D 를 light_min_scale 까지 더 내린다. 기기에 기억한다 (가벼운 화면이 full_room_ms 안에 넉넉히 들어가는 판단이 이어지면 다음 판은 원래 화면). OpenGL ES 기기는 처음부터 가벼운 화면이다
## 시간은 실제 시간으로 잰다 (전투 2배속 Engine.time_scale 의 영향을 받지 않게). 3D 가장자리 다듬기(fxaa · msaa_3d)도 여기서. docs/PERFORMANCE.md
class_name RenderScale
extends Node

## 가벼운 화면으로 바뀌었다 (전투 도중 한 번. 시작부터 가벼우면 light 만 참)
signal lightened

## 그래픽 칩 시간을 못 재는 기기에서 여유를 보고 한 칸 올려 본 것 (넘치면 그것만 되돌린다)
enum Probe { NONE, SCALE, SMOOTH }

const RAISE_MARGIN := 0.85
const MEMORY_PATH := "user://device_perf.json"
## 이 주사율 이상인 화면은 60 을 못 지킬 때 40 (3번 갱신마다 1프레임), 아래는 30 (2번마다)
const HIGH_REFRESH_HZ := 90.0
const FALLBACK_HIGH := 40
const FALLBACK_LOW := 30
## 간격이 한 프레임의 이만큼을 넘으면 제때 못 나온 것 (화면 주사율에 맞추느라 조금씩 흔들린다)
const LATE := 1.12
## 못 나온 까닭이 스크립트 · 물리면(간격의 이만큼 이상) 그래픽을 낮춰도 나아지지 않는다
const CPU_SHARE := 0.75
## 한 번의 판단에 드는 프레임이 이보다 적으면 더 모은다: 장면을 여는 멈칫 한두 번이 가운데 값이 되면 빠른 기기도 느려 보인다
const MIN_FRAMES := 12

static var light := false

var max_width := 720.0
var min_scale := 0.75
var gpu_budget := 0.85
var check_sec := 1.5
var step := 0.05
var adaptive := true
var msaa := 0
var fxaa := false
var down_checks := 3
var up_checks := 8
var pixel_share := 0.7
var raise_cooldown_sec := 6.0
var light_min_scale := 0.5
var light_over := 1.15
var light_now_ms := 60.0
var full_room_ms := 3.0

var _vp: Viewport
var _rid: RID
var _cap := 1.0
var _samples := PackedFloat32Array()
var _since := 0
var _fps := FrameRate.SMOOTH
## 설정 graphics (FrameRate.GRADES)
var _grade := FrameRate.AUTO
var _tight := 0
var _easy := 0
var _measured := false
var _raised_msec := -1000000
var _gaps := PackedFloat32Array()
var _last_usec := 0
## 스크립트 · 물리가 쓴 시간: 프레임이 시작된 때부터 그리기 직전까지. 엔진의 TIME_PROCESS 는 화면을 기다린 시간까지 들어 있어 쓸 수 없다
var _works := PackedFloat32Array()
var _began_usec := 0
var _late := false
var _probe := Probe.NONE
var _sharp_floor := 0.75
var _heavy := 0
var _calm := 0
var _hopeless := 0
var _roomy := 0
## 간격으로 어림하는 기기에서, 올렸다가 넘쳤던 배율 아래까지만 다시 올린다
var _ceiling := 1.0
var _tried_smooth := false
var _slow_fps := FALLBACK_LOW
## 화면 없이 도는 테스트 · 도구 (헤드리스): 잴 것이 없으니 아무것도 바꾸지 않는다
var _unseen := DisplayServer.get_name() == "headless"


## 배율을 from → to 로 바꿨을 때의 그래픽 칩 시간 어림: share 만큼은 점 수에 비례하고 나머지는 그대로
## (S20+ 에서 점을 56% 줄이면 시간은 40% 줄었다 → 약 0.7. 1.0 이면 모두 점 수 비례)
static func estimate(gpu_ms: float, from: float, to: float, share: float) -> float:
	return gpu_ms * ((1.0 - share) + share * (to * to) / (from * from))


## 그래픽 칩 시간 대신 화면에 나온 간격: 제때 나왔거나 스크립트가 막은 것이면 0 (알 수 없음 → 그대로 둔다), 아니면 간격이 곧 그래픽 칩 시간
static func from_interval(gap_ms: float, cpu_ms: float, fps: int) -> float:
	if gap_ms <= 1000.0 / float(fps) * LATE or cpu_ms >= gap_ms * CPU_SHARE:
		return 0.0
	return gap_ms


## 가벼운 화면이 필요한가: 낮춘 프레임(또는 고른 프레임)조차 최저 3D 로 못 지키면 셈을 하나 올린다
static func heavy_checks(count: int, gpu_ms: float, scale: float, low: float, fps: int, over: float) -> int:
	return count + 1 if scale <= low + 0.001 and gpu_ms > 1000.0 / float(fps) * over else 0


## 다음 배율: 예산을 넘으면 어림으로 맞춰 낮추고(적어도 한 칸), 여유가 있으면 어림이 예산의 RAISE_MARGIN 안에 드는 가장 큰 배율로
## 한 번에 올린다 — 배율을 바꿀 때마다 렌더 버퍼를 다시 만들어 잠깐 멈칫하므로 여러 번에 나눠 올리지 않는다
static func next_scale(now: float, gpu_ms: float, budget_ms: float, low: float, cap: float, step_size: float, share := 1.0) -> float:
	if gpu_ms <= 0.0:
		return now
	if gpu_ms > budget_ms and now > low:
		var room := (budget_ms / gpu_ms - (1.0 - share)) / share
		var fit := snappedf(now * sqrt(maxf(room, 0.0)), step_size)
		return clampf(minf(fit, now - step_size), low, cap)
	var best := now
	var up := snappedf(now + step_size, step_size)
	while up <= cap + 0.001 and estimate(gpu_ms, now, up, share) < budget_ms * RAISE_MARGIN:
		best = minf(up, cap)
		up += step_size
	return best


## 자동 프레임: { fps, tight, easy } → 다음 { fps, tight, easy }. 최저 배율에서 60 예산을 넘는 판단이 down 번 이어지면 fallback 으로,
## fallback 에서 최저 배율로 60 이 여유 있게 들어간다는 어림이 up 번 이어지면 60 으로
static func next_fps(state: Dictionary, gpu_ms: float, scale: float, low: float, budget_ratio: float, fallback: int, down: int, up: int, share := 1.0) -> Dictionary:
	var out := state.duplicate()
	if gpu_ms <= 0.0:
		return out
	var budget60 := budget_ratio * 1000.0 / float(FrameRate.SMOOTH)
	if int(state["fps"]) >= FrameRate.SMOOTH:
		out["tight"] = int(state["tight"]) + 1 if gpu_ms > budget60 and scale <= low + 0.001 else 0
		if int(out["tight"]) >= down:
			out["fps"] = fallback
			out["tight"] = 0
	else:
		out["easy"] = int(state["easy"]) + 1 if estimate(gpu_ms, scale, low, share) < budget60 * RAISE_MARGIN else 0
		if int(out["easy"]) >= up:
			out["fps"] = FrameRate.SMOOTH
			out["easy"] = 0
	return out


func _ready() -> void:
	max_width = float(GameDB.bal("render.max_3d_width", max_width)) if OS.has_feature("mobile") else float(GameDB.bal("render.max_3d_width_pc", 0.0))
	min_scale = clampf(float(GameDB.bal("render.min_scale", min_scale)), 0.25, 1.0)
	gpu_budget = float(GameDB.bal("render.gpu_budget", gpu_budget))
	check_sec = float(GameDB.bal("render.check_sec", check_sec))
	step = float(GameDB.bal("render.step", step))
	adaptive = bool(GameDB.bal("render.adaptive", adaptive))
	msaa = int(GameDB.bal("render.msaa_3d", msaa))
	fxaa = bool(GameDB.bal("render.fxaa", fxaa))
	down_checks = int(GameDB.bal("render.fps_down_checks", down_checks))
	up_checks = int(GameDB.bal("render.fps_up_checks", up_checks))
	pixel_share = clampf(float(GameDB.bal("render.pixel_share", pixel_share)), 0.1, 1.0)
	raise_cooldown_sec = float(GameDB.bal("render.raise_cooldown_sec", raise_cooldown_sec))
	light_min_scale = clampf(float(GameDB.bal("render.light_min_scale", light_min_scale)), 0.25, min_scale)
	light_over = float(GameDB.bal("render.light_over", light_over))
	light_now_ms = float(GameDB.bal("render.light_now_ms", light_now_ms))
	full_room_ms = float(GameDB.bal("render.full_room_ms", full_room_ms))
	_sharp_floor = min_scale
	_grade = str(Profile.setting("graphics"))
	if _grade == FrameRate.SHARP:
		adaptive = false
		max_width = 0.0
	var known: Dictionary = _memory().get(_device_key(), {}) if _grade == FrameRate.AUTO else { "light": _grade == FrameRate.PLAIN }
	light = adaptive and bool(known.get("light", OS.has_feature("mobile") and RenderingServer.get_current_rendering_method() == "gl_compatibility"))
	if light:
		min_scale = light_min_scale
	_vp = get_viewport()
	_vp.msaa_3d = Viewport.MSAA_4X if msaa >= 4 else (Viewport.MSAA_2X if msaa >= 2 else Viewport.MSAA_DISABLED)
	_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if fxaa and not light else Viewport.SCREEN_SPACE_AA_DISABLED
	_rid = _vp.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_rid, true)
	get_window().size_changed.connect(_fit_width)
	get_tree().physics_frame.connect(_begin)
	get_tree().process_frame.connect(_begin)
	RenderingServer.frame_pre_draw.connect(_drawn)
	_fit_width()
	_fps = FrameRate.cap(str(Profile.setting("fps")))
	if _auto() and known.has("fps"):
		_fps = int(known.get("fps", _fps))
		_vp.scaling_3d_scale = clampf(float(known.get("scale", _cap)), min_scale, _cap)
	FrameRate.hold(_fps)


func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_drawn)
	_remember()
	_vp.scaling_3d_scale = 1.0
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	FrameRate.hold(FrameRate.cap(str(Profile.setting("fps"))))


## 화면 너비로 정한 상한. 처음과 창 크기가 바뀔 때 (PC 창 · 폴더블)
func _fit_width() -> void:
	var width := float(maxi(1, get_window().size.x))
	_cap = clampf(max_width / width, _sharp_floor, 1.0) if max_width > 0.0 else 1.0
	_vp.scaling_3d_scale = _cap
	_reset()


func _process(_delta: float) -> void:
	if not adaptive or _unseen:
		return
	if Router.busy:
		_reset()
		return
	var stamp := Time.get_ticks_usec()
	_gaps.append((stamp - _last_usec) / 1000.0)
	_last_usec = stamp
	_samples.append(RenderingServer.viewport_get_measured_render_time_gpu(_rid))
	if Time.get_ticks_msec() - _since < int(check_sec * 1000.0) or _samples.size() < MIN_FRAMES:
		return
	_judge(_measure())


## 이번 판단의 그래픽 칩 시간. 못 재는 기기는 화면에 나온 간격으로 어림하고, 0 이면 알 수 없음 (그때 _late 는 스크립트가 막은 것)
func _measure() -> float:
	_late = false
	var gpu_ms := _middle(_samples)
	if gpu_ms > 0.0:
		return gpu_ms
	var screen := DisplayServer.screen_get_refresh_rate()
	var target := mini(_fps, roundi(screen)) if screen > 1.0 else _fps
	var gap := _middle(_gaps)
	_late = gap > 1000.0 / float(target) * LATE
	gpu_ms = from_interval(gap, _middle(_works), target)
	if gpu_ms > 0.0:
		_ceiling = minf(_ceiling, maxf(min_scale, _vp.scaling_3d_scale - step))
	return gpu_ms


func _judge(gpu_ms: float) -> void:
	if gpu_ms <= 0.0:
		_calm = 0 if _late else _calm + 1
		if _calm >= up_checks:
			_calm = 0
			_try_more()
		_reset()
		return
	_calm = 0
	if _probe != Probe.NONE:
		_undo_probe()
		return
	_measured = _measured or gpu_ms > 0.0
	var now := _vp.scaling_3d_scale
	_heavy = heavy_checks(_heavy, gpu_ms, now, min_scale, mini(_fps, FrameRate.SMOOTH), light_over) if _fps < FrameRate.SMOOTH or not _auto() else 0
	_hopeless = _hopeless + 1 if gpu_ms > light_now_ms else 0
	if not light and (_heavy >= down_checks or _hopeless >= 2):
		_lighten(gpu_ms)
		return
	_roomy = _roomy + 1 if light and _fps >= FrameRate.SMOOTH and now >= _cap - 0.001 and gpu_ms < full_room_ms else 0
	if _auto():
		var fallback := FALLBACK_HIGH if DisplayServer.screen_get_refresh_rate() >= HIGH_REFRESH_HZ else FALLBACK_LOW
		var state := next_fps({ "fps": _fps, "tight": _tight, "easy": _easy }, gpu_ms, now, min_scale, gpu_budget, fallback, down_checks, up_checks, pixel_share)
		_tight = int(state["tight"])
		_easy = int(state["easy"])
		if int(state["fps"]) != _fps:
			GameLog.debug("RenderScale", "프레임 %d → %d (그래픽 칩 %.1fms, 3D %.2f배)" % [_fps, int(state["fps"]), gpu_ms, now])
			_fps = int(state["fps"])
			FrameRate.hold(_fps)
			_remember()
			_reset()
			return
	else:
		_fps = FrameRate.cap(str(Profile.setting("fps")))
	var budget := gpu_budget * 1000.0 / float(_fps)
	var next := next_scale(now, gpu_ms, budget, min_scale, _cap, step, pixel_share)
	if next > now and Time.get_ticks_msec() - _raised_msec < int(raise_cooldown_sec * 1000.0):
		next = now
	if next > now:
		_raised_msec = Time.get_ticks_msec()
	if not is_equal_approx(next, now):
		_vp.scaling_3d_scale = next
		GameLog.debug("RenderScale", "그래픽 칩 %.1fms (예산 %.1f, %d프레임) → 3D %.2f배" % [gpu_ms, budget, _fps, next])
	_reset()


## 가벼운 화면으로 바꾼다 (한 번). 바닥 셰이더는 lightened 를 듣는 쪽이 갈아 끼우고, 배율은 다음 판단부터 다시 맞춘다
func _lighten(gpu_ms: float) -> void:
	light = true
	_heavy = 0
	min_scale = light_min_scale
	_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	GameLog.info("RenderScale", "이 기기에는 무거움 (그래픽 칩 %.1fms, %d프레임, 3D %.2f배) → 가벼운 화면" % [gpu_ms, _fps, _vp.scaling_3d_scale])
	lightened.emit()
	_remember()
	_reset()


## 얼마나 남는지 모르는 기기: 제때 나오는 판단이 up_checks 번 이어지면 한 칸 선명하게, 다 올렸으면 60 프레임을 한 번 해 본다
func _try_more() -> void:
	_probe = Probe.NONE
	var now := _vp.scaling_3d_scale
	var more := minf(minf(_cap, _ceiling), now + step)
	if more > now + 0.001:
		_probe = Probe.SCALE
		_vp.scaling_3d_scale = more
	elif _auto() and _fps < FrameRate.SMOOTH and not _tried_smooth:
		_tried_smooth = true
		_probe = Probe.SMOOTH
		_slow_fps = _fps
		_fps = FrameRate.SMOOTH
		FrameRate.hold(_fps)


## 올려 본 것이 넘쳤다: 처음부터 다시 맞추지 않고 그 한 칸만 되돌린다 (천장은 _measure 가 이미 낮췄다)
func _undo_probe() -> void:
	if _probe == Probe.SCALE:
		_vp.scaling_3d_scale = maxf(min_scale, _vp.scaling_3d_scale - step)
	else:
		_fps = _slow_fps
		FrameRate.hold(_fps)
	_probe = Probe.NONE
	_reset()


func _begin() -> void:
	if _began_usec == 0:
		_began_usec = Time.get_ticks_usec()


func _drawn() -> void:
	if _began_usec > 0 and adaptive and not get_tree().paused:
		_works.append((Time.get_ticks_usec() - _began_usec) / 1000.0)
	_began_usec = 0


func _middle(list: PackedFloat32Array) -> float:
	if list.is_empty():
		return 0.0
	list.sort()
	return list[list.size() / 2]


func _reset() -> void:
	_samples.clear()
	_gaps.clear()
	_works.clear()
	_last_usec = Time.get_ticks_usec()
	_since = Time.get_ticks_msec()


func _auto() -> bool:
	return adaptive and str(Profile.setting("fps")) == FrameRate.AUTO


## 이 기기 · 이 화면 크기의 이름 (그래픽 칩 · 모델 · 창 크기)
func _device_key() -> String:
	var size := get_window().size
	return "%s|%s|%dx%d" % [RenderingServer.get_video_adapter_name(), OS.get_model_name(), size.x, size.y]


func _memory() -> Dictionary:
	if not FileAccess.file_exists(MEMORY_PATH):
		return {}
	var read: Variant = JsonIO.read(MEMORY_PATH)["data"]
	return read if read is Dictionary else {}


## 실제로 잰 적이 있을 때만, 찾은 프레임 · 배율(자동 프레임일 때)과 가벼운 화면인지를 기억한다 (다음 판은 처음부터 그 값으로. 헤드리스 테스트는 쓰지 않음)
func _remember() -> void:
	if _vp == null or not _measured or _grade != FrameRate.AUTO:
		return
	var memory := _memory()
	var known: Dictionary = memory.get(_device_key(), {})
	if _auto():
		known = { "fps": _fps, "scale": snappedf(_vp.scaling_3d_scale, 0.01) }
	elif not light:
		return
	known["light"] = light and _roomy < up_checks
	memory[_device_key()] = known
	JsonIO.write(MEMORY_PATH, memory, false)
