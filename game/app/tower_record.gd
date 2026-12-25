## 특별 타워의 조립과 발견 기록. 프로필을 파일에 쓰는 일은 호출자가 한 번만 맡는다.
extends RefCounted

## 옛 저장의 "조립 세트" (한 타워의 옷 세 벌)를 특별 타워 1 · 2 · 3 으로 나눠 담는다. sets 의 지금 세트는 낡은 사본이라 그 자리는 끼우고 있던 조립을 쓴다
static func split_sets(data: Dictionary, presets: Variant) -> void:
	var ids := GameDB.hero_towers.keys()
	var book: Variant = (presets as Dictionary).get(ids[0]) if presets is Dictionary and not ids.is_empty() else null
	if not book is Dictionary or not (book as Dictionary).get("sets") is Array:
		return
	var heroes: Dictionary = data["heroes"]
	var sets: Array = ((book as Dictionary)["sets"] as Array).duplicate()
	var active := int((book as Dictionary).get("active", 0))
	if active >= 0 and active < sets.size() and heroes.has(ids[0]):
		sets[active] = heroes[ids[0]]
	for i: int in mini(sets.size(), ids.size()):
		if sets[i] is Dictionary and not (sets[i] as Dictionary).is_empty():
			heroes[ids[i]] = (sets[i] as Dictionary).duplicate()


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


## 업데이트 전에 직접 저장한 조립도 발견으로 옮긴다. 아직 장착하지 않은 보관함은 보지 않는다.
static func import_saved(data: Dictionary, parts_now: Dictionary) -> bool:
	var changed := record_pair(data, parts_now)
	for parts: Variant in (data["heroes"] as Dictionary).values():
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
