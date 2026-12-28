## 끊김 기록기 (개발용, 디버그 빌드 · 태그 spikes 를 단 시험판에서만 로비와 전투에 붙는다): 실제 시간으로 limit_ms 를 넘은 프레임마다 그 프레임에 있었던 일을
## GameLog("Spike") 한 줄로 남긴다 — 사건(타워 설치 · 기술 · 처치 · 맞힘 · 웨이브 · 터치), 셰이더 파이프라인 준비 수, 늘어난 텍스처 MB · 객체 수,
## 3D 배율이 바뀌었는지. 폰에서 "처음 무엇을 할 때 끊긴다"의 원인을 바로 짚는다 (adb logcat -s godot | grep Spike). docs/PERFORMANCE.md
class_name SpikeLog
extends Node

const TAG := "Spike"
## 이보다 긴 프레임을 기록 (40fps 의 25ms 를 넘어 눈에 띄는 끊김)
const LIMIT_MS := 40.0
## 한 판에 남길 최대 줄 수 (로그가 넘치지 않게)
const MAX_LINES := 60
## 이만큼마다 평균 프레임과, 60 에서 한 번 놓친 화면(SLIP_MS 넘음)의 몫을 한 줄로
const REPORT_SEC := 10.0
const SLIP_MS := 20.0

## 지금 재고 있는 것 (전투를 조립하는 단계가 제 이름을 적는다)
## 마물 수를 쉼표로 ("100,150,220")
const HORDE := "FIVE_HORDE"
const HORDE_WAIT := 5.0

static var current: SpikeLog

var _last_usec := 0
var _events: Dictionary = {}
var _lines := 0
var _scale := 1.0
var _pipelines := 0.0
var _texture_mb := 0.0
var _objects := 0.0
var _started_msec := 0
var _where := ""
## 로비에서 재는 판으로 넘어갈 때까지 (0 = 안 넘어간다)
var _hop := 0.0
var _frames := 0
var _slips := 0
var _span_ms := 0.0


## 재는 빌드인가
static func on() -> bool:
	return (OS.is_debug_build() or OS.has_feature("spikes")) and DisplayServer.get_name() != "headless"


## 마물 떼의 빠르기를 재 달라고 켰나 (HordeProbe, tools/ios_run.sh --horde)
static func horde() -> bool:
	return on() and OS.get_environment(HORDE) != ""


## 화면이 있는 디버그 빌드와, 출시와 같은 빠르기로 재려고 태그 spikes 를 단 빌드(tools/ios_run.sh --spikes)에만 붙인다 (스토어 빌드 · 헤드리스 테스트에는 아무 일도 없음)
static func attach_if_debug(host: Node) -> void:
	if on():
		var log := SpikeLog.new()
		log._where = host.name
		current = log
		host.add_child(log)
		if horde() and host is Control:
			log._hop = HORDE_WAIT


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Events.tower_built.connect(note.bind("tower_built").unbind(2))
	Events.build_failed.connect(note.bind("build_failed").unbind(1))
	Events.hero_skill_fired.connect(note.bind("skill").unbind(3))
	Events.monster_killed.connect(note.bind("kill").unbind(3))
	Events.monster_hit.connect(note.bind("hit").unbind(4))
	Events.hero_attacked.connect(note.bind("hero_attack").unbind(2))
	Events.monster_attacked.connect(note.bind("monster_attack").unbind(3))
	Events.wave_started.connect(note.bind("wave").unbind(1))
	Events.boss_spawned.connect(note.bind("boss").unbind(1))
	Events.gate_warning.connect(note.bind("gate_warning").unbind(2))
	Events.gate_spawned.connect(note.bind("gate_spawn").unbind(1))
	_started_msec = Time.get_ticks_msec()
	_last_usec = Time.get_ticks_usec()
	_scale = get_viewport().scaling_3d_scale
	_take_counts()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		note("touch")


func note(what: String) -> void:
	_events[what] = int(_events.get(what, 0)) + 1


func _process(delta: float) -> void:
	if _hop > 0.0 and not Router.busy:
		_hop -= delta
		if _hop <= 0.0:
			Router.goto(Routes.BATTLE, { "mode": "endless", "class_id": Profile.selected_class() })
	var now := Time.get_ticks_usec()
	var ms := (now - _last_usec) / 1000.0
	_last_usec = now
	_report(ms)
	var scale := get_viewport().scaling_3d_scale
	if not is_equal_approx(scale, _scale):
		note("scale %.2f->%.2f" % [_scale, scale])
		_scale = scale
	var pipelines := _pipelines if Router.busy else _pipeline_count()
	var texture_mb := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0
	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	if ms > LIMIT_MS and _lines < MAX_LINES:
		_lines += 1
		GameLog.info(TAG, "%.0fms at %.1fs %s pipelines+%d texture%+.1fMB objects%+d" % [ms, (Time.get_ticks_msec() - _started_msec) / 1000.0,
				JSON.stringify(_events), int(pipelines - _pipelines), texture_mb - _texture_mb, int(objects - _objects)])
	_events.clear()
	_pipelines = pipelines
	_texture_mb = texture_mb
	_objects = objects


func _report(ms: float) -> void:
	_frames += 1
	_slips += int(ms > SLIP_MS)
	_span_ms += ms
	if _span_ms < REPORT_SEC * 1000.0:
		return
	GameLog.info(TAG, "%s avg %.1ffps slipped %.0f%% cap %d scale %.2f%s" % [_where, _frames * 1000.0 / _span_ms, 100.0 * _slips / _frames,
			Engine.max_fps if not FrameRate.apple else OS.get_environment(FrameRate.PACE).to_int(), get_viewport().scaling_3d_scale, " light" if RenderScale.light else ""])
	_frames = 0
	_slips = 0
	_span_ms = 0.0


func _take_counts() -> void:
	_pipelines = _pipeline_count()
	_texture_mb = Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0
	_objects = Performance.get_monitor(Performance.OBJECT_COUNT)


## 엔진이 셰이더를 만드는 동안 물으면 다 만들 때까지 기다린다 (한 번에 40ms) → 로딩 중에는 묻지 않는다. 물으면 재는 도구가 멈춤을 만들어 낸다
static func _pipeline_count() -> float:
	var total := 0.0
	for monitor: Performance.Monitor in [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH,
			Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
		total += Performance.get_monitor(monitor)
	return total
