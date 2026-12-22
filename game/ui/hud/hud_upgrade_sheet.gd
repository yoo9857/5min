## 보급 카드 창 (HudModal 안에 판 없이 카드를 바로 띄운다). 시간이 다 되면 첫 카드(「자동」 배지)를 저절로 고른다.
## 고른 카드는 HudModal.upgrade_chosen 으로 나간다.
class_name HudUpgradeSheet
extends RefCounted

const RUNE_CARD_COLOR := Color(0.75, 0.45, 1.0)
const CARD_HEIGHT := 150.0
const CARD_ICON := 92.0
const CARD_PAD := 26.0
const CARD_TAG_FONT := 20
const CARD_NAME_FONT := 30
const CARD_DESC_FONT := 26
## 언어마다 설명 길이가 달라 칸에서 넘치면 이 크기들 중 들어가는 가장 큰 글자로
const DESC_SIZES: Array[int] = [CARD_DESC_FONT, CARD_DESC_FONT - 3, CARD_DESC_FONT - 6, CARD_DESC_FONT - 9]
const CARD_TINT := 0.3
const AUTO_PICK_BAR_HEIGHT := 14.0

## 고를 수 있는 카드 (고르거나 전투가 끝나면 비운다) · 자동 선택까지 남은 초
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
	for i: int in cards.size():
		_modal.content.add_child(_card(cards[i], i == 0))
	auto_pick_t = maxf(1.0, auto_pick_sec)
	_auto_pick_bar = GaugeBar.create(HudKit.GOLD_COLOR, AUTO_PICK_BAR_HEIGHT)
	_auto_pick_bar.max_value = auto_pick_t
	_auto_pick_bar.value = auto_pick_t
	_modal.content.add_child(_auto_pick_bar)
	_auto_pick_label = HudKit.label(T.t("supply.countdown", [ceili(auto_pick_t)]), HudModal.MODAL_NOTE_FONT)
	_modal.content.add_child(_auto_pick_label)


## 보급 카드 한 장: 왼쪽에 대상 타워 그림(모든 타워 · 룬은 타워 아이콘), 오른쪽에 종류 · 대상(작게) / 카드 이름(크게) / 효과(금색).
## 테는 대상 타워 색(룬은 보라)을 입힌 카드 그림(card) — 세 장이 글자를 읽기 전에 구분된다
func _card(card: Dictionary, auto_pick: bool) -> Button:
	var rune := str(card.get("kind", "")) == UpgradeSystem.RUNE
	var target := str(card.get("target", UpgradeSystem.ALL))
	var tower: Dictionary = GameDB.towers.get(target, {})
	var who := T.t("supply.all") if target == UpgradeSystem.ALL else T.data("tower", target, "name", str(tower.get("name", target)))
	var edge := RUNE_CARD_COLOR if rune else (Color.from_string(str(tower.get("color", "")), HudKit.GOLD_COLOR) if not tower.is_empty() else HudKit.GOLD_COLOR)
	var btn := HudKit.button("")
	btn.custom_minimum_size = Vector2(0, CARD_HEIGHT)
	var wood := Color.WHITE.lerp(edge, CARD_TINT)
	var style := UiTheme.battle_skin("card", UiTheme.box(Color(0.08, 0.08, 0.12, 0.92), edge, 4, 14, 16), wood)
	btn.add_theme_stylebox_override("normal", style)
	btn.add_theme_stylebox_override("hover", style)
	btn.add_theme_stylebox_override("pressed", UiTheme.battle_skin("card", UiTheme.box(edge.darkened(0.6), edge, 4, 14, 16), wood * UiTheme.PRESSED_TINT))
	btn.pressed.connect(pick.bind(card))
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(CARD_PAD))
	row.add_theme_constant_override("separation", 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(row)
	var icon_path := HudKit.TOWER_ICON % target
	if ResourceLoader.exists(icon_path):
		var art := TextureRect.new()
		art.texture = load(icon_path) as Texture2D
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.custom_minimum_size = Vector2(CARD_ICON, CARD_ICON)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(art)
	else:
		row.add_child(IconView.create("tower", CARD_ICON, edge))
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation", 0)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	var tag := HudKit.label("%s · %s" % [T.t("supply.rune") if rune else T.t("supply.boost"), who], CARD_TAG_FONT)
	tag.add_theme_color_override("font_color", edge.lightened(0.45))
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tag.clip_text = true
	var heading := HBoxContainer.new()
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_child(tag)
	if auto_pick:
		var badge := HudKit.label(T.t("supply.auto"), CARD_TAG_FONT)
		var plate := UiTheme.box(HudKit.GOLD_COLOR, UiTheme.GOLD_DARK, 1, 1, 12)
		plate.content_margin_left = 10
		plate.content_margin_right = 10
		badge.add_theme_stylebox_override("normal", plate)
		badge.add_theme_color_override("font_color", UiTheme.INK)
		badge.add_theme_constant_override("outline_size", 0)
		heading.add_child(badge)
	text.add_child(heading)
	var title := HudKit.label(UpgradeSystem.card_name(card), CARD_NAME_FONT)
	var desc := HudKit.label(UpgradeSystem.card_desc(card), CARD_DESC_FONT)
	desc.add_theme_color_override("font_color", HudKit.GOLD_COLOR)
	desc.clip_text = true
	var fitted := [-1.0]
	desc.resized.connect(func() -> void:
		if is_equal_approx(fitted[0], desc.size.x):
			return
		fitted[0] = desc.size.x
		BattlePage.fit_font(desc, DESC_SIZES, Vector2(desc.size.x, 0.0)))
	for line: Label in [title, desc]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.clip_text = true
		text.add_child(line)
	return btn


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
