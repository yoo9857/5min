## 런타임 데이터 (autoload: GameDB)
## - data/config/balance.json  : 손으로 고치는 설정값
## - data/generated/*.json     : tools/build_data.gd 가 CSV 에서 만든 검증된 압축 데이터 (직접 수정 금지)
## 빌드 단계에서 타입 검증이 끝났으므로 여기선 존재·교차 규칙만 확인하고, 문제 항목은 버리고 계속 진행한다.
extends Node

const TAG := "GameDB"
const BALANCE_PATH := "res://data/config/balance.json"
const GENERATED_DIR := "res://data/generated/"

var balance: Dictionary = {}
var classes: Dictionary = {}
var monsters: Dictionary = {}
var waves: Array = []
var upgrades: Array = []
var towers: Dictionary = {}
var load_errors: PackedStringArray = []


func _ready() -> void:
	reload()


func reload() -> bool:
	load_errors.clear()
	balance = _read_dict(BALANCE_PATH)
	classes = _read_dict(GENERATED_DIR + "classes.json")
	monsters = _read_dict(GENERATED_DIR + "monsters.json")
	waves = _read_list(GENERATED_DIR + "waves.json").filter(_wave_ok)
	upgrades = _read_list(GENERATED_DIR + "upgrades.json")
	towers = _read_dict(GENERATED_DIR + "towers.json")
	if load_errors.is_empty():
		GameLog.info(TAG, "데이터 로드: 직업 %d, 몬스터 %d, 웨이브 %d, 카드 %d, 타워 %d"
				% [classes.size(), monsters.size(), waves.size(), upgrades.size(), towers.size()])
	else:
		GameLog.warn(TAG, "데이터 문제 %d건 — 해당 항목 제외하고 진행" % load_errors.size())
	return load_errors.is_empty()



## "circle.max_hp" 처럼 점 경로 가능. 없거나 타입이 다르면 default.
func bal(path: String, default: Variant) -> Variant:
	var node: Variant = balance
	for key: String in path.split("."):
		if node is Dictionary and (node as Dictionary).has(key):
			node = node[key]
		else:
			GameLog.warn_once("bal:" + path, TAG, "balance.%s 없음 → 기본값 %s" % [path, str(default)])
			return default
	var both_numbers := (node is int or node is float) and (default is int or default is float)
	if typeof(node) != typeof(default) and not both_numbers:
		GameLog.warn_once("baltype:" + path, TAG, "balance.%s 타입 불일치 → 기본값" % path)
		return default
	if default is int:
		return int(node)
	if default is float:
		return float(node)
	return node


func get_class_def(id: String) -> Dictionary:
	if classes.has(id):
		return classes[id]
	GameLog.error(TAG, "알 수 없는 직업 '%s'" % id)
	return classes.values()[0] if not classes.is_empty() else {}


func get_monster(id: String) -> Dictionary:
	if monsters.has(id):
		return monsters[id]
	GameLog.error(TAG, "알 수 없는 몬스터 '%s'" % id)
	return {}


## 테스트용 공개
func parse_json_text(text: String, context: String) -> Variant:
	var res := JsonIO.parse(text, context)
	if res["error"] != "":
		_fail(res["error"])
	return res["data"]



func _read_dict(path: String) -> Dictionary:
	var res := JsonIO.read(path)
	if res["error"] != "":
		_fail(res["error"])
	elif not (res["data"] is Dictionary):
		_fail("%s 최상위는 객체여야 함" % path)
	else:
		return res["data"]
	return {}


func _read_list(path: String) -> Array:
	var res := JsonIO.read(path)
	if res["error"] != "":
		_fail(res["error"])
	elif not (res["data"] is Array):
		_fail("%s 최상위는 배열이어야 함" % path)
	else:
		return res["data"]
	return []


## CSV 한 줄 검사로는 못 잡는 교차 규칙
func _wave_ok(e: Variant) -> bool:
	if not (e is Dictionary) or not monsters.has(e.get("monster", "")):
		return _fail("웨이브 몬스터 없음: %s" % str(e))
	if float(e.get("end", 0)) <= float(e.get("start", 0)):
		return _fail("웨이브 end ≤ start: %s" % str(e))
	return true


func _fail(msg: String) -> bool:
	load_errors.append(msg)
	GameLog.error(TAG, msg)
	return false
