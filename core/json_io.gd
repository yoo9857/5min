## JSON 파일 안전 입출력 (시리즈 공용). 실패해도 예외 대신 null/false + 오류 문자열.
class_name JsonIO
extends RefCounted


## 결과: { "data": Variant(null=실패), "error": String }
static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return { "data": null, "error": "%s 파일 없음" % path }
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		return { "data": null, "error": "%s 비어 있거나 읽기 실패 (%s)" % [path, error_string(FileAccess.get_open_error())] }
	return parse(text, path)


static func parse(text: String, context: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK:
		return { "data": null, "error": "%s %d번째 줄 JSON 오류: %s" % [context, json.get_error_line(), json.get_error_message()] }
	return { "data": json.data, "error": "" }


## JSON 의 [x, y] → 좌표. 모양이 다르면 fallback
static func vec2(v: Variant, fallback: Vector2) -> Vector2:
	if v is Array and (v as Array).size() >= 2:
		return Vector2(float(v[0]), float(v[1]))
	return fallback


## minify=true 면 공백 없이 저장 (런타임용). 정렬 고정으로 diff 가 안정적.
static func write(path: String, data: Variant, minify: bool = true) -> String:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return "%s 쓰기 실패 (%s)" % [path, error_string(FileAccess.get_open_error())]
	f.store_string(JSON.stringify(data, "" if minify else "\t", true))
	f.close()
	return ""
