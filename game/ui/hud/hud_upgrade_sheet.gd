## 보급 카드 창 (HudModal 안에 판 없이 카드를 바로 띄운다). 시간이 다 되면 첫 카드(「자동」 배지)를 저절로 고른다.
## 고른 카드는 HudModal.upgrade_chosen 으로 나간다.
## 카드 세 장은 supply_cards.gd: 가로 화면은 세워서 나란히, 세로 화면은 눕혀서 위아래로.
class_name HudUpgradeSheet
extends RefCounted

const CARD_ART := "res://art/ui/supply/%s.png"
const RUNE_CARD_COLOR := Color(0.75, 0.45, 1.0)
const CARD_TAG_FONT := 20
const AUTO_PICK_BAR_HEIGHT := 14.0
const Cards := preload("res://game/ui/hud/supply_cards.gd")

## 고를 수 있는 카드 (고르거나 전투가 끝나면 비운다) · 자동 선택까지 남은 초
## 한 번 읽은 카드 그림은 전투가 끝나도 붙들어 둔다 (열 때마다 디스크에서 풀면 카드 한 장에 7ms)
static var _pictures: Dictionary[String, Texture2D] = {}
var pending_cards: Array = []
var auto_pick_t := 0.0
var _auto_pick_label: Label
var _auto_pick_bar: GaugeBar
var _modal: HudModal


func _init(modal: HudModal) -> void:
	_modal = modal


func show(cards: Array, auto_pick_sec: float) -> void:
	_modal.open(T.t("supply.title"), false)
	Sfx.play("supply")
	_modal.content.add_child(HudKit.label(T.t("supply.choose"), HudModal.MODAL_NOTE_FONT + 4))
	pending_cards = cards
	if _modal.is_wide():
		_modal.content.add_child(Cards.row(cards, pick))
	else:
		_modal.content.add_child(Cards.stack(cards, pick))
	auto_pick_t = maxf(1.0, auto_pick_sec)
	_auto_pick_bar = GaugeBar.create(HudKit.GOLD_COLOR, AUTO_PICK_BAR_HEIGHT)
	_auto_pick_bar.max_value = auto_pick_t
	_auto_pick_bar.value = auto_pick_t
	if _modal.is_wide():
		_auto_pick_bar.custom_minimum_size.x = Cards.BAR
		_auto_pick_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_modal.content.add_child(_auto_pick_bar)
	_auto_pick_label = HudKit.label(T.t("supply.countdown", [ceili(auto_pick_t)]), HudModal.MODAL_NOTE_FONT)
	_modal.content.add_child(_auto_pick_label)


## 카드 그림: 카드마다 한 장 (art/ui/supply/<카드 id>.png · tools/art/gen_supply.py), 아직 없으면 대상 타워 그림
static func picture_of(card: Dictionary) -> Texture2D:
	var id := str(card.get("id", ""))
	if not _pictures.has(id):
		for path: String in [CARD_ART % id, HudKit.TOWER_ICON % str(card.get("target", ""))]:
			if ResourceLoader.exists(path):
				_pictures[id] = load(path) as Texture2D
				break
	return _pictures.get(id)


## 전투를 여는 동안: 나올 수 있는 카드의 그림을 모두 들고 있는다 (작은 그림 14장)
static func keep_pictures() -> void:
	for card: Dictionary in GameDB.upgrades:
		picture_of(card)


## 자동 선택 시간을 깎는다 (멈춘 동안에도 흐른다 — 카드 창이 전투를 멈추므로)
func tick(delta: float) -> void:
	if auto_pick_t > 0.0 and not pending_cards.is_empty():
		var seconds := ceili(auto_pick_t)
		auto_pick_t = maxf(0.0, auto_pick_t - delta)
		if seconds != ceili(auto_pick_t):
			_auto_pick_label.text = T.t("supply.countdown", [ceili(auto_pick_t)])
		_auto_pick_bar.value = auto_pick_t
		if auto_pick_t <= 0.0:
			pick(pending_cards[0])


func pick(card: Dictionary) -> void:
	if pending_cards.is_empty():
		return
	pending_cards = []
	auto_pick_t = 0.0
	_modal.close()
	_modal.upgrade_chosen.emit(card)


## 전투가 끝났다: 고르던 카드는 버린다 (결과 창이 같은 틀을 쓴다)
func cancel() -> void:
	pending_cards = []
