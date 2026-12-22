## 전투 화질 · 프레임 자동 조절 (HUD 글자 · 그림은 화면 해상도 그대로). 폰 그래픽 칩의 일은 3D 로 칠하는 점 수에 거의 비례한다.
## - 큰 화면(FHD+ · QHD+)은 3D 를 render.max_3d_width 점 너비 가까이로 그려 늘린다 (S20 기본 1080×2400 이면 0.67배 = 점 44%)
## - 그래픽 칩 시간(check_sec 동안의 중앙값 — 처음 셰이더 준비 같은 한 번의 멈칫에 흔들리지 않게)이 한 프레임 예산
##   (프레임 상한 × gpu_budget)을 넘으면 그만큼 min_scale 까지 낮추고, 한 칸 올려도(점 수 비례로 어림) 예산 안이면 올린다
## - 화면 프레임이 자동(FrameRate)이면: 3D 를 최저로 내려도 60 이 넘치는 판단이 fps_down_checks 번 이어지면 40(120Hz 화면, 60Hz 는 30)으로
##   고정한다 — 60 과 40 이 섞여 끊겨 보이는 것보다 고른 40 이 부드럽고, 예산이 늘어 3D 를 다시 선명하게 올릴 수 있다.
##   최저 3D 로 60 이 여유 있게 들어간다는 판단이 fps_up_checks 번 이어지면 60 으로 돌아간다.
## - 기기마다 마지막에 찾은 프레임 · 배율을 user://device_perf.json 에 기억해 다음 판은 거기서 시작한다 (계정과 함께 옮겨지지 않는 기기 값).
## 바꾸는 것은 check_sec 마다 한 번 (배율을 바꿀 때 렌더 버퍼를 다시 만들어 잠깐 멈칫하므로 자주 흔들지 않는다). 값은 balance.json render.
## 시간은 실제 시간으로 잰다 (전투 2배속 Engine.time_scale 의 영향을 받지 않게). 3D 가장자리 다듬기(fxaa · msaa_3d)도 여기서. docs/PERFORMANCE.md
class_name RenderScale
extends Node

const RAISE_MARGIN := 0.85
const MEMORY_PATH := "user://device_perf.json"
## 이 주사율 이상인 화면은 60 을 못 지킬 때 40 (3번 갱신마다 1프레임), 아래는 30 (2번마다)
const HIGH_REFRESH_HZ := 90.0
const FALLBACK_HIGH := 40
const FALLBACK_LOW := 30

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

var _vp: Viewport
var _rid: RID
var _cap := 1.0
var _samples := PackedFloat32Array()
var _since := 0
var _fps := FrameRate.SMOOTH
var _tight := 0
var _easy := 0
var _measured := false
var _raised_msec := -1000000


## 배율을 from → to 로 바꿨을 때의 그래픽 칩 시간 어림: share 만큼은 점 수에 비례하고 나머지는 그대로
## (S20+ 에서 점을 56% 줄이면 시간은 40% 줄었다 → 약 0.7. 1.0 이면 모두 점 수 비례)
static func estimate(gpu_ms: float, from: float, to: float, share: float) -> float:
	return gpu_ms * ((1.0 - share) + share * (to * to) / (from * from))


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
	max_width = float(GameDB.bal("render.max_3d_width", max_width))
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
	_vp = get_viewport()
	_vp.msaa_3d = Viewport.MSAA_4X if msaa >= 4 else (Viewport.MSAA_2X if msaa >= 2 else Viewport.MSAA_DISABLED)
	_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if fxaa else Viewport.SCREEN_SPACE_AA_DISABLED
	_rid = _vp.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_rid, true)
	get_window().size_changed.connect(_fit_width)
	_fit_width()
	_fps = FrameRate.cap(str(Profile.setting("fps")))
	if _auto():
		var known: Dictionary = _memory().get(_device_key(), {})
		if not known.is_empty():
			_fps = int(known.get("fps", _fps))
			_vp.scaling_3d_scale = clampf(float(known.get("scale", _cap)), min_scale, _cap)
	Engine.max_fps = _fps


func _exit_tree() -> void:
	_remember()
	_vp.scaling_3d_scale = 1.0
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	Engine.max_fps = FrameRate.cap(str(Profile.setting("fps")))


## 화면 너비로 정한 상한. 처음과 창 크기가 바뀔 때 (PC 창 · 폴더블)
func _fit_width() -> void:
	var width := float(maxi(1, get_window().size.x))
	_cap = clampf(max_width / width, min_scale, 1.0) if max_width > 0.0 else 1.0
	_vp.scaling_3d_scale = _cap
	_reset()


func _process(_delta: float) -> void:
	if not adaptive:
		return
	_samples.append(RenderingServer.viewport_get_measured_render_time_gpu(_rid))
	if Time.get_ticks_msec() - _since < int(check_sec * 1000.0):
		return
	_samples.sort()
	var gpu_ms := _samples[_samples.size() / 2]
	_measured = _measured or gpu_ms > 0.0
	var now := _vp.scaling_3d_scale
	if _auto():
		var fallback := FALLBACK_HIGH if DisplayServer.screen_get_refresh_rate() >= HIGH_REFRESH_HZ else FALLBACK_LOW
		var state := next_fps({ "fps": _fps, "tight": _tight, "easy": _easy }, gpu_ms, now, min_scale, gpu_budget, fallback, down_checks, up_checks, pixel_share)
		_tight = int(state["tight"])
		_easy = int(state["easy"])
		if int(state["fps"]) != _fps:
			GameLog.debug("RenderScale", "프레임 %d → %d (그래픽 칩 %.1fms, 3D %.2f배)" % [_fps, int(state["fps"]), gpu_ms, now])
			_fps = int(state["fps"])
			Engine.max_fps = _fps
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


func _reset() -> void:
	_samples.clear()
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


## 자동 프레임이고 실제로 잰 적이 있을 때만, 찾은 프레임 · 배율을 기억한다 (다음 판은 처음부터 그 값으로. 헤드리스 테스트는 쓰지 않음)
func _remember() -> void:
	if not _auto() or _vp == null or not _measured:
		return
	var memory := _memory()
	memory[_device_key()] = { "fps": _fps, "scale": snappedf(_vp.scaling_3d_scale, 0.01) }
	JsonIO.write(MEMORY_PATH, memory, false)
