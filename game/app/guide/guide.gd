## 「수련원 공책」: 처음 온 사람에게 시스템을 정해진 순서로 한 장씩 알려 준다 (docs/ONBOARDING.md). 한꺼번에 말하지 않는다 —
## 앞 네 장은 첫 전투 안에서(FirstSteps · BattleTips), 나머지는 전투 한 판에 한 장씩 로비에서(LobbyGuide). 배울 때만 나타나고, 끝나면 아무것도 남기지 않는다.
## 배운 것은 설정 lessons 에 남고 가이드북(GuideBook)에서 다시 본다. 순서 · 때 · 길이는 balance guide, 글은 texts.csv guide.*
class_name Guide
extends RefCounted

const KEPT := "lessons"
## 그 안에서 가이드북의 열린 장 · 펴 본 장
const OPENED := "opened"
const READ := "read"
const ROOMS := "rooms"


## 저절로 띄울까: 설정 「도움말」이 켜져 있고, 진짜로 노는 실행일 때 (출시 빌드 · 폰 · dev_run 만 — 테스트 · 증거 도구의 화면은 바뀌지 않는다)
static func live() -> bool:
	return Legal.live() and bool(Profile.setting("hints"))


## 수업 순서 (이름들)
static func order() -> Array:
	return GameDB.bal("guide.order", [])


static func number(id: String) -> int:
	return order().find(id) + 1


static func title(id: String) -> String:
	return T.t("guide.book.%s.title" % id)


## 그 수업이 열리기까지 남은 전투 수 (0 = 지금 할 수 있다, -1 = 전투 안에서 배운다)
static func battles_left(id: String) -> int:
	var after: Dictionary = GameDB.bal("guide.after_plays", {})
	return maxi(0, int(after[id]) - int(Profile.stat("plays"))) if after.has(id) else -1


## 순서로 보아 다음에 배울 것 ("" = 모두 배웠다)
static func next_after(id: String) -> String:
	for other: String in order().slice(number(id)):
		if not learned(other):
			return other
	return ""


static func learned(id: String) -> bool:
	return id in _book().get("done", [])


## 앞 수업을 모두 마쳤나
static func reached(id: String) -> bool:
	return order().slice(0, number(id) - 1).all(func(before: String) -> bool: return learned(before))


static func learn(id: String) -> void:
	if learned(id):
		return
	var book := _book()
	(book.get_or_add("done", []) as Array).append(id)
	Profile.set_setting(KEPT, book)


## [나중에]: 이번에는 접는다. 여러 번 미뤘으면 저절로 펴지지 않는다 — 배운 것으로 치지는 않고, 설정의 공책에서 언제든 이어서 한다
static func later(id: String) -> void:
	_count_up("later", id)


static func hushed(id: String) -> bool:
	return int((_book().get("later", {}) as Dictionary).get(id, 0)) >= int(GameDB.bal("guide.later_max", 2))


## 졌을 때 들은 조언 { 이름: 횟수 } (DefeatCoach 가 같은 말을 되풀이하지 않게)
static func heard() -> Dictionary:
	return _book().get("coach", {})


static func hear(id: String) -> void:
	_count_up("coach", id)


static func _count_up(shelf: String, id: String) -> void:
	var book := _book()
	var counts: Dictionary = book.get_or_add(shelf, {})
	counts[id] = int(counts.get(id, 0)) + 1
	Profile.set_setting(KEPT, book)


## 안내하는 반 친구: 아는 것이 많고 걱정도 많은 미아 (docs/world/인물/용사/미아). 그 용사로 놀고 있으면 다음 친구가 맡는다
static func mentor() -> String:
	for id: String in GameDB.bal("guide.mentors", []):
		if id != Profile.selected_class():
			return id
	return Profile.selected_class()


static func mentor_name() -> String:
	return T.t("class.%s.hero" % mentor())


## 수업만 처음으로. 가이드북에서 이미 열고 읽은 장은 그대로 둔다
static func start_over() -> void:
	var book := _book()
	for key: String in book.keys():
		if key not in [OPENED, READ]:
			book.erase(key)
	Profile.set_setting(KEPT, book)


## 둘러본 방 (RoomTour)
static func room_seen(id: String) -> bool:
	return id in _book().get(ROOMS, [])


static func see_room(id: String) -> void:
	_add(ROOMS, id)


## 가이드북의 그 장이 열렸나: 정해진 스테이지를 깼거나 그 일을 처음 해 봤거나 (balance guide.chapters). 규칙이 없는 장은 늘 열려 있다.
## 책의 장만 잠근다 — 게임에서 할 수 있는 일은 장이 닫혀 있어도 그대로 된다
static func chapter_open(id: String) -> bool:
	var rule := chapter_rule(id)
	return rule.is_empty() or Profile.dev_mode() or id in _book().get(OPENED, []) \
			or Profile.stage_stars(str(rule.stage)) > 0 or _done_before(str(rule.get("deed", "")))


static func chapter_rule(id: String) -> Dictionary:
	return (GameDB.bal("guide.chapters", {}) as Dictionary).get(id, {})


## 조건을 기다리지 않고 바로 연다 (그 장의 문을 눌러 들어온 사람)
static func open_chapter(id: String) -> void:
	_add(OPENED, id)
	_add(READ, id)


## 열렸지만 아직 펴 보지 않은 장
static func chapter_new(id: String) -> bool:
	var book := _book()
	return book.has(READ) and id not in book[READ] and not chapter_rule(id).is_empty() and chapter_open(id)


static func read_chapter(id: String) -> void:
	_add(READ, id)


static func new_chapters() -> Array[String]:
	var out: Array[String] = []
	out.assign((GameDB.bal("guide.chapters", {}) as Dictionary).keys().filter(chapter_new))
	return out


## 가이드북의 장을 아직 한 번도 세어 보지 않았다 (막 시작한 사람 · 이 기능이 생기기 전부터 하던 사람)
static func new_shelf() -> bool:
	return not _book().has(READ)


## 지난번에 본 뒤로 새로 열린 장들. 처음 부를 때는 지금까지 열린 것을 말없이 읽은 것으로 친다
static func settle_chapters() -> Array[String]:
	var book := _book()
	var known: Array = book.get(OPENED, [])
	var fresh: Array[String] = []
	fresh.assign((GameDB.bal("guide.chapters", {}) as Dictionary).keys().filter(func(id: String) -> bool: return id not in known and chapter_open(id)))
	var first := new_shelf()
	if first:
		book[READ] = known + fresh
	if first or not fresh.is_empty():
		book[OPENED] = known + fresh
		Profile.set_setting(KEPT, book)
	return [] as Array[String] if first else fresh


## 그 일을 해 본 적이 있나 (guide.chapters 의 deed)
static func _done_before(deed: String) -> bool:
	match deed:
		"supply":
			return learned("supply")
		"enhance":
			return _any(["character", "weapon"], Profile.enhance_level)
		"summon":
			return _any(["character", "weapon", "part"], Profile.owned)
		"weapon", "part":
			return _any([deed], Profile.owned)
		"dragon":
			return _any(["wings"], Profile.owned) or ["claws", "scales"].any(func(key: String) -> bool: return Profile.currency(key) > 0)
	return false


static func _any(pools: Array, count: Callable) -> bool:
	return pools.any(func(pool: String) -> bool: return items(pool).any(func(id: String) -> bool: return int(count.call(pool, id)) > 0))


## 그 뽑기에서 나오는 것 모두
static func items(pool: String) -> Array:
	return (GameDB.classes if pool == "character" else GameDB.weapons if pool == "weapon" else GameDB.wings if pool == "wings" else GameDB.tower_parts).keys()


static func _add(shelf: String, id: String) -> void:
	var book := _book()
	var list: Array = book.get_or_add(shelf, [])
	if id not in list:
		list.append(id)
		Profile.set_setting(KEPT, book)


## 공책 한 장의 글
static func page(id: String) -> String:
	var args: Array = []
	match id:
		"stars":
			args = (GameDB.bal("story.star_circle", [0.5, 0.9]) as Array).map(func(share: float) -> String: return "%d%%" % roundi(share * 100.0))
		"enhance":
			args = [int((GameDB.bal("enhance.unlock", [0, 3]) as Array)[-1])]
	return keep(T.t("guide.book.%s.body" % id, args))


## 한국어는 낱말 가운데에서 줄이 바뀌지 않게 글자를 붙여 둔다 ("눌러 / 요!" 가 되지 않게)
static func keep(text: String) -> String:
	if Profile.language() != "ko":
		return text
	var out := ""
	for i: int in text.length():
		out += text[i]
		if i + 1 < text.length() and text[i] != " " and text[i + 1] != " ":
			out += "\u2060"
	return out


static func _book() -> Dictionary:
	var kept: Variant = Profile.setting(KEPT)
	return (kept as Dictionary).duplicate(true) if kept is Dictionary else {}
