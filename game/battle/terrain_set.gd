## 지형 세트(data/config/terrain/<이름>.json) 읽기: 바닥 재질 · 스탬프 · 무늬 말고도 그 전장이 심는 소품(scenery)을 고른다.
## 소품의 칸 번호는 어느 세트나 같은 구실이다 (MapView: 0~3 나무, 4 덤불, 5 · 6 바위, 7 그루터기 …). 숲에 없는 칸은 extras 로 더한다.
## 로딩 화면(ArrivalCache)도 부르므로 전투 클래스를 이름으로 부르지 않는다.
extends RefCounted

const DIR := "res://data/config/terrain/%s.json"
const ART := "res://art/sprites/"
## [스프라이트 id, 가장 큰 칸의 월드 높이, 프레임별 흔들림]
const FOREST: Array = [
	["props_forest", 3.8, [0.05, 0.05, 0.04, 0.05, 0.06, 0.0, 0.0, 0.0]],
	["props_detail", 0.75, [0.12, 0.1, 0.1, 0.1, 0.1, 0.1, 0.08, 0.06, 0.1, 0.0, 0.0, 0.0]],
]

const LAND := "res://art/terrain/"
## 성 안(court)이면 언제나 쓰는 그림
const COURT: Array[String] = ["water_net", "landmarks/round", "landmarks/medal", "landmarks/floor_marks",
	"sluice/wall", "sluice/cap", "sluice/quay", "sluice/kerb", "sluice/plank", "sluice/beam"]

static var _read := {}


static func config(id: String) -> Dictionary:
	if not _read.has(id):
		var data: Variant = JsonIO.read(DIR % id)["data"]
		_read[id] = data if data is Dictionary else {}
	return _read[id]


static func scenery(id: String) -> Dictionary:
	return config(id).get("scenery", {})


static func props(id: String) -> Array:
	return scenery(id).get("sets", FOREST)


## 성 안의 전장이 읽는 그림: 늘 쓰는 것과, 지도 파일(court)이 이름으로 부르는 건물 · 벽 장식
static func court_pictures(court: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for picture: String in COURT:
		out.append(LAND + picture + ".png")
	_named(court, out)
	return out


static func _named(part: Variant, out: Array[String]) -> void:
	if part is String:
		var path := LAND + "landmarks/%s.png" % part
		if path not in out and ResourceLoader.exists(path):
			out.append(path)
	elif part is Array:
		for piece: Variant in part:
			_named(piece, out)
	elif part is Dictionary:
		for piece: Variant in (part as Dictionary).values():
			_named(piece, out)


## 이 세트로 그리는 전장이 읽는 그림 전부 (바닥 · 스탬프 · 무늬 · 큰 물건 · 소품)
static func pictures(id: String) -> Array[String]:
	var out: Array[String] = []
	var set_def := config(id)
	for layer: Dictionary in (set_def.get("layers", {}) as Dictionary).values():
		if not str(layer["texture"]) in out:
			out.append(str(layer["texture"]))
	for stamp: Dictionary in set_def.get("stamps", []):
		out.append(str(stamp["texture"]))
	out.append(str((set_def.get("decals", {}) as Dictionary).get("texture", "")))
	out.append_array(scenery(id).get("pictures", []))
	for entry: Array in props(id):
		if ResourceLoader.exists(ART + "%s/%s_sheet.png" % [entry[0], entry[0]]):
			out.append(ART + "%s/%s_sheet.png" % [entry[0], entry[0]])
			continue
		var n := 0
		while ResourceLoader.exists(ART + "%s/frame_%02d.png" % [entry[0], n]):
			out.append(ART + "%s/frame_%02d.png" % [entry[0], n])
			n += 1
	return out
