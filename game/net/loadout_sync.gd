## 장착 · 고른 것을 계정에 따라가게 (docs/SERVER.md "무엇이 어디서"): 돈이 걸리지 않은 Profile 값 몇 가지를 묶어 서버의 loadout 칸에 둔다.
## 묶는 것 = KEYS (고른 용사 · 특별 타워 셋의 부품 · 출전 덱 · 용사 무기) + 고른 스테이지. 설정(소리 · 언어 등)은 기기마다 다르게 두므로 넣지 않는다.
## 들어온 값이 사라진 id 를 가리켜도 괜찮다: Profile 의 읽는 쪽(hero_parts · weapon_of · hero_deck · selected_class)이 처음 값으로 대신한다.
class_name LoadoutSync
extends RefCounted

const KEYS: Array[String] = ["selected_class", "heroes", "hero_deck", "weapons"]
const STAGE := "stage"
const TowerRecord := preload("res://game/app/tower_record.gd")


static func pack(data: Dictionary) -> Dictionary:
	var out := {}
	for key: String in KEYS:
		if data.has(key):
			out[key] = data[key]
	var story: Variant = data.get("story")
	if story is Dictionary and str((story as Dictionary).get(STAGE, "")) != "":
		out[STAGE] = str((story as Dictionary)[STAGE])
	return out


## 서버의 loadout → Profile 데이터 (모양이 맞는 칸만)
static func unpack(data: Dictionary, loadout: Dictionary) -> void:
	for key: String in KEYS:
		var value: Variant = loadout.get(key)
		if value != null and typeof(value) == typeof(data.get(key)):
			data[key] = whole(value) if value is Dictionary or value is Array else value
	TowerRecord.split_sets(data, whole(loadout.get("presets")))
	if loadout.get(STAGE) is String and data.get("story") is Dictionary:
		(data["story"] as Dictionary)[STAGE] = str(loadout[STAGE])


## 비교용 한 줄 (사전 순서와 상관없이 같은 값이면 같은 글)
static func digest(loadout: Dictionary) -> String:
	return JSON.stringify(loadout, "", true)


## JSON에서 읽은 장착·수량 자료의 숫자 변환. 시간·비율이 있는 기록에는 쓰지 않는다.
static func whole(value: Variant) -> Variant:
	if value is Dictionary:
		var out := {}
		for key: Variant in value:
			out[key] = whole((value as Dictionary)[key])
		return out
	if value is Array:
		var list := []
		for item: Variant in value:
			list.append(whole(item))
		return list
	return int(value) if value is float else value
