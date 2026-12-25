## 가로 화면의 머리줄 (HudHeader 가 부른다): 세로에서 세 줄로 쌓던 것을 한 줄로 편다.
##   미니맵 | [수호석 체력] (남은 시간) [다음 적] | 속도 · 전투 정보 · 일시정지
## 시계를 가운데 두고 왼쪽 날개 = 우리(수호석), 오른쪽 날개 = 적. 보스가 나오면 오른쪽 날개가 보스 체력이 되고 다음 적은 그 아래 작은 알약으로 내려간다.
## 레이드도 같은 자리: 오른쪽 날개가 잿불룡의 세 겹 비늘. 그래서 화면 가운데 위에는 시계 하나만 있고 수호목 · 용의 얼굴을 덮지 않는다.
## 골드는 타워 값 옆(설치 판 오른쪽 끝 금고 칸)으로 간다. 치수는 HUD 안의 좌표(hud_frame.gd 의 zoom 전)다.
extends RefCounted

const Frame := preload("res://game/ui/hud/hud_frame.gd")
const TOP := 14.0
const TIMER := Vector2(208, 76)
const TIMER_TOP := 4.0
## 날개: 높이 · 가장 긴 폭(레이드는 비늘 막대가 길어야 해서 더)
const WING := 46.0
const WING_TOP := 24.0
const WING_MOST := 420.0
const WING_RAID := 500.0
const GAP := 14.0
const RAID_METER := 72.0
const RAID_METER_TOP := 10.0
## 보스가 있을 때 다음 적 알약 (좁은 화면에서는 날개의 이 비율까지 줄어든다)
const NEXT := Vector2(268, 38)
const NEXT_SHARE := 0.68
const FACE := 42.0
const WAVE_FONTS := Vector2i(23, 19)
const BOTTOM := 84.0
const MAP_SCALE := 1.15
## 금고 칸 그림 (tools/art/gen_supply.py): 위 = 아치 안에서 도는 금화, 아래 = 쇠 명판에 금액. PURSE_COIN_AT · PURSE_SUM_AT = 그림 높이 가운데 비율
const PURSE_ART := preload("res://art/ui/battle/purse.png")
const PURSE_COIN := 54.0
const PURSE_COIN_AT := 0.38
const PURSE_SUM_AT := 0.86
const PURSE_FONTS := Vector2i(28, 21)
const PURSE_GLOW := Color(1.0, 0.68, 0.22, 0.34)
const Trim := preload("res://game/ui/side_trim.gd")

var on := false
var left := 0.0
var _header: HudHeader
var _frame := Frame.new()
var _bottom := 0.0
var _home: Control
var _seat := 0
var _chip_look: StyleBox
var _row_gap := 0


func _init(header: HudHeader) -> void:
	_header = header


## 가로로 편다. purse = 설치 판의 금고 칸
func open(purse: Control) -> void:
	if not on:
		on = true
		_bottom = _header.bottom
		_header.bottom = BOTTOM
		_dock_gold(purse)
	arrange()


func close() -> void:
	if not on:
		return
	on = false
	_header.bottom = _bottom
	_header.wave_label.add_theme_font_size_override("font_size", HudHeader.WAVE_FONT)
	var row := _header.gold_row
	row.vertical = false
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.add_theme_constant_override("separation", _row_gap)
	_header.gold_chip.add_theme_stylebox_override("panel", _chip_look)
	_header.gold_chip.draw.disconnect(_glow)
	(row.get_child(0) as Control).custom_minimum_size = Vector2.ONE * HudHeader.GOLD_CHIP_ICON
	_header.gold_label.custom_minimum_size = Vector2.ZERO
	_header.circle_bar.ticks = HudHeader.CIRCLE_TICKS
	_header.circle_bar.queue_redraw()
	_header.gold_chip.reparent(_home, false)
	_home.move_child(_header.gold_chip, _seat)
	_header.set_gold_fonts(Vector2i(HudHeader.GOLD_FONT, HudHeader.GOLD_FONT_LONG))
	_frame.restore()
	_header.dress_tag(HudHeader.WAVE_FACE, true)


## 골드 = 금고 칸: 아치 안의 금화, 아래 명판에 금액 (타워 칸과 같은 높이). 수호석 막대의 눈금은 숫자를 가로질러서 가로에서는 긋지 않는다
func _dock_gold(purse: Control) -> void:
	var chip := _header.gold_chip
	_home = _header.home
	_seat = chip.get_index()
	_frame.keep(chip)
	chip.reparent(purse, false)
	chip.custom_minimum_size = Vector2.ZERO
	chip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row := _header.gold_row
	_chip_look = chip.get_theme_stylebox("panel")
	var tall := HudBuildBar.BUILD_ROW_HEIGHT
	var sum := floorf((1.0 - PURSE_SUM_AT) * tall * 2.0)
	var coin := floorf(PURSE_COIN_AT * tall - PURSE_COIN * 0.5)
	var vault := StyleBoxTexture.new()
	vault.texture = PURSE_ART
	vault.content_margin_top = coin
	chip.add_theme_stylebox_override("panel", vault)
	_row_gap = row.get_theme_constant("separation")
	row.vertical = true
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.add_theme_constant_override("separation", floori(tall - sum - coin - PURSE_COIN))
	_header.gold_label.custom_minimum_size = Vector2(0.0, sum)
	_header.circle_bar.ticks = 0
	_header.circle_bar.queue_redraw()
	if not chip.draw.is_connected(_glow):
		chip.draw.connect(_glow)
	(row.get_child(0) as Control).custom_minimum_size = Vector2.ONE * PURSE_COIN
	_header.set_gold_fonts(PURSE_FONTS)


## 금고 칸: 금화 뒤의 따뜻한 빛
func _glow() -> void:
	var chip := _header.gold_chip
	var wide := chip.size.x * 0.92
	Trim._halo(chip, chip.size.x * 0.5, chip.size.y * PURSE_COIN_AT, wide, wide, PURSE_GLOW)


## 한 줄로 놓는다: 폭 · 단추 수 · 보스 유무가 바뀔 때마다
func arrange() -> void:
	if not on:
		return
	var h := _header
	var width := _home.size.x
	var mid := width * 0.5
	var raid := h.is_raid()
	var keys := h.buttons.get_children().filter(func(c: Node) -> bool: return (c as Control).visible).size()
	var from := HudKit.MARGIN + map_width() + HudHeader.MINIMAP_GAP
	var upto := width - HudKit.MARGIN - keys * HudHeader.TOP_ROW_HEIGHT - maxi(keys - 1, 0) * HudHeader.TOP_BUTTON_GAP - GAP
	var side := TIMER.x * 0.5
	var wing := minf(minf(mid - from, upto - mid) - side, WING_RAID if raid else WING_MOST)
	left = mid - side - wing
	_frame.put(h.time_plate, Rect2(mid - TIMER.x * 0.5, TIMER_TOP, TIMER.x, TIMER.y))
	h.time_label.add_theme_font_size_override("font_size", HudHeader.TIME_FONT)
	_frame.put(h.circle_row, Rect2(left, WING_TOP, wing, WING))
	_frame.keep(h.buttons)
	h.buttons.offset_top = TOP
	h.buttons.offset_bottom = TOP + HudHeader.TOP_ROW_HEIGHT
	var right := Rect2(mid + side, WING_TOP, wing, WING)
	if raid:
		_frame.put(h.boss_row, Rect2(right.position.x, RAID_METER_TOP, wing, RAID_METER))
		return
	_frame.put(h.boss_row, right)
	var boss := h.boss_row.visible
	var pill := minf(NEXT.x, wing * NEXT_SHARE)
	_frame.put(h.wave_row, Rect2(right.end.x - pill, right.end.y + HudKit.ROW_GAP, pill, NEXT.y) if boss else right)
	_frame.keep(h.wave_label)
	h.wave_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.dress_tag(FACE * (0.78 if boss else 1.0), false)
	fit_wave()


## 시계 아래 안내 띠가 쓸 수 있는 폭: 보스 때는 오른쪽 작은 알약에 닿지 않게
func band_room() -> float:
	if not on or _header.is_raid() or not _header.boss_row.visible:
		return INF
	return (_header.wave_row.offset_left - GAP - _home.size.x * 0.5) * 2.0


func map_width() -> float:
	return float(GameDB.bal("ui.minimap_width", 130.0)) * MAP_SCALE


## 글자는 얼굴 오른쪽 남은 폭에 들어가는 가장 큰 크기로
func fit_wave() -> void:
	if not on or _header.is_raid():
		return
	var line := _header.wave_label
	var room := _header.wave_row.size.x - (HudHeader.FoeTag.FACE_LEFT + FACE) * 2.0
	var px := WAVE_FONTS.x if not _header.boss_row.visible else WAVE_FONTS.y
	var font := line.get_theme_font("font")
	while px > HudKit.MIN_FONT and font.get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	if line.get_theme_font_size("font_size") != px:
		line.add_theme_font_size_override("font_size", px)
