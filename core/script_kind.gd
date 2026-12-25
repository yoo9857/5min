## 스크립트 파일의 종류를 바로 답한다 (늘 "GDScript" — 엔진이 내는 답과 같다). 읽기는 하지 않고 엔진의 읽기 담당에게 넘긴다.
## 엔진은 스크립트를 읽을 때 자동 로드나 다른 클래스의 함수를 부르는 줄마다 그 파일의 종류를 다시 묻고, 그때마다
## 없는 "<이름>.gd.import" 를 디스크에서 찾는다. 한 줄에 1ms 라 로비 스크립트만 7초 가운데 4초가 이것이었다 (docs/PERFORMANCE.md "첫 화면").
## 맨 앞에 서야 먼저 답하므로 가장 먼저 켜지는 자동 로드(GameLog)가 만들어질 때 등록한다
extends ResourceFormatLoader


static func install() -> void:
	ResourceLoader.add_resource_format_loader(new(), true)


func _get_resource_type(path: String) -> String:
	return "GDScript" if path.ends_with(".gd") else ""


func _get_resource_uid(_path: String) -> int:
	return ResourceUID.INVALID_ID


func _recognize_path(_path: String, _type: StringName) -> bool:
	return false


func _handles_type(_type: StringName) -> bool:
	return false


func _get_recognized_extensions() -> PackedStringArray:
	return PackedStringArray()
