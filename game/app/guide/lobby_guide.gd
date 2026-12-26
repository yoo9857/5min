## 로비의 길잡이: 공책 순서대로 다음 한 장을 펴고, 그 일을 하는 단추까지 차례로 데려간다. 전투 한 판에 한 장 (balance guide.after_plays).
## 각본대로 밀고 가지 않는다 — 매번 지금 화면을 보고 할 일 목록의 어디까지 했는지 다시 세므로, 딴 데를 눌러도 길을 잃지 않는다.
## 이미 할 줄 아는 것은 말없이 넘어간다.
class_name LobbyGuide
extends Control

const LOOK_SEC := 0.12
const GRADUATE := "graduate"
const EnhanceRite := preload("res://game/app/pages/enhance_rite.gd")
const Bookmark := preload("res://game/app/guide/guide_bookmark.gd")

var lesson := ""
var note := GuideNote.new()
var book: GuideBook
## 가이드북에 새 장이 열렸다는 쪽지
var bookmark: Bookmark
var rooms: RoomTour
var _lobby: Lobby
var _calm := 0.0
var _tick := 0.0
var _praise := -1.0
## 여는 장을 넘기고 따라 하는 중
var _begun := false
## 이번에 로비에 들어와서 이미 한 장을 가르쳤다
var _taught := false
## 가이드북에서 다시 편, 이미 할 줄 아는 장: 할 줄 아는지가 아니라 이번에 해 봤는지(_deed 가 _mark 에서 바뀌었나)로 센다
var _reading := false
var _mark := 0
## 「처음부터 다시 배우기」로 이어서 볼 수업들. 로비에서 끊지 않고 한 바퀴 돈다
var _tour: Array[String] = []
var _touring := false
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
	guide.bookmark = Bookmark.new(lobby.entry.gear, guide)
	guide.bookmark.picked.connect(guide.open_book)
	guide.add_child(guide.bookmark)
	guide.set_process(Legal.live())
	if Legal.live() and Guide.new_shelf():
		Guide.settle_chapters()
	return guide


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(note)
	rooms = RoomTour.new(_lobby, note)
	add_child(rooms)
	note.put_off.connect(func() -> void:
		if rooms.room != "":
			rooms.leave(true)
			return
		if _reading and _begun:
			Guide.learn(lesson)
			_finish()
			_onward()
			return
		if not _reading:
			Guide.later(lesson)
		_tour.clear()
		_touring = false
		_finish())
	note.began.connect(func() -> void:
		_begun = true
		look())
	note.understood.connect(func() -> void:
		if rooms.room != "":
			rooms.next()
			return
		if lesson == GRADUATE or Guide.learned(lesson) or _reading:
			Guide.learn(lesson)
			_finish()
			_onward()
		else:
			_pass())


## 가이드북을 편다. chapter = 바로 펼 장 ("" = 보던 장)
func open_book(chapter := "") -> void:
	if book == null:
		book = GuideBook.new()
		book.z_index = Lobby.OVERLAY_Z
		_lobby.add_child(book)
		book.tried.connect(start)
		book.toured.connect(tour)
		book.left.connect(travel)
		book.visibility_changed.connect(bookmark.mark)
	bookmark.put_away()
	rooms.leave()
	book.open(chapter)


## 이야기 카드의 약점: 그 판의 적에게 무엇이 잘 통하나. 눌러 본 것이 곧 배운 것이므로 상성 장이 열린다
func open_match() -> void:
	Guide.open_chapter("match")
	open_book("match")
	(book.leaf as GuideBook.Match).find(_lobby._battle_page.stage_id)


func reading() -> bool:
	return book != null and book.visible


## 가이드북의 [가기]: 책을 덮고 그 일을 하는 화면을 연다
func travel(where: String) -> void:
	book.shut()
	if where.begins_with("room:"):
		_finish()
		rooms.visit(where.trim_prefix("room:"))
		return
	if where.begins_with("pull:"):
		_lobby.entry.summon(_lobby, where.trim_prefix("pull:"))
		return
	match where:
		"attendance":
			_lobby.open_attendance()
		"daily":
			_lobby.open_daily()
		"mail":
			_lobby.open_mail()
		"events":
			_lobby.open_events()
		"elements":
			_lobby.open_elements()
		"ranking":
			_lobby._ranking.open()
		"raid":
			_lobby._boss.open()
		"invite":
			_lobby.open_invite()
		"gems":
			_lobby.open_currency_shop("gem")
		"bless":
			_lobby.select_tab("character")
			_lobby._character_page.aura_requested.emit(_hero(), Profile.worn_weapon(_hero()), "")
		"endless":
			_lobby.select_tab(Lobby.HOME_TAB)
		_:
			_lobby.select_tab(where)


## 닫을 것이 있었나 (뒤로 가기): 가이드북, 펼친 여는 장
func close_book() -> bool:
	if reading():
		book.shut()
		return true
	if rooms.room != "":
		rooms.leave(true)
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
			_onward()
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
		if rooms.room != "":
			rooms.look()
			return
		if lesson == "" and not bool(Profile.setting("hints")):
			Guide.settle_chapters()
			return
		look()
		if rooms.enter(lesson != "" or _praise > 0.0) or lesson != "" or bookmark.visible:
			return
		tell_chapters()


## 가이드북에 새 장이 열렸으면 한 번 알린다 (수업이 끝나고 로비가 조용할 때)
func tell_chapters() -> void:
	var opened := Guide.settle_chapters()
	if not opened.is_empty():
		bookmark.tell(opened, float(GameDB.bal("guide.bookmark_sec", 5.0)))


## 다른 것이 화면을 쓰고 있지 않은가 (열린 창 · 동의 · 지도 연출 · 소환 연출 · 강화 의식 · 소식)
func calm() -> bool:
	return not (_lobby.consent.visible or _lobby.overlay_open() or _lobby._battle_page.stage_map.is_celebrating() or (_lobby.entry.news != null and _lobby.entry.news.visible)
			or reading() or EnhanceRite.on_stage > 0 or _lobby._gacha_page.reveal.visible or _lobby._gacha_page.waiting() or not Backend.gate.is_empty())


## 순서에서 아직 안 배운 첫 장 (첫 출전은 출전 단추가 이미 목표라 뺀다)
func next_goal() -> String:
	for id: String in Guide.order():
		if not Guide.learned(id) and id != Guide.order()[0]:
			return id
	return ""


## 그 장을 지금 편다 (가이드북의 [해 보기])
func start(id: String) -> void:
	_tour.clear()
	_touring = false
	_begin(id)


## 로비에서 배우는 수업을 처음부터 잇달아 본다. 아직 때가 안 된 것은 빼고, 다 보면 수료 장면으로
func tour() -> void:
	_tour.assign(Guide.order().filter(func(id: String) -> bool: return Guide.battles_left(id) == 0 and Guide.number(id) > 1))
	_touring = true
	if reading():
		book.shut()
	_finish()
	_lobby.show_notice(T.t("guide.again_done"))
	_onward()


func _onward() -> void:
	if not _touring:
		return
	if _tour.is_empty():
		_touring = false
		_taught = false
		look()
	else:
		_begin(_tour.pop_front())


func _begin(id: String) -> void:
	rooms.leave()
	if reading():
		book.shut()
	_finish()
	_taught = false
	_open_lesson(id)
	_reading = _knows(id)
	_mark = _deed(id)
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
	var steps := _steps(lesson)
	var over := not steps.is_empty() and steps.all(func(step: Dictionary) -> bool: return step.done)
	if over and not _begun and (_reading or _touring):
		steps.clear()
	elif over or (_knows(lesson) and not _reading):
		_pass()
		return
	var names := steps.map(func(step: Dictionary) -> String: return T.t("guide.step." + str(step.name)))
	if not _begun or names.is_empty():
		note.card(lesson, names)
		return
	for i: int in steps.size():
		if not steps[i].done:
			note.coach(lesson, names, i, T.t("guide.say." + str(steps[i].name)), steps[i].at, _reading)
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
			return ["character", "weapon"].any(func(pool: String) -> bool: return Guide.items(pool).any(func(item: String) -> bool: return Profile.enhance_level(pool, item) > 0))
		"summon":
			return Guide.items("character").any(func(item: String) -> bool: return Profile.owned("character", item) > 0)
		"weapon":
			return GameDB.classes.keys().any(func(cls: String) -> bool: return Profile.weapon_of(cls) != "")
		"stars":
			return GameDB.stage_ids().any(func(stage: String) -> bool: return Profile.stage_stars(stage) == 3)
	return false


## 이미 아는 일을 이번에 또 했는지 알아보는 표시
func _deed(id: String) -> int:
	var sum := 0
	match id:
		"enhance":
			for pool: String in ["character", "weapon"]:
				for item: String in Guide.items(pool):
					sum += Profile.enhance_level(pool, item)
		"summon":
			for item: String in Guide.items("character"):
				sum += Profile.owned("character", item)
		"weapon":
			sum = hash(GameDB.classes.keys().map(func(cls: String) -> String: return Profile.weapon_of(cls)))
	return sum


func _did(id: String) -> bool:
	return _deed(id) != _mark if _reading else _knows(id)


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
			out.append({ "name": "enhance", "done": _did(id), "at": room.loadout.enhance_button })
		"summon":
			if _reading and _mark == _deed(id) and not Gacha.free_ready("character"):
				return out
			out.append_array([_go("gacha"), _pull("character", _did(id))])
		"weapon":
			var best := _best_weapon()
			if best == "" and not Gacha.free_ready("weapon"):
				return out
			_show_weapon(best)
			out.append_array([_pull("weapon", best != ""), _go("weapon"), { "name": "equip", "done": _did(id), "at": _lobby._weapon_page.equip_button }])
		"resonance":
			if _mate == "" or WeaponPage.resonance_of(_hero(), _mate) != WeaponPage.WeaponCard.Resonance.NOW:
				return out
			_show_weapon(_mate)
			out.append_array([_go("weapon"), { "name": "pair", "done": Profile.worn_weapon(_hero()) == _mate, "at": _lobby._weapon_page.equip_button }])
		"craft":
			var got := Guide.items("part").any(func(part: String) -> bool: return Profile.owned("part", part) > 0)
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
