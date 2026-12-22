## 타워 조립 세트와 발견 기록. 프로필을 파일에 쓰는 일은 호출자가 한 번만 맡는다.
extends RefCounted

const PRESETS := 3


## 조립 세트: 히어로 타워마다 조립을 PRESETS 벌 저장해 두고 바꿔 쓴다. 늘 "지금 고른 세트"를 고치는 것 — 부품을 끼우면 그 세트에 들어간다
static func preset_index(data: Dictionary, hero_id: String) -> int:
	return clampi(int((_presets(data,hero_id)).get("active", 0)), 0, PRESETS - 1)


## 다른 세트로 바꾼다: 지금 조립을 지금 세트에 적어 두고, 고른 세트의 조립을 끼운다 (비어 있던 세트는 지금 조립으로 시작). 바뀌었으면 true
static func select_preset(data: Dictionary, hero_id: String, index: int, equipped: Callable) -> bool:
	if not GameDB.hero_towers.has(hero_id) or index < 0 or index >= PRESETS or index == preset_index(data,hero_id):
		return false
	var book := _presets(data,hero_id)
	var sets: Array = book["sets"]
	sets[preset_index(data,hero_id)] = equipped.call(hero_id)
	var saved: Variant = sets[index]
	if saved is Dictionary and not (saved as Dictionary).is_empty():
		(data["heroes"] as Dictionary)[hero_id] = (saved as Dictionary).duplicate()
	book["active"] = index
	sets[index] = equipped.call(hero_id)
	return true


static func _presets(data: Dictionary, hero_id: String) -> Dictionary:
	if not (data.get("presets") is Dictionary):
		data["presets"] = {}
	var all: Dictionary = data["presets"]
	if not (all.get(hero_id) is Dictionary):
		all[hero_id] = { "active": 0, "sets": [] }
	var book: Dictionary = all[hero_id]
	if not (book.get("sets") is Array):
		book["sets"] = []
	while (book["sets"] as Array).size() < PRESETS:
		(book["sets"] as Array).append({})
	return book


## 도감은 실제로 끼운 짝만 기록한다. 보유 여부·미리보기·해금 테스트는 발견 조건이 아니다.
static func recipe_known(data: Dictionary, id: String) -> bool:
	var found: Variant = data.get("tower_discoveries")
	return not id.is_empty() and found is Dictionary and found.get(id, false) == true


static func record_pair(data: Dictionary, parts: Dictionary) -> bool:
	for recipe: Dictionary in GameDB.part_sets:
		if recipe.body != parts.get("body") or recipe.weapon != parts.get("weapon") or recipe_known(data,recipe.id):
			continue
		if not (data.get("tower_discoveries") is Dictionary):
			data["tower_discoveries"] = {}
		data["tower_discoveries"][recipe.id] = true
		return true
	return false


## 업데이트 전에 직접 저장한 조립과 예비 세트도 이전한다. 아직 장착하지 않은 보관함은 보지 않는다.
static func import_saved(data: Dictionary, hero_id: String, parts_now: Dictionary) -> bool:
	var changed := record_pair(data, parts_now)
	for parts: Variant in _presets(data,hero_id).sets:
		if parts is Dictionary and record_pair(data, parts):
			changed = true
	return changed


## 네 칸을 함께 검증하고 한 번에 기록한다. 추천 장착 중간에 스치는 짝은 발견에 넣지 않는다.
static func equip(data: Dictionary, hero_id: String, parts: Dictionary, owns: Callable) -> bool:
	if not GameDB.hero_towers.has(hero_id) or parts.size() != TowerCraft.SLOTS.size():
		return false
	for slot: String in TowerCraft.SLOTS:
		var id := str(parts.get(slot, ""))
		if GameDB.tower_parts.get(id, {}).get("slot", "") != slot or not owns.call("part",id):
			return false
	data["heroes"][hero_id] = parts.duplicate()
	record_pair(data,parts)
	return true


## 발견한 짝만 다시 장착한다. 받침과 룬은 직접 설정한 그대로 둔다.
static func recall(data: Dictionary, current: Dictionary, id: String) -> Dictionary:
	if recipe_known(data,id):
		for recipe: Dictionary in GameDB.part_sets:
			if recipe.id == id:
				var parts := current.duplicate()
				parts.body = recipe.body
				parts.weapon = recipe.weapon
				return parts
	return {}
