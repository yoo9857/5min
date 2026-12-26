## 방 둘러보기: 로비 · 캐릭터 · 무기 · 타워 · 상점에 처음 들어서면 거기에 무엇이 있는지 서너 군데를 차례로 비추며 한 줄씩 말한다 (docs/ONBOARDING.md).
## 방마다 한 번. 수업이 하고 있는 동안 들어선 방은 건너뛰고 다음에 들어올 때 한다. 다시 보기는 가이드북의 「처음 배우기」.
## 어느 화면을 비추나는 여기에, 무엇을 어떤 차례로 말하나는 balance guide.rooms 와 글 guide.room.* 에 있다.
class_name RoomTour
extends Control

## 방에 들어서서 화면이 자리를 잡을 때까지 (넘어오는 움직임이 끝나야 비출 자리를 잴 수 있다)
const SETTLE_SEC := 0.5

## 지금 둘러보는 방 ("" = 아님)
var room := ""
var _lobby: Lobby
var _note: GuideNote
var _spots: Array[String] = []
var _at := 0
## 마지막으로 들어선 방. 들어서는 순간에만 시작한다
var _entered := ""
var _wait := 0.0
## 속성을 보여 주려고 다른 용사를 펼친 동안, 돌아갈 용사
var _came_from := ""


func _init(lobby: Lobby, note: GuideNote) -> void:
	_lobby = lobby
	_note = note
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.stepped.connect(next)


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	if _wait <= 0.0:
		follow()
		return
	_wait -= delta
	if _wait <= 0.0:
		_start()


static func rooms() -> Dictionary:
	return GameDB.bal("guide.rooms", {})


## 그 방에서 비출 곳: 이름 → 칸들 (여럿이면 다 들어가는 네모)
static func places(lobby: Lobby, id: String) -> Dictionary:
	match id:
		"battle":
			var home := lobby._battle_page
			return { "map": [home.stage_map.scroll], "weak": [home._card.foe_name, home._card.weak], "daily": ["attendance", "daily", "event", "mail"].map(func(key: String) -> Control: return home.side_buttons[key]) }
		"character":
			var hero := lobby._character_page
			return { "info": _figures(hero._info), "element": _figures(hero._info), "bless": [hero.shelf.aura], "list": [hero._list_title, hero._scroll] }
		"weapon":
			var rack := lobby._weapon_page
			return { "list": [rack._count, rack._scroll], "info": _figures(rack._info), "act": [rack.loadout.enhance_button, rack.equip_button] }
		"tower":
			var bench := lobby._tower_page
			if bench.wide:
				var leaf := bench.leaf
				return { "sets": leaf.draft.tabs, "parts": leaf.draft.callouts.values(), "element": leaf.draft.tags.get_children(), "recipes": [leaf.browse] }
			return { "sets": [bench._preset_button], "parts": [bench._slots], "element": bench._traits_box.get_children(), "recipes": [bench._browse] }
		"gacha":
			var shop := lobby._shop_page
			return { "pools": shop.gacha.home.rows.values(), "free": [shop.gacha.home.free_button], "menu": shop._chips.values().filter(func(chip: Control) -> bool: return chip != shop._chips.get("gacha")) }
	return {}


static func _figures(info: Control) -> Array:
	return [info.get("_tab_bar"), info.get("_stats"), info.get("_skills")]


## 로비가 조용할 때마다: 방금 들어선 방이 처음이면 둘러보기를 시작한다. busy = 수업이 하고 있다 (이 방은 다음에)
func enter(busy: bool) -> bool:
	var tab := _lobby.current_tab()
	var fresh := tab != _entered
	_entered = tab
	if busy or not fresh or Guide.room_seen(tab) or Guide.learned(LobbyGuide.GRADUATE) or int(Profile.stat("plays")) < int(GameDB.bal("guide.rooms_after_plays", 1)):
		return false
	_begin(tab)
	return true


## 가이드북에서 다시 보기
func visit(id: String) -> void:
	_lobby.select_tab(id)
	match id:
		"gacha":
			_lobby._shop_page.show_section("gacha")
			_lobby._gacha_page.show_home()
		"tower":
			_lobby._tower_page.select_slot(_lobby._tower_page._slot)
	_entered = id
	_begin(id)


func _begin(id: String) -> void:
	leave()
	room = id
	_wait = SETTLE_SEC
	_hush(true)
	set_process(true)


## 스킬의 속성을 말할 때는 캐릭터 방의 표를 스킬로 넘기고, 보던 용사에게 속성 스킬이 없으면 있는 용사를 잠깐 보기로 펼친다
func _show_skills(on: bool) -> void:
	var page := _lobby._character_page
	if room != "character" or page._info._skills.visible == on:
		return
	page._info.show_skills(on)
	if on and not _has_medal(page.viewing()):
		var able := page.source.keys().filter(_has_medal)
		if not able.is_empty():
			_came_from = page.viewing()
			page.view(str(able[0]))
	elif not on and _came_from != "":
		page.view(_came_from)
		_came_from = ""


static func _has_medal(hero: String) -> bool:
	return HeroSkills.of(GameDB.classes[hero], Enhance.max_level()).any(func(skill: Dictionary) -> bool: return Affinity.skill_element(str(skill.id)) != "")


## 타워 방의 시험 전투는 이름표를 흐리게 하므로 둘러보는 동안 쉰다
func _hush(on: bool) -> void:
	var leaf := _lobby._tower_page.leaf
	if room == "tower" and leaf != null:
		leaf.draft.quiet = on


func _start() -> void:
	_at = 0
	_spots.assign((rooms().get(room, []) as Array).filter(func(spot: String) -> bool: return _reach(spot).has_area()))
	if _spots.is_empty():
		leave()
	else:
		look()


## 지금 비출 곳을 편다. 창이 떠서 접혔던 종이도 여기서 다시 펴진다
func look() -> void:
	if _lobby.current_tab() != room:
		leave()
		return
	if _wait > 0.0:
		return
	_show_skills(_spots[_at] == "element")
	follow()
	_note.tour(room, _spots.map(func(spot: String) -> String: return T.t("guide.room.%s.%s" % [room, spot])), _at, words(room, _spots[_at], _lobby._character_page.viewing()), self)


## 그곳에 대한 말. hero = 스킬의 속성을 보기로 보여 주는 용사
static func words(id: String, spot: String, hero: String) -> String:
	return T.t("guide.room.%s.%s.say" % [id, spot], [T.data("class", hero, "name", hero)] if id == "character" and spot == "element" else [])


## 화면이 움직여도 비추는 자리가 따라간다
func follow() -> void:
	var lit := _reach(_spots[_at])
	position = lit.position
	size = lit.size


func next() -> void:
	if room == "" or _wait > 0.0:
		return
	_at += 1
	if _at >= _spots.size():
		leave(true)
	else:
		look()


## 그만 본다. done = 다 봤거나 건너뛰었다 (다시 저절로 나오지 않는다)
func leave(done := false) -> void:
	if room == "":
		return
	if done:
		Guide.see_room(room)
	_hush(false)
	_show_skills(false)
	room = ""
	set_process(false)
	_note.fold()


## 그곳의 네모 (화면 밖으로 나간 데는 자른다). 하나도 안 보이면 빈 네모
func _reach(spot: String) -> Rect2:
	var out := Rect2()
	for part: Control in (places(_lobby, room).get(spot, []) as Array):
		if part != null and part.is_visible_in_tree():
			var box := part.get_global_rect()
			out = out.merge(box) if out.has_area() else box
	return out.intersection(_lobby.get_global_rect()) if out.has_area() else out
