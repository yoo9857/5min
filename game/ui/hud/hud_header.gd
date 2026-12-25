## 전투 HUD 머리줄 (Hud 가 조립하고 Events 를 받아 넘겨준다).
## 맨 위 한 줄 = 왼쪽 위 모서리 미니맵 · 남은 시간 판(가운데, 왕관 달린 전용 판 timer — 양옆을 비워 중심 장식으로) · 오른쪽에 전투 정보 버튼 + 일시정지 버튼.
## 둘째 줄(미니맵 오른쪽) = 마법진 체력 · 오른쪽 끝에 골드 칩. 그 아래 다음 적 예고 → (보스가 나오면) 보스 체력.
## 전투 정보 버튼: 멈추고 창을 연다 — 용사 능력치 · 타워별 지금 능력치(강화 반영: 공격 · 간격 · 사거리 · 치명타 확률 …) · 고른 보급 카드 · 기록. 내용은 전투가 준다(show_details).
## 골드는 자릿수가 늘어도 칩이 커지지 않는다: 10만 미만은 쉼표(12,345), 그 위는 만 · 억 단위로 줄여 쓴다(format_gold: 999,998 → 99.9만).
## 마법진 체력 줄 = 마법진 문양 + 눈금(25%) 있는 굵은 막대 안에 "640 / 1000" + 오른쪽 %. 색이 남은 양을 말한다: 넉넉(하늘) → 절반 이하(노랑) → 4분의 1 이하(빨강 + 깜빡임).
## 미니맵을 누르면 머리줄 아래로 내려와 크게 펼쳐진다 (마법진 체력 · 다음 적 예고를 가리지 않는다).
## 일시정지: 골드 칩 옆 버튼(뒤로 가기가 없는 폰에서도 열 수 있게).
## 전투 속도(VIP 평생 혜택 speed_x2 가 있을 때만): 전투 정보 왼쪽 같은 모양 단추. 누를 때마다 ×1 ↔ ×2, 켜지면 금빛 (add_speed_key · set_speed).
## 그 아래 한 줄: 다음 적 예고 ("다음 적 0:12 · 고블린"). 무한 모드에서는 "고리 n · 다음 고리까지".
## 가로 화면에서는 이 줄들을 한 줄로 편다: 수호석 | 시계 | 다음 적 · 보스 (header_wide.gd).
class_name HudHeader
extends RefCounted

## 마지막 LOW_TIME_SEC 초 동안 초가 바뀔 때마다
signal last_second(sec: int)
signal details_requested
signal pause_requested
signal speed_requested
## 미니맵이 자리를 옮겼다 (안내 띠가 펼친 지도를 피해 다시 놓인다)
signal minimap_moved

var stage_id := ""
var story_waves: Array = []
## 지금 기다리는 웨이브와 그것이 맞는 시간 구간 [앞 웨이브 시작, 이 웨이브 시작)
var _next_wave: Dictionary = {}
var _wave_span := Vector2.ZERO
## 「다음 적」 알약에 지금 적힌 것 (_tag_changed)
var _tag_shown: Array = []

## 마법진 막대 줄의 좌우 끝 (화면 폭 비율) — 오른쪽 위 모서리의 미니맵을 피한다
const CIRCLE_BAR_HEIGHT := 28.0
const CIRCLE_ICON := 30.0
## 머리줄 격자: 가운데 열과 오른쪽 열 사이 · 버튼 사이 · 막대 틀 안쪽 여백
const COLUMN_GAP := 16.0
const TOP_BUTTON_GAP := 8.0
const BAR_STRIP_PAD := 5
const CIRCLE_TICKS := 4
const CIRCLE_TEXT_FONT := 19
const CIRCLE_PCT_FONT := 22
const CIRCLE_PCT_WIDTH := 56.0
const CIRCLE_WARN_RATIO := 0.5
const OVERTIME_COLOR := Color(1.0, 0.84, 0.36)
const CIRCLE_DANGER_RATIO := 0.25
const CIRCLE_WARN_COLOR := Color(1.0, 0.82, 0.32)
const CIRCLE_DANGER_COLOR := Color(1.0, 0.36, 0.36)
const CIRCLE_PULSE_SPEED := 7.0
const CIRCLE_PULSE_GAIN := 0.45
const CIRCLE_COLOR := Color(0.35, 0.9, 1.0)
const MINIMAP_GAP := 22.0
const MINIMAP_TOP := 14.0
const GOLD_CHIP_ICON := 28.0
const GOLD_ROW_HEIGHT := 46.0
const GOLD_FONT := 26
const GOLD_FONT_LONG := 22
const GOLD_SHORT_CHARS := 5
const GOLD_PLAIN_BELOW := 100000
const MAN := 10000
const EOK := 100000000
const GOLD_POP := Vector2(1.25, 1.25)
const GOLD_POP_SEC := 0.18
const TIMER_SIZE := Vector2(208, 76)
const TIMER_TOP := 6.0
const TIMER_TEXT_DROP := 12
const TIME_FONT := 42
const LOW_TIME_SEC := 10.0
const TOP_ROW_HEIGHT := 64.0
const PAUSE_ICON_INSET := 14.0
## 전투 속도 단추: 위에 두 겹 화살, 아래에 배수 글자. 켜지면(×2) 단추 판에 금빛을 입힌다
const SPEED_ICON := 24.0
const SPEED_ICON_TOP := 8.0
const SPEED_FONT := 22
const SPEED_LABEL_BOTTOM := 5.0
const SPEED_ON_TINT := Color(1.0, 0.84, 0.5)
const SPEED_POP := Vector2(1.12, 1.12)
const SPEED_POP_SEC := 0.16
const KEY_FALLBACK := Color(0.08, 0.08, 0.14, 0.85)
const KEY_MARGIN := 6
const WAVE_ROW_HEIGHT := 42.0
## 세로의 다음 적 알약: 얼굴 크기 · 글 아래 도화선 자리
const WAVE_FACE := 32.0
const WAVE_FUSE := 10.0
const WAVE_FONT := 22
const WAVE_SOON_SEC := 10.0
## 다음 적의 도화선: 이만큼 남았을 때부터 줄어든다
const WAVE_FUSE_SEC := 30.0
const BOSS_COLOR := Color(0.85, 0.25, 0.9)
const BOSS_ROW_HEIGHT := 48.0
const BOSS_FONT := 22
const BOSS_FONTS: Array[int] = [BOSS_FONT, 19, 17, 15]
const BOSS_HIDE_DELAY := 1.2
const RaidMeter := preload("res://game/ui/hud/hud_raid_meter.gd")
const RAID_HEADER_END := 188.0
const Wide := preload("res://game/ui/hud/header_wide.gd")
const FoeTag := preload("res://game/ui/hud/foe_tag.gd")

var time_plate: PanelContainer
var time_label: Label
var details_button: Button
var pause_button: Button
## VIP 만 있다 (없으면 null)
var speed_button: Button
var gold_chip: PanelContainer
var gold_label: Label
var gold_row: BoxContainer
var circle_row: PanelContainer
var circle_bar: GaugeBar
var circle_text: Label
var circle_pct: Label
var wave_label: Label
## 다음 적의 얼굴과 도화선 (wave_label 안)
var foe: FoeTag
var boss_row: PanelContainer
var boss_bar: GaugeBar
var boss_weak: WeakRow
## 싸우고 있는 보스 ("" = 없음)
var boss_role := ""
var boss_name: Label
var minimap: Minimap
## 다음 적 알약이 놓인 줄 · 오른쪽 위 단추 묶음 · 머리줄이 붙은 틀 · 가로 배치 (header_wide.gd 가 함께 본다)
var wave_row: Control
var buttons: HBoxContainer
var home: Control
var wide: Wide
## 머리줄(다음 적 예고 줄까지)의 아래 끝 — 펼친 미니맵 · 경고 화살표 영역이 이 아래에서 시작한다
var bottom := 0.0
var _boss_hide_t := 0.0
var _last_second := 0
var _hug := true
var _circle_ratio := 1.0
var _pulse_t := 0.0
var _gold := 0
var _gold_font_size := 0
var _gold_fonts := Vector2i(GOLD_FONT, GOLD_FONT_LONG)
var _gold_pop_frame := -1
var _gold_tween: Tween
var _minimap_big := false
var _play_layer: Control
var _raid_meter: RaidMeter
var _speed_icon: IconView
var _speed_label: Label


## 맨 위 한 줄: 골드 칩 + 일시정지(왼쪽) · 남은 시간 판(가운데) / 마법진 체력 / 다음 적 예고 / 보스 체력(보스가 있을 때만)
func build(root: Control, endless: bool) -> void:
	home = root
	wide = Wide.new(self)
	var top_bottom := 14.0 + TOP_ROW_HEIGHT
	time_plate = PanelContainer.new()
	var timer_look := UiTheme.battle_skin("timer", UiTheme.box(Color(0, 0, 0, 0.5), UiTheme.PANEL_EDGE, 2, 6, 28))
	timer_look.set_content_margin_all(0)
	timer_look.content_margin_top = TIMER_TEXT_DROP
	time_plate.add_theme_stylebox_override("panel", timer_look)
	time_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	time_plate.set_anchors_preset(Control.PRESET_CENTER_TOP)
	time_plate.offset_left = -TIMER_SIZE.x * 0.5
	time_plate.offset_right = TIMER_SIZE.x * 0.5
	time_plate.offset_top = TIMER_TOP
	time_plate.offset_bottom = TIMER_TOP + TIMER_SIZE.y
	root.add_child(time_plate)
	time_label = HudKit.label("00:00" if endless else "05:00", TIME_FONT)
	time_plate.add_child(time_label)
	buttons = HBoxContainer.new()
	buttons.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	buttons.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	buttons.offset_right = -HudKit.MARGIN
	buttons.offset_left = -HudKit.MARGIN
	buttons.offset_top = 14.0
	buttons.offset_bottom = top_bottom
	buttons.add_theme_constant_override("separation", int(TOP_BUTTON_GAP))
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(buttons)
	details_button = _top_button("stats")
	details_button.pressed.connect(func() -> void: details_requested.emit())
	buttons.add_child(details_button)
	pause_button = _top_button("pause")
	pause_button.accessibility_name = T.t("boss.hud.pause")
	pause_button.pressed.connect(func() -> void: pause_requested.emit())
	buttons.add_child(pause_button)

	var right_width := TOP_ROW_HEIGHT * 2.0 + TOP_BUTTON_GAP
	var side := maxf(HudKit.MARGIN + float(GameDB.bal("ui.minimap_width", 130.0)) + MINIMAP_GAP, HudKit.MARGIN + right_width + COLUMN_GAP)
	gold_chip = _plate(Vector2(right_width, 0))
	gold_chip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	gold_chip.offset_right = -HudKit.MARGIN
	gold_chip.offset_left = -HudKit.MARGIN - right_width
	gold_chip.offset_top = top_bottom + HudKit.ROW_GAP
	gold_chip.offset_bottom = gold_chip.offset_top + GOLD_ROW_HEIGHT
	root.add_child(gold_chip)
	gold_row = BoxContainer.new()
	gold_row.add_theme_constant_override("separation", 6)
	gold_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gold_chip.add_child(gold_row)
	var coin := IconView.create("coin", GOLD_CHIP_ICON, HudKit.GOLD_COLOR)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gold_row.add_child(coin)
	gold_label = HudKit.label("0", GOLD_FONT)
	gold_label.add_theme_color_override("font_color", HudKit.GOLD_COLOR)
	gold_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gold_label.clip_text = true
	gold_row.add_child(gold_label)

	circle_row = _bar_strip(side, gold_chip.offset_top, GOLD_ROW_HEIGHT)
	root.add_child(circle_row)
	var circle_line := HBoxContainer.new()
	circle_line.add_theme_constant_override("separation", 8)
	circle_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	circle_row.add_child(circle_line)
	var stone := TextureRect.new()
	stone.texture = MagicCircle.heart_icon()
	stone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stone.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	stone.custom_minimum_size = Vector2.ONE * CIRCLE_ICON
	stone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stone.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	circle_line.add_child(stone)
	var stone_name := HudKit.label(T.t("battle.stone"), CIRCLE_TEXT_FONT)
	stone_name.add_theme_color_override("font_color", Color("ffe09a"))
	circle_line.add_child(stone_name)
	circle_bar = GaugeBar.create(CIRCLE_COLOR, CIRCLE_BAR_HEIGHT)
	circle_bar.ticks = CIRCLE_TICKS
	circle_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	circle_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	circle_line.add_child(circle_bar)
	circle_text = HudKit.label("", CIRCLE_TEXT_FONT)
	circle_bar.add_child(circle_text)
	circle_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	circle_pct = HudKit.label("100%", CIRCLE_PCT_FONT)
	circle_pct.custom_minimum_size = Vector2(CIRCLE_PCT_WIDTH, 0)
	circle_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	circle_pct.add_theme_color_override("font_color", CIRCLE_COLOR)
	circle_line.add_child(circle_pct)

	wave_row = Control.new()
	wave_row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	wave_row.offset_left = side
	wave_row.offset_right = -side
	wave_row.offset_top = gold_chip.offset_bottom + HudKit.ROW_GAP
	wave_row.offset_bottom = wave_row.offset_top + WAVE_ROW_HEIGHT
	wave_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(wave_row)
	wave_label = HudKit.pill("", WAVE_FONT)
	wave_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	wave_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	wave_label.offset_bottom = WAVE_ROW_HEIGHT
	wave_row.add_child(wave_label)
	foe = FoeTag.new(wave_label)
	dress_tag(WAVE_FACE, true)
	bottom = wave_row.offset_bottom

	boss_row = _bar_strip(side, bottom + HudKit.ROW_GAP, BOSS_ROW_HEIGHT - HudKit.ROW_GAP)
	boss_row.visible = false
	root.add_child(boss_row)
	boss_bar = GaugeBar.create(BOSS_COLOR, BOSS_ROW_HEIGHT - HudKit.ROW_GAP - BAR_STRIP_PAD * 2.0)
	boss_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	boss_row.add_child(boss_bar)
	boss_name = HudKit.label("", BOSS_FONT)
	boss_bar.add_child(boss_name)
	boss_name.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	boss_weak = WeakRow.new(26.0, true)
	boss_bar.add_child(boss_weak)
	boss_weak.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	boss_weak.offset_right = -HudKit.ROW_GAP
	boss_bar.resized.connect(_fit_boss_name)


## 레이드는 골드 · 시간 · 조작을 한 줄에 두고 두 체력 줄의 좌우를 맞춘다.
## 낮은 화면에서도 용의 얼굴을 덮지 않도록 다음 적 자리까지 접어 쓴다.
func set_raid() -> void:
	if _raid_meter != null:
		return
	buttons.offset_top = 8
	buttons.offset_bottom = buttons.offset_top + TOP_ROW_HEIGHT
	var left := circle_row.offset_left
	gold_chip.set_anchors_preset(Control.PRESET_TOP_LEFT)
	gold_chip.offset_left = left
	gold_chip.offset_right = left + gold_chip.custom_minimum_size.x
	gold_chip.offset_top = 17
	gold_chip.offset_bottom = gold_chip.offset_top + GOLD_ROW_HEIGHT
	time_plate.offset_top = 2
	time_plate.offset_bottom = 72
	circle_row.offset_top = 74
	circle_row.offset_bottom = 114
	circle_row.offset_right = -HudKit.MARGIN
	circle_row.resized.connect(_fit_raid_clock)
	_fit_raid_clock()
	boss_row.offset_top = 116
	boss_row.offset_bottom = RAID_HEADER_END
	boss_row.offset_right = -HudKit.MARGIN
	bottom = RAID_HEADER_END - BOSS_ROW_HEIGHT
	var plate := UiTheme.battle_skin("plate", UiTheme.box(HudKit.PILL_COLOR, HudKit.PILL_EDGE, 2))
	plate.set_content_margin_all(6)
	plate.content_margin_left = 18
	plate.content_margin_right = 18
	boss_row.add_theme_stylebox_override("panel", plate)
	foe.queue_free()
	wave_row.remove_child(wave_label)
	wave_row.queue_free()
	boss_bar.remove_child(boss_name)
	boss_row.remove_child(boss_bar)
	boss_bar.queue_free()
	_raid_meter = RaidMeter.new()
	boss_bar = _raid_meter
	boss_row.add_child(_raid_meter)
	_raid_meter.setup(boss_name, wave_label)
	_boss_hide_t = 0.0
	boss_row.show()
	place_minimap()


## 레이드 시간 판: 왼쪽 골드 칩과 오른쪽 단추 묶음(보이는 단추 수만큼 — VIP 속도 단추가 있으면 셋) 사이 한가운데, 남는 폭에 맞춘다
func _fit_raid_clock() -> void:
	if wide.on:
		return
	var total := circle_row.offset_left + circle_row.size.x + HudKit.MARGIN
	var keys := buttons.get_children().filter(func(c: Node) -> bool: return (c as Control).visible).size()
	var start := circle_row.offset_left + gold_chip.custom_minimum_size.x + TOP_BUTTON_GAP
	var finish := total - HudKit.MARGIN - keys * TOP_ROW_HEIGHT - maxi(keys - 1, 0) * TOP_BUTTON_GAP - TOP_BUTTON_GAP
	var width := clampf(finish - start, 120, TIMER_SIZE.x)
	time_plate.offset_left = (start + finish - total - width) * 0.5
	time_plate.offset_right = time_plate.offset_left + width
	time_label.add_theme_font_size_override("font_size", mini(38, floori(width * 0.21)))


func raid_cue(text: String, kind: String) -> void:
	if _raid_meter != null:
		_raid_meter.cue(text, kind)


func raid_clock(timeline: RaidTimeline) -> void:
	if _raid_meter != null:
		_raid_meter.sync(timeline)


func is_raid() -> bool:
	return _raid_meter != null


## 화면 모양에 맞춘다: 가로 = 한 줄 + 골드는 설치 판의 금고 칸(purse), 세로 = 처음 만든 자리 그대로
func fit(landscape: bool, purse: Control) -> void:
	if landscape:
		wide.open(purse)
	else:
		wide.close()
	if _raid_meter != null:
		_raid_meter.set_compact(landscape)
		_fit_raid_clock()
	place_minimap()


func set_gold_fonts(sizes: Vector2i) -> void:
	_gold_fonts = sizes
	_gold_font_size = 0
	on_gold(_gold)


## 가운데 열의 막대 틀 (마법진 체력 · 보스 체력): 화면 가운데 축에 맞춰 좌우 여백이 같고, 다음 적 알약과 같은 그림(pill)을 쓴다
func _bar_strip(side: float, top: float, height: float) -> PanelContainer:
	var strip := PanelContainer.new()
	var look := UiTheme.battle_skin("pill", UiTheme.box(HudKit.PILL_COLOR, HudKit.PILL_EDGE, 2, 4, 16))
	look.set_content_margin_all(BAR_STRIP_PAD)
	look.content_margin_left = HudKit.PILL_PAD
	look.content_margin_right = HudKit.PILL_PAD
	strip.add_theme_stylebox_override("panel", look)
	strip.set_anchors_preset(Control.PRESET_TOP_WIDE)
	strip.offset_left = side
	strip.offset_right = -side
	strip.offset_top = top
	strip.offset_bottom = top + height
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return strip


## 맨 위 오른쪽의 네모 버튼 (전투 정보 · 일시정지): 버튼 그림(key) + 가운데 아이콘
func _top_button(icon_kind: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(TOP_ROW_HEIGHT, TOP_ROW_HEIGHT)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func() -> void: Sfx.play("click"))
	b.add_theme_stylebox_override("normal", _key(Color.WHITE))
	b.add_theme_stylebox_override("hover", _key(Color.WHITE))
	b.add_theme_stylebox_override("pressed", _key(UiTheme.PRESSED_TINT))
	var icon := IconView.create(icon_kind, TOP_ROW_HEIGHT - PAUSE_ICON_INSET * 2.0, UiTheme.TEXT)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(PAUSE_ICON_INSET))
	b.add_child(icon)
	return b


## 전투 속도 단추를 전투 정보 왼쪽에 붙인다 (VIP 평생 혜택이 있을 때 전투가 부른다)
func add_speed_key() -> void:
	if speed_button != null:
		return
	speed_button = Button.new()
	speed_button.custom_minimum_size = Vector2(TOP_ROW_HEIGHT, TOP_ROW_HEIGHT)
	speed_button.focus_mode = Control.FOCUS_NONE
	speed_button.pressed.connect(func() -> void: Sfx.play("click"))
	speed_button.pressed.connect(func() -> void: speed_requested.emit())
	_speed_icon = IconView.create("speed", SPEED_ICON, UiTheme.TEXT)
	_speed_icon.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_speed_icon.offset_left = -SPEED_ICON * 0.5
	_speed_icon.offset_right = SPEED_ICON * 0.5
	_speed_icon.offset_top = SPEED_ICON_TOP
	_speed_icon.offset_bottom = SPEED_ICON_TOP + SPEED_ICON
	speed_button.add_child(_speed_icon)
	_speed_label = HudKit.label("", SPEED_FONT)
	_speed_label.add_theme_constant_override("outline_size", 4)
	speed_button.add_child(_speed_label)
	_speed_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_speed_label.offset_bottom = -SPEED_LABEL_BOTTOM
	_speed_label.offset_top = -SPEED_LABEL_BOTTOM - SPEED_FONT - 6.0
	buttons.add_child(speed_button)
	buttons.move_child(speed_button, 0)
	if _raid_meter != null:
		_fit_raid_clock()
	wide.arrange()


## 지금 배수를 단추에 보인다: ×1 = 다른 단추와 같은 판 · ×2 이상 = 금빛 판과 금빛 화살. pop 이면 눌렀을 때처럼 한 번 튄다
func set_speed(mult: float, pop := false) -> void:
	if speed_button == null:
		return
	if _raid_meter != null:
		_fit_raid_clock()
	wide.arrange()
	var fast := mult > 1.0
	var color := HudKit.GOLD_COLOR if fast else UiTheme.TEXT
	var tint := SPEED_ON_TINT if fast else Color.WHITE
	speed_button.add_theme_stylebox_override("normal", _key(tint))
	speed_button.add_theme_stylebox_override("hover", _key(tint))
	speed_button.add_theme_stylebox_override("pressed", _key(tint * UiTheme.PRESSED_TINT))
	_speed_icon.tint = color
	_speed_icon.queue_redraw()
	_speed_label.text = "×%d" % roundi(mult)
	_speed_label.add_theme_color_override("font_color", color)
	speed_button.accessibility_name = T.t("battle.speed_name", [roundi(mult)])
	if pop:
		speed_button.pivot_offset = speed_button.size * 0.5
		speed_button.scale = SPEED_POP
		speed_button.create_tween().set_ignore_time_scale().tween_property(speed_button, "scale", Vector2.ONE, SPEED_POP_SEC).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 재화 판: 전투 세트의 판 그림(plate)이 있으면 그것, 없으면 어두운 둥근 판
func _plate(min_size: Vector2) -> PanelContainer:
	var plate := PanelContainer.new()
	var style := UiTheme.battle_skin("plate", UiTheme.box(Color(0, 0, 0, 0.5), UiTheme.PANEL_EDGE, 2, 6, 28))
	style.set_content_margin_all(6)
	style.content_margin_left = 14
	style.content_margin_right = 14
	plate.add_theme_stylebox_override("panel", style)
	plate.custom_minimum_size = min_size
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return plate


## 따로 뜬 버튼 하나의 모양: 전투 세트의 버튼 그림(key)에 색을 입힌다 (없으면 어두운 둥근 상자). 위쪽 HUD 의 일시정지 버튼
func _key(tint: Color) -> StyleBox:
	var look := UiTheme.battle_skin("key", UiTheme.box(KEY_FALLBACK * tint, UiTheme.PANEL_EDGE * tint, 3, KEY_MARGIN, 14), tint)
	look.set_content_margin_all(KEY_MARGIN)
	return look


## 마법진이 4분의 1 이하면 줄 전체가 깜빡인다 (step = 멈추면 0)
func pulse(step: float) -> void:
	_pulse_t += step
	var danger := is_stone_low()
	circle_row.modulate = Color.WHITE.lerp(Color.WHITE * (1.0 + CIRCLE_PULSE_GAIN), absf(sin(_pulse_t * CIRCLE_PULSE_SPEED))) if danger else Color.WHITE


## 쓰러진 보스의 체력 줄을 잠깐 뒤 숨긴다
func tick_boss(step: float) -> void:
	if _boss_hide_t > 0.0:
		_boss_hide_t -= step
		if _boss_hide_t <= 0.0:
			boss_row.visible = false
			wide.arrange()
			place_minimap()


func show_minimap(layout: MapLayout, cam_back: float, play_layer: Control) -> void:
	_play_layer = play_layer
	minimap = Minimap.new()
	minimap.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_play_layer.add_child(minimap)
	_play_layer.move_child(minimap, 0)
	minimap.setup(layout, cam_back)
	var tap := Button.new()
	tap.flat = true
	tap.focus_mode = Control.FOCUS_NONE
	tap.set_anchors_preset(Control.PRESET_FULL_RECT)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		tap.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	tap.pressed.connect(toggle_minimap)
	minimap.add_child(tap)
	place_minimap()


## 미니맵을 누르면 머리줄 아래로 내려와 크게(ui.minimap_zoom 배), 다시 누르면 모서리로 돌아간다
func toggle_minimap() -> void:
	_minimap_big = not _minimap_big
	place_minimap()


func is_minimap_big() -> bool:
	return _minimap_big


func place_minimap() -> void:
	if minimap == null:
		return
	var half := minimap.extent()
	var width := float(GameDB.bal("ui.minimap_width", 130.0)) * (float(GameDB.bal("ui.minimap_zoom", 2.4)) if _minimap_big else 1.0)
	if wide.on and not _minimap_big:
		width = wide.map_width()
	var boss := BOSS_ROW_HEIGHT if boss_row.visible and not wide.on else 0.0
	minimap.offset_left = HudKit.MARGIN
	minimap.offset_right = HudKit.MARGIN + width
	minimap.offset_top = bottom + boss + MINIMAP_TOP if _minimap_big else MINIMAP_TOP
	minimap.offset_bottom = minimap.offset_top + width * half.y / half.x
	minimap_moved.emit()


func use_stage(id: String) -> Array:
	stage_id = id
	story_waves = GameDB.stage_waves(id)
	_wave_span = Vector2.ZERO
	return story_waves


func on_time(remaining: float, total: float) -> void:
	if remaining < 0.0:
		_on_overtime(-remaining)
		return
	var s := ceili(remaining)
	time_label.text = "%02d:%02d" % [s / 60, s % 60]
	time_label.modulate = Color(1, 0.35, 0.35) if remaining <= LOW_TIME_SEC else Color.WHITE
	if remaining <= LOW_TIME_SEC and s != _last_second and s > 0:
		last_second.emit(s)
	_last_second = s
	if _raid_meter == null:
		_refresh_next_wave(total - remaining)


## 마지막 결전 (Showdown): 5분이 지난 뒤의 시간을 위로 세고, 다음 적 자리에 이길 조건을 적는다
func _on_overtime(sec: float) -> void:
	time_label.text = "+" + EndlessPlan.clock(sec)
	time_label.modulate = OVERTIME_COLOR
	wave_label.visible = true
	foe.next(stage_id, "", 0.0, false)
	if _tag_changed(["showdown"]):
		_write_tag(T.t("battle.showdown_goal"), true)


## elapsed 다음에 시작할 웨이브. 같은 웨이브를 기다리는 동안(_wave_span)은 다시 찾지 않는다
func _wave_after(elapsed: float) -> Dictionary:
	if elapsed >= _wave_span.x and elapsed < _wave_span.y:
		return _next_wave
	_next_wave = {}
	_wave_span = Vector2(-INF, INF)
	for e: Dictionary in (story_waves if not story_waves.is_empty() else GameDB.waves):
		var start := float(e.get("start", 0.0))
		if start <= elapsed:
			_wave_span.x = maxf(_wave_span.x, start)
		elif start < _wave_span.y:
			_wave_span.y = start
			_next_wave = e
	return _next_wave


## 다음에 시작할 웨이브까지 남은 시간과 몬스터 이름. 임박하면(WAVE_SOON_SEC) 빨갛게
func _refresh_next_wave(elapsed: float) -> void:
	var next := _wave_after(elapsed)
	wave_label.visible = not next.is_empty()
	if next.is_empty():
		wave_label.text = ""
		_tag_shown = []
		return
	var left := ceili(float(next["start"]) - elapsed)
	var id := str(next["monster"])
	foe.next(stage_id, id, (float(next["start"]) - elapsed) / WAVE_FUSE_SEC, left <= WAVE_SOON_SEC)
	if _tag_changed([stage_id, id, left]):
		_write_tag(T.t("wave.next", ["%d:%02d" % [left / 60, left % 60], T.foe(stage_id, id)]), left <= WAVE_SOON_SEC)


## 알약에 적을 것(says)이나 칸의 모양이 지난번과 달라졌는가. 글자 폭 재기와 테마 바꾸기는 비싸서 달라졌을 때만 한다 (전에는 매 프레임 0.5ms)
func _tag_changed(says: Array) -> bool:
	var now := says + [TranslationServer.get_locale(), boss_row.visible, wave_row.size.x if wave_row != null else 0.0]
	if now == _tag_shown:
		return false
	_tag_shown = now
	return true


func _write_tag(text: String, soon: bool) -> void:
	wave_label.text = text
	wave_label.add_theme_color_override("font_color", HudKit.NOTICE_COLOR if soon else UiTheme.TEXT)
	_fit_tag()


## 다음 적 알약의 얼굴 크기를 정한다. hug = 알약이 얼굴과 글에 꼭 맞는다 (세로), 아니면 정해진 칸을 채운다 (가로)
func dress_tag(face_px: float, hug: bool) -> void:
	if _raid_meter != null:
		return
	_hug = hug
	foe.place(face_px)
	_fit_tag()


func _fit_tag() -> void:
	var look := wave_label.get_theme_stylebox("normal")
	look.content_margin_left = FoeTag.FACE_LEFT + foe.px + 6.0 if _hug and foe.visible else float(HudKit.PILL_PAD)
	look.content_margin_bottom = WAVE_FUSE if _hug and foe.visible else 4.0
	wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if _hug and foe.visible else HORIZONTAL_ALIGNMENT_CENTER
	wide.fit_wave()


func next_wave_text() -> String:
	return wave_label.text


## 무한 모드: 시간은 버틴 시간(위로), 웨이브 알림 줄은 "고리 n · 다음 고리까지" 와 다음 고리의 주된 적
func show_endless(elapsed: float, ring: int, ring_left: float) -> void:
	time_label.text = EndlessPlan.clock(elapsed)
	time_label.modulate = Color.WHITE
	wave_label.visible = true
	var left := ceili(ring_left)
	foe.next("", EndlessPlan.lead_foe(ring + 1), ring_left / EndlessPlan.ring_sec(), left <= WAVE_SOON_SEC)
	if _tag_changed([ring, left]):
		_write_tag(T.t("endless.status", [ring, "%d:%02d" % [left / 60, left % 60]]), left <= WAVE_SOON_SEC)


## 한꺼번에 수십 마리가 쓰러지면 한 프레임에 수십 번 불린다 (필살기). 그래서 숫자만 바로 바꾸고,
## 무거운 일(글자 크기 · 튀어 오르기)은 바뀔 때만 · 프레임마다 한 번만 한다. 설치 칸은 HudBuildBar.on_gold 가 따로.
func on_gold(gold: int) -> void:
	if gold > _gold and Engine.get_process_frames() != _gold_pop_frame:
		_gold_pop_frame = Engine.get_process_frames()
		if _gold_tween != null:
			_gold_tween.kill()
		gold_label.pivot_offset = gold_label.size * 0.5
		gold_label.scale = GOLD_POP
		_gold_tween = gold_label.create_tween()
		_gold_tween.tween_property(gold_label, "scale", Vector2.ONE, GOLD_POP_SEC)
	_gold = gold
	gold_label.text = format_gold(gold)
	var font_size := _gold_fonts.x if gold_label.text.length() <= GOLD_SHORT_CHARS else _gold_fonts.y
	if font_size != _gold_font_size:
		_gold_font_size = font_size
		gold_label.add_theme_font_size_override("font_size", font_size)


## 골드를 칩 폭 안에 들어가는 글자로: 10만 미만은 쉼표, 1000만 미만은 "99.9만"(버림), 1억 미만은 "1234만", 그 위는 "1.2억"(버림)
static func format_gold(gold: int) -> String:
	var n := maxi(0, gold)
	if n >= EOK:
		return "%d.%d억" % [n / EOK, n % EOK * 10 / EOK]
	if n >= MAN * 1000:
		return "%d만" % (n / MAN)
	if n >= GOLD_PLAIN_BELOW:
		return "%d.%d만" % [n / MAN, n % MAN * 10 / MAN]
	var digits := str(n)
	var out := ""
	for i: int in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += ","
		out += digits[i]
	return out


func on_circle_hp(current: float, maximum: float) -> void:
	HudKit.set_bar(circle_bar, current, maximum)
	_circle_ratio = clampf(current / maxf(1.0, maximum), 0.0, 1.0)
	circle_text.text = "%d / %d" % [ceili(maxf(0.0, current)), roundi(maximum)]
	circle_pct.text = "%d%%" % roundi(100.0 * _circle_ratio)
	var tone := circle_tone(_circle_ratio)
	circle_bar.queue_redraw()
	if circle_bar.color != tone:
		circle_bar.color = tone
		circle_pct.add_theme_color_override("font_color", tone)


## 수호석이 곧 깨질 만큼 위험한지 (막대가 빨갛게 깜빡이는 때)
func is_stone_low() -> bool:
	return _circle_ratio <= CIRCLE_DANGER_RATIO and _circle_ratio > 0.0


## 남은 비율이 말하는 색: 넉넉 → 절반 이하 → 4분의 1 이하
static func circle_tone(ratio: float) -> Color:
	if ratio <= CIRCLE_DANGER_RATIO:
		return CIRCLE_DANGER_COLOR
	return CIRCLE_WARN_COLOR if ratio <= CIRCLE_WARN_RATIO else CIRCLE_COLOR


## 보스가 나오면 가운데 위에 이름 + 체력 막대. 쓰러지면 잠깐 뒤 숨긴다.
func on_boss_spawned(monster_id: String) -> void:
	if _raid_meter == null:
		boss_name.text = T.foe(stage_id, monster_id)
		boss_weak.of(GameDB.foe_def(stage_id, monster_id))
		boss_role = monster_id
		_fit_boss_name()
		if not foe.visible:
			foe.foe_changed.emit(stage_id, "")
	boss_row.visible = true
	_boss_hide_t = 0.0
	wide.arrange()
	place_minimap()


## 이름은 약점 메달을 뺀 자리의 가운데에, 긴 언어에서는 글자를 줄인다
func _fit_boss_name() -> void:
	boss_name.offset_left = HudKit.ROW_GAP
	boss_name.offset_right = -boss_weak.get_combined_minimum_size().x - HudKit.ROW_GAP * 2.0
	BattlePage.fit_font(boss_name, BOSS_FONTS, Vector2(boss_name.size.x, 0.0))


func on_boss_hp(current: float, maximum: float) -> void:
	HudKit.set_bar(boss_bar, current, maximum)
	if _raid_meter != null:
		_raid_meter.refresh_text()
	elif current <= 0.0:
		_boss_hide_t = BOSS_HIDE_DELAY
		boss_role = ""


func is_boss_bar_shown() -> bool:
	return boss_row.visible


## 머리줄의 배치 구역: 골드 · 전투 정보 · 일시정지 · 전투 속도(VIP) · 남은 시간 · 마법진 · 다음 적 예고 · 보스 · 미니맵
func zones() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append(HudKit.zone("gold", "골드", "status", gold_chip.get_global_rect()))
	out.append(HudKit.zone("details", "전투 정보", "action", details_button.get_global_rect()))
	out.append(HudKit.zone("pause", pause_button.accessibility_name, "action", pause_button.get_global_rect()))
	if speed_button != null and speed_button.visible:
		out.append(HudKit.zone("speed", "전투 속도", "action", speed_button.get_global_rect()))
	out.append(HudKit.zone("time", "남은 시간", "status", time_plate.get_global_rect()))
	out.append(HudKit.zone("circle", T.t("battle.stone"), "status", circle_row.get_global_rect()))
	if _raid_meter != null:
		out.append(HudKit.zone("wave", wave_label.text, "alert", wave_label.get_global_rect()))
		var area := boss_row.get_global_rect()
		area.size.y = wave_label.global_position.y - area.position.y
		out.append(HudKit.zone("boss", boss_name.text, "status", area))
	else:
		var circle := circle_row.get_global_rect()
		var next := Rect2(circle.position.x, wave_label.get_global_rect().position.y, circle.size.x, WAVE_ROW_HEIGHT)
		out.append(HudKit.zone("wave", "다음 적 예고", "alert", wave_row.get_global_rect() if wide.on else next))
		if not wide.on or boss_row.visible:
			out.append(HudKit.zone("boss", "보스 체력 (보스가 있을 때)", "status", boss_row.get_global_rect()))
	if minimap != null:
		out.append(HudKit.zone("minimap", "미니맵 (누르면 펼침)", "action", minimap.get_global_rect()))
	return out
