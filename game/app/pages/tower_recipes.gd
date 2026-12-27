## 조합 도감의 기록과 말: 직접 완성한 조합만 알고, 미발견 기술은 몸체마다 원할 때만 단서를 보여 준다. 그리는 것은 tower_leaf.
extends RefCounted

var page: TowerPage
## 도감 쪽을 펼쳐 두었나 (아니면 부품 쪽)
var open := false
## 지금 몸체가 드는 조합과, 그 단서를 펼쳐 보았나
var _source := ""
var _revealed := false


func _init(owner_page: TowerPage) -> void:
	page = owner_page


static func entry(id: String) -> Dictionary:
	for row: Dictionary in GameDB.part_sets:
		if row.id == id:
			return row
	return {}


static func title(id: String) -> String:
	return T.data("set", id, "name", str(entry(id).name))


static func found() -> int:
	return GameDB.part_sets.filter(func(row: Dictionary) -> bool: return Profile.recipe_known(row.id)).size()


## 몸체가 바뀌면 펼쳤던 단서는 다시 접힌다
func refresh() -> void:
	var body := str(Profile.hero_parts(page.hero_id).body)
	var target := ""
	for row: Dictionary in GameDB.part_sets:
		if row.body == body:
			target = row.id
	if _source != target:
		_revealed = false
	_source = target


func _known() -> bool:
	return _source != "" and Profile.recipe_known(_source)


## 고른 조합이 없을 때의 한 줄: 안내 · 단서 · 찾아낸 정도
func line() -> String:
	if _known():
		return T.t("tower.book_all" if found() == GameDB.part_sets.size() else "tower.book_found")
	if _revealed and T.has("tower.clue." + _source):
		return T.t("tower.clue." + _source)
	return T.t("tower.book_intro")


## 그때 단추가 하는 일의 이름
func next() -> String:
	return T.t("tower.book_next" if _source == "" or _known() else "tower.book_try" if _revealed else "tower.book_clue")


## 단추: 단서를 펼친다 → 무기를 고르러 간다. 이미 찾은 몸체면 다른 몸체로
func follow() -> void:
	if _source == "" or _known():
		page.select_slot("body")
	elif _revealed:
		page.select_slot("weapon")
	else:
		_revealed = true


## 이 부품이 조합을 완성하나 · 푸나 · 어떤 짝이 있나 (찾아낸 조합만 말한다). recipe = 문장
static func bond(on: TowerPage, part_id: String) -> Dictionary:
	var out := { "recipe": "", "text": "", "losing": false }
	var slot := str(GameDB.tower_parts[part_id].slot)
	var worn := Profile.hero_parts(on.hero_id)
	var current := on._def_with(worn)
	var after := on._def_with(TowerPage._with_part(worn, slot, part_id))
	var combo := TowerPage.combo_name(after)
	var old := TowerPage.combo_name(current)
	var paired := slot in ["body", "weapon"]
	if combo != "" and paired and Profile.recipe_known(after.set_id):
		out.recipe = after.set_id
		out.text = T.t("tower.combo" if worn[slot] == part_id else "tower.sheet.forms", [combo])
	elif current.set_id != after.set_id and old != "":
		out.recipe = current.set_id
		out.losing = true
		out.text = T.t("tower.lost_combo", [old])
	elif paired:
		for row: Dictionary in GameDB.part_sets:
			if row[slot] == part_id and Profile.recipe_known(row.id):
				out.recipe = row.id
				out.text = T.t("tower.match", [TowerPage.part_name(row["body" if slot == "weapon" else "weapon"])])
				break
	return out
