## CSV → 타입 검증된 데이터 변환기 (시리즈 공용, 게임 내용을 모른다).
## 규칙은 data/schema.json 의 테이블 정의로 받는다.
##
## 컬럼 정의 예:
##   "max_hp":        { "type": "float", "min": 1 }
##   "target":        { "type": "enum", "values": ["circle", "player"] }
##   "monster":       { "type": "ref", "table": "monsters" }
##   "label":         { "type": "string", "required": false, "default": "" }
##   "attack.damage": { "type": "float" }      ← 점(.)은 중첩 객체로 변환
## 지원 타입: string, int, float, bool, color, enum, ref
##
## CSV 규칙: 첫 줄 = 헤더, '#' 으로 시작하는 줄 = 주석, 빈 줄 무시, 엑셀 UTF-8(BOM) 허용.
class_name CsvTable
extends RefCounted

const TYPES := ["string", "int", "float", "bool", "color", "enum", "ref"]

var errors: PackedStringArray = []


## known_keys: 이미 빌드된 테이블의 키 목록 { "monsters": ["slime", ...] } (ref 검사용)
## 반환: output="map" 이면 Dictionary(key → row), "list" 면 Array
func build(path: String, table: Dictionary, known_keys: Dictionary) -> Variant:
	var name: String = path.get_file()
	var columns: Dictionary = table.get("columns", {})
	var output: String = table.get("output", "list")
	var key_col: String = table.get("key", "")
	var result: Variant = []
	if output == "map":
		result = {}
	if columns.is_empty():
		_err(name, 0, "스키마에 columns 가 없음")
		return result
	for col: String in columns:
		var t: String = columns[col].get("type", "")
		if not (t in TYPES):
			_err(name, 0, "컬럼 '%s' 의 타입 '%s' 은 지원하지 않음" % [col, t])
			return result

	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		_err(name, 0, "열기 실패 (%s)" % error_string(FileAccess.get_open_error()))
		return result

	var header := PackedStringArray()
	var line_no := 0
	while not f.eof_reached():
		var cells := f.get_csv_line()
		line_no += 1
		if cells.size() == 0 or (cells.size() == 1 and cells[0].strip_edges() == ""):
			continue
		if cells[0].strip_edges().begins_with("#"):
			continue
		if header.is_empty():
			header = _read_header(cells, columns, name)
			if header.is_empty():
				return result
			continue
		var row := _convert_row(cells, header, columns, known_keys, name, line_no)
		if row.is_empty():
			continue
		if output == "map":
			var key: String = str(row.get(key_col, ""))
			if key == "":
				_err(name, line_no, "키 컬럼 '%s' 이 비어 있음" % key_col)
			elif result.has(key):
				_err(name, line_no, "키 '%s' 중복" % key)
			else:
				result[key] = _nest(row)
		else:
			result.append(_nest(row))
	if header.is_empty():
		_err(name, 0, "헤더 줄이 없음")
	return result


func _read_header(cells: PackedStringArray, columns: Dictionary, name: String) -> PackedStringArray:
	var header := PackedStringArray()
	for c in cells:
		header.append(c.strip_edges().trim_prefix("﻿"))
	for col: String in columns:
		var required: bool = columns[col].get("required", true)
		if required and not (col in header):
			_err(name, 1, "필수 컬럼 '%s' 없음" % col)
			return PackedStringArray()
	for h: String in header:
		if h != "" and not columns.has(h):
			_err(name, 1, "스키마에 없는 컬럼 '%s' (오타?)" % h)
			return PackedStringArray()
	return header


func _convert_row(cells: PackedStringArray, header: PackedStringArray, columns: Dictionary,
		known_keys: Dictionary, name: String, line_no: int) -> Dictionary:
	var row := {}
	var ok := true
	for col: String in columns:
		var spec: Dictionary = columns[col]
		var idx := header.find(col)
		var raw := cells[idx].strip_edges() if idx >= 0 and idx < cells.size() else ""
		if raw == "":
			if spec.get("required", true):
				_err(name, line_no, "'%s' 값이 비어 있음" % col)
				ok = false
			elif spec.has("default"):
				row[col] = spec["default"]
			continue
		var v: Variant = _convert(raw, spec, known_keys)
		if v == null:
			_err(name, line_no, "'%s' 값 '%s' 이(가) %s 규칙에 맞지 않음" % [col, raw, _describe(spec)])
			ok = false
		else:
			row[col] = v
	return row if ok else {}


func _convert(raw: String, spec: Dictionary, known_keys: Dictionary) -> Variant:
	var v: Variant = null
	match spec["type"]:
		"string":
			v = raw
		"int":
			if raw.is_valid_int():
				v = raw.to_int()
		"float":
			if raw.is_valid_float():
				v = raw.to_float()
		"bool":
			var low := raw.to_lower()
			if low in ["true", "1", "y", "yes", "o"]:
				v = true
			elif low in ["false", "0", "n", "no", "x"]:
				v = false
		"color":
			if Color.html_is_valid(raw):
				v = "#" + raw.trim_prefix("#").to_lower()
		"enum":
			if raw in spec.get("values", []):
				v = raw
		"ref":
			if raw in known_keys.get(spec.get("table", ""), []):
				v = raw
	if (v is int or v is float):
		if spec.has("min") and v < spec["min"]:
			return null
		if spec.has("max") and v > spec["max"]:
			return null
	return v


## "attack.damage" → { "attack": { "damage": ... } }
func _nest(row: Dictionary) -> Dictionary:
	var out := {}
	for col: String in row:
		var parts: PackedStringArray = col.split(".")
		var node: Dictionary = out
		for i in parts.size() - 1:
			if not node.has(parts[i]):
				node[parts[i]] = {}
			node = node[parts[i]]
		node[parts[-1]] = row[col]
	return out


func _describe(spec: Dictionary) -> String:
	match spec["type"]:
		"enum": return "enum%s" % str(spec.get("values", []))
		"ref": return "%s 테이블의 키" % spec.get("table", "?")
		_:
			var s: String = spec["type"]
			if spec.has("min"): s += " ≥%s" % str(spec["min"])
			if spec.has("max"): s += " ≤%s" % str(spec["max"])
			return s


func _err(file: String, line: int, msg: String) -> void:
	errors.append("%s:%d  %s" % [file, line, msg])
