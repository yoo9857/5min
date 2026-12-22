## 끊김 기록기 (개발용, 디버그 빌드에서만 전투에 붙는다): 실제 시간으로 limit_ms 를 넘은 프레임마다 그 프레임에 있었던 일을
## GameLog("Spike") 한 줄로 남긴다 — 사건(타워 설치 · 기술 · 처치 · 맞힘 · 웨이브 · 터치), 셰이더 파이프라인 준비 수, 늘어난 텍스처 MB · 객체 수,
## 3D 배율이 바뀌었는지. 폰에서 "처음 무엇을 할 때 끊긴다"의 원인을 바로 짚는다 (adb logcat -s godot | grep Spike). docs/PERFORMANCE.md
class_name SpikeLog
extends Node

const TAG := "Spike"
## 이보다 긴 프레임을 기록 (40fps 의 25ms 를 넘어 눈에 띄는 끊김)
const LIMIT_MS := 40.0
## 한 판에 남길 최대 줄 수 (로그가 넘치지 않게)
const MAX_LINES := 60

var _last_usec := 0
var _events: Dictionary = {}
var _lines := 0
var _scale := 1.0
var _pipelines := 0.0
var _texture_mb := 0.0
var _objects := 0.0
var _started_msec := 0


## 화면이 있는 디버그 빌드에서만 붙인다 (출시 빌드 · 헤드리스 테스트에는 아무 일도 없음)
static func attach_if_debug(host: Node) -> void:
	if OS.is_debug_build() and DisplayServer.get_name() != "headless":
		host.add_child(SpikeLog.new())


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Events.tower_built.connect(_note.bind("tower_built").unbind(2))
	Events.build_failed.connect(_note.bind("build_failed").unbind(1))
	Events.hero_skill_fired.connect(_note.bind("skill").unbind(3))
	Events.monster_killed.connect(_note.bind("kill").unbind(3))
	Events.monster_hit.connect(_note.bind("hit").unbind(3))
	Events.hero_attacked.connect(_note.bind("hero_attack").unbind(2))
	Events.monster_attacked.connect(_note.bind("monster_attack").unbind(3))
	Events.wave_started.connect(_note.bind("wave").unbind(1))
	Events.boss_spawned.connect(_note.bind("boss").unbind(1))
	Events.gate_warning.connect(_note.bind("gate_warning").unbind(2))
	Events.gate_spawned.connect(_note.bind("gate_spawn").unbind(1))
	_started_msec = Time.get_ticks_msec()
	_last_usec = Time.get_ticks_usec()
	_scale = get_viewport().scaling_3d_scale
	_take_counts()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		_note("touch")


func _note(what: String) -> void:
	_events[what] = int(_events.get(what, 0)) + 1


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last_usec) / 1000.0
	_last_usec = now
	var scale := get_viewport().scaling_3d_scale
	if not is_equal_approx(scale, _scale):
		_note("scale %.2f->%.2f" % [_scale, scale])
		_scale = scale
	var pipelines := _pipeline_count()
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


func _take_counts() -> void:
	_pipelines = _pipeline_count()
	_texture_mb = Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0
	_objects = Performance.get_monitor(Performance.OBJECT_COUNT)


static func _pipeline_count() -> float:
	var total := 0.0
	for monitor: Performance.Monitor in [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH,
			Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
		total += Performance.get_monitor(monitor)
	return total
