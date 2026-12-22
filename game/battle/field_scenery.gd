## 정해진 시드와 배치 순서를 유지하면서 전경과 배경을 한 묶음씩 준비한다.
extends RefCounted

enum Step { WATER, PORTALS, SETS, FOREST, DETAILS, MESHES, SHADOWS, MARKS, PASS, DONE }

var step := Step.WATER


func advance(field: MapView) -> bool:
	var layout := field._layout
	match step:
		Step.WATER:
			field._add_river()
			field._add_ponds()
			field._add_bridges()
		Step.PORTALS:
			field._add_portals(layout)
		Step.SETS:
			for s: Array in MapView.PROP_SETS:
				field._sets.append(field._load_prop_set(s[0],s[1]))
		Step.FOREST:
			if field._has_set(MapView.FOREST_SET):
				field._plant_props(MapView.extent_of(layout))
		Step.DETAILS:
			if field._has_set(MapView.DETAIL_SET):
				field._plant_details()
		Step.MESHES:
			field._build_prop_meshes()
		Step.SHADOWS:
			field._shadows.bake(field)
		Step.MARKS:
			if not layout.terrain.get("landmarks",[]).is_empty():
				var marks := preload("res://game/battle/stage_landmarks.gd").new()
				field.add_child(marks)
				marks.build(layout)
		Step.PASS:
			if layout.terrain.has("winter"):
				preload("res://game/battle/pass_sites.gd").new().build(field,layout)
		Step.DONE:
			return true
	step = (int(step)+1) as Step
	return step == Step.DONE
