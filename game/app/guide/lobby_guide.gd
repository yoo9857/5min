## 로비의 길잡이: 공책 순서대로 다음 한 장을 펴고, 그 일을 하는 단추까지 차례로 데려간다. 전투 한 판에 한 장 (balance guide.after_plays).
## 각본대로 밀고 가지 않는다 — 매번 지금 화면을 보고 할 일 목록의 어디까지 했는지 다시 세므로, 딴 데를 눌러도 길을 잃지 않는다.
## 이미 할 줄 아는 것은 말없이 넘어간다.
class_name LobbyGuide
extends Control

const LOOK_SEC := 0.12
const GRADUATE := "graduate"

var lesson := ""
var note := GuideNote.new()
var book: GuideSheet
var _lobby: Lobby
var _calm := 0.0
var _tick := 0.0
var _praise := -1.0
## 여는 장을 넘기고 따라 하는 중
var _begun := false
## 이번에 로비에 들어와서 이미 한 장을 가르쳤다
var _taught := false
## 공책에서 다시 편, 이미 할 줄 아는 장: 읽기만 한다
var _reading := false
## 무기 방에서 앞에 꺼내 놓은 무기 · 공명할 짝 · 추천 장착을 눌렀나
var _put := ""
var _mate := ""
var _fitted := false


static func attach(lobby: Lobby) -> LobbyGuide:
	var guide := LobbyGuide.new()
	guide._lobby = lobby
	guide.z_index = Lobby.OVERLAY_Z - 1
	lobby.add_child(guide)
	lobby._settings.book_requested.connect(guide.open_book)
	lobby._tower_page._auto.pressed.connect(func() -> void: guide._fitted = true)
	guide.set_process(Guide.live())
	return guide


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(note)
	note.put_off.connect(func() -> void:
		Guide.later(lesson)
		_finish())
	note.began.connect(func() -> void:
		_begun = true
		look())
	note.understood.connect(func() -> void:
		if lesson == GRADUATE or Guide.learned(lesson):
			Guide.learn(lesson)
			_finish()
		else:
			_pass())


func open_book() -> void:
	if book == null:
		book = GuideSheet.new()
		book.z_index = Lobby.OVERLAY_Z
		_lobby.add_child(book)
		book.tried.connect(start)
	book.open()


## 닫을 것이 있었나 (뒤로 가기): 공책 창, 펼친 여는 장
func close_book() -> bool:
	if book != null and book.visible:
		book.hide()
		return true
	if note.is_open() and note.kind == GuideNote.Kind.CARD:
		_finish()
		return true
	return false


func _process(delta: float) -> void:
	if _praise > 0.0:
		_praise -= delta
		if _praise <= 0.0:
			_finish()
			_taught = next_lesson() != GRADUATE
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = LOOK_SEC
	if not calm():
		_calm = 0.0
		note.fold()
		return
	_calm += LOOK_SEC
	if _calm >= float(GameDB.bal("guide.delay_sec", 0.7)):
		look()


## 다른 것이 화면을 쓰고 있지 않은가 (열린 창 · 동의 · 지도 연출 · 소환 연출 · 소식)
func calm() -> bool:
	return not (_lobby.consent.visible or _lobby.overlay_open() or _lobby._battle_page.stage_map.is_celebrating() or (_lobby.entry.news != null and _lobby.entry.news.visible)
			or (book != null and book.visible) or _lobby._gacha_page.reveal.visible or _lobby._gacha_page.waiting() or not Backend.gate.is_empty())


## 순서에서 아직 안 배운 첫 장 (첫 출전은 출전 단추가 이미 목표라 뺀다)
func next_goal() -> String:
	for id: String in Guide.order():
		if not Guide.learned(id) and id != Guide.order()[0]:
			return id
	return ""


## 그 장을 지금 편다 (공책의 [해 보기])
func start(id: String) -> void:
	if book != null:
		book.hide()
	_finish()
	_taught = false
	_open_lesson(id)
	_reading = _knows(id)
	look()


func _open_lesson(id: String) -> void:
	lesson = id
	_begun = false
	_reading = false
	_fitted = false
	_put = ""
	_mate = _find_mate() if id == "resonance" else ""


## 지금 화면에 맞는 한 장을 편다 (가르칠 것이 없으면 접는다)
func look() -> void:
	if _praise > 0.0:
		return
	if lesson == "" and not _taught:
		var next := next_lesson()
		if next != "":
			_open_lesson(next)
	if lesson == "":
		note.fold()
		return
	if lesson == GRADUATE:
		note.graduate()
		return
	if _reading:
		note.card(lesson, [])
		return
	var steps := _steps(lesson)
	if _knows(lesson) or (not steps.is_empty() and steps.all(func(step: Dictionary) -> bool: return step.done)):
		_pass()
		return
	var names := steps.map(func(step: Dictionary) -> String: return T.t("guide.step." + str(step.name)))
	if not _begun:
		note.card(lesson, names)
		return
	for i: int in steps.size():
		if not steps[i].done:
			note.coach(lesson, names, i, T.t("guide.say." + str(steps[i].name)), steps[i].at)
			return


## 배웠다: 도장과 다음 수업
func _pass() -> void:
	Guide.learn(lesson)
	_taught = true
	note.praise(lesson)
	_praise = float(GameDB.bal("guide.praise_sec", 3.5))


func _finish() -> void:
	_praise = -1.0
	_taught = true
	_begun = false
	_reading = false
	lesson = ""
	note.fold()


## 순서에서 아직 안 배운 첫 장이 로비에서 배우는 것이고 때가 됐으면 그것, 아니면 "".
## 전투에서 배우는 앞 장들이 남았으면 기다리되, 오래 기다렸으면(guide.patience 판) 막지 않는다
func next_lesson() -> String:
	var after: Dictionary = GameDB.bal("guide.after_plays", {})
	var plays := int(Profile.stat("plays"))
	var waiting := false
	for id: String in Guide.order():
		if Guide.learned(id) or Guide.hushed(id):
			continue
		if _knows(id):
			Guide.learn(id)
		elif not after.has(id):
			waiting = true
		elif plays < int(after[id]) + (int(GameDB.bal("guide.patience", 2)) if waiting else 0) or not _can(id):
			return ""
		else:
			return id
	return GRADUATE if not Guide.learned(GRADUATE) and next_goal() == "" else ""


## 이미 할 줄 아나
func _knows(id: String) -> bool:
	var first: String = GameDB.stage_ids()[0]
	match id:
		"fight":
			return Profile.stat("plays") > 0.0
		"build":
			return Profile.stage_stars(first) > 0
		"supply", "mix":
			return Profile.stage_stars(str(GameDB.bal("guide.battle_until", ""))) > 0
		"enhance":
			return ["character", "weapon"].any(func(pool: String) -> bool: return _items(pool).any(func(item: String) -> bool: return Profile.enhance_level(pool, item) > 0))
		"summon":
			return _items("character").any(func(item: String) -> bool: return Profile.owned("character", item) > 0)
		"weapon":
			return GameDB.classes.keys().any(func(cls: String) -> bool: return Profile.weapon_of(cls) != "")
		"stars":
			return GameDB.stage_ids().any(func(stage: String) -> bool: return Profile.stage_stars(stage) == 3)
	return false


## 지금 할 수 있나 (강화만 코인을 기다린다. 나머지는 할 일이 없으면 읽는 장이 된다)
func _can(id: String) -> bool:
	return id != "enhance" or Enhance.check("character", _hero()) == Enhance.OK or _gift_waits()


## 할 일 목록 [{ name 글 이름, done, at 비출 곳 }]. 비었으면 읽는 장
func _steps(id: String) -> Array[Dictionary]:
	var tab := _lobby.current_tab()
	var out: Array[Dictionary] = []
	match id:
		"fight":
			out.append({ "name": "start", "done": false, "at": _lobby._battle_page.start_button if tab == Lobby.HOME_TAB else _tab(Lobby.HOME_TAB) })
		"enhance":
			if _gift_waits() and Enhance.check("character", _hero()) == Enhance.ERR_COINS:
				out.append({ "name": "mail", "done": false, "at": _lobby._battle_page.side_buttons["mail"] if tab == Lobby.HOME_TAB else _tab(Lobby.HOME_TAB) })
			var room := _lobby._character_page
			if tab == "character" and not Profile.has("character", room.viewing()):
				room.view(_hero())
			out.append(_go("character"))
			out.append({ "name": "enhance", "done": _knows(id), "at": room.loadout.enhance_button })
		"summon":
			out.append_array([_go("gacha"), _pull("character", _knows(id))])
		"weapon":
			var best := _best_weapon()
			if best == "" and not Gacha.free_ready("weapon"):
				return out
			_show_weapon(best)
			out.append_array([_pull("weapon", best != ""), _go("weapon"), { "name": "equip", "done": _knows(id), "at": _lobby._weapon_page.equip_button }])
		"resonance":
			if _mate == "" or WeaponPage.resonance_of(_hero(), _mate) != WeaponPage.WeaponCard.Resonance.NOW:
				return out
			_show_weapon(_mate)
			out.append_array([_go("weapon"), { "name": "pair", "done": Profile.worn_weapon(_hero()) == _mate, "at": _lobby._weapon_page.equip_button }])
		"craft":
			var got := _items("part").any(func(part: String) -> bool: return Profile.owned("part", part) > 0)
			if not got and not Gacha.free_ready("part"):
				return out
			var bench := _lobby._tower_page
			var listed := bench._auto.is_visible_in_tree()
			out.append_array([_pull("part", got), _go("tower"), { "name": "sets", "done": listed or _fitted, "at": bench._preset_button }, { "name": "craft", "done": _fitted, "at": bench._auto }])
	return out


func _tab(tab: String) -> Control:
	return _lobby._nav_bar.cells[tab]["cell"]


func _go(tab: String) -> Dictionary:
	return { "name": "go_" + tab, "done": _lobby.current_tab() == tab, "at": _tab(tab) }


## 무료 뽑기: 상점 탭 → 그 뽑기 → 단추. 어디에 있든 다음에 누를 곳을 비춘다
func _pull(pool: String, done: bool) -> Dictionary:
	var shop := _lobby._gacha_page
	var at: Control = shop.one_button
	if _lobby.current_tab() != "gacha":
		at = _tab("gacha")
	elif shop.is_home():
		at = shop.home.rows.get(pool)
	elif shop.pool() != pool:
		at = shop.banner_buttons[pool]
	return { "name": "pull_" + pool, "done": done, "at": at }


## 무기 방에 들어섰으면 그 무기를 앞에 놓아 준다 (목록에서 찾게 하지 않는다)
func _show_weapon(id: String) -> void:
	if id != "" and _put != id and _lobby.current_tab() == "weapon":
		_put = id
		_lobby._weapon_page.view(id)


## 우편함에 아직 안 받은 선물이 있다
static func _gift_waits() -> bool:
	return Profile.mail_unclaimed() > 0


static func _hero() -> String:
	return Profile.selected_class()


static func _items(pool: String) -> Array:
	return (GameDB.classes if pool == "character" else GameDB.weapons if pool == "weapon" else GameDB.tower_parts).keys()


## 뽑아서 가진 무기 가운데 등급이 가장 높은 것 (지금 용사의 기본 무기는 뺀다)
static func _best_weapon() -> String:
	var best := ""
	for id: String in GameDB.weapons:
		if Profile.owned("weapon", id) > 0 and id != GameDB.starter_weapon(_hero()) \
				and (best == "" or Gacha.rank(str(GameDB.weapons[id].rarity)) > Gacha.rank(str(GameDB.weapons[best].rarity))):
			best = id
	return best


## 지금 용사와 바로 공명하는 가진 무기 (이미 들었거나 없으면 "" — 읽는 장)
static func _find_mate() -> String:
	var hero := _hero()
	if WeaponPage.resonance_of(hero, Profile.worn_weapon(hero)) == WeaponPage.WeaponCard.Resonance.NOW:
		return ""
	for id: String in GameDB.weapons:
		if Profile.owned("weapon", id) > 0 and WeaponPage.resonance_of(hero, id) == WeaponPage.WeaponCard.Resonance.NOW:
			return id
	return ""
