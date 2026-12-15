## 전투 HUD + 직업 선택 / 성장 카드 / 일시정지 / 결과 화면.
## 게임 로직을 모르고, Events 를 듣고 화면만 그린다. 버튼 결과는 신호로 돌려준다.
## 배치 (세로 화면): 맨 위 한 줄 = 왼쪽 위 모서리 미니맵 · 남은 시간 판(가운데, 왕관 달린 전용 판 timer — 양옆을 비워 중심 장식으로) · 오른쪽에 전투 정보 버튼 + 일시정지 버튼.
## 둘째 줄(미니맵 오른쪽) = 마법진 체력 · 오른쪽 끝에 골드 칩. 그 아래 다음 적 예고 → (보스가 나오면) 보스 체력.
## 전투 정보 버튼: 멈추고 창을 연다 — 용사 능력치 · 타워별 지금 능력치(강화 반영: 공격 · 간격 · 사거리 · 치명타 확률 …) · 고른 보급 카드 · 기록. 내용은 전투가 준다(show_details).
## 골드는 자릿수가 늘어도 칩이 커지지 않는다: 10만 미만은 쉼표(12,345), 그 위는 만 · 억 단위로 줄여 쓴다(format_gold: 999,998 → 99.9만).
## 마법진 체력 줄 = 마법진 문양 + 눈금(25%) 있는 굵은 막대 안에 "640 / 1000" + 오른쪽 %. 색이 남은 양을 말한다: 넉넉(하늘) → 절반 이하(노랑) → 4분의 1 이하(빨강 + 깜빡임).
## 미니맵을 누르면 머리줄 아래로 내려와 크게 펼쳐진다 (마법진 체력 · 다음 적 예고를 가리지 않는다).
## 일시정지: 골드 칩 옆 버튼(뒤로 가기가 없는 폰에서도 열 수 있게) · 뒤로 가기 · Esc · 앱이 뒤로 갈 때 → 메뉴(계속 · 다시 · 로비 · 옵션).
## 그 아래 한 줄: 다음 적 예고 ("다음 적 0:12 · 고블린"). 전장 위에 뜨는 작은 글자(예고 · 관문 이름 · 설치 안내)는 어두운 알약 판 위에 쓴다.
## 아래: 타워 설치 판이 처음부터 늘 보인다. 한 번에 한 묶음 — 일반 타워(기본 5) 또는 특별 타워(deck.hero_slots 칸).
## 판 왼쪽의 교체 버튼을 누르면 두 묶음이 연출과 함께 바뀐다 (칸이 차례로 튀어 오르고 판 테두리가 금색 ↔ 보라, 번쩍).
## 칸을 한 번 누르면 고름(사거리 미리 보기 + 판 위 한 줄 설명), 같은 칸을 한 번 더 누르면 설치.
## 지을 수 없는 땅이면 타워 칸의 돌 테가 어두워진다. 골드가 모자란 칸은 값만 빨갛다.
## 테두리는 전투 HUD 전용 세트(art/ui/kit_battle/, UiTheme.battle_skin)를 쓴다: 판 plate · 버튼 key(일시정지 · 설치 칸 · 묶음 교체) · 보급 카드 card · 알약 pill · 기술 ring · 미니맵 map_frame.
## 설치 버튼 줄 (콘솔 게임의 버튼 줄처럼): 화면 맨 아래에 성벽(rampart)을 바탕으로 깔고 — 성가퀴와 양 끝 망루가 전장 쪽으로 솟는다 — 그 벽면 위에 칸 하나하나를 따로 뜬 버튼(key)으로 올린다.
## 버튼은 바탕을 넘지 않는다: 타워 칸은 두 망루 사이 벽면(rampart_face) 안에만 놓이고, 묶음 교체 버튼은 왼쪽 망루 몸통에 박힌다 (오른쪽 망루는 장식).
## 성벽은 테두리가 아니라 바탕이다: 버튼을 둘러싸는 판은 없다 (테두리 안에 테두리를 넣지 않는다). 성벽은 홈 바 아래 화면 끝까지 내려간다.
## 칸 = 성벽에 판 아치형 벽감(niche): 벽감 안에 타워 그림, 아래 놋쇠 명판에 "이름 값" 한 줄 (고르면 "설치!"). 성벽과 같은 돌이라 바탕과 한 몸으로 보인다.
## 고른 칸은 횃불빛이 켜진 벽감(niche_lit)으로 바뀌며 살짝 커진다. 누르면 어두워지고, 못 쓰는 칸은 불 꺼진 벽감(어둡게) + 흐린 타워, 골드가 모자라면 명판 값이 빨갛다.
## 묶음 교체 = 왼쪽 망루의 아치문(gate). 빈 특별 칸 = 빈 벽감 + 명판 "빈 칸".
## 화면 틀: 머리줄 · 조작부는 안전 영역(노치 · 홈 바 안쪽, apply_safe_margins) 안에 놓고, 모달의 어두운 덮개만 화면 끝까지 덮는다.
## 배치 구역은 layout_zones() 가 실제 컨트롤에서 읽어 돌려준다 → 와이어프레임(HudWireframe, 전투 중 F3) · 겹침 테스트 · docs/HUD_LAYOUT.md 가 같은 값을 본다.
## 그 위 오른쪽에 장착한 기술 버튼을 같은 크기로 세로로 쌓는다 (엄지 자리, 첫 칸이 아래). 빈 칸은 전장 조작에 쓴다.
## 기술을 쓰면 시전 표시: 버튼 둘레를 금색 고리가 돌며 차고 용사 머리 위에 시전 막대(기술 이름) → 다 차면 발동 → 쿨타임 부채꼴.
## 디펜스가 목표라 용사 레벨·경험치는 보여 주지 않는다.
## 가운데는 비워 둔다: 안내 문구는 위쪽(ui.banner_y), 용사 체력은 머리 위.
## 모달(카드·일시정지·결과)이 열리면 뒤를 어둡게 덮고 안내·경고·타워 버튼·조이스틱을 숨긴다.
## 모달 창 = 제목 띠(ribbon)가 위에 걸친 돌 테 판(dialog) + 전투 세트 버튼(btn_primary 주요 · btn 일반, 왼쪽에 아이콘). 보급 카드만 판 없이 카드를 바로 띄운다.
## 일시정지: 지금 상황 한 줄 → 계속하기(주요) → 다시 하기 | 로비로 → 「설정」 구분선 → 소리(아이콘 · 금빛 슬라이더 · %) · 진동(아이콘 · 스위치).
## 결과: 이유 한 줄 → 기록 세 칸(버틴 시간 · 처치 · 번 골드) → 다시 하기(주요) · 로비로.
class_name Hud
extends CanvasLayer

signal class_chosen(class_id: String)
signal upgrade_chosen(card: Dictionary)
signal restart_requested
signal lobby_requested
signal build_requested(tower_id: String)
## 설치 판에서 타워를 골랐다 (빈 문자열 = 고르기 취소). 전투가 사거리 미리 보기와 설명을 준다
signal build_selected(tower_id: String)
signal resume_requested
signal pause_requested
signal details_requested
signal skill_requested(slot: int)
## 시전이 끝나 기술이 발동하는 순간
signal skill_fired(slot: int)

const MARGIN := 20.0
const BAR_HEIGHT := 24.0
## 마법진 막대 줄의 좌우 끝 (화면 폭 비율) — 오른쪽 위 모서리의 미니맵을 피한다
const CIRCLE_BAR_HEIGHT := 28.0
const CIRCLE_ICON := 30.0
## 머리줄 격자: 줄 사이 · 가운데 열과 오른쪽 열 사이 · 버튼 사이 · 막대 틀 안쪽 여백
const ROW_GAP := 6.0
const COLUMN_GAP := 16.0
const TOP_BUTTON_GAP := 8.0
const BAR_STRIP_PAD := 5
const CIRCLE_TICKS := 4
const CIRCLE_TEXT_FONT := 19
const CIRCLE_PCT_FONT := 22
const CIRCLE_PCT_WIDTH := 56.0
const CIRCLE_WARN_RATIO := 0.5
const CIRCLE_DANGER_RATIO := 0.25
const CIRCLE_WARN_COLOR := Color(1.0, 0.82, 0.32)
const CIRCLE_DANGER_COLOR := Color(1.0, 0.36, 0.36)
const CIRCLE_PULSE_SPEED := 7.0
const CIRCLE_PULSE_GAIN := 0.45
const MINIMAP_GAP := 22.0
const GOLD_CHIP_ICON := 28.0
const GOLD_ROW_HEIGHT := 46.0
const GOLD_FONT := 26
const GOLD_FONT_LONG := 22
const TIMER_SIZE := Vector2(208, 76)
const TIMER_TOP := 6.0
const TIMER_TEXT_DROP := 12
const TIME_FONT := 42
const DETAILS_HEIGHT := 600.0
const DETAILS_ICON := 40.0
const DETAILS_NAME_WIDTH := 118.0
const DETAILS_CELL_PAD := 10.0
const DETAILS_ROW_HEIGHT := 46.0
const DETAILS_FONT := 22
const DETAILS_HEAD_FONT := 18
const DETAILS_MIN_FONT := 12
const RESULT_STAR := 54.0
const DETAILS_CHIP_FONT := 26
## 전투 정보 표: 보급 카드로 오른 값의 색 · 줄 바탕(번갈아) · 값이 없는 칸
const DETAILS_UP_COLOR := Color(0.5, 1.0, 0.55)
const DETAILS_ROW_FILLS: Array[Color] = [Color(0, 0, 0, 0.34), Color(0, 0, 0, 0.16)]
const DETAILS_NONE := "–"
const GOLD_SHORT_CHARS := 5
const GOLD_PLAIN_BELOW := 100000
const MAN := 10000
const EOK := 100000000
const HEAD_BAR_SIZE := Vector2(104, 16)
const TOP_ROW_HEIGHT := 64.0
const CHIP_ICON := 34.0
const GOLD_POP := Vector2(1.25, 1.25)
const GOLD_POP_SEC := 0.18
const BUILD_ROW_HEIGHT := 132.0
const BUILD_PAD := 10.0
const BUILD_SLOT_GAP := 8
const SWAP_FONT := 21
## 망루 몸통 안쪽으로 교체 버튼을 들이는 여백 · 망루와 첫 칸 사이 틈
const TURRET_INSET := 8.0
const FACE_GAP := 6.0
const SWAP_TEXT := { false: "특별\n타워", true: "일반\n타워" }
const EMPTY_SLOT_TEXT := "빈 칸"
## 교체 연출: 칸이 아래에서 차례로 튀어 오르고(POP_SEC, 칸마다 POP_STAGGER 늦게) 판이 번쩍인다
const POP_SEC := 0.26
const POP_STAGGER := 0.05
const FLASH := Color(1.7, 1.6, 1.3)
const FLASH_SEC := 0.3
## 타워 설치 판: 덱 버튼 한 줄 (왼쪽 히어로 타워, 오른쪽 기본 타워)
const BUILD_BAR_HEIGHT := BUILD_ROW_HEIGHT + BUILD_PAD * 2.0
const BUILD_FONT := 21
const PRICE_FONT := 23
const BUILD_HINT_HEIGHT := 38.0
const BUILD_HINT_GAP := 4.0
const CARD_TINT := 0.3
const CARD_MARGIN := 6
## 벽감 그림 안의 자리 (칸 크기 대비): 타워가 서는 홈(왼 · 위 · 오른 · 아래 = 턱 위), 명판(위 · 아래)
const NICHE_RECESS := [0.16, 0.15, 0.84, 0.731]
const NICHE_PLAQUE := [0.035, 0.795, 0.965, 0.997]
const NICHE_OFF_TINT := Color(0.7, 0.72, 0.78)
const NICHE_FALLBACK := Color(0.2, 0.17, 0.15, 0.92)
const NICHE_FALLBACK_EDGE := Color(0.5, 0.42, 0.34)
const ART_OFF := Color(0.9, 0.91, 0.97, 0.93)
const ART_ON := Color(1.12, 1.1, 1.05)
## 벽감 그림의 가로 ÷ 세로 (특별 묶음처럼 칸 수가 적어도 벽감이 옆으로 늘어나지 않게 이 비율로 고정) · 명판에 이름까지 쓰는 최대 글자 수
const NICHE_ASPECT := 0.746
const HERO_SLOT_GAP := 28
const PLAQUE_NAME_MAX := 3
const PLAQUE_TEXT := Color(1.0, 0.93, 0.76)
const GATE_SPECIAL_TINT := Color(1.3, 1.12, 0.72)
const KEY_FALLBACK := Color(0.08, 0.08, 0.14, 0.85)
const PICK_SCALE := Vector2(1.05, 1.05)
## 성벽 그림에서 늘리지 않는 부분 (그림 크기 대비): 위 = 깃발 · 성가퀴 · 금 띠, 아래 = 밑단, 옆 = 망루
const RAMPART_TOP := 0.54
const RAMPART_BOTTOM := 0.1
const RAMPART_SIDE := 0.125
const RAMPART_BASE_WIDTH := 720.0
## 버튼 줄 위로 솟는 높이: 금 띠가 버튼 줄 바로 위에 오게 (CROWN), 그중 가운데 성가퀴가 차지하는 높이(MERLON — 안내 알약 판이 이만큼 더 위로)
const RAMPART_CROWN := 98.0
const RAMPART_MERLON := 46.0
const RAMPART_FALLBACK := Color(0.16, 0.17, 0.24, 0.9)
const BUILD_HINT_FONT := 22
const WAVE_ROW_HEIGHT := 34.0
const WAVE_FONT := 22
const PILL_COLOR := Color(0.05, 0.04, 0.12, 0.74)
const PILL_EDGE := Color(0.62, 0.42, 0.08, 0.8)
const PILL_PAD := 16
const PAUSE_ICON_INSET := 14.0
const WAVE_SOON_SEC := 10.0
const SHORT_COLOR := Color(1.0, 0.52, 0.45)
const NOTICE_COLOR := Color(1.0, 0.66, 0.58)
const TOWER_ICON := "res://art/sprites/tower_%s/frame_00.png"
## 기술 버튼: 오른쪽에 세로로 쌓는다 (첫 칸이 아래, 다음 칸이 그 위)
const SKILL_SIZE := 116.0
const CAST_BAR_SIZE := Vector2(120, 14)
const CAST_BAR_GAP := 6.0
const CAST_COLOR := Color(1.0, 0.82, 0.32)
const SKILL_GAP := 14.0
const MINIMAP_TOP := 14.0
const SKILL_LIFT_GAP := 14.0
const WARN_LINGER_SEC := 2.0
const WARN_EDGE_MARGIN := 40.0
const WARN_TOP_GAP := 36.0
const WARN_TAG_FONT := 22
const BANNER_ROW_HEIGHT := 56.0
const BANNER_SUB_HEIGHT := 32.0
const BANNER_FONT := 34
const BANNER_WIDTH := 540.0
const BANNER_SEC := 2.5
const GATE_MARK := preload("res://game/ui/gate_mark.gd")
const GOLD_COLOR := Color(1.0, 0.85, 0.3)
const BOSS_COLOR := Color(0.85, 0.25, 0.9)
const BOSS_ROW_HEIGHT := 48.0
const BOSS_FONT := 22
const BOSS_HIDE_DELAY := 1.2
const CIRCLE_COLOR := Color(0.35, 0.9, 1.0)
const HP_COLOR := Color(0.95, 0.3, 0.35)
const DIM_COLOR := Color(0, 0, 0, 0.62)
const LOW_TIME_SEC := 10.0
const RUNE_CARD_COLOR := Color(0.75, 0.45, 1.0)
const CARD_HEIGHT := 150.0
const CARD_ICON := 92.0
const CARD_PAD := 26.0
const CARD_TAG_FONT := 20
const CARD_NAME_FONT := 30
const CARD_DESC_FONT := 26
const AUTO_PICK_BAR_HEIGHT := 14.0
const MODAL_BOX_WIDTH := 520.0
const MODAL_PAD := 36
const MODAL_TOP_PAD := 64
const MODAL_TITLE_FONT := 40
const RIBBON_SIZE := Vector2(420, 92)
const RIBBON_OVERLAP := 44
const RIBBON_TEXT_LIFT := 12
const RIBBON_FALLBACK := Color(0.6, 0.12, 0.14)
const MODAL_BUTTON_HEIGHT := 92.0
const MODAL_BUTTON_FONT := 30
const MODAL_ICON := 38.0
const MODAL_ICON_LEFT := 30.0
const MODAL_NOTE_FONT := 22
const SETTING_ROW_HEIGHT := 60.0
const SETTING_NAME_WIDTH := 84.0
const SETTING_VALUE_WIDTH := 70.0
const SETTING_FONT := 26
const SLIDER_HALF := 7
const KNOB_PX := 44
const KNOB_RIM := 4.0
const DIVIDER_COLOR := Color(1.0, 0.82, 0.32, 0.35)
const STAT_FILL := Color(0, 0, 0, 0.32)
const STAT_VALUE_FONT := 34
const STAT_NAME_FONT := 20

## 무한 모드: 고리 띠와 웨이브 띠가 이 안에 겹치면 한 줄로 (밀리초, 실제 시간)
const RING_MERGE_MSEC := 600
var _time_label: Label
var _gold_label: Label
var _boss_row: PanelContainer
var _boss_name: Label
var _boss_bar: GaugeBar
var _boss_hide_t := 0.0
var _circle_bar: GaugeBar
var _circle_pct: Label
var _circle_text: Label
var _circle_ratio := 1.0
var _pulse_t := 0.0
var _head_bar: GaugeBar
var _band: ColorRect
var _banner: Label
var _intro := false
var _first_defense := false
var _intro_gate := ""
var _gate_banner := false
var _subtitle: Label
var _banner_t := 0.0
var _modal: PanelContainer
var _modal_box: VBoxContainer
## 전투 정보 창의 내용 묶음 (열려 있는 동안)
var _details_box: VBoxContainer
var _modal_title: Label
var _modal_panel: PanelContainer
var _auto_pick_t := 0.0
var _auto_pick_label: Label
var _auto_pick_bar: GaugeBar
var _pause_button: Button
var _details_button: Button
var _safe_frame: Control
var _gold_chip: PanelContainer
var _time_plate: PanelContainer
var _circle_row: PanelContainer
var _wireframe: HudWireframe
var _rampart: Panel
var _pending_cards: Array = []
var _play_layer: Control
var _build_bar: PanelContainer
var _skill_buttons: Array[SkillButton] = []
var _gold_tween: Tween
var _minimap: Minimap
var _minimap_big := false
var _hero_row: HBoxContainer
var _basic_row: HBoxContainer
var _build_buttons: Dictionary = {}
var _build_costs: Dictionary = {}
var _build_names: Dictionary = {}
var _build_available := false
var _build_reason := ""
var _build_hint: Label
var _build_info := ""
var _selected := ""
var _build_styles: Dictionary = {}
var _build_labels: Dictionary = {}
var _build_prices: Dictionary = {}
var _build_arts: Dictionary = {}
var _deck_special := false
var _swap_button: Button
var _swap_tween: Tween
var _wave_label: Label
## 무한 모드 「긴 밤」 (battle 이 add_child 전에 정한다): 시간은 위로 세고 "고리 n" · 다음 고리까지 · 신기록 알림 · 결과 화면이 다르다
var endless := false
var _record_told := false
var _ring_now := 1
## 고리 띠를 띄운 때 (같은 때 웨이브 띠가 오면 한 줄로 합친다)
var _ring_banner_msec := -100000
var _gold := 0
var _cast_bar: GaugeBar
var _cast_name: Label
## 칸 → { title, fired, cast, cast_total, cool, cool_total } 진행 중인 기술
var _skill_runs: Dictionary = {}
var _joystick: JoystickView
var click_fx: ClickFx
var _warn_layer: Control
var _warnings: Array[Dictionary] = []
var _header_bottom := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.get_theme()
	add_child(root)
	click_fx = ClickFx.attach(root)

	_rampart = Panel.new()
	_rampart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rampart.add_theme_stylebox_override("panel", _rampart_look())
	root.add_child(_rampart)
	_safe_frame = Control.new()
	_safe_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_safe_frame)
	_play_layer = Control.new()
	_play_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe_frame.add_child(_play_layer)
	_play_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_joystick = JoystickView.new()
	_play_layer.add_child(_joystick)
	_warn_layer = Control.new()
	_warn_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_warn_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play_layer.add_child(_warn_layer)
	_head_bar = GaugeBar.create(HP_COLOR, HEAD_BAR_SIZE.y)
	_head_bar.size = HEAD_BAR_SIZE
	_head_bar.visible = false
	_play_layer.add_child(_head_bar)
	_cast_bar = GaugeBar.create(CAST_COLOR, CAST_BAR_SIZE.y)
	_cast_bar.size = CAST_BAR_SIZE
	_cast_bar.visible = false
	_play_layer.add_child(_cast_bar)
	_cast_name = _label("", 18)
	_cast_name.visible = false
	_play_layer.add_child(_cast_name)
	_band = ColorRect.new()
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_band.material = ShaderMaterial.new()
	(_band.material as ShaderMaterial).shader = preload("res://game/ui/field_banner.gdshader")
	_band.visible = false
	_play_layer.add_child(_band)
	_banner = _label("", BANNER_FONT)
	_banner.add_theme_color_override("font_color", Color("fff1bf"))
	_banner.add_theme_color_override("font_outline_color", Color("281729"))
	_band.add_child(_banner)
	_subtitle = _label("", WARN_TAG_FONT)
	_subtitle.add_theme_color_override("font_color", Color("ffce89"))
	_band.add_child(_subtitle)
	_build_header(_safe_frame)
	_play_layer.resized.connect(_place_banner)
	_build_skill_buttons()
	_build_build_bar()
	apply_safe_margins(SafeArea.margins(get_viewport()))

	_modal = PanelContainer.new()
	_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := StyleBoxFlat.new()
	dim.bg_color = DIM_COLOR
	_modal.add_theme_stylebox_override("panel", dim)
	_modal.visible = false
	root.add_child(_modal)
	var center := CenterContainer.new()
	_modal.add_child(center)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", -RIBBON_OVERLAP)
	center.add_child(stack)
	_modal_title = _label("", MODAL_TITLE_FONT)
	_modal_title.z_index = 1
	_modal_title.custom_minimum_size = RIBBON_SIZE
	_modal_title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var ribbon := UiTheme.battle_skin("ribbon", UiTheme.box(RIBBON_FALLBACK, UiTheme.GOLD, 3, 0, 14))
	ribbon.set_content_margin_all(0)
	ribbon.content_margin_left = RIBBON_SIZE.x * 0.2
	ribbon.content_margin_right = RIBBON_SIZE.x * 0.2
	ribbon.content_margin_bottom = RIBBON_TEXT_LIFT
	_modal_title.add_theme_stylebox_override("normal", ribbon)
	stack.add_child(_modal_title)
	_modal_panel = PanelContainer.new()
	stack.add_child(_modal_panel)
	_modal_box = VBoxContainer.new()
	_modal_box.custom_minimum_size = Vector2(MODAL_BOX_WIDTH, 0)
	_modal_box.add_theme_constant_override("separation", 16)
	_modal_panel.add_child(_modal_box)
	_wireframe = HudWireframe.new()
	_wireframe.visible = false
	root.add_child(_wireframe)

	Events.time_changed.connect(_on_time)
	Events.endless_changed.connect(_on_endless)
	Events.ring_started.connect(_on_ring)
	Events.gold_changed.connect(_on_gold)
	Events.build_failed.connect(func(message: String) -> void: _show_banner(message))
	Events.tower_built.connect(func(tower_id: String, _site: int) -> void: _show_banner("%s 설치!" % tower_id))
	Events.battle_ended.connect(_on_battle_ended)
	Events.circle_hp_changed.connect(_on_circle_hp)
	Events.player_hp_changed.connect(_on_player_hp)
	Events.wave_started.connect(_on_wave_started)
	Events.gate_warning.connect(_on_gate_warning)
	Events.boss_spawned.connect(_on_boss_spawned)
	Events.boss_hp_changed.connect(_on_boss_hp)


## 머리줄 · 조작부를 안전 영역 안으로 들인다 (위 · 아래 · 왼쪽 · 오른쪽 여백, 캔버스 좌표). 모달 덮개는 그대로 화면 전체
func apply_safe_margins(safe: Dictionary) -> void:
	_safe_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe_frame.offset_left = float(safe.get("left", 0.0))
	_safe_frame.offset_top = float(safe.get("top", 0.0))
	_safe_frame.offset_right = -float(safe.get("right", 0.0))
	_safe_frame.offset_bottom = -float(safe.get("bottom", 0.0))
	_rampart.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_rampart.offset_top = -float(safe.get("bottom", 0.0)) - float(GameDB.bal("ui.build_bar_bottom", 24.0)) - BUILD_BAR_HEIGHT - RAMPART_CROWN
	_rampart.offset_bottom = 0.0


## 망루 하나의 폭 (성벽 그림의 옆 여백). 그림이 없으면 기준 화면의 같은 비율
func _turret_width() -> float:
	var wall := UiTheme.battle_texture("rampart")
	return roundf((float(wall.get_width()) if wall != null else RAMPART_BASE_WIDTH) * RAMPART_SIDE)


## 두 망루 사이의 벽면 (전체 화면 좌표): 타워 칸이 놓이는 바탕. 버튼 줄의 위아래 범위만
func rampart_face() -> Rect2:
	var bar := _build_bar.get_global_rect()
	var turret := _turret_width()
	return Rect2(bar.position.x + turret, bar.position.y, bar.size.x - turret * 2.0, bar.size.y)


## 성벽 바탕: 위(깃발 · 성가퀴 · 금 띠)와 양 끝 망루는 그대로, 벽면만 돌 줄을 이어 붙여 늘린다. 그림이 없으면 어두운 띠
func _rampart_look() -> StyleBox:
	var wall := UiTheme.battle_texture("rampart")
	if wall == null:
		return UiTheme.box(RAMPART_FALLBACK, UiTheme.GOLD_DARK, 0, 0, 0)
	var look := StyleBoxTexture.new()
	look.texture = wall
	look.texture_margin_top = roundf(wall.get_height() * RAMPART_TOP)
	look.texture_margin_bottom = roundf(wall.get_height() * RAMPART_BOTTOM)
	look.texture_margin_left = roundf(wall.get_width() * RAMPART_SIDE)
	look.texture_margin_right = look.texture_margin_left
	look.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	return look


## 맨 위 한 줄: 골드 칩 + 일시정지(왼쪽) · 남은 시간 판(가운데) / 마법진 체력 / 다음 적 예고 / 보스 체력(보스가 있을 때만)
func _build_header(root: Control) -> void:
	var top_bottom := 14.0 + TOP_ROW_HEIGHT
	var time_plate := PanelContainer.new()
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
	_time_plate = time_plate
	root.add_child(time_plate)
	_time_label = _label("00:00" if endless else "05:00", TIME_FONT)
	time_plate.add_child(_time_label)
	var right := HBoxContainer.new()
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right.offset_right = -MARGIN
	right.offset_left = -MARGIN
	right.offset_top = 14.0
	right.offset_bottom = top_bottom
	right.add_theme_constant_override("separation", int(TOP_BUTTON_GAP))
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(right)
	_details_button = _top_button("stats")
	_details_button.pressed.connect(func() -> void: details_requested.emit())
	right.add_child(_details_button)
	_pause_button = _top_button("pause")
	_pause_button.pressed.connect(func() -> void: pause_requested.emit())
	right.add_child(_pause_button)

	var right_width := TOP_ROW_HEIGHT * 2.0 + TOP_BUTTON_GAP
	var side := maxf(MARGIN + float(GameDB.bal("ui.minimap_width", 130.0)) + MINIMAP_GAP, MARGIN + right_width + COLUMN_GAP)
	var gold_chip := _plate(Vector2(right_width, 0))
	gold_chip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	gold_chip.offset_right = -MARGIN
	gold_chip.offset_left = -MARGIN - right_width
	gold_chip.offset_top = top_bottom + ROW_GAP
	gold_chip.offset_bottom = gold_chip.offset_top + GOLD_ROW_HEIGHT
	_gold_chip = gold_chip
	root.add_child(gold_chip)
	var gold_row := HBoxContainer.new()
	gold_row.add_theme_constant_override("separation", 6)
	gold_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gold_chip.add_child(gold_row)
	var coin := IconView.create("coin", GOLD_CHIP_ICON, GOLD_COLOR)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gold_row.add_child(coin)
	_gold_label = _label("0", GOLD_FONT)
	_gold_label.add_theme_color_override("font_color", GOLD_COLOR)
	_gold_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gold_label.clip_text = true
	gold_row.add_child(_gold_label)

	var circle_strip := _bar_strip(side, gold_chip.offset_top, GOLD_ROW_HEIGHT)
	_circle_row = circle_strip
	root.add_child(circle_strip)
	var circle_row := HBoxContainer.new()
	circle_row.add_theme_constant_override("separation", 8)
	circle_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	circle_strip.add_child(circle_row)
	var stone := TextureRect.new()
	stone.texture = MagicCircle.STONE
	stone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stone.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	stone.custom_minimum_size = Vector2.ONE * CIRCLE_ICON
	stone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stone.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	circle_row.add_child(stone)
	var stone_name := _label(T.t("battle.stone"), CIRCLE_TEXT_FONT)
	stone_name.add_theme_color_override("font_color", Color("ffe09a"))
	circle_row.add_child(stone_name)
	_circle_bar = GaugeBar.create(CIRCLE_COLOR, CIRCLE_BAR_HEIGHT)
	_circle_bar.ticks = CIRCLE_TICKS
	_circle_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_circle_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	circle_row.add_child(_circle_bar)
	_circle_text = _label("", CIRCLE_TEXT_FONT)
	_circle_bar.add_child(_circle_text)
	_circle_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_circle_pct = _label("100%", CIRCLE_PCT_FONT)
	_circle_pct.custom_minimum_size = Vector2(CIRCLE_PCT_WIDTH, 0)
	_circle_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_circle_pct.add_theme_color_override("font_color", CIRCLE_COLOR)
	circle_row.add_child(_circle_pct)

	var wave_row := Control.new()
	wave_row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	wave_row.offset_left = side
	wave_row.offset_right = -side
	wave_row.offset_top = gold_chip.offset_bottom + ROW_GAP
	wave_row.offset_bottom = wave_row.offset_top + WAVE_ROW_HEIGHT
	wave_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(wave_row)
	_wave_label = _pill("", WAVE_FONT)
	_wave_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_wave_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_wave_label.offset_bottom = WAVE_ROW_HEIGHT
	wave_row.add_child(_wave_label)
	_header_bottom = wave_row.offset_bottom

	_boss_row = _bar_strip(side, _header_bottom + ROW_GAP, BOSS_ROW_HEIGHT - ROW_GAP)
	_boss_row.visible = false
	root.add_child(_boss_row)
	_boss_bar = GaugeBar.create(BOSS_COLOR, BOSS_ROW_HEIGHT - ROW_GAP - BAR_STRIP_PAD * 2.0)
	_boss_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_boss_row.add_child(_boss_bar)
	_boss_name = _label("", BOSS_FONT)
	_boss_bar.add_child(_boss_name)
	_boss_name.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## 가운데 열의 막대 틀 (마법진 체력 · 보스 체력): 화면 가운데 축에 맞춰 좌우 여백이 같고, 다음 적 알약과 같은 그림(pill)을 쓴다
func _bar_strip(side: float, top: float, height: float) -> PanelContainer:
	var strip := PanelContainer.new()
	var look := UiTheme.battle_skin("pill", UiTheme.box(PILL_COLOR, PILL_EDGE, 2, 4, 16))
	look.set_content_margin_all(BAR_STRIP_PAD)
	look.content_margin_left = PILL_PAD
	look.content_margin_right = PILL_PAD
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


## 오른쪽 아래 기술 버튼. 빈 칸은 숨기고 장착할 때 원래 자리에 표시한다.
func _build_skill_buttons() -> void:
	for i: int in int(GameDB.bal("ui.skill_slots", 2)):
		var btn := SkillButton.create(i, SKILL_SIZE)
		btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		btn.pressed_slot.connect(func(slot: int) -> void: skill_requested.emit(slot))
		_play_layer.add_child(btn)
		_skill_buttons.append(btn)


## 타워 설치 판(과 그 위 한 줄 설명) 바로 위, 오른쪽 가장자리에 세로로. 같은 크기, 첫 칸이 아래
func _place_skill_buttons() -> void:
	var bottom_gap := float(GameDB.bal("ui.build_bar_bottom", 24.0))
	var center_x := -MARGIN - SKILL_SIZE * 0.5
	var bottom := -bottom_gap - BUILD_BAR_HEIGHT - RAMPART_MERLON - BUILD_HINT_HEIGHT - SKILL_LIFT_GAP
	for btn: SkillButton in _skill_buttons:
		var d := btn.custom_minimum_size.x
		btn.offset_left = center_x - d * 0.5
		btn.offset_right = center_x + d * 0.5
		btn.offset_bottom = bottom
		btn.offset_top = bottom - d
		bottom -= d + SKILL_GAP


func set_skill(slot: int, title: String, icon: Texture2D = null) -> void:
	if slot >= 0 and slot < _skill_buttons.size():
		_skill_buttons[slot].set_skill(title, icon)


func set_skill_cooldown(slot: int, remain: float, total: float) -> void:
	if slot >= 0 and slot < _skill_buttons.size():
		_skill_buttons[slot].set_cooldown(remain, total)


## 기술을 쓴다 (화면 표시): cast_sec 동안 시전(버튼 둘레 고리 + 머리 위 시전 막대) → 발동 → cooldown_sec 쿨타임.
## 시전 · 쿨타임 중이거나 없는 칸이면 false. 발동 순간은 skill_fired(slot) 로 알린다
func start_skill(slot: int, title: String, cast_sec: float, cooldown_sec: float) -> bool:
	if slot < 0 or slot >= _skill_buttons.size() or _skill_runs.has(slot):
		return false
	_skill_runs[slot] = { "title": title, "fired": false, "cast": maxf(0.0, cast_sec), "cast_total": maxf(0.0, cast_sec),
			"cool": maxf(0.0, cooldown_sec), "cool_total": maxf(0.0, cooldown_sec) }
	_update_skill_runs(0.0)
	return true


func is_casting() -> bool:
	return _cast_bar.visible


func is_skill_busy(slot: int) -> bool:
	return _skill_runs.has(slot)


## 시전 → 쿨타임 진행. 멈춘 동안(일시정지 · 카드 고르기)은 흐르지 않는다
func _update_skill_runs(delta: float) -> void:
	var step := 0.0 if get_tree().paused else delta
	var casting := {}
	for slot: int in _skill_runs.keys():
		var run: Dictionary = _skill_runs[slot]
		var btn := _skill_buttons[slot]
		if not bool(run["fired"]):
			run["cast"] = float(run["cast"]) - step
			if float(run["cast"]) > 0.0:
				casting = run
				btn.set_cast(float(run["cast_total"]) - float(run["cast"]), float(run["cast_total"]))
				continue
			run["fired"] = true
			btn.set_cast(0.0, 0.0)
			btn.set_cooldown(float(run["cool"]), float(run["cool_total"]))
			skill_fired.emit(slot)
			continue
		run["cool"] = float(run["cool"]) - step
		btn.set_cooldown(float(run["cool"]), float(run["cool_total"]))
		if float(run["cool"]) <= 0.0:
			_skill_runs.erase(slot)
	_cast_bar.visible = not casting.is_empty() and _head_bar.visible
	_cast_name.visible = _cast_bar.visible
	if not casting.is_empty():
		_cast_bar.max_value = float(casting["cast_total"])
		_cast_bar.value = float(casting["cast_total"]) - float(casting["cast"])
		_cast_name.text = str(casting["title"])


func skill_rect(slot: int) -> Rect2:
	return _skill_buttons[slot].get_global_rect()


## 아래: 타워 설치 판. 처음부터 늘 보인다 — 왼쪽에 교체 버튼, 오른쪽에 지금 묶음(일반 또는 특별)의 칸
func _build_build_bar() -> void:
	var bottom_gap := float(GameDB.bal("ui.build_bar_bottom", 24.0))
	_build_bar = PanelContainer.new()
	_build_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_build_bar.offset_left = 0.0
	_build_bar.offset_right = 0.0
	var turret := _turret_width()
	_build_bar.offset_top = -BUILD_BAR_HEIGHT - bottom_gap
	_build_bar.offset_bottom = -bottom_gap
	var bare := StyleBoxEmpty.new()
	bare.set_content_margin_all(BUILD_PAD)
	bare.content_margin_left = TURRET_INSET
	bare.content_margin_right = turret + FACE_GAP
	_build_bar.add_theme_stylebox_override("panel", bare)
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", int(TURRET_INSET + FACE_GAP))
	_build_bar.add_child(box)
	_swap_button = _button("")
	_swap_button.custom_minimum_size = Vector2(turret - TURRET_INSET * 2.0, BUILD_ROW_HEIGHT)
	_swap_button.focus_mode = Control.FOCUS_NONE
	_swap_button.add_theme_font_size_override("font_size", SWAP_FONT)
	_swap_button.add_theme_color_override("font_color", PLAQUE_TEXT)
	_swap_button.add_theme_constant_override("outline_size", 5)
	_swap_button.pressed.connect(swap_deck)
	box.add_child(_swap_button)
	var area := Control.new()
	area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area.custom_minimum_size = Vector2(0, BUILD_ROW_HEIGHT)
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(area)
	_hero_row = HBoxContainer.new()
	_basic_row = HBoxContainer.new()
	_hero_row.alignment = BoxContainer.ALIGNMENT_CENTER
	for row: HBoxContainer in [_hero_row, _basic_row]:
		row.add_theme_constant_override("separation", HERO_SLOT_GAP if row == _hero_row else BUILD_SLOT_GAP)
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		area.add_child(row)
	_apply_deck_look()
	_play_layer.add_child(_build_bar)
	_build_hint = _pill("", BUILD_HINT_FONT)
	_build_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_build_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_build_hint.offset_bottom = _build_bar.offset_top - RAMPART_MERLON - BUILD_HINT_GAP
	_build_hint.offset_top = _build_hint.offset_bottom - BUILD_HINT_HEIGHT
	_play_layer.add_child(_build_hint)
	_place_skill_buttons()
	_apply_build_state()


func _process(delta: float) -> void:
	var step := 0.0 if get_tree().paused else delta
	if _banner_t > 0.0:
		_banner_t = maxf(0.0, _banner_t - step)
		_band.modulate.a = smoothstep(0.0, 0.55, _banner_t)
		_band.visible = _banner_t > 0.0
	if _wireframe.visible:
		_wireframe.show_zones(layout_zones())
	_pulse_t += step
	var danger := _circle_ratio <= CIRCLE_DANGER_RATIO and _circle_ratio > 0.0
	_circle_row.modulate = Color.WHITE.lerp(Color.WHITE * (1.0 + CIRCLE_PULSE_GAIN), absf(sin(_pulse_t * CIRCLE_PULSE_SPEED))) if danger else Color.WHITE
	_update_warnings(step)
	_update_head_bar()
	_update_skill_runs(delta)
	if _boss_hide_t > 0.0:
		_boss_hide_t -= step
		if _boss_hide_t <= 0.0:
			_boss_row.visible = false
			_place_minimap()
	if _auto_pick_t > 0.0 and not _pending_cards.is_empty():
		var seconds := ceili(_auto_pick_t)
		_auto_pick_t = maxf(0.0, _auto_pick_t - delta)
		if seconds != ceili(_auto_pick_t):
			_auto_pick_label.text = T.t("supply.countdown", [ceili(_auto_pick_t)])
		_auto_pick_bar.value = _auto_pick_t
		if _auto_pick_t <= 0.0:
			_pick(_pending_cards[0])


## 용사 머리 위 체력 막대: 화면 좌표로 매 프레임 따라간다.
func _update_head_bar() -> void:
	var cam := get_viewport().get_camera_3d()
	var player := get_tree().get_first_node_in_group("players") as Player
	var on_screen := cam != null and player != null and not _modal.visible and not player.downed
	_head_bar.visible = on_screen
	if on_screen:
		var head := player.head_bar_point(float(GameDB.bal("ui.head_bar_gap", 0.3)))
		if cam.is_position_behind(head):
			_head_bar.visible = false
			return
		_head_bar.position = cam.unproject_position(head) - _play_layer.global_position - HEAD_BAR_SIZE * 0.5
		_cast_bar.position = _head_bar.position + Vector2((HEAD_BAR_SIZE.x - CAST_BAR_SIZE.x) * 0.5, -CAST_BAR_SIZE.y - CAST_BAR_GAP)
		_cast_name.position = _cast_bar.position + Vector2((CAST_BAR_SIZE.x - _cast_name.size.x) * 0.5, -_cast_name.size.y)


func show_class_select(classes: Dictionary) -> void:
	_open_modal("직업을 고르세요")
	for id: String in classes:
		var def: Dictionary = classes[id]
		var btn := _modal_button("%s\n체력 %d · 사거리 %.1f" % [def["name"], def["max_hp"], def["attack"]["range"]])
		btn.pressed.connect(func() -> void:
			_close_modal()
			class_chosen.emit(id))
		_modal_box.add_child(btn)


func show_minimap(layout: MapLayout, cam_back: float) -> void:
	_minimap = Minimap.new()
	_minimap.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_play_layer.add_child(_minimap)
	_play_layer.move_child(_minimap, 0)
	_minimap.setup(layout, cam_back)
	var tap := Button.new()
	tap.flat = true
	tap.focus_mode = Control.FOCUS_NONE
	tap.set_anchors_preset(Control.PRESET_FULL_RECT)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		tap.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	tap.pressed.connect(toggle_minimap)
	_minimap.add_child(tap)
	_place_minimap()


## 미니맵을 누르면 머리줄 아래로 내려와 크게(ui.minimap_zoom 배), 다시 누르면 모서리로 돌아간다
func toggle_minimap() -> void:
	_minimap_big = not _minimap_big
	_place_minimap()


func is_minimap_big() -> bool:
	return _minimap_big


func _place_minimap() -> void:
	if _minimap == null:
		return
	var half := _minimap.extent()
	var width := float(GameDB.bal("ui.minimap_width", 130.0)) * (float(GameDB.bal("ui.minimap_zoom", 2.4)) if _minimap_big else 1.0)
	_minimap.offset_left = MARGIN
	_minimap.offset_right = MARGIN + width
	_minimap.offset_top = _header_bottom + (BOSS_ROW_HEIGHT if _boss_row.visible else 0.0) + MINIMAP_TOP if _minimap_big else MINIMAP_TOP
	_minimap.offset_bottom = _minimap.offset_top + width * half.y / half.x
	_place_banner()


## 출전 덱 버튼을 만든다. 일반 묶음: 기본 타워(basic, 순서대로). 특별 묶음: hero_slots 칸 — 만든 특별 타워, 모자란 칸은 빈 칸.
## 칸 = 타워 그림 + 이름 + 값. 골드가 모자라면 꺼지고 값이 빨갛게, 지을 수 없는 땅이면 판 전체가 흐려지고 꺼진다.
func show_build_bar(basic: Array[Dictionary], heroes: Array, hero_slots: int) -> void:
	for row: HBoxContainer in [_hero_row, _basic_row]:
		for c: Node in row.get_children():
			c.queue_free()
	_build_buttons.clear()
	_build_styles.clear()
	_build_labels.clear()
	_build_prices.clear()
	_build_names.clear()
	_build_costs.clear()
	_build_arts.clear()
	for i: int in hero_slots:
		if i < heroes.size():
			_hero_row.add_child(_deck_button(heroes[i]))
		else:
			var empty := _slot_button()
			empty.name = "Empty%d" % i
			empty.add_theme_stylebox_override("disabled", _card_skin("niche", NICHE_OFF_TINT))
			empty.disabled = true
			var note := _plaque_label()
			_fit(note, NICHE_PLAQUE)
			note.text = EMPTY_SLOT_TEXT
			note.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
			empty.add_child(note)
			_hero_row.add_child(empty)
	for slot: Control in _hero_row.get_children():
		if not slot.is_queued_for_deletion():
			slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			slot.custom_minimum_size.x = roundf(BUILD_ROW_HEIGHT * NICHE_ASPECT)
	for def: Dictionary in basic:
		_basic_row.add_child(_deck_button(def))
	_deck_special = false
	_apply_deck_look()
	_select("")


## 일반 타워 ↔ 특별 타워 묶음을 바꾼다 (교체 버튼). 고르던 타워는 풀리고, 새 묶음의 칸이 차례로 튀어 오르며 판이 번쩍인다
func swap_deck() -> void:
	Sfx.play("click")
	_deck_special = not _deck_special
	_apply_deck_look()
	_select("")
	if _swap_tween != null:
		_swap_tween.kill()
	_swap_tween = create_tween().set_parallel(true)
	_build_bar.self_modulate = FLASH
	_swap_tween.tween_property(_build_bar, "self_modulate", Color.WHITE, FLASH_SEC)
	var row := _hero_row if _deck_special else _basic_row
	var i := 0
	for card: Control in row.get_children():
		card.scale = Vector2(1.0, 0.0)
		card.modulate.a = 0.0
		var delay := POP_STAGGER * i
		_swap_tween.tween_callback(func() -> void: card.pivot_offset = Vector2(card.size.x * 0.5, card.size.y)).set_delay(delay)
		_swap_tween.tween_property(card, "scale", Vector2.ONE, POP_SEC).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_swap_tween.tween_property(card, "modulate:a", 1.0, POP_SEC * 0.5).set_delay(delay)
		i += 1


func is_special_deck() -> bool:
	return _deck_special


## 빈 칸과 다른 묶음은 제외한다. 현재 위치에서 건설할 수 있는지는 골드와 별도로 판정한다.
func has_affordable_tower() -> bool:
	var row := _hero_row if _deck_special else _basic_row
	for id: String in _build_buttons:
		if not is_short(id) and row.is_ancestor_of(_build_buttons[id]):
			return true
	return false


## 지금 묶음에 맞춘 모습: 보이는 줄, 교체 버튼 글자(바꿀 쪽 이름) · 색, 판 테두리(특별 = 금색)
func _apply_deck_look() -> void:
	_hero_row.visible = _deck_special
	_basic_row.visible = not _deck_special
	_swap_button.text = SWAP_TEXT[_deck_special]
	var tint := Color.WHITE if _deck_special else GATE_SPECIAL_TINT
	_swap_button.add_theme_stylebox_override("normal", _card_skin("gate", tint))
	_swap_button.add_theme_stylebox_override("hover", _card_skin("gate", tint))
	_swap_button.add_theme_stylebox_override("pressed", _card_skin("gate", tint * UiTheme.PRESSED_TINT))


func _deck_button(def: Dictionary) -> Button:
	var id := str(def["id"])
	var btn := _slot_button()
	var art: Control
	var icon_path := TOWER_ICON % id
	if ResourceLoader.exists(icon_path):
		var picture := TextureRect.new()
		picture.texture = load(icon_path) as Texture2D
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art = picture
	elif def.has("parts"):
		var parts: Dictionary = def["parts"]
		var assembly := TowerAssembly.new()
		assembly.ready.connect(func() -> void: assembly.show_parts(parts))
		art = assembly
	if art != null:
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fit(art, NICHE_RECESS)
		if art is TowerAssembly:
			art.offset_bottom = TowerAssembly.BOTTOM_MARGIN
		btn.add_child(art)
		_build_arts[id] = art
	var style := _card_skin("niche", Color.WHITE)
	btn.add_theme_stylebox_override("normal", style)
	btn.add_theme_stylebox_override("hover", style)
	btn.add_theme_stylebox_override("pressed", _card_skin("niche", UiTheme.PRESSED_TINT))
	btn.add_theme_stylebox_override("disabled", _card_skin("niche", NICHE_OFF_TINT))
	_build_styles[id] = [style, _card_skin("niche_lit", Color.WHITE)]
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.grow_horizontal = Control.GROW_DIRECTION_BOTH
	line.grow_vertical = Control.GROW_DIRECTION_BOTH
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 5)
	_fit(line, NICHE_PLAQUE)
	btn.add_child(line)
	var title := _plaque_label()
	var price := _plaque_label()
	price.add_theme_font_size_override("font_size", PRICE_FONT)
	line.add_child(title)
	line.add_child(price)
	_build_labels[id] = title
	_build_prices[id] = price
	btn.pressed.connect(_on_card_pressed.bind(id))
	_build_buttons[id] = btn
	btn.set_meta(ClickFx.KEEP_SCALE, true)
	_build_costs[id] = int(def["cost"])
	_build_names[id] = str(def["name"]).trim_suffix(" 타워")
	return btn


## 설치 칸의 빈 버튼 (그림 · 글자는 자식으로 얹는다)
func _slot_button() -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, BUILD_ROW_HEIGHT)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.focus_mode = Control.FOCUS_NONE
	return btn


## 명판 위 한 줄 글자
func _plaque_label() -> Label:
	var l := _label("", BUILD_FONT)
	l.add_theme_color_override("font_color", PLAQUE_TEXT)
	l.add_theme_constant_override("outline_size", 4)
	return l


## 부모 크기 대비 자리(왼 · 위 · 오른 · 아래 비율)에 맞춘다
func _fit(c: Control, box: Array) -> void:
	c.anchor_left = box[0]
	c.anchor_top = box[1]
	c.anchor_right = box[2]
	c.anchor_bottom = box[3]
	c.offset_left = 0.0
	c.offset_top = 0.0
	c.offset_right = 0.0
	c.offset_bottom = 0.0


## 성벽 구역 버튼의 모양: 전투 세트의 통짜 그림(niche · niche_lit · gate)을 칸 크기에 맞춰 그린다. 없으면 어두운 돌색 상자
func _card_skin(skin_name: String, tint: Color) -> StyleBox:
	var look := UiTheme.battle_skin(skin_name, UiTheme.box(NICHE_FALLBACK * tint, NICHE_FALLBACK_EDGE * tint, 3, 0, 12), tint)
	look.set_content_margin_all(0)
	return look


## 따로 뜬 버튼 하나의 모양: 전투 세트의 버튼 그림(key)에 색을 입힌다 (없으면 어두운 둥근 상자). 위쪽 HUD 의 일시정지 버튼
func _key(tint: Color) -> StyleBox:
	var look := UiTheme.battle_skin("key", UiTheme.box(KEY_FALLBACK * tint, UiTheme.PANEL_EDGE * tint, 3, CARD_MARGIN, 14), tint)
	look.set_content_margin_all(CARD_MARGIN)
	return look


## 용사 발밑이 지을 수 있는 땅인지 battle 이 알려준다. 개별 칸이 꺼져도 묶음 교체는 계속 가능하다.
func set_build_available(available: bool) -> void:
	if available == _build_available:
		return
	_build_available = available
	_apply_build_state()


func is_build_ready() -> bool:
	return _build_available


## 못 짓는 이유 (전투가 발밑 땅을 보고 알려준다). 판 위 한 줄에 나온다
func set_build_reason(reason: String) -> void:
	if reason != _build_reason:
		_build_reason = reason
		_refresh_build_hint()


## 고른 타워의 한 줄 설명 (전투가 강화가 반영된 수치로 써 준다)
func set_build_info(text: String) -> void:
	_build_info = text
	_refresh_build_hint()


func selected_tower() -> String:
	return _selected


## 칸을 한 번 누르면 고르고, 고른 칸을 한 번 더 누르면 설치를 요청한다
func _on_card_pressed(id: String) -> void:
	if _selected == id:
		_select("")
		build_requested.emit(id)
	else:
		_select(id)


func _select(id: String) -> void:
	_selected = id
	_build_info = ""
	for other: String in _build_buttons:
		var styles: Array = _build_styles[other]
		var look: StyleBox = styles[1] if other == id else styles[0]
		var card: Button = _build_buttons[other]
		card.pivot_offset = card.size * 0.5
		card.scale = PICK_SCALE if other == id else Vector2.ONE
		(_build_buttons[other] as Button).add_theme_stylebox_override("normal", look)
		(_build_buttons[other] as Button).add_theme_stylebox_override("hover", look)
	_refresh_build_buttons()
	_refresh_build_hint()
	build_selected.emit(id)


func _apply_build_state() -> void:
	_refresh_build_buttons()
	_refresh_build_hint()


func _refresh_build_hint() -> void:
	if _build_hint == null:
		return
	var blocked := not _build_available and _build_reason != ""
	_build_hint.text = _build_reason if blocked else _build_info
	_build_hint.visible = _build_hint.text != ""
	_build_hint.add_theme_color_override("font_color", NOTICE_COLOR if blocked else UiTheme.TEXT)


func _refresh_build_buttons() -> void:
	for id: String in _build_buttons:
		var btn: Button = _build_buttons[id]
		var cost: int = _build_costs[id]
		var short := _gold < cost
		btn.disabled = short or not _build_available
		var picked := id == _selected and not btn.disabled
		var plaque: Label = _build_labels[id]
		var price: Label = _build_prices[id]
		var title: String = _build_names[id]
		var short_name := title.length() <= PLAQUE_NAME_MAX
		plaque.visible = picked or short_name
		plaque.text = "설치!" if picked else title
		plaque.add_theme_font_size_override("font_size", BUILD_FONT - 2 if not picked and title.length() == PLAQUE_NAME_MAX else BUILD_FONT)
		plaque.add_theme_color_override("font_color", GOLD_COLOR if picked else PLAQUE_TEXT)
		price.visible = not picked
		price.text = str(cost) if short_name else "%d G" % cost
		price.add_theme_color_override("font_color", SHORT_COLOR if short else GOLD_COLOR)
		if _build_arts.has(id):
			(_build_arts[id] as Control).modulate = ART_OFF if btn.disabled else ART_ON


func is_short(tower_id: String) -> bool:
	return _gold < int(_build_costs.get(tower_id, 0))


func show_upgrade(cards: Array, auto_pick_sec: float) -> void:
	_open_modal(T.t("supply.title"), false)
	Sfx.play("supply")
	_modal_box.add_child(_label(T.t("supply.choose"), MODAL_NOTE_FONT + 4))
	_pending_cards = cards
	for i: int in cards.size():
		_modal_box.add_child(_upgrade_card(cards[i], i == 0))
	_auto_pick_t = maxf(1.0, auto_pick_sec)
	_auto_pick_bar = GaugeBar.create(GOLD_COLOR, AUTO_PICK_BAR_HEIGHT)
	_auto_pick_bar.max_value = _auto_pick_t
	_auto_pick_bar.value = _auto_pick_t
	_modal_box.add_child(_auto_pick_bar)
	_auto_pick_label = _label(T.t("supply.countdown", [ceili(_auto_pick_t)]), MODAL_NOTE_FONT)
	_modal_box.add_child(_auto_pick_label)


## 보급 카드 한 장: 왼쪽에 대상 타워 그림(모든 타워 · 룬은 타워 아이콘), 오른쪽에 종류 · 대상(작게) / 카드 이름(크게) / 효과(금색).
## 테는 대상 타워 색(룬은 보라)을 입힌 카드 그림(card) — 세 장이 글자를 읽기 전에 구분된다
func _upgrade_card(card: Dictionary, auto_pick: bool) -> Button:
	var rune := str(card.get("kind", "")) == UpgradeSystem.RUNE
	var target := str(card.get("target", UpgradeSystem.ALL))
	var tower: Dictionary = GameDB.towers.get(target, {})
	var who := "모든 타워" if target == UpgradeSystem.ALL else str(tower.get("name", target))
	var edge := RUNE_CARD_COLOR if rune else (Color.from_string(str(tower.get("color", "")), GOLD_COLOR) if not tower.is_empty() else GOLD_COLOR)
	var btn := _button("")
	btn.custom_minimum_size = Vector2(0, CARD_HEIGHT)
	var wood := Color.WHITE.lerp(edge, CARD_TINT)
	var style := UiTheme.battle_skin("card", UiTheme.box(Color(0.08, 0.08, 0.12, 0.92), edge, 4, 14, 16), wood)
	btn.add_theme_stylebox_override("normal", style)
	btn.add_theme_stylebox_override("hover", style)
	btn.add_theme_stylebox_override("pressed", UiTheme.battle_skin("card", UiTheme.box(edge.darkened(0.6), edge, 4, 14, 16), wood * UiTheme.PRESSED_TINT))
	btn.pressed.connect(_pick.bind(card))
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(CARD_PAD))
	row.add_theme_constant_override("separation", 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(row)
	var icon_path := TOWER_ICON % target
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
	var tag := _label("%s · %s" % ["룬" if rune else "타워 강화", who], CARD_TAG_FONT)
	tag.add_theme_color_override("font_color", edge.lightened(0.45))
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tag.clip_text = true
	var heading := HBoxContainer.new()
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_child(tag)
	if auto_pick:
		var badge := _label(T.t("supply.auto"), CARD_TAG_FONT)
		var plate := UiTheme.box(GOLD_COLOR, UiTheme.GOLD_DARK, 1, 1, 12)
		plate.content_margin_left = 10
		plate.content_margin_right = 10
		badge.add_theme_stylebox_override("normal", plate)
		badge.add_theme_color_override("font_color", UiTheme.INK)
		badge.add_theme_constant_override("outline_size", 0)
		heading.add_child(badge)
	text.add_child(heading)
	var title := _label(str(card["name"]), CARD_NAME_FONT)
	var desc := _label(str(card["desc"]), CARD_DESC_FONT)
	desc.add_theme_color_override("font_color", GOLD_COLOR)
	for line: Label in [title, desc]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.clip_text = true
		text.add_child(line)
	return btn


func show_pause() -> void:
	_open_modal("일시정지")
	var told := T.t("endless.pause_status", [_time_label.text, _ring_now]) if endless else T.t("battle.time_left", [_time_label.text])
	var status := _label("%s  ·  %s %s" % [told, T.t("battle.stone"), _circle_pct.text], MODAL_NOTE_FONT)
	status.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_modal_box.add_child(status)
	var resume := _modal_button("계속하기", "play", true)
	resume.pressed.connect(func() -> void: resume_requested.emit())
	_modal_box.add_child(resume)
	_add_exit_buttons(false)
	_modal_box.add_child(_divider("설정"))
	_add_options()


## 전투 정보 창. sections 의 한 묶음은 넷 중 하나:
## { chips: [[이름, 값], …] } 맨 위에 늘 보이는 한 줄 요약 / { title, table: { columns, rows: [{ icon, name, values: [{ text, up }] }] }, note } 열을 맞춘 표 (up = 카드로 오른 값, 초록)
## / { title, lines: [{ badge, name, text }] , empty } 고른 카드 줄. 표와 줄은 길면 창 안에서 위아래로 민다. 닫으면 resume_requested
func show_details(sections: Array[Dictionary]) -> void:
	_open_modal("전투 정보")
	for section: Dictionary in sections:
		if section.has("chips"):
			_modal_box.add_child(_details_chips(section["chips"]))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, DETAILS_HEIGHT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_modal_box.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	scroll.add_child(box)
	_details_box = box
	for section: Dictionary in sections:
		if section.has("chips"):
			continue
		box.add_child(_divider(str(section.get("title", ""))))
		if section.has("table"):
			_add_details_table(box, section["table"])
		var lines: Array = section.get("lines", [])
		for i: int in lines.size():
			box.add_child(_details_line(lines[i], i))
		if section.has("note"):
			var note := _label(str(section["note"]), DETAILS_HEAD_FONT)
			note.add_theme_color_override("font_color", DETAILS_UP_COLOR)
			box.add_child(note)
		if not section.has("table") and lines.is_empty():
			var none := _label(str(section.get("empty", "")), DETAILS_FONT)
			none.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
			box.add_child(none)
	var close := _modal_button("닫고 계속하기", "play", true)
	close.pressed.connect(func() -> void: resume_requested.emit())
	_modal_box.add_child(close)


## 맨 위 요약 한 줄: 이름(작게) + 값(크게, 금색) 칸을 나란히
func _details_chips(chips: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	for chip: Array in chips:
		var cell := PanelContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_stylebox_override("panel", UiTheme.box(STAT_FILL, DIVIDER_COLOR, 1, 8, 12))
		var pair := HBoxContainer.new()
		pair.alignment = BoxContainer.ALIGNMENT_CENTER
		pair.add_theme_constant_override("separation", 10)
		cell.add_child(pair)
		var caption := _label(str(chip[0]), DETAILS_HEAD_FONT)
		caption.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
		pair.add_child(caption)
		var value := _label(str(chip[1]), DETAILS_CHIP_FONT)
		value.add_theme_color_override("font_color", GOLD_COLOR)
		pair.add_child(value)
		row.add_child(cell)
	return row


## 열을 맞춘 표: 머리줄(열 이름, 흐리게) + 줄마다 그림 · 이름 · 값. 열 폭은 그 열에서 가장 긴 글자에 비례해 나눠, 위아래로 훑어 비교할 수 있고 긴 값도 잘리지 않는다
func _add_details_table(box: VBoxContainer, table: Dictionary) -> void:
	var rows: Array = table.get("rows", [])
	var columns: Array = table.get("columns", [])
	var named := rows.any(func(r: Dictionary) -> bool: return str(r.get("name", "")) != "")
	var strips: Array[HBoxContainer] = [_details_row(named, "", "")]
	for column: String in columns:
		var caption := _details_cell(column, DETAILS_HEAD_FONT)
		caption.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
		strips[0].add_child(caption)
	box.add_child(_details_strip(strips[0], Color.TRANSPARENT, 0.0))
	for i: int in rows.size():
		var data: Dictionary = rows[i]
		var row := _details_row(named, str(data.get("icon", "")), str(data.get("name", "")))
		for value: Dictionary in data.get("values", []):
			var text := str(value.get("text", ""))
			var cell := _details_cell(text, DETAILS_FONT)
			if bool(value.get("up", false)):
				cell.add_theme_color_override("font_color", DETAILS_UP_COLOR)
			elif text == DETAILS_NONE:
				cell.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
			row.add_child(cell)
		strips.append(row)
		box.add_child(_details_strip(row, DETAILS_ROW_FILLS[i % DETAILS_ROW_FILLS.size()], DETAILS_ROW_HEIGHT))
	var first := strips[0].get_child_count() - columns.size()
	for c: int in columns.size():
		var widest := 1.0
		for strip: HBoxContainer in strips:
			if first + c < strip.get_child_count():
				widest = maxf(widest, _text_width(strip.get_child(first + c)))
		for strip: HBoxContainer in strips:
			if first + c < strip.get_child_count():
				(strip.get_child(first + c) as Label).size_flags_stretch_ratio = widest + DETAILS_CELL_PAD
	for strip: HBoxContainer in strips:
		strip.sort_children.connect(_fit_details_cells.bind(strip, first))


## 칸 너비가 정해질 때마다, 글자가 칸보다 넓은 칸만 그만큼 글자를 줄인다 — 보급 카드가 여럿 겹쳐 값이 길어져도 잘리지 않게
func _fit_details_cells(strip: HBoxContainer, first: int) -> void:
	for i: int in range(first, strip.get_child_count()):
		var cell: Label = strip.get_child(i)
		var width := _text_width(cell)
		var font := cell.get_theme_font_size("font_size")
		while width > cell.size.x and font > DETAILS_MIN_FONT:
			font -= 1
			cell.add_theme_font_size_override("font_size", font)
			width = _text_width(cell)


func _text_width(label: Label) -> float:
	return label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x + label.get_theme_constant("outline_size")


## 표의 한 줄 뼈대: (이름 열이 있으면) 그림 자리 + 이름. 값 칸은 부르는 쪽이 붙인다
func _details_row(named: bool, icon_path: String, title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	if not named:
		return row
	var art := TextureRect.new()
	if icon_path != "" and ResourceLoader.exists(icon_path):
		art.texture = load(icon_path) as Texture2D
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2(DETAILS_ICON, 0)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(art)
	var label := _label(title, DETAILS_FONT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.custom_minimum_size = Vector2(DETAILS_NAME_WIDTH, 0)
	label.clip_text = true
	label.add_theme_color_override("font_color", GOLD_COLOR)
	row.add_child(label)
	return row


## 표의 값 한 칸: 폭을 똑같이 나눠 갖는다 (넘치는 글자는 잘라 열이 밀리지 않게)
func _details_cell(text: String, font: int) -> Label:
	var cell := _label(text, font)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.clip_text = true
	return cell


func _details_strip(content: Control, fill: Color, height: float) -> PanelContainer:
	var strip := PanelContainer.new()
	strip.custom_minimum_size = Vector2(0, height)
	strip.add_theme_stylebox_override("panel", UiTheme.box(fill, Color.TRANSPARENT, 0, 4, 8))
	strip.add_child(content)
	return strip


## 고른 카드 한 줄: 겹친 수(금색 배지) + 이름 + 효과(흐리게, 오른쪽)
func _details_line(line: Dictionary, index: int) -> PanelContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var badge := _label(str(line.get("badge", "")), DETAILS_FONT)
	badge.custom_minimum_size = Vector2(DETAILS_ICON, 0)
	badge.add_theme_color_override("font_color", GOLD_COLOR)
	row.add_child(badge)
	var title := _label(str(line.get("name", "")), DETAILS_FONT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(title)
	var text := _label(str(line.get("text", "")), DETAILS_HEAD_FONT)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.clip_text = true
	text.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	row.add_child(text)
	return _details_strip(row, DETAILS_ROW_FILLS[index % DETAILS_ROW_FILLS.size()], DETAILS_ROW_HEIGHT)


## 일시정지 메뉴의 옵션: 소리 크기 · 진동 (로비 설정과 같은 값, Profile 에 저장). 줄 = 아이콘 + 이름 + 조절 장치
func _add_options() -> void:
	var vol := HSlider.new()
	vol.min_value = 0.0
	vol.max_value = 1.0
	vol.step = 0.05
	vol.value = float(Profile.setting("volume"))
	vol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vol.custom_minimum_size = Vector2(0, KNOB_PX)
	vol.add_theme_stylebox_override("slider", UiTheme.box(Color(0, 0, 0, 0.55), Color(1, 1, 1, 0.14), 1, SLIDER_HALF, 8))
	vol.add_theme_stylebox_override("grabber_area", UiTheme.box(GOLD_COLOR, UiTheme.GOLD_DARK, 1, SLIDER_HALF, 8))
	vol.add_theme_stylebox_override("grabber_area_highlight", UiTheme.box(GOLD_COLOR.lightened(0.2), UiTheme.GOLD_DARK, 1, SLIDER_HALF, 8))
	var knob := _knob_texture()
	for icon_name: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		vol.add_theme_icon_override(icon_name, knob)
	var percent := _label("%d%%" % roundi(vol.value * 100.0), MODAL_NOTE_FONT)
	percent.custom_minimum_size = Vector2(SETTING_VALUE_WIDTH, 0)
	percent.add_theme_color_override("font_color", GOLD_COLOR)
	vol.value_changed.connect(func(v: float) -> void: percent.text = "%d%%" % roundi(v * 100.0))
	vol.drag_ended.connect(func(_changed: bool) -> void: Profile.set_setting("volume", vol.value))
	_modal_box.add_child(_setting_row("sound", "소리", [vol, percent]))
	var vib := ToggleSwitch.create(bool(Profile.setting("vibration")))
	vib.toggled.connect(func(on: bool) -> void: Profile.set_setting("vibration", on))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_box.add_child(_setting_row("vibrate", "진동", [spacer, vib]))


func _setting_row(icon_kind: String, title: String, controls: Array[Control]) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, SETTING_ROW_HEIGHT)
	row.add_theme_constant_override("separation", 14)
	var icon := IconView.create(icon_kind, MODAL_ICON, UiTheme.TEXT)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var caption := _label(title, SETTING_FONT)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	caption.custom_minimum_size = Vector2(SETTING_NAME_WIDTH, 0)
	row.add_child(caption)
	for c: Control in controls:
		if c.size_flags_vertical != Control.SIZE_SHRINK_CENTER and not c is Label:
			c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(c)
	return row


## 슬라이더 손잡이: 어두운 테를 두른 금빛 구슬 (위쪽이 밝다)
func _knob_texture() -> Texture2D:
	var img := Image.create_empty(KNOB_PX, KNOB_PX, false, Image.FORMAT_RGBA8)
	var half := KNOB_PX * 0.5
	for y: int in KNOB_PX:
		for x: int in KNOB_PX:
			var r := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(half, half))
			var body := GOLD_COLOR.lerp(Color.WHITE, clampf(0.55 - float(y) / KNOB_PX, 0.0, 0.55))
			var paint := UiTheme.INK.lerp(body, clampf(half - KNOB_RIM - r, 0.0, 1.0))
			img.set_pixel(x, y, Color(paint, clampf(half - r, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


## 가운데 글자를 낀 금빛 구분선 (모달 창의 묶음 나누기)
func _divider(text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	for part: int in 3:
		if part == 1:
			var caption := _label(text, MODAL_NOTE_FONT)
			caption.add_theme_color_override("font_color", GOLD_COLOR)
			row.add_child(caption)
			continue
		var line := ColorRect.new()
		line.color = DIVIDER_COLOR
		line.custom_minimum_size = Vector2(0, 2)
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(line)
	return row


func _on_battle_ended(victory: bool, reason: String, summary: Dictionary) -> void:
	_pending_cards = []
	if str(summary.get("mode", "")) == EndlessPlan.MODE:
		_endless_result(reason, summary)
		return
	var stage_id := str(summary.get("stage", ""))
	var stage: Dictionary = GameDB.stages.get(stage_id, {})
	var story_win := victory and not stage.is_empty()
	_open_modal(T.t("result.clear", [GameDB.stage_code(stage_id)]) if story_win else ("승리!" if victory else "패배..."))
	if story_win:
		_add_result_stars(summary)
		var notice := _label(T.t("battle.stone_ready"), 22)
		notice.add_theme_color_override("font_color", Color("83f4e7"))
		_modal_box.add_child(notice)
	_modal_box.add_child(_label(T.data("stage", stage_id, "name", str(stage["name"])) if story_win else reason, 26))
	var t := int(summary.get("survived_sec", 0))
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 12)
	stats.add_child(_stat(T.t("result.time"), "%02d:%02d" % [t / 60, t % 60]))
	stats.add_child(_stat(T.t("result.kills"), str(summary.get("kills", 0))))
	stats.add_child(_stat(T.t("result.gold"), "%s G" % format_gold(int(summary.get("gold_earned", summary.get("gold", 0))))))
	_modal_box.add_child(stats)
	if story_win:
		_add_story_result(summary)
		return
	_add_exit_buttons(true)


## 무한 모드 결과: "긴 밤 · 고리 n" · 끝난 까닭 · 버틴 시간 · 처치 · 번 골드 · 신기록이면 금색 띠, 아니면 내 최고 · [다시] [로비]
func _endless_result(reason: String, summary: Dictionary) -> void:
	_open_modal(T.t("endless.result_title", [int(summary.get("ring", 1))]))
	_modal_box.add_child(_label(reason, 24))
	if bool(summary.get("new_record", false)):
		var record := _label(T.t("endless.new_record"), 30)
		record.add_theme_color_override("font_color", GOLD_COLOR)
		_modal_box.add_child(record)
	elif float(summary.get("best_before", 0.0)) > 0.0:
		var best := _label(T.t("endless.best", [EndlessPlan.clock(float(summary["best_before"])), EndlessPlan.ring_at(float(summary["best_before"]))]), MODAL_NOTE_FONT)
		best.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
		_modal_box.add_child(best)
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 12)
	stats.add_child(_stat(T.t("result.time"), EndlessPlan.clock(float(summary.get("survived_sec", 0.0)))))
	stats.add_child(_stat(T.t("result.kills"), str(summary.get("kills", 0))))
	stats.add_child(_stat(T.t("result.gold"), "%s G" % format_gold(int(summary.get("gold_earned", summary.get("gold", 0))))))
	_modal_box.add_child(stats)
	_add_exit_buttons(true)


## 보유 최고 기록 대신 이번 판의 별과 체력을 표시한다. 모두 얻었으면 마지막 별의 기준을 남긴다.
func _add_result_stars(summary: Dictionary) -> void:
	var stars := int(summary.get("stars", 1))
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", 4)
	group.add_child(StarRow.new(stars, RESULT_STAR))
	_modal_box.add_child(group)
	var thresholds: Array = GameDB.bal("story.star_circle", []).duplicate()
	if thresholds.is_empty() or not summary.has("circle_ratio"):
		return
	thresholds.sort()
	var index := clampi(stars - 1, 0, thresholds.size() - 1)
	## HUD와 같은 반올림을 쓰되, 기준에 못 미친 체력이 목표치에 도달해 보이지 않게 한다.
	var percent := roundi(float(summary["circle_ratio"]) * 100.0)
	var goal := ceili(float(thresholds[index]) * 100.0)
	if stars < index + 2:
		percent = mini(percent, goal - 1)
	var note := _label(T.t("result.star_goal", [percent, index + 2, goal]), MODAL_NOTE_FONT)
	note.add_theme_color_override("font_color", UiTheme.ACCENT)
	group.add_child(note)


## 이야기 스테이지를 깬 결과: 첫 클리어 보상 · 다음 이야기 예고 · [이야기 계속](주요) + [다시 하기]
func _add_story_result(summary: Dictionary) -> void:
	if int(summary.get("reward", 0)) > 0:
		var reward := _label(T.t("result.first_reward", [format_gold(int(summary["reward"]))]), 24)
		reward.add_theme_color_override("font_color", GOLD_COLOR)
		_modal_box.add_child(reward)
	var next: Dictionary = GameDB.stages.get(str(summary.get("next", "")), {})
	if not next.is_empty():
		var next_id := str(next["id"])
		var teaser := _label("%s\n%s" % [T.t("result.next", [GameDB.stage_code(next_id), T.data("stage", next_id, "name", str(next["name"]))]),
				T.data("stage", next_id, "synopsis", str(next["synopsis"]))], 22)
		teaser.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		teaser.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
		_modal_box.add_child(teaser)
	var go := _modal_button(T.t("result.continue"), "home", true)
	go.pressed.connect(func() -> void: lobby_requested.emit())
	_modal_box.add_child(go)
	var again := _modal_button(T.t("result.retry"), "retry")
	again.pressed.connect(func() -> void: restart_requested.emit())
	_modal_box.add_child(again)


## 결과 화면의 기록 한 칸: 값(크게, 금색) 위 · 이름(작게) 아래
func _stat(title: String, value: String, value_font: int = STAT_VALUE_FONT) -> PanelContainer:
	var cell := PanelContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_stylebox_override("panel", UiTheme.box(STAT_FILL, DIVIDER_COLOR, 1, 12, 14))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	cell.add_child(box)
	var number := _label(value, value_font)
	number.add_theme_color_override("font_color", GOLD_COLOR)
	box.add_child(number)
	var caption := _label(title, STAT_NAME_FONT)
	caption.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	box.add_child(caption)
	return cell


func show_fatal(msg: String) -> void:
	_open_modal("오류")
	var text := _label(msg, 24)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_modal_box.add_child(text)
	var lobby := _modal_button("로비로", "home", true)
	lobby.pressed.connect(func() -> void: lobby_requested.emit())
	_modal_box.add_child(lobby)


## 다시 하기 + 로비로. 결과 화면에서는 다시 하기가 주요 행동(금색, 한 줄씩), 일시정지에서는 계속하기가 주요라 둘을 한 줄에 나란히.
func _add_exit_buttons(again_is_primary: bool) -> void:
	var again := _modal_button("다시 하기", "retry", again_is_primary)
	again.pressed.connect(func() -> void: restart_requested.emit())
	var lobby := _modal_button("로비로", "home")
	lobby.pressed.connect(func() -> void: lobby_requested.emit())
	if again_is_primary:
		_modal_box.add_child(again)
		_modal_box.add_child(lobby)
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.add_child(again)
	row.add_child(lobby)
	_modal_box.add_child(row)


## 모달 창의 버튼: 전투 세트 그림(주요 = 금 btn_primary, 일반 = 돌 btn) + 왼쪽 아이콘. 누르면 어두워진다
func _modal_button(text: String, icon_kind: String = "", primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, MODAL_BUTTON_HEIGHT)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", MODAL_BUTTON_FONT)
	b.pressed.connect(func() -> void: Sfx.play("click"))
	b.add_theme_stylebox_override("normal", _btn_look(primary, Color.WHITE))
	b.add_theme_stylebox_override("hover", _btn_look(primary, UiTheme.HOVER_TINT))
	b.add_theme_stylebox_override("pressed", _btn_look(primary, UiTheme.PRESSED_TINT))
	b.add_theme_stylebox_override("disabled", _btn_look(primary, UiTheme.DISABLED_TINT))
	var ink := UiTheme.INK if primary else UiTheme.TEXT
	if primary:
		for color_name: String in ["font_color", "font_pressed_color", "font_hover_color", "font_focus_color"]:
			b.add_theme_color_override(color_name, ink)
		b.add_theme_constant_override("outline_size", 0)
	if icon_kind != "":
		var icon := IconView.create(icon_kind, MODAL_ICON, ink)
		icon.anchor_top = 0.5
		icon.anchor_bottom = 0.5
		icon.offset_left = MODAL_ICON_LEFT
		icon.offset_right = MODAL_ICON_LEFT + MODAL_ICON
		icon.offset_top = -MODAL_ICON * 0.5
		icon.offset_bottom = MODAL_ICON * 0.5
		b.add_child(icon)
	return b


func _btn_look(primary: bool, tint: Color) -> StyleBox:
	if primary:
		return UiTheme.battle_skin("btn_primary", UiTheme.box(UiTheme.GOLD * tint, UiTheme.GOLD_DARK, 4), tint)
	return UiTheme.battle_skin("btn", UiTheme.box(UiTheme.PANEL * tint, UiTheme.PANEL_EDGE, 3), tint)


func _on_player_hp(current: float, maximum: float) -> void:
	if current < _head_bar.value - 0.01 and _head_bar.max_value == maxf(1.0, maximum):
		Profile.vibrate_hit()
	_set_bar(_head_bar, current, maximum)


func _pick(card: Dictionary) -> void:
	if _pending_cards.is_empty():
		return
	_pending_cards = []
	_auto_pick_t = 0.0
	_close_modal()
	upgrade_chosen.emit(card)


func show_stage_title(id: String) -> void:
	var stage: Dictionary = GameDB.stages[id]
	_show_banner("%s   %s" % [GameDB.stage_code(id), T.data("stage", id, "name", str(stage["name"]))])
	_intro = true
	_first_defense = id == "forest_1"
	_intro_gate = ""


func _on_wave_started(text: String) -> void:
	if endless and Time.get_ticks_msec() - _ring_banner_msec < RING_MERGE_MSEC:
		_show_banner("%s  ·  %s" % [T.t("endless.ring", [_ring_now]), text])
		return
	if _intro and _banner_t > 0.0:
		_subtitle.text = text if _intro_gate.is_empty() else "%s   ·   %s" % [_intro_gate, text]
		if _first_defense:
			_subtitle.text = T.t("battle.defend")
		_intro = false
		_place_banner()
		return
	_show_banner(text)


func _on_gate_warning(warnings: Array[Dictionary], lead_sec: float) -> void:
	if warnings.is_empty():
		return
	var opening := _intro and warnings.size() == 1 and lead_sec <= 0.0 and _banner_t > 0.0
	var first := _gate_name(warnings[0])
	if opening:
		_intro_gate = first
	else:
		_show_banner(T.t("wave.all") if warnings.size() > 1 else T.t("wave.from", [first]), true)
		_gate_banner = true
	for w: Dictionary in warnings:
		var arrow := GATE_MARK.new()
		var tag := _pill(_gate_name(w), WARN_TAG_FONT)
		tag.add_theme_color_override("font_color", NOTICE_COLOR)
		_warn_layer.add_child(arrow)
		_warn_layer.add_child(tag)
		tag.reset_size()
		var id := str(w.get("id", ""))
		if _minimap != null:
			_minimap.mark_gate(id, true)
		_warnings.append({ "id": id, "position": w["position"], "t": lead_sec + WARN_LINGER_SEC,
				"arrow": arrow, "tag": tag, "opening": opening })
	_update_warnings(0.0)


func _gate_name(warning: Dictionary) -> String:
	return T.data("gate", str(warning.get("id", "")), "name", str(warning["name"]))


## 경고 화살표가 머물 수 있는 화면 영역: 위 HUD 와 아래 타워 버튼 자리를 뺀 안쪽
func warning_area() -> Rect2:
	var full := _warn_layer.get_rect()
	var bottom_gap := BUILD_BAR_HEIGHT + RAMPART_MERLON + BUILD_HINT_HEIGHT + BUILD_HINT_GAP + float(GameDB.bal("ui.build_bar_bottom", 24.0))
	var top := _header_bottom + WARN_TOP_GAP + (BOSS_ROW_HEIGHT if _boss_row.visible else 0.0)
	var area := Rect2(full.position.x, full.position.y + top, full.size.x, full.size.y - top - bottom_gap)
	return area.grow(-WARN_EDGE_MARGIN)


## 문이 보이면 전장의 문이 빛난다. 입장 부제와 펼친 지도에서는 지도 안의 표시만 쓴다.
func _update_warnings(delta: float) -> void:
	if _warnings.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	var field := warning_area()
	var rect := field
	if _banner_t > 0.0:
		rect = rect.grow_side(SIDE_TOP, -maxf(0.0, _band.get_rect().end.y + WARN_EDGE_MARGIN + ROW_GAP - rect.position.y))
	var center := _warn_layer.size * 0.5
	var offscreen := false
	for w: Dictionary in _warnings.duplicate():
		w["t"] = float(w["t"]) - delta
		var arrow: GATE_MARK = w["arrow"]
		var tag: Label = w["tag"]
		if float(w["t"]) <= 0.0 or cam == null:
			if _minimap != null:
				_minimap.mark_gate(w["id"], false)
			arrow.queue_free()
			tag.queue_free()
			_warnings.erase(w)
			continue
		var world: Vector3 = w["position"]
		var on_screen := not cam.is_position_behind(world) and field.has_point(cam.unproject_position(world) - _warn_layer.global_position)
		offscreen = offscreen or not on_screen
		arrow.visible = not (on_screen or _minimap_big or w["opening"])
		tag.visible = arrow.visible and not (_gate_banner and _banner_t > 0.0 and _warnings.size() == 1)
		if not arrow.visible:
			continue
		var view := cam.to_local(world)
		var dir := Vector2(view.x, -view.y).normalized()
		var limit := Vector2(rect.end.x if dir.x > 0.0 else rect.position.x, rect.end.y if dir.y > 0.0 else rect.position.y)
		var reach := (limit - center).abs() / dir.abs().max(Vector2(0.001, 0.001))
		var pos := center + dir * minf(reach.x, reach.y)
		var side := reach.x < reach.y
		for btn: SkillButton in _skill_buttons:
			if btn.visible and pos.x + WARN_EDGE_MARGIN >= btn.position.x:
				pos.y = minf(pos.y, btn.position.y - WARN_EDGE_MARGIN - ROW_GAP)
		arrow.point_toward(dir)
		arrow.position = pos
		var inset := tag.size * 0.5 + Vector2.ONE * (GATE_MARK.RADIUS + ROW_GAP)
		var shift := Vector2(signf(dir.x) * inset.x, 0.0) if side else Vector2(0.0, signf(dir.y) * inset.y)
		tag.position = (pos - shift - tag.size * 0.5).clamp(rect.position, rect.end - tag.size)
		arrow.modulate.a = 0.84 + 0.16 * sin(float(w["t"]) * 8.0)
		tag.modulate.a = minf(1.0, float(w["t"]) * 3.0)
	if _gate_banner:
		_band.visible = _banner_t > 0.0 and (offscreen or _minimap_big)


## 무한 모드: 시간은 버틴 시간(위로), 웨이브 알림 줄은 "고리 n · 다음 고리까지", 내 최고를 처음 넘는 순간 "신기록!"
func _on_endless(elapsed: float, ring: int, ring_left: float) -> void:
	_ring_now = ring
	_time_label.text = EndlessPlan.clock(elapsed)
	_time_label.modulate = Color.WHITE
	_wave_label.visible = true
	var left := ceili(ring_left)
	_wave_label.text = T.t("endless.status", [ring, "%d:%02d" % [left / 60, left % 60]])
	_wave_label.add_theme_color_override("font_color", NOTICE_COLOR if left <= WAVE_SOON_SEC else UiTheme.TEXT)
	var best := Profile.endless_best_sec()
	if not _record_told and best > 0.0 and elapsed > best:
		_record_told = true
		_show_banner(T.t("endless.new_record"))


func _on_ring(ring: int) -> void:
	_ring_now = ring
	_ring_banner_msec = Time.get_ticks_msec()
	_show_banner(T.t("endless.ring", [ring]))


func _on_time(remaining: float, total: float) -> void:
	var s := ceili(remaining)
	_time_label.text = "%02d:%02d" % [s / 60, s % 60]
	_time_label.modulate = Color(1, 0.35, 0.35) if remaining <= LOW_TIME_SEC else Color.WHITE
	_refresh_next_wave(total - remaining)


## 다음에 시작할 웨이브까지 남은 시간과 몬스터 이름. 임박하면(WAVE_SOON_SEC) 빨갛게
func _refresh_next_wave(elapsed: float) -> void:
	var next: Dictionary = {}
	for e: Dictionary in GameDB.waves:
		var start := float(e.get("start", 0.0))
		if start > elapsed and (next.is_empty() or start < float(next["start"])):
			next = e
	_wave_label.visible = not next.is_empty()
	if next.is_empty():
		_wave_label.text = ""
		return
	var left := ceili(float(next["start"]) - elapsed)
	var id := str(next["monster"])
	var who := T.data("monster", id, "name", str(GameDB.monsters.get(id, {}).get("name", id)))
	_wave_label.text = T.t("wave.next", ["%d:%02d" % [left / 60, left % 60], who])
	_wave_label.add_theme_color_override("font_color", NOTICE_COLOR if left <= WAVE_SOON_SEC else UiTheme.TEXT)


func next_wave_text() -> String:
	return _wave_label.text


func _on_gold(gold: int) -> void:
	if gold > _gold:
		if _gold_tween != null:
			_gold_tween.kill()
		_gold_label.pivot_offset = _gold_label.size * 0.5
		_gold_label.scale = GOLD_POP
		_gold_tween = create_tween()
		_gold_tween.tween_property(_gold_label, "scale", Vector2.ONE, GOLD_POP_SEC)
	_gold = gold
	_gold_label.text = format_gold(gold)
	_gold_label.add_theme_font_size_override("font_size", GOLD_FONT if _gold_label.text.length() <= GOLD_SHORT_CHARS else GOLD_FONT_LONG)
	_refresh_build_buttons()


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


func _on_circle_hp(current: float, maximum: float) -> void:
	_set_bar(_circle_bar, current, maximum)
	_circle_ratio = clampf(current / maxf(1.0, maximum), 0.0, 1.0)
	_circle_text.text = "%d / %d" % [ceili(maxf(0.0, current)), roundi(maximum)]
	_circle_pct.text = "%d%%" % roundi(100.0 * _circle_ratio)
	var tone := circle_tone(_circle_ratio)
	_circle_bar.color = tone
	_circle_bar.queue_redraw()
	_circle_pct.add_theme_color_override("font_color", tone)


## 남은 비율이 말하는 색: 넉넉 → 절반 이하 → 4분의 1 이하
static func circle_tone(ratio: float) -> Color:
	if ratio <= CIRCLE_DANGER_RATIO:
		return CIRCLE_DANGER_COLOR
	return CIRCLE_WARN_COLOR if ratio <= CIRCLE_WARN_RATIO else CIRCLE_COLOR


## 보스가 나오면 가운데 위에 이름 + 체력 막대. 쓰러지면 잠깐 뒤 숨긴다.
func _on_boss_spawned(monster_id: String) -> void:
	_show_banner(T.t("wave.boss"), true)
	_boss_name.text = T.data("monster", monster_id, "name", str(GameDB.monsters.get(monster_id, {}).get("name", monster_id)))
	_boss_row.visible = true
	_boss_hide_t = 0.0
	_place_minimap()


func _on_boss_hp(current: float, maximum: float) -> void:
	_set_bar(_boss_bar, current, maximum)
	if current <= 0.0:
		_boss_hide_t = BOSS_HIDE_DELAY


func is_boss_bar_shown() -> bool:
	return _boss_row.visible


func _show_banner(text: String, alert := false) -> void:
	if text.strip_edges().is_empty():
		return
	_intro = false
	_gate_banner = false
	_subtitle.text = ""
	_banner.text = text
	_banner_t = BANNER_SEC
	_band.visible = true
	_band.modulate.a = 1.0
	(_band.material as ShaderMaterial).set_shader_parameter("alert", alert)
	_place_banner()


## 제목과 부제를 같은 띠 안에 고정한다. 글자 수 · 안전 여백 · 펼친 지도에 따라 여백과 글꼴만 바꾼다.
func _place_banner() -> void:
	var start := _minimap.get_rect().end.x + MINIMAP_GAP if _minimap_big else MARGIN
	var room := _play_layer.size.x - start - MARGIN
	if room <= 0.0:
		return
	var width := minf(room, BANNER_WIDTH)
	var top := maxf(_boss_row.get_rect().end.y + ROW_GAP * 2.0, _play_layer.size.y * float(GameDB.bal("ui.banner_y", 0.18)))
	_subtitle.visible = not _subtitle.text.is_empty()
	_band.position = Vector2(start + (room - width) * 0.5, top).round()
	_band.size = Vector2(width, BANNER_ROW_HEIGHT + (BANNER_SUB_HEIGHT if _subtitle.visible else 0.0))
	_banner.size = Vector2(width, BANNER_ROW_HEIGHT)
	_subtitle.position.y = BANNER_ROW_HEIGHT - ROW_GAP
	_subtitle.size = Vector2(width, BANNER_SUB_HEIGHT)
	for line: Label in [_banner, _subtitle]:
		line.clip_text = true
		var px := BANNER_FONT if line == _banner else WARN_TAG_FONT
		line.add_theme_font_size_override("font_size", px)
		var needed := _text_width(line)
		if needed > width * 0.8:
			line.add_theme_font_size_override("font_size", maxi(DETAILS_MIN_FONT, floori(px * width * 0.8 / needed)))


## 화면 배치 구역 (전체 화면 좌표). 실제 컨트롤에서 읽으므로 화면과 어긋날 수 없다.
## 모달이 열려 있으면 모달 안의 줄(제목 · 버튼 · 막대)을, 아니면 전투 화면의 구역을 돌려준다.
## 칸 = { id, name, group, rect }. group: status(상태 표시) · alert(알림) · action(누르는 것) · area(다른 구역을 품는 넓은 영역, 겹침 검사에서 뺀다)
func layout_zones() -> Array[Dictionary]:
	var zones: Array[Dictionary] = []
	if _modal.visible:
		zones.append(_zone("modal", "모달 (뒤 어둡게)", "area", _modal.get_global_rect()))
		zones.append(_zone("modal_title", "제목 띠: %s" % _modal_title.text, "status", _modal_title.get_global_rect()))
		zones.append(_zone("modal_panel", "창", "area", _modal_panel.get_global_rect()))
		_collect_modal_zones(_modal_box, zones)
		return zones
	var safe := _safe_frame.get_global_rect()
	var wide := Rect2(safe.position.x + MARGIN, 0.0, safe.size.x - MARGIN * 2.0, 0.0)
	zones.append(_zone("safe", "안전 영역", "area", safe))
	zones.append(_zone("gold", "골드", "status", _gold_chip.get_global_rect()))
	zones.append(_zone("details", "전투 정보", "action", _details_button.get_global_rect()))
	zones.append(_zone("pause", "일시정지", "action", _pause_button.get_global_rect()))
	zones.append(_zone("time", "남은 시간", "status", _time_plate.get_global_rect()))
	zones.append(_zone("circle", T.t("battle.stone"), "status", _circle_row.get_global_rect()))
	var circle := _circle_row.get_global_rect()
	zones.append(_zone("wave", "다음 적 예고", "alert", Rect2(circle.position.x, _wave_label.get_global_rect().position.y, circle.size.x, WAVE_ROW_HEIGHT)))
	zones.append(_zone("boss", "보스 체력 (보스가 있을 때)", "status", _boss_row.get_global_rect()))
	if _minimap != null:
		zones.append(_zone("minimap", "미니맵 (누르면 펼침)", "action", _minimap.get_global_rect()))
	zones.append(_zone("warning", "관문 경고 화살표가 머무는 영역", "area", Rect2(warning_area().position + _warn_layer.global_position, warning_area().size)))
	var field_top := _boss_row.get_global_rect().end.y
	zones.append(_zone("field", "전장 (빈 곳을 끌면 조이스틱)", "area", Rect2(safe.position.x, field_top, safe.size.x, _build_hint.get_global_rect().position.y - field_top)))
	zones.append(_zone("banner", "안내 문구", "alert", _band.get_global_rect()))
	for btn: SkillButton in _skill_buttons:
		if btn.visible:
			zones.append(_zone("skill_%d" % btn.slot, "기술 %d" % (btn.slot + 1), "action", btn.get_global_rect()))
	zones.append(_zone("hint", "설치 안내 · 못 짓는 이유", "alert", Rect2(wide.position.x, _build_hint.get_global_rect().position.y, wide.size.x, BUILD_HINT_HEIGHT)))
	zones.append(_zone("rampart", "성벽 바탕 (화면 끝까지)", "area", _rampart.get_global_rect()))
	zones.append(_zone("tray", "타워 설치 버튼 줄", "area", _build_bar.get_global_rect()))
	zones.append(_zone("swap", "묶음 교체", "action", _swap_button.get_global_rect()))
	var row := _hero_row if _deck_special else _basic_row
	var n := 0
	for card: Control in row.get_children():
		if not card.is_queued_for_deletion():
			zones.append(_zone("slot_%d" % n, "칸 %d" % (n + 1), "action", card.get_global_rect()))
			n += 1
	return zones


## 모달 창 안의 줄: 누르는 것(버튼 · 슬라이더 · 스위치)과 글자 · 막대를 구역으로. 버튼 안쪽은 더 들어가지 않는다
func _collect_modal_zones(node: Control, zones: Array[Dictionary]) -> void:
	for c: Node in node.get_children():
		var item := c as Control
		if item == null or item.is_queued_for_deletion():
			continue
		var pressable := item is BaseButton or item is Range or item is ToggleSwitch
		if pressable or item is Label or item is GaugeBar:
			var title := item.get_class()
			if item is Button:
				title = (item as Button).text.get_slice("\n", 0)
			elif item is Label:
				title = (item as Label).text
			elif item is ToggleSwitch:
				title = "스위치"
			elif item is Range:
				title = "슬라이더"
			zones.append(_zone("modal_%d" % zones.size(), title if title != "" else "카드", "action" if pressable else "status", item.get_global_rect()))
		else:
			_collect_modal_zones(item, zones)


func _zone(id: String, title: String, group: String, rect: Rect2) -> Dictionary:
	return { "id": id, "name": title, "group": group, "rect": rect }


## 와이어프레임 보기: OFF → OVERLAY(게임 위에 겹쳐) → BLUEPRINT(설계도 바탕) → OFF. 켜져 있는 동안 구역을 매 프레임 다시 읽는다
func cycle_wireframe() -> void:
	set_wireframe(((_wireframe.mode + 1) % HudWireframe.Mode.size()) as HudWireframe.Mode)


func set_wireframe(mode: HudWireframe.Mode) -> void:
	_wireframe.mode = mode
	_wireframe.visible = mode != HudWireframe.Mode.OFF
	_wireframe.show_zones(layout_zones())


## 모달을 연다: 제목은 띠에, 내용은 _modal_box 에. framed = 돌 테 판 위에 (보급 카드처럼 스스로 판인 내용은 false)
func _open_modal(title: String, framed: bool = true) -> void:
	for c: Node in _modal_box.get_children():
		c.queue_free()
	_modal_title.text = title
	var look: StyleBox = UiTheme.battle_skin("dialog", UiTheme.box(UiTheme.PANEL, UiTheme.GOLD_DARK, 4, 0, 24)) if framed else StyleBoxEmpty.new()
	look.set_content_margin_all(MODAL_PAD if framed else 0)
	look.content_margin_top = MODAL_TOP_PAD
	_modal_panel.add_theme_stylebox_override("panel", look)
	_modal.visible = true
	_play_layer.visible = false
	_joystick.release()


func close_modal() -> void:
	_close_modal()


func _close_modal() -> void:
	_modal.visible = false
	_play_layer.visible = true


func is_modal_open() -> bool:
	return _modal.visible


func _set_bar(bar: GaugeBar, current: float, maximum: float) -> void:
	bar.max_value = maxf(1.0, maximum)
	bar.value = clampf(current, 0.0, bar.max_value)


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## 전장 위에 뜨는 작은 글자: 어두운 알약 판 + 청동 테 (풀밭 · 길 위에서도 읽히게). 글자 길이만큼만 차지한다
func _pill(text: String, size: int) -> Label:
	var l := _label(text, size)
	var plate := UiTheme.battle_skin("pill", UiTheme.box(PILL_COLOR, PILL_EDGE, 2, 4, 16))
	plate.set_content_margin_all(4)
	plate.content_margin_left = PILL_PAD
	plate.content_margin_right = PILL_PAD
	l.add_theme_stylebox_override("normal", plate)
	l.visible = text != ""
	return l


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 120)
	b.add_theme_font_size_override("font_size", 28)
	return b
