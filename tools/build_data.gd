## 데이터 빌드: data/source/*.csv → 검증 → data/generated/*.json (압축)
## 실행:  godot --headless --path . --script res://tools/build_data.gd
##        (--check 를 붙이면 파일을 쓰지 않고 검증만)
## 오류가 하나라도 있으면 종료 코드 1, generated 는 건드리지 않는다 (반쯤 깨진 데이터 방지).
extends SceneTree

const CsvTableT := preload("res://core/csv_table.gd")
const JsonIOT := preload("res://core/json_io.gd")
const SCHEMA_PATH := "res://data/schema.json"
const SOURCE_DIR := "res://data/source/"
const OUT_DIR := "res://data/generated/"


func _init() -> void:
	var check_only := "--check" in OS.get_cmdline_user_args() or "--check" in OS.get_cmdline_args()
	quit(_run(check_only))


func _run(check_only: bool) -> int:
	var schema_res := JsonIOT.read(SCHEMA_PATH)
	if schema_res["data"] == null or not (schema_res["data"] is Dictionary):
		printerr("스키마 읽기 실패: ", schema_res["error"])
		return 1
	var schema: Dictionary = schema_res["data"]
	var tables: Dictionary = schema.get("tables", {})
	var built := {}
	var known_keys := {}
	var manifest := { "schema_version": schema.get("version", 1), "tables": {} }
	var errors := PackedStringArray()

	# 스키마에 적힌 순서대로 (ref 대상 테이블이 먼저 와야 함)
	for table_name: String in tables:
		var src: String = SOURCE_DIR + str(table_name) + ".csv"
		var conv := CsvTableT.new()
		var data: Variant = conv.build(src, tables[table_name], known_keys)
		errors.append_array(conv.errors)
		built[table_name] = data
		known_keys[table_name] = (data as Dictionary).keys() if data is Dictionary else []
		var rows: int = data.size()
		manifest["tables"][table_name] = { "rows": rows, "source_md5": _normalized_md5(src) }
		print("  %-10s %3d행" % [table_name, rows])

	if not errors.is_empty():
		printerr("\n데이터 오류 %d건 — generated 는 갱신하지 않음:" % errors.size())
		for e: String in errors:
			printerr("  ✗ ", e)
		return 1
	if check_only:
		print("검증 통과 (--check: 파일은 쓰지 않음)")
		return 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	for table_name: String in built:
		var err := JsonIOT.write(OUT_DIR + table_name + ".json", built[table_name])
		if err != "":
			printerr(err)
			return 1
	var merr := JsonIOT.write(OUT_DIR + "manifest.json", manifest, false)
	if merr != "":
		printerr(merr)
		return 1
	print("빌드 완료 → ", OUT_DIR)
	return 0


func _normalized_md5(path: String) -> String:
	return FileAccess.get_file_as_string(path).replace("\r\n", "\n").md5_text()
