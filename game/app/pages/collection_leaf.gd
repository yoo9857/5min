## 책의 오른쪽 한 쪽 (세로 화면) — 용사 · 무기 도감이 똑같이 쓰는 배치. 설정 책 · 가이드북의 세로와 같은 책 자리다 (Album.lay_single).
## 위 왼쪽 = 인쇄한 그림과 그 아래 [신의 축복], 위 오른쪽 = 이름 → 소개 → 능력치, 그 아래 두 단추, 남는 자리 = 도감. 펼친 책과 부품 · 차례가 같다.
extends RefCounted

const Shelf := preload("res://game/app/pages/collection_layout.gd")
const Album := preload("res://game/app/pages/collection_album.gd")
## 그림의 폭 (종이 폭의 몫) · 세로 비의 끝 · 그림과 글 사이
const ART_WIDE := 0.465
const ART_TALL := 1.64
const GAP := 16.0
## 윗부분(그림 · 글)의 가장 낮은 높이, 도감 두 줄이 다 들어가는 높이
const TOP_LEAST := 440.0
const ROSTER := 246.0
## 그림 아래의 [신의 축복]: 틈 · 높이
const BLESS_GAP := 6.0
const BLESS := 60.0
const ACTION := 66.0
const ACTION_GAP := 10.0
const RULE := 28.0
const HEAD := 44.0
const SEAL := 62.0
const SEAL_GAP := 10.0
const TITLE := 40
## 글의 줄: 등급 줄의 위 · 아래, 소개의 위, 탭, 장착 무기 · 비교 상대
const RANK_TOP := 40.0
const RANK_END := 68.0
const BIO_TOP := 76.0
const TAB := 44.0
const PAIR := 36.0


## 그림과 글의 폭 (소개가 몇 줄인지 먼저 재려고)
static func words_wide(page: Control) -> float:
	var area := Album.single(page.size)
	return area.size.x - _art(area).x - GAP


static func _art(area: Rect2) -> Vector2:
	var below := ACTION_GAP + ACTION + RULE + HEAD + Shelf.CARD_GAP
	var tall := maxf(TOP_LEAST, area.size.y - below - ROSTER) - BLESS_GAP - BLESS
	var wide := area.size.x * ART_WIDE
	return Vector2(wide, minf(tall, wide * ART_TALL))


## story = 소개 글의 높이, rival = 비교 상대 단추, gear = 그 왼쪽의 장착 무기 (용사)
static func lay(shelf: Shelf, story: float, rival: Control, gear: Control = null) -> void:
	var page := shelf.page
	var area := shelf.album.lay_single(page.size)
	var art := _art(area)
	var top := art.y + BLESS_GAP + BLESS
	shelf.story = story
	ShopSkin.pin(shelf.detail, area.position.x, area.position.y, area.end.x - page.size.x, area.end.y - page.size.y)
	ShopSkin.pin(shelf.holder, 0, 0, art.x, art.y, Rect2())
	ShopSkin.pin(shelf.aura, 0, art.y + BLESS_GAP, art.x, top, Rect2())
	shelf.album.picture = Rect2(area.position, art)
	shelf.paint.set_shader_parameter("extent", art)
	shelf.paint.set_shader_parameter("fold_shade", 0.0)
	ShopSkin.pin(shelf.info, art.x + GAP, 0, 0, top, Rect2(0, 0, 1, 0))
	var wide := area.size.x - art.x - GAP
	var tabs := BIO_TOP + story + 6.0
	var pair := tabs + TAB + 6.0
	shelf.info.lay_open(tabs, wide + 3.0, TAB, pair + PAIR + 2.0, 1)
	var rival_wide := wide * (0.49 if gear != null else 1.0)
	if gear != null:
		ShopSkin.pin(gear, 0, pair, -rival_wide - 8, pair + PAIR, Rect2(0, 0, 1, 0))
	ShopSkin.pin(rival, -rival_wide, pair, 0, pair + PAIR, Rect2(1, 0, 0, 0))
	ShopSkin.pin(shelf.controls, -3, top + ACTION_GAP, 3, top + ACTION_GAP + ACTION, Rect2(0, 0, 1, 0))
	for action: Button in shelf.buttons:
		action.custom_minimum_size.y = ACTION
	for part: Control in [shelf.info, shelf.controls, shelf.holder, shelf.aura]:
		part.visible = not shelf.expanded
	var below := area.position.y + (0.0 if shelf.expanded else top + ACTION_GAP + ACTION + RULE)
	shelf.album.rule(Vector3.ZERO if shelf.expanded else Vector3(area.position.x, below - RULE * 0.5, area.end.x))
	ShopSkin.pin(shelf.column, area.position.x, below, area.end.x - page.size.x, area.end.y - page.size.y)
	shelf.head.custom_minimum_size.y = HEAD


## 이름 줄: 봉인 → 이름 → 강화 단계, 그 아래 등급과 (용사) [원화 보기], 소개는 그 밑에 온 폭으로
static func headline(shelf: Shelf, crest: Shelf.Crest, grade: Label, level: Label, note: Label, aside: Control) -> void:
	var title := shelf.info._title
	var start := SEAL + SEAL_GAP
	ShopSkin.pin(crest, -2, 0, SEAL - 2, SEAL, Rect2())
	var tag := ceilf(Shelf.Detail._reach(level)) + 34.0 if level.visible else 0.0
	ShopSkin.pin(title, start, -8, -tag - (8.0 if level.visible else 0.0), 42, Rect2(0, 0, 1, 0))
	shelf.info._fit(title, TITLE)
	var reach := start + minf(title.size.x, Shelf.Detail._reach(title))
	ShopSkin.pin(level, reach + 8.0, 3, reach + 8.0 + tag, 34, Rect2())
	var room := aside.custom_minimum_size.x + 8.0 if aside != null else 0.0
	ShopSkin.pin(grade, start + 1.0, RANK_TOP, -room, RANK_END, Rect2(0, 0, 1, 0))
	shelf.info._fit(grade, 20)
	if aside != null:
		ShopSkin.pin(aside, -aside.custom_minimum_size.x, RANK_TOP - 3.0, 0, RANK_END + 5.0, Rect2(1, 0, 0, 0))
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ShopSkin.pin(note, 2, BIO_TOP, 0, BIO_TOP + shelf.story, Rect2(0, 0, 1, 0))
