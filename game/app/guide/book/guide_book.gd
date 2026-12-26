## 「가이드북」: 게임의 모든 규칙을 그림과 지금 내 상태로 보여 주는 책 (설정 첫 화면의 맨 위, docs/ONBOARDING.md). 책의 모양은 book_sheet.gd.
## 처음에는 「처음 배우기」만 펴지고 나머지 장은 스테이지를 깨거나 그 일을 처음 해 보면 열린다 (Guide.chapter_open).
## 처음 열면 차례대로 배우던 곳, 다음부터는 보던 장이 펴진다.
class_name GuideBook
extends "res://game/app/pages/book_sheet.gd"

## 수업의 [해 보기] · 그 일을 하는 화면으로 가기 (LobbyGuide.travel)
signal tried(id: String)
signal left(where: String)
## 「처음부터 다시 배우기」
signal toured

const Background := preload("res://core/background.gd")
const Leaf := preload("res://game/app/guide/book/guide_leaf.gd")
const Lessons := preload("res://game/app/guide/book/leaf_lessons.gd")
const Match := preload("res://game/app/guide/book/leaf_match.gd")
const Sealed := preload("res://game/app/guide/book/leaf_sealed.gd")
## 장: 이름 → [내용, 차례의 그림]. 차례 = 배우기 → 전투 (보급 · 상성 · 조합) → 키우기 (강화 · 재료 · 뽑기 · 공명 · 축복) → 놀거리
const CHAPTERS := {
	"lessons": [Lessons, "res://art/ui/shortcuts/guide.png"],
	"cards": [preload("res://game/app/guide/book/leaf_cards.gd"), "res://art/ui/supply/all_rate.png"],
	"match": [Match, "res://art/ui/icons/battle.png"],
	"combo": [preload("res://game/app/guide/book/leaf_combo.gd"), "res://art/ui/icons/tower.png"],
	"enhance": [preload("res://game/app/guide/book/leaf_enhance.gd"), "res://art/ui/icons/character.png"],
	"stuff": [preload("res://game/app/guide/book/leaf_stuff.gd"), "res://art/ui/icons/coin.png"],
	"pull": [preload("res://game/app/guide/book/leaf_pull.gd"), "res://art/ui/icons/gacha.png"],
	"echo": [preload("res://game/app/guide/book/leaf_echo.gd"), "res://art/ui/icons/weapon.png"],
	"bless": [preload("res://game/app/guide/book/leaf_bless.gd"), "res://art/skills/holy_light.png"],
	"quest": [preload("res://game/app/guide/book/leaf_quest.gd"), "res://art/story/flag_clear.png"],
	"daily": [preload("res://game/app/guide/book/leaf_daily.gd"), "res://art/ui/shortcuts/daily.png"],
}
## 한 장면에 읽기를 부탁하는 그림 수 (한꺼번에 부탁하면 펴는 순간 20ms 가 든다)
const ASK := 5

var leaf: Leaf
## 책을 펴 둔 동안 들고 있는 그림 · 읽어야 할 길 · 뒤에서 읽는 중인 길
var _shelf: Array[Resource] = []
var _wanted: Array[String] = []
var _asked: Array[String] = []


func _ready() -> void:
	_bind(T.t("guidebook.name"), CHAPTERS.keys())
	close_button.pressed.connect(shut)
	set_process(false)


## 읽는 도중에 로비를 떠나도 부탁한 그림은 받아서 놓는다 (안 받으면 게임이 꺼질 때까지 메모리에 남는다)
func _exit_tree() -> void:
	for path: String in _asked:
		ResourceLoader.load_threaded_get(path)
	_asked.clear()
	_wanted.clear()
	_shelf.clear()


static func picture_of(id: String) -> Texture2D:
	return load(str(CHAPTERS[id][1])) as Texture2D


static func title_of(id: String) -> String:
	return T.t("guidebook.%s" % id)


## 그 장을 편다 ("" = 보던 장, 처음이면 다음에 배울 수업)
func open(to := "") -> void:
	Kit.Album.BookArt.tex(Kit.Album.BookArt.BOOK)
	Kit.Album.BookArt.tex(Kit.Album.BookArt.PARTS)
	show()
	Sfx.play("paper_open")
	chapter = to if to != "" else chapter if chapter != "" else CHAPTERS.keys()[0]
	_fit()
	_stock()


func shut() -> void:
	hide()
	_drop()
	_wanted.clear()
	_shelf.clear()
	if not ScreenMode.landscape(self):
		Kit.Album.BookArt.close()


## 장마다 여러 장씩 쓰는 그림을 뒤에서 미리 읽는다: 넘길 때마다 그 자리에서 읽으면 한 장에 30ms 씩 멈칫했다
func _stock() -> void:
	for id: String in CHAPTERS:
		if not Guide.chapter_open(id):
			continue
		var kind: GDScript = CHAPTERS[id][0]
		for path: String in kind.call("pictures"):
			if not path in _wanted and not path in _asked:
				_wanted.append(path)
	set_process(true)


func _process(_delta: float) -> void:
	for i: int in mini(ASK, _wanted.size()):
		var next: String = _wanted.pop_front()
		if ResourceLoader.exists(next) and Background.read(next, "Texture2D") == OK:
			_asked.append(next)
	for path: String in _asked.duplicate():
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_asked.erase(path)
			var art := ResourceLoader.load_threaded_get(path)
			if visible and art != null:
				_shelf.append(art)
	set_process(not _asked.is_empty() or not _wanted.is_empty())


func _caption(id: String) -> String:
	return title_of(id)


func _subtitle(id: String) -> String:
	return T.t("guidebook.%s.sub" % id)


func _picture(id: String) -> Texture2D:
	return picture_of(id)


func _shut(id: String) -> bool:
	return not Guide.chapter_open(id)


## 닫힌 장 = 푸른 봉인, 새로 열린 장 = 붉은 표, 오늘 받을 것이 있는 장 = 붉은 점
func _adorn(b: Button, id: String) -> void:
	if _shut(id):
		var side := 36.0 if _wide else 30.0
		var at := Vector2(b.size.x - side - 12.0, (b.size.y - side) * 0.5) if _wide else Vector2(b.size.x - side + 1.0, -3.0)
		b.draw_texture_rect(Sealed.CLASP, Rect2(at, Vector2.ONE * side), false, Color(1, 1, 1, 0.92))
	elif Guide.chapter_new(id):
		Kit.fresh(b, Vector2(b.size.x - (33.0 if _wide else 23.0), b.size.y * 0.5 if _wide else 11.0), _wide)
	elif id == "daily" and _waiting():
		Kit.dot(b, Vector2(b.size.x - 14.0, 14.0))


func _drop() -> void:
	if leaf != null:
		scroll.remove_child(leaf)
		leaf.queue_free()
		leaf = null


## 닫힌 장이면 봉인된 쪽을, 새로 열린 장이면 봉인이 풀리는 것부터 보인다
func _lay_leaf() -> void:
	var sealed := _shut(chapter)
	var fresh := not sealed and Guide.chapter_new(chapter)
	if fresh:
		Guide.read_chapter(chapter)
	_put_leaf(sealed or fresh)
	if fresh:
		(leaf as Sealed).unseal(_unsealed.bind(leaf))


func _unsealed(page: Leaf) -> void:
	if page == leaf and visible:
		_put_leaf(false)
		_slide_in()


func _put_leaf(sealed: bool) -> void:
	_drop()
	_announce()
	var kind: GDScript = Sealed if sealed else CHAPTERS[chapter][0]
	leaf = kind.new()
	leaf.turned.connect(turn_to)
	leaf.left.connect(func(where: String) -> void: left.emit(where))
	if leaf is Sealed:
		(leaf as Sealed).chapter = chapter
	if leaf is Lessons:
		(leaf as Lessons).tried.connect(func(id: String) -> void: tried.emit(id))
		(leaf as Lessons).restarted.connect(func() -> void: toured.emit())
	scroll.add_child(leaf)
	leaf.open(_seat.size - Vector2(Kit.Album.BAR + 6.0, 0), _wide)


## 오늘 받을 것이 남았나
static func _waiting() -> bool:
	return Profile.attendance_ready() or Gacha.any_free() or Profile.daily_claimable()
