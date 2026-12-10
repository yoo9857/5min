## 로비: 상단 바(프로필 · 코인 · 보석 · 설정) + 탭 페이지 + 하단 탭바(캐릭터 · 타워 · 전투 · 무기 · 뽑기).
## 탭을 바꿔도 장면은 그대로 (페이지만 밀어서 교체) → 즉시 반응. 처음 탭과 뒤로 가기의 목적지는 [전투].
## 고른 용사는 Profile 에 저장, 출전하면 Router 로 전투 장면에 { class_id } 를 넘긴다.
## 안내(notice): 전환 params 의 notice 또는 Profile.recovered_notice 를 한 번 보여 준다.
class_name Lobby
extends Control

const TAG := "Lobby"
const BG_ART := "res://art/ui/lobby_bg.jpg"
const NOTICE_SEC := 4.0
## 배경 그림을 위로 올리는 정도 (키 아트의 주인공 얼굴이 아래 카드에 가리지 않고 제목과 카드 사이에 오게)
const BG_RAISE := 230.0
const HOME_TAB := "battle"
const TABS: Array[Dictionary] = [
	{ "id": "character", "label": "캐릭터" },
	{ "id": "tower", "label": "타워" },
	{ "id": "battle", "label": "전투" },
	{ "id": "weapon", "label": "무기" },
	{ "id": "gacha", "label": "뽑기" },
]
const COMING_SOON := {
	"gacha": ["뽑기 · 상점", "부품과 무기를 뽑고, 보석으로 패키지와 이펙트 스킨을 사요.",
		["모든 확률을 게임 안에서 공개", "천장(확정) 있음", "능력치 없는 이펙트 스킨"]],
}
const TOP_BAR_HEIGHT := 92.0
const NAV_HEIGHT := 150.0
const NAV_GAP := 6
const NAV_ICON := 78.0
const NAV_ACTIVE_SCALE := 1.3
const NAV_ACTIVE_RAISE := 22.0
const NAV_LABEL_HEIGHT := 34.0
const NAV_DOT := 22.0
const NAV_BACK := Color(0.08, 0.07, 0.09)
const NAV_IDLE_TINT := Color(0.62, 0.6, 0.66)
const PAGE_SLIDE_SEC := 0.18
const PAGE_SLIDE_PX := 80.0
const CHIP_ICON := 34.0

var _params: Dictionary = {}
var _pages: Dictionary = {}
var _nav: Dictionary = {}
var _tab := ""
var _battle_page: BattlePage
var _tower_page: TowerPage
var _weapon_page: WeaponPage
var _character_page: CharacterPage
var _page_host: Control
var _settings: Control
var _notice: Label
var _notice_t := 0.0
var _coin_label: Label
var _gem_label: Label
var _safe := { "top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0 }


func enter(params: Dictionary) -> void:
	_params = params


func _ready() -> void:
	theme = UiTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe = SafeArea.margins(get_viewport())
	_build_background()
	_page_host = Control.new()
	_page_host.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page_host.offset_top = float(_safe["top"]) + TOP_BAR_HEIGHT
	_page_host.offset_bottom = -(float(_safe["bottom"]) + NAV_HEIGHT)
	_page_host.clip_contents = true
	_page_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page_host)
	_build_pages()
	_build_top_bar()
	_build_nav()
	_settings = _build_settings()
	add_child(_settings)
	_notice = UiTheme.label("", UiTheme.SMALL_SIZE, UiTheme.GOLD)
	_notice.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_notice.anchor_top = 0.16
	_notice.anchor_bottom = 0.16
	_notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_notice.modulate.a = 0.0
	add_child(_notice)
	Profile.currency_changed.connect(func(_k: String, _v: int) -> void: _refresh_wallet())
	_refresh_wallet()
	var notice := str(_params.get("notice", ""))
	if notice == "" and Profile.recovered_notice != "":
		notice = Profile.recovered_notice
		Profile.recovered_notice = ""
	if notice != "":
		show_notice(notice)
	_select_class(Profile.selected_class())
	select_tab(str(_params.get("tab", HOME_TAB)), false)


func _process(delta: float) -> void:
	if _notice_t > 0.0:
		_notice_t -= delta
		_notice.modulate.a = clampf(_notice_t, 0.0, 1.0)



func current_tab() -> String:
	return _tab


func select_tab(id: String, animate: bool = true) -> void:
	if not _pages.has(id):
		GameLog.warn(TAG, "없는 탭 '%s' → %s" % [id, HOME_TAB])
		id = HOME_TAB
	if id == _tab:
		return
	var from := _tab_index(_tab)
	var to := _tab_index(id)
	_tab = id
	Router.set_param("tab", id)
	for key: String in _pages:
		var page: Control = _pages[key]
		page.visible = key == id
		page.position = Vector2.ZERO
		page.modulate.a = 1.0
	if animate and from >= 0:
		var page: Control = _pages[id]
		page.position.x = PAGE_SLIDE_PX * signf(to - from)
		page.modulate.a = 0.0
		var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(page, "position:x", 0.0, PAGE_SLIDE_SEC)
		tw.tween_property(page, "modulate:a", 1.0, PAGE_SLIDE_SEC)
	_refresh_nav()


func _tab_index(id: String) -> int:
	for i: int in TABS.size():
		if TABS[i]["id"] == id:
			return i
	return -1


func _build_pages() -> void:
	_character_page = CharacterPage.new()
	_character_page.class_selected.connect(_select_class)
	_battle_page = BattlePage.new()
	_battle_page.start_requested.connect(_on_start)
	_battle_page.change_hero_requested.connect(func() -> void: select_tab("character"))
	_tower_page = TowerPage.new()
	_weapon_page = WeaponPage.new()
	_weapon_page.weapon_equipped.connect(_on_weapon_equipped)
	_pages = { "character": _character_page, "battle": _battle_page, "tower": _tower_page, "weapon": _weapon_page }
	for id: String in COMING_SOON:
		var info: Array = COMING_SOON[id]
		_pages[id] = ComingSoonPage.create(id, info[0], info[1], PackedStringArray(info[2]))
	for tab: Dictionary in TABS:
		var page: Control = _pages[tab["id"]]
		page.visible = false
		_page_host.add_child(page)


## 하단 탭바: 다섯 칸을 같은 너비로 나눈 돌 칸. 고른 칸은 금테 칸 그림(tab_cell_active)으로 밝아지고 아이콘이 커지며 위로
## 솟고 이름이 붙는다. 나머지 칸은 어두운 칸(tab_cell)에 아이콘만 흐리게. 칸마다 빨간 알림 점을 켤 수 있다.
func _build_nav() -> void:
	var back := ColorRect.new()
	back.color = NAV_BACK
	back.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	back.offset_top = -(float(_safe["bottom"]) + NAV_HEIGHT)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(back)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = NAV_GAP
	row.offset_right = -NAV_GAP
	row.offset_top = NAV_GAP
	row.offset_bottom = -(float(_safe["bottom"]) + NAV_GAP)
	row.add_theme_constant_override("separation", NAV_GAP)
	back.add_child(row)
	for tab: Dictionary in TABS:
		var id: String = tab["id"]
		var cell := Button.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cell.focus_mode = Control.FOCUS_NONE
		cell.clip_contents = false
		cell.pressed.connect(select_tab.bind(id))
		row.add_child(cell)
		var icon := IconView.create(id, NAV_ICON, Color.WHITE)
		cell.add_child(icon)
		var label := UiTheme.label(str(tab["label"]), UiTheme.SMALL_SIZE, UiTheme.GOLD)
		label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		label.offset_top = -NAV_LABEL_HEIGHT
		label.offset_bottom = -6
		cell.add_child(label)
		var dot := Panel.new()
		dot.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.DANGER, UiTheme.INK, 3, 0, int(NAV_DOT)))
		dot.size = Vector2(NAV_DOT, NAV_DOT)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.visible = false
		cell.add_child(dot)
		cell.resized.connect(_place_nav_cell.bind(id))
		_nav[id] = { "cell": cell, "icon": icon, "label": label, "dot": dot }


func _place_nav_cell(id: String) -> void:
	var n: Dictionary = _nav[id]
	var cell: Button = n["cell"]
	var icon: IconView = n["icon"]
	var on := id == _tab
	var s := NAV_ICON * (NAV_ACTIVE_SCALE if on else 1.0)
	icon.size = Vector2(s, s)
	var y := (cell.size.y - s) * 0.5 - (NAV_ACTIVE_RAISE if on else 0.0)
	icon.position = Vector2((cell.size.x - s) * 0.5, y)
	(n["dot"] as Panel).position = Vector2(cell.size.x - NAV_DOT - 4, 4)


## 칸 하나에 알림 점 켜기/끄기 (새 보상·무료 뽑기 등 확인할 것이 있을 때)
func set_tab_badge(id: String, on: bool) -> void:
	if _nav.has(id):
		((_nav[id] as Dictionary)["dot"] as Panel).visible = on


func tab_badge(id: String) -> bool:
	return _nav.has(id) and ((_nav[id] as Dictionary)["dot"] as Panel).visible


func _refresh_nav() -> void:
	for id: String in _nav:
		var n: Dictionary = _nav[id]
		var on := id == _tab
		var cell: Button = n["cell"]
		var flat := UiTheme.box(Color(0.22, 0.2, 0.24) if on else Color(0.13, 0.12, 0.15), UiTheme.GOLD if on else Color(0.3, 0.29, 0.33), 3, 0, 10)
		var look := UiTheme.skin_or("tab_cell_active" if on else "tab_cell", flat)
		for state: String in ["normal", "hover", "pressed", "focus"]:
			cell.add_theme_stylebox_override(state, look)
		(n["icon"] as IconView).modulate = Color.WHITE if on else NAV_IDLE_TINT
		(n["label"] as Label).visible = on
		_place_nav_cell(id)


func _build_top_bar() -> void:
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 20
	bar.offset_right = -20
	bar.offset_top = float(_safe["top"]) + 14
	bar.offset_bottom = bar.offset_top + TOP_BAR_HEIGHT - 20
	bar.add_theme_constant_override("separation", 12)
	add_child(bar)
	var badge := PanelContainer.new()
	var badge_style := UiTheme.skin_or("chip", UiTheme.box(UiTheme.PANEL, UiTheme.PANEL_EDGE, 3, 8, 36))
	badge_style.set_content_margin_all(8)
	badge.add_theme_stylebox_override("panel", badge_style)
	var badge_row := HBoxContainer.new()
	badge_row.add_theme_constant_override("separation", 8)
	badge.add_child(badge_row)
	badge_row.add_child(IconView.create("character", CHIP_ICON, UiTheme.ACCENT))
	badge_row.add_child(UiTheme.label("%d판" % int(Profile.stat("plays")), UiTheme.SMALL_SIZE))
	bar.add_child(badge)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)
	_coin_label = _currency_chip(bar, "coin", UiTheme.GOLD)
	_gem_label = _currency_chip(bar, "gem", Color(0.95, 0.5, 1.0))
	var gear := UiTheme.button("설정", 56)
	gear.custom_minimum_size = Vector2(96, 56)
	gear.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE)
	gear.pressed.connect(func() -> void: _settings.visible = true)
	bar.add_child(gear)


## 재화 칩: 아이콘 + 숫자 + [+](뽑기·상점 탭으로)
func _currency_chip(bar: HBoxContainer, kind: String, color: Color) -> Label:
	var chip := Button.new()
	chip.focus_mode = Control.FOCUS_NONE
	chip.add_theme_stylebox_override("normal", UiTheme.skin_or("chip", UiTheme.box(Color(0, 0, 0, 0.45), UiTheme.PANEL_EDGE, 2, 6, 28)))
	chip.add_theme_stylebox_override("hover", UiTheme.skin_or("chip", UiTheme.box(Color(0, 0, 0, 0.55), color, 2, 6, 28), UiTheme.HOVER_TINT))
	chip.add_theme_stylebox_override("pressed", UiTheme.skin_or("chip", UiTheme.box(Color(0, 0, 0, 0.65), color, 2, 6, 28), UiTheme.PRESSED_TINT))
	chip.pressed.connect(select_tab.bind("gacha"))
	bar.add_child(chip)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 8
	row.offset_right = -8
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(row)
	var icon := IconView.create(kind, CHIP_ICON, color)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var amount := UiTheme.label("0", UiTheme.SMALL_SIZE)
	amount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(amount)
	row.add_child(UiTheme.label("+", UiTheme.FONT_SIZE, color))
	chip.custom_minimum_size = Vector2(150, 56)
	return amount


func _refresh_wallet() -> void:
	_coin_label.text = _short_number(Profile.currency("coins"))
	_gem_label.text = _short_number(Profile.currency("gems"))


static func _short_number(n: int) -> String:
	if n >= 1000000:
		return "%.1fM" % (n / 1000000.0)
	if n >= 10000:
		return "%.1fK" % (n / 1000.0)
	return str(n)



func _build_background() -> void:
	var tex := load(BG_ART) as Texture2D if ResourceLoader.exists(BG_ART) else null
	if tex != null:
		var art := TextureRect.new()
		art.texture = tex
		art.set_anchors_preset(Control.PRESET_FULL_RECT)
		art.offset_top = -BG_RAISE
		art.offset_bottom = -BG_RAISE
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(art)
	else:
		GameLog.warn_once("lobby_bg", TAG, "로비 배경 그림 없음 → 단색")
		var bg := ColorRect.new()
		bg.color = UiTheme.INK
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
	var shade := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(UiTheme.INK, 0.35))
	grad.set_color(1, Color(UiTheme.INK, 0.9))
	grad.add_point(0.3, Color(UiTheme.INK, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 0.85)
	shade.texture = gt
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)


func _build_settings() -> Control:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.visible = false
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	panel.add_child(box)
	box.add_child(UiTheme.panel_label("설정", UiTheme.HEADING_SIZE))
	box.add_child(UiTheme.panel_label("소리 크기", UiTheme.SMALL_SIZE, "dim"))
	var vol := HSlider.new()
	vol.min_value = 0.0
	vol.max_value = 1.0
	vol.step = 0.05
	vol.value = float(Profile.setting("volume"))
	vol.custom_minimum_size = Vector2(0, 48)
	vol.drag_ended.connect(func(_changed: bool) -> void: Profile.set_setting("volume", vol.value))
	box.add_child(vol)
	var vib := CheckButton.new()
	vib.text = "진동"
	vib.button_pressed = bool(Profile.setting("vibration"))
	vib.toggled.connect(func(on: bool) -> void: Profile.set_setting("vibration", on))
	box.add_child(vib)
	box.add_child(UiTheme.panel_label(version_text(), UiTheme.SMALL_SIZE, "dim"))
	var close := UiTheme.button("닫기", 80)
	close.pressed.connect(func() -> void: dim.visible = false)
	box.add_child(close)
	return dim


func _select_class(id: String) -> void:
	if not GameDB.classes.has(id):
		return
	_character_page.mark_selected(id)
	_battle_page.show_hero(id)
	if id != str(Profile.data.get("selected_class", "")):
		Profile.select_class(id)


func _on_weapon_equipped(_class_id: String, _weapon_id: String) -> void:
	_character_page.refresh_look()
	_battle_page.show_hero(Profile.selected_class())


func _on_start() -> void:
	var id := Profile.selected_class()
	if id == "":
		show_notice("고를 수 있는 용사가 없어요")
		return
	if Router.busy:
		return
	_battle_page.start_button.disabled = true
	Router.goto(Routes.BATTLE, { "class_id": id })


func show_notice(text: String) -> void:
	_notice.text = text
	_notice_t = NOTICE_SEC


func is_settings_open() -> bool:
	return _settings.visible


## 안드로이드 뒤로 가기: 설정이 열려 있으면 닫고, 다른 탭이면 [전투] 탭으로
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST or _settings == null:
		return
	if _settings.visible:
		_settings.visible = false
	elif _tab != HOME_TAB:
		select_tab(HOME_TAB)


static func record_text() -> String:
	var best := int(Profile.stat("best_sec"))
	if int(Profile.stat("plays")) == 0:
		return "첫 출전을 기다리는 중"
	return "최고 %02d:%02d · 승리 %d / %d판 · 처치 %d" % [best / 60, best % 60, int(Profile.stat("wins")), int(Profile.stat("plays")),
			int(Profile.stat("total_kills"))]


static func version_text() -> String:
	return "버전 %s" % str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
