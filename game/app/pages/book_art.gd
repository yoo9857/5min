## 가로 화면의 책에만 쓰는 큰 그림 (모두 약 39MB). 스크립트 상수(preload)로 두면 책을 펼치지 않는 세로 화면과 전투에서도 늘 메모리에 있다.
## 그래서 책을 펼칠 때 읽고(open), 로비를 떠나면 놓는다(close). 가로 화면은 로딩 화면이 미리 읽는다 (arrival_cache.lobby) — 재는 도구 = tools/verify/texture_list
extends RefCounted

const DIR := "res://art/collection/album/"
const BOOK := "book.png"
const PARTS := "parts.png"
const BONDS := "bonds.png"
const DRAFT := "draft.png"
const RING := "draft_ring.png"
const NICHE := "plate.jpg"
const ALL: Array[String] = [BOOK, PARTS, BONDS, DRAFT, RING, NICHE]

static var _held: Dictionary[String, Texture2D] = {}
## 부품의 작은 그림: PARTS 에서 오려 낸 조각 (tower_print.part_picture)
static var cuts: Dictionary[String, AtlasTexture] = {}


static func tex(file: String) -> Texture2D:
	if not _held.has(file):
		_held[file] = load(DIR + file) as Texture2D
	return _held[file]


## 책을 펼친다: 그리는 도중에 읽어 멈칫하지 않게 한꺼번에
static func open() -> void:
	for file: String in ALL:
		tex(file)


static func close() -> void:
	cuts.clear()
	_held.clear()
