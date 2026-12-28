## 정해진 시드와 배치 순서를 유지하면서 전경과 배경을 한 묶음씩 준비한다.
## 나무 · 풀 자리를 고르는 계산(한 판에 1만 번 넘게)은 로딩 화면이 도는 동안(threaded) 다른 스레드가 한다: 제 난수와 제 목록만 쓰고
## 노드는 만들지 않으므로 결과가 한 스레드에서 할 때와 같다. 성 안(court)은 심으면서 노드를 세우므로 여기서 한다.
extends RefCounted

enum Step { WATER, PORTALS, SETS, FOREST, DETAILS, MESHES, SHADOWS, MARKS, PASS, DONE }

const CAMP := preload("res://game/battle/war_camp.gd")
const SCENES := preload("res://game/battle/stage_scenes.gd")
const FIELD := preload("res://game/battle/war_field.gd")
const WIND := preload("res://game/battle/war_wind.gd")
const MIST := preload("res://game/battle/war_mist.gd")
const COURT := preload("res://game/battle/court_dress.gd")
const STONEWORK := preload("res://game/battle/stonework.gd")
const Background := preload("res://core/background.gd")
var step := Step.WATER
var threaded := false
var _job := -1
var _camp: CAMP
## 이야기 전장의 장면 (stories.json 에 적힌 맵만)
var _scenes: SCENES


func advance(field: MapView) -> bool:
	var layout := field._layout
	if _job >= 0:
		if not WorkerThreadPool.is_task_completed(_job):
			return false
		Background.join(_job)
		_job = -1
		step = (int(step)+1) as Step
		return false
	if threaded and (step == Step.DETAILS or (step == Step.FOREST and layout.court == null)):
		_job = Background.run(_grow.bind(field, layout) if step == Step.FOREST else _sprinkle.bind(field, layout), "Scenery")
		return false
	match step:
		Step.WATER when layout.court != null:
			STONEWORK.new().build(field,layout)
		Step.WATER:
			field._add_river()
			field._add_ponds()
			field._add_bridges()
		Step.PORTALS:
			field._add_portals(layout)
		Step.SETS:
			var set_id := str(layout.terrain.get("set",MapView.DEFAULT_TERRAIN_SET))
			field._scenery = MapView.SET.scenery(set_id)
			field._props.read(MapView.SET.props(set_id))
			if layout.court == null and not SCENES.story(layout.map_id).is_empty():
				_scenes = SCENES.new()
				field._props.read(SCENES.props())
		Step.FOREST:
			_grow(field,layout)
		Step.DETAILS:
			_sprinkle(field,layout)
		Step.MESHES:
			field._props.build(field,layout,field._instances,field._scenery.get("alive",[MapView.FOREST_SET,MapView.DETAIL_SET]))
		Step.SHADOWS:
			field._shadows.bake(field,layout,field._props.lit if _camp != null else (func(_p: Vector2) -> Vector3: return COURT.SLANT) if layout.court != null else Callable())
		Step.MARKS when layout.court != null:
			COURT.new().raise(field,layout)
		Step.MARKS:
			if not layout.terrain.get("landmarks",[]).is_empty():
				var marks := preload("res://game/battle/stage_landmarks.gd").new()
				field.add_child(marks)
				marks.build(layout)
		Step.PASS:
			if layout.terrain.has("winter"):
				preload("res://game/battle/pass_sites.gd").new().build(field,layout)
			if _camp != null:
				var fires := FIELD.new()
				field.add_child(fires)
				fires.build(layout,_camp.fires,_camp.falls)
				_camp.lines.build(field,layout)
			else:
				_breathe(field,layout)
		Step.DONE:
			return true
	step = (int(step)+1) as Step
	return step == Step.DONE


## 큰 것들: 진지 · 나무 · 바위
func _grow(field: MapView,layout: MapLayout) -> void:
	if layout.terrain.has("war"):
		_camp = CAMP.new()
		_camp.plant(field,layout)
	if layout.court != null:
		COURT.new().plant(field,layout)
	elif field._props.has(MapView.FOREST_SET):
		field._plant_props(MapView.extent_of(layout))


## 작은 것들: 풀 · 꽃 · 자갈, 이야기 전장의 장면
func _sprinkle(field: MapView,layout: MapLayout) -> void:
	if _camp != null:
		_camp.settle()
		field._props.light(_camp.fires)
	if field._props.has(MapView.DETAIL_SET) and (layout.court == null or layout.court.isle()):
		field._plant_details()
	if _scenes != null:
		_scenes.plant(field,layout)
		field._props.light(_scenes.fires)


## 이야기 전장의 숨: 장면의 모닥불과 등불, 낮은 안개, 골렘의 발자국, 숲바람 · 눈보라
func _breathe(field: MapView,layout: MapLayout) -> void:
	var story := SCENES.story(layout.map_id)
	if _scenes != null and not _scenes.fires.is_empty():
		var fires := FIELD.new()
		field.add_child(fires)
		fires.build(layout,_scenes.fires)
	if story.has("mist") and not RenderScale.light:
		var mist := MIST.new()
		field.add_child(mist)
		mist.build(layout,story["mist"])
	if story.has("steps"):
		var steps := preload("res://game/battle/giant_steps.gd").new()
		field.add_child(steps)
		steps.build(layout,str(story["steps"]))
	var wind := WIND.new()
	field.add_child(wind)
	wind.build(SCENES.breeze(layout))
