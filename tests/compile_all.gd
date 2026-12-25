## 모든 .gd 를 한 번에 읽어 컴파일한다 (경고 = 오류, project.godot 의 debug/gdscript/warnings). 종료 코드 = 못 읽은 파일 수.
##   godot --headless --path . res://tests/compile_all.tscn        또는  bash tools/check_scripts.sh <godot>
## 스크립트마다 Godot 을 새로 띄우면 몇 분이 걸린다. 게임을 켠 채 읽으므로 autoload 이름도 진짜로 확인된다.
extends Node

const ErrorWatch := preload("res://tests/error_watch.gd")
const ROOTS: Array[String] = ["res://core", "res://game", "res://tools", "res://tests"]
const MAX_EXIT_CODE := 125


func _ready() -> void:
	var watch := ErrorWatch.new()
	OS.add_logger(watch)
	var count := 0
	var broken := 0
	for root: String in ROOTS:
		for path: String in _scripts(root):
			count += 1
			var script := load(path) as GDScript
			var hits := watch.take()
			if script == null or not hits.is_empty():
				broken += 1
				printerr("✗ ", path)
				for hit: String in hits:
					printerr("    ", hit)
	OS.remove_logger(watch)
	print("스크립트 검사: %d개, 오류 %d개" % [count, broken])
	get_tree().quit(mini(broken, MAX_EXIT_CODE))


func _scripts(dir: String) -> Array[String]:
	var out: Array[String] = []
	for file: String in DirAccess.get_files_at(dir):
		if file.get_extension() == "gd":
			out.append(dir.path_join(file))
	for child: String in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(child)))
	return out
