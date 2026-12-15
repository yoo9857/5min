## 로비: 상단 바(프로필 · 코인 · 보석 · 설정) + 탭 페이지 + 하단 탭바(캐릭터 · 타워 · 전투 · 무기 · 뽑기).
## 탭을 바꿔도 장면은 그대로 (페이지만 밀어서 교체) → 즉시 반응. 처음 탭과 뒤로 가기의 목적지는 [전투].
## 고른 용사는 Profile 에 저장, 출전하면 Router 로 전투 장면에 { class_id } 를 넘긴다.
## 안내(notice): 전환 params 의 notice 또는 Profile.recovered_notice 를 한 번 보여 준다.
class_name Lobby
extends Control

const TAG := "Lobby"
const BG_ART := "res://art/ui/lobby_bg.jpg"
const NOTICE_SEC := 4.0
## 안내 한 줄의 높이 (화면 비율): 평소 · 창이 열려 있을 때
const NOTICE_HIGH := 0.16
const NOTICE_LOW := 0.9
## 배경 그림을 위로 올리는 정도 (키 아트의 주인공 얼굴이 아래 카드에 가리지 않고 제목과 카드 사이에 오게)
const BG_RAISE := 230.0
const HOME_TAB := "battle"
const TABS: Array[Dictionary] = [
	{ "id": "character", "label": "nav.character" },
	{ "id": "tower", "label": "nav.tower" },
	{ "id": "battle", "label": "nav.battle" },
	{ "id": "weapon", "label": "nav.weapon" },
	{ "id": "gacha", "label": "nav.gacha" },
]
const TOP_BAR_HEIGHT := 92.0
const NavBar := preload("res://game/app/lobby_nav.gd")
const NAV_HEIGHT := NavBar.BAR_HEIGHT
const PAGE_SLIDE_SEC := 0.18
const PAGE_SLIDE_PX := 80.0
const LobbyButton := preload("res://game/ui/lobby_button.gd")
const LobbyRail := preload("res://game/ui/lobby_rail.gd")
const Portrait := preload("res://game/app/pages/collection_art.gd")
const CHIP_ICON := 44.0
const CHIP_PAD_X := 4.0
const CHIP_WIDTH := 179.0
## 설정 창이 페이지 안의 겹쳐 그린 것(용사 그림의 무기 · 모자 층)보다 위에 오게
const OVERLAY_Z := 100
const SETTING_CONTROL_WIDTH := 250.0
const SETTING_BUTTON_HEIGHT := 64.0
## 설정 창 약관 · 정책 링크 단추 높이 (두 줄이라 조금 낮게)
const SETTING_LINK_HEIGHT := 54.0
## 설정 창 위아래로 남길 여백 + [닫기] 단추 · 판 테두리 몫
const SETTINGS_ROOM_MARGIN := 200.0
## 언어 단추를 한 줄에 몇 개 (언어가 늘어도 단추 너비가 줄지 않게 여러 줄로)
const LANGUAGE_COLUMNS := 2

var _params: Dictionary = {}
var _pages: Dictionary = {}
var _nav: Dictionary = {}
var _nav_bar: NavBar
var _page_tween: Tween
var _tab := ""
var _battle_page: BattlePage
var _tower_page: TowerPage
var _weapon_page: WeaponPage
var _character_page: CharacterPage
var _gacha_page: GachaPage
## [상점] 탭 = 뽑기 + 패키지 (뽑기는 _gacha_page 로 그대로 부른다)
var _shop_page: ShopPage
var _page_host: Control
var _settings: Control
var _ranking: RankingSheet
var _attendance: AttendanceSheet
## 처음 동의 창 (약관 버전에 아직 동의하지 않았으면 다른 창보다 먼저)
var consent: ConsentSheet
var _settings_scroll: ScrollContainer
var _daily: DailySheet
var _events: EventSheet
var _mail: MailSheet
var _invite: InviteSheet
## 출석 창을 저절로 연 날 (하루 한 번)
static var _attendance_auto_day := ""
## 왼쪽 위 프로필 칩: 출전 용사 얼굴 + 닉네임 (깬 스테이지 / 전체)
var _profile_button: LobbyButton
var _wallet_buttons := {}
var _avatar: TextureRect
## 평생 VIP 를 샀으면 닉네임 옆에 VIP 방패
var _vip_tag: IconView
var _notice: Label
var _notice_t := 0.0
## 서버 요청이 busy_hint_sec 넘게 걸리면 보이는 '연결 중' 한 줄
var _busy_hint: Label
var _busy_t := -1.0
var _progress_label: Label
## 눌림 연출 (이 화면의 모든 단추에 붙는다)
var click_fx: ClickFx
var _chip_rows: Array[HBoxContainer] = []
var _reset_armed := false
var _delete_armed := false
## 설정 창의 닉네임 칸
var nickname_edit: LineEdit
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
	_ranking = RankingSheet.new()
	_ranking.visible = false
	_ranking.z_index = OVERLAY_Z
	add_child(_ranking)
	_attendance = AttendanceSheet.new()
	_attendance.visible = false
	_attendance.z_index = OVERLAY_Z
	_attendance.notice_requested.connect(show_notice)
	_attendance.claimed.connect(func(_day: int) -> void:
		_refresh_wallet()
		_refresh_attendance_dot())
	add_child(_attendance)
	_daily = DailySheet.new()
	_daily.visible = false
	_daily.z_index = OVERLAY_Z
	_daily.notice_requested.connect(show_notice)
	_daily.claimed.connect(func() -> void:
		_refresh_wallet()
		_refresh_attendance_dot())
	_daily.go_requested.connect(_go_mission)
	add_child(_daily)
	_events = EventSheet.new()
	_events.visible = false
	_events.z_index = OVERLAY_Z
	_events.notice_requested.connect(show_notice)
	_events.claimed.connect(func() -> void:
		_refresh_wallet()
		_refresh_attendance_dot())
	_events.go_requested.connect(_go_mission)
	add_child(_events)
	_mail = MailSheet.new()
	_mail.visible = false
	_mail.z_index = OVERLAY_Z
	_mail.notice_requested.connect(show_notice)
	_mail.claimed.connect(func() -> void:
		_refresh_wallet()
		_refresh_attendance_dot())
	add_child(_mail)
	_invite = InviteSheet.new()
	_invite.visible = false
	_invite.z_index = OVERLAY_Z
	_invite.notice_requested.connect(show_notice)
	_invite.redeemed.connect(_refresh_attendance_dot)
	add_child(_invite)
	consent = ConsentSheet.new()
	consent.visible = false
	consent.z_index = OVERLAY_Z
	consent.agreed.connect(_maybe_auto_attendance)
	add_child(consent)
	_busy_hint = UiTheme.label(T.t("net.connecting"), UiTheme.SMALL_SIZE, UiTheme.TEXT)
	_busy_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_busy_hint.offset_top = float(_safe["top"]) + TOP_BAR_HEIGHT + 6
	_busy_hint.add_theme_constant_override("outline_size", 6)
	_busy_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_busy_hint.visible = false
	_busy_hint.z_index = OVERLAY_Z
	add_child(_busy_hint)
	Backend.busy_changed.connect(_on_backend_busy)
	_notice = UiTheme.label("", UiTheme.SMALL_SIZE, UiTheme.GOLD)
	_notice.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_notice.anchor_top = NOTICE_HIGH
	_notice.anchor_bottom = NOTICE_HIGH
	_notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_notice.modulate.a = 0.0
	_notice.z_index = OVERLAY_Z + 1
	add_child(_notice)
	Profile.currency_changed.connect(func(_k: String, _v: int) -> void: _refresh_wallet())
	Profile.server_state_applied.connect(_on_server_state)
	_refresh_wallet()
	_refresh_attendance_dot()
	Backend.sync()
	_maybe_consent()
	_maybe_auto_attendance()
	var notice := str(_params.get("notice", ""))
	if notice == "" and Profile.recovered_notice != "":
		notice = Profile.recovered_notice
		Profile.recovered_notice = ""
	if notice != "":
		show_notice(notice)
	_select_class(Profile.selected_class())
	_battle_page.celebrate(str(_params.get("cleared", "")))
	select_tab(str(_params.get("tab", HOME_TAB)), false)
	_refresh_gacha_badge()
	click_fx = ClickFx.attach(self)


func _process(delta: float) -> void:
	if _notice_t > 0.0:
		_notice_t -= delta
		_notice.modulate.a = clampf(_notice_t, 0.0, 1.0)
	if _busy_t > 0.0:
		_busy_t -= delta
		_busy_hint.visible = _busy_t <= 0.0 and Backend.busy()


## 서버가 보낸 값이 들어왔다 (켤 때 · 앱 복귀 · 요청 응답): 지갑 · VIP · 닉네임 · 진행 · 상점을 다시 그린다
func _on_server_state() -> void:
	_refresh_wallet()
	_refresh_vip()
	_refresh_name()
	if nickname_edit != null and not nickname_edit.has_focus():
		nickname_edit.text = str(Profile.data.get("nickname", ""))
	if not _battle_page.stage_map.is_celebrating():
		_battle_page.refresh()
	_shop_page.refresh()
	_character_page.refresh_look()
	_refresh_gacha_badge()
	_refresh_attendance_dot()
	_attendance.refresh()
	if _daily.visible:
		_daily.refresh()
	if _events.visible:
		_events.refresh()
	_maybe_auto_attendance()


func open_attendance() -> void:
	_attendance.open()


func attendance_open() -> bool:
	return _attendance.visible


## 지도 옆 배지의 빨간 점: 출석 (오늘 받을 수 있음) · 일일 미션 (받을 미션 · 상자)
func _refresh_attendance_dot() -> void:
	_battle_page.set_side_dot("attendance", Profile.attendance_ready())
	_battle_page.set_side_dot("daily", Profile.daily_claimable())
	_battle_page.set_side_dot("event", Profile.events_claimable())
	_battle_page.set_side_dot("mail", Profile.mail_unclaimed() > 0)
	if _daily != null and _daily.visible:
		_daily.refresh()
	if _events != null and _events.visible:
		_events.refresh()


func open_daily() -> void:
	_daily.open()


func daily_open() -> bool:
	return _daily.visible


func open_events(card_id: String = "") -> void:
	_events.open(card_id)


func events_open() -> bool:
	return _events.visible


func open_mail() -> void:
	_mail.open()


func mail_open() -> bool:
	return _mail.visible


func open_invite() -> void:
	_invite.open()


func invite_open() -> bool:
	return _invite.visible


## 일일 미션 [이동]: 그 미션을 하는 곳으로 (출석 → 출석 창, 뽑기 → 상점 뽑기, 강화 → 캐릭터, 그 밖 = 전투)
func _go_mission(event: String) -> void:
	match event:
		"attendance":
			open_attendance()
		"pull":
			select_tab("gacha")
			_shop_page.show_section("gacha")
		"enhance":
			select_tab("character")
		_:
			select_tab("battle")


## 그날 처음 로비에 오면 출석 창을 저절로 (실제 실행에서만 — 테스트 · 증거 도구는 화면이 바뀌지 않게 열지 않는다)
func _maybe_auto_attendance() -> void:
	if not auto_popups() or consent.visible or not Profile.attendance_ready() or _attendance_auto_day == Gacha.today() or _params.has("cleared"):
		return
	_attendance_auto_day = Gacha.today()
	open_attendance()


## 지금 약관 버전에 아직 동의하지 않았으면 처음 동의 창 (저절로 뜨는 창과 같은 조건)
func _maybe_consent() -> void:
	if auto_popups() and not Legal.agreed():
		consent.visible = true


## 저절로 뜨는 창을 띄울까: 출시 빌드이거나 dev_run 으로 켠 개발 실행
static func auto_popups() -> bool:
	return not OS.is_debug_build() or DevReload.enabled


func _on_backend_busy(on: bool) -> void:
	_busy_t = float(GameDB.bal("backend.busy_hint_sec", 0.6)) if on else -1.0
	_busy_hint.visible = false


func busy_hint_visible() -> bool:
	return _busy_hint.visible



func current_tab() -> String:
	return _tab


func select_tab(id: String, animate: bool = true) -> void:
	if not _pages.has(id):
		GameLog.warn(TAG, "없는 탭 '%s' → %s" % [id, HOME_TAB])
		id = HOME_TAB
	if id == _tab and animate:
		_nav_bar.select(id, true)
		return
	var from := _tab_index(_tab)
	var to := _tab_index(id)
	if _page_tween != null and _page_tween.is_valid():
		_page_tween.kill()
	if id != _tab:
		Router.set_param("tab", id)
	_tab = id
	for key: String in _pages:
		var page: Control = _pages[key]
		page.visible = key == id
		page.position = Vector2.ZERO
		page.modulate.a = 1.0
	if animate and from >= 0:
		var page: Control = _pages[id]
		page.position.x = PAGE_SLIDE_PX * signf(to - from)
		page.modulate.a = 0.0
		_page_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_page_tween.tween_property(page, "position:x", 0.0, PAGE_SLIDE_SEC)
		_page_tween.tween_property(page, "modulate:a", 1.0, PAGE_SLIDE_SEC)
	_nav_bar.select(id, animate and from >= 0)


func _tab_index(id: String) -> int:
	for i: int in TABS.size():
		if TABS[i]["id"] == id:
			return i
	return -1


func _build_pages() -> void:
	_character_page = CharacterPage.new()
	_character_page.class_selected.connect(_select_class)
	_character_page.summon_requested.connect(func() -> void:
		select_tab("gacha")
		_shop_page.show_section("gacha")
		_gacha_page.open_pool("character"))
	_character_page.notice_requested.connect(show_notice)
	_battle_page = BattlePage.new()
	_battle_page.start_requested.connect(_on_start)
	_battle_page.notice_requested.connect(show_notice)
	_battle_page.ranking_requested.connect(func() -> void: _ranking.open())
	_battle_page.attendance_requested.connect(open_attendance)
	_battle_page.daily_requested.connect(open_daily)
	_battle_page.event_requested.connect(open_events)
	_battle_page.invite_requested.connect(open_invite)
	_battle_page.mail_requested.connect(open_mail)
	_battle_page.endless_requested.connect(start_endless)
	_tower_page = TowerPage.new()
	_weapon_page = WeaponPage.new()
	_weapon_page.weapon_equipped.connect(_on_weapon_equipped)
	_weapon_page.notice_requested.connect(show_notice)
	_shop_page = ShopPage.new()
	_shop_page.notice_requested.connect(show_notice)
	_shop_page.purchased.connect(func(_id: String) -> void:
		_refresh_wallet()
		_refresh_vip())
	_pages = { "character": _character_page, "battle": _battle_page, "tower": _tower_page, "weapon": _weapon_page, "gacha": _shop_page }
	for tab: Dictionary in TABS:
		var page: Control = _pages[tab["id"]]
		page.visible = false
		_page_host.add_child(page)
	_gacha_page = _shop_page.gacha
	_gacha_page.free_changed.connect(_refresh_gacha_badge)


func _build_nav() -> void:
	_nav_bar = NavBar.new()
	_nav_bar.setup(TABS, _safe, select_tab)
	_nav = _nav_bar.cells
	add_child(_nav_bar)


## 칸 하나에 알림 점 켜기/끄기 (새 보상·무료 뽑기 등 확인할 것이 있을 때)
func set_tab_badge(id: String, on: bool) -> void:
	if _nav.has(id):
		((_nav[id] as Dictionary)["dot"] as Panel).visible = on


## 오늘의 무료 뽑기가 남아 있으면 [뽑기] 칸에 빨간 점
func _refresh_gacha_badge() -> void:
	set_tab_badge("gacha", Gacha.any_free())


func tab_badge(id: String) -> bool:
	return _nav.has(id) and ((_nav[id] as Dictionary)["dot"] as Panel).visible


func _build_top_bar() -> void:
	var rail := LobbyRail.new()
	ShopSkin.place(self, rail, -1, -1, 1, float(_safe["top"]) + TOP_BAR_HEIGHT, Rect2(0, 0, 1, 0))
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	var y := float(_safe["top"]) + 12
	ShopSkin.place(self, bar, 16, y, -16, y + TOP_BAR_HEIGHT - 24, Rect2(0, 0, 1, 0))
	_profile_button = LobbyButton.new()
	_profile_button.display(LobbyButton.Face.PROFILE)
	_profile_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_profile_button.pressed.connect(_edit_profile)
	bar.add_child(_profile_button)
	var mount := ShopSkin.panel(Color.WHITE, Color.TRANSPARENT, 32, 0)
	mount.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	ShopSkin.place(_profile_button, mount, 5, -32, 67, 30, Rect2(0, 0.5, 0, 0))
	_avatar = TextureRect.new()
	_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_avatar.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ShopSkin.place(mount, _avatar, 0, 0, 0, 0)
	var medal := TextureRect.new()
	medal.texture = preload("res://art/collection/trim/portrait_ring.svg")
	medal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	medal.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ShopSkin.place(_profile_button, medal, -3, -40, 75, 38, Rect2(0, 0.5, 0, 0))
	_progress_label = ShopSkin.text("", 23, ShopSkin.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	_progress_label.add_theme_constant_override("outline_size", 3)
	_progress_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ShopSkin.place(_profile_button, _progress_label, 77, 0, -14, -2)
	_progress_label.resized.connect(_fit_name)
	_refresh_name()
	_vip_tag = IconView.create("vip", 27, UiTheme.GOLD)
	_vip_tag.tooltip_text = T.t("shop.vip.name")
	ShopSkin.place(_profile_button, _vip_tag, 49, -28, 76, -1, Rect2(0, 1, 0, 0))
	_refresh_vip()
	_coin_label = _currency_chip(bar, "coin")
	_gem_label = _currency_chip(bar, "gem")
	var gear := LobbyButton.new()
	gear.custom_minimum_size = Vector2(68, 60)
	gear.display(LobbyButton.Face.SETTINGS)
	gear.accessibility_name = T.t("top.settings")
	gear.tooltip_text = T.t("top.settings")
	gear.pressed.connect(func() -> void: _settings.visible = true)
	bar.add_child(gear)


func _refresh_name() -> void:
	_progress_label.text = badge_text()
	_profile_button.accessibility_name = badge_text() + ", " + T.t("settings.nickname")
	_fit_name()


func _fit_name() -> void:
	var font := _progress_label.get_theme_font("font")
	var px := 23
	var width := _progress_label.size.x
	while width > 0 and px > 14 and font.get_string_size(_progress_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width - 2:
		px -= 1
	if _progress_label.get_theme_font_size("font_size") != px:
		_progress_label.add_theme_font_size_override("font_size", px)


func _edit_profile() -> void:
	_settings.visible = true
	_settings_scroll.ensure_control_visible.call_deferred(nickname_edit)


func _currency_chip(bar: HBoxContainer, kind: String) -> Label:
	var chip := LobbyButton.new()
	chip.display(LobbyButton.Face.COIN if kind == "coin" else LobbyButton.Face.GEM)
	chip.pressed.connect(open_currency_shop)
	chip.custom_minimum_size = Vector2(CHIP_WIDTH, 60)
	bar.add_child(chip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShopSkin.place(chip, row, CHIP_PAD_X, 0, -CHIP_PAD_X, -2)
	var icon := IconView.create(kind, CHIP_ICON, Color.WHITE, false)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var amount := UiTheme.label("0", 22, ShopSkin.IVORY)
	amount.add_theme_constant_override("outline_size", 3)
	amount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	amount.clip_text = true
	row.add_child(amount)
	var plus := Control.new()
	plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plus.custom_minimum_size.x = 41
	row.add_child(plus)
	_chip_rows.append(row)
	_wallet_buttons[kind] = chip
	return amount


func _refresh_wallet() -> void:
	_set_amount(_wallet_buttons["coin"], _coin_label, Profile.currency("coins"), "shop.coins")
	_set_amount(_wallet_buttons["gem"], _gem_label, Profile.currency("gems"), "shop.gems")


func _set_amount(button: LobbyButton, label: Label, amount: int, key: String) -> void:
	var exact := T.t(key, [ShopPage.grouped(amount)])
	if button.accessibility_name != "" and button.accessibility_name != exact and button.is_visible_in_tree():
		button.flash()
	button.accessibility_name = exact
	button.tooltip_text = exact
	label.text = _short_number(amount)


static func _short_number(n: int) -> String:
	if n >= 1000000000:
		return "%.1fB" % (floorf(n / 100000000.0) * 0.1)
	if n >= 1000000:
		return "%.1fM" % (floorf(n / 100000.0) * 0.1)
	if n >= 10000:
		return "%.1fK" % (floorf(n / 100.0) * 0.1)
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
	dim.z_index = OVERLAY_Z
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	panel.add_child(outer)
	_settings_scroll = ScrollContainer.new()
	_settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(_settings_scroll)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_scroll.add_child(box)
	box.add_child(UiTheme.panel_label(T.t("settings.title"), UiTheme.HEADING_SIZE))
	_settings_section(box, "settings.sound")
	var vol_row := _settings_row(box, "settings.volume")
	var vol := HSlider.new()
	vol.min_value = 0.0
	vol.max_value = 1.0
	vol.step = 0.05
	vol.value = float(Profile.setting("volume"))
	vol.custom_minimum_size = Vector2(SETTING_CONTROL_WIDTH, 44)
	vol.drag_ended.connect(func(_changed: bool) -> void:
		Profile.set_setting("volume", vol.value)
		Sfx.play("click"))
	vol_row.add_child(vol)
	_settings_section(box, "settings.display")
	_settings_toggle(box, "settings.fps", "smooth_fps")
	_settings_toggle(box, "settings.damage_numbers", "damage_numbers")
	if Profile.has_perk("speed_x2"):
		_settings_toggle(box, "settings.battle_speed_x2", "battle_speed_x2")
	_settings_section(box, "settings.controls")
	_settings_toggle(box, "settings.vibration", "vibration")
	_settings_section(box, "settings.language")
	var lang_row := GridContainer.new()
	lang_row.columns = LANGUAGE_COLUMNS
	lang_row.add_theme_constant_override("h_separation", 10)
	lang_row.add_theme_constant_override("v_separation", 8)
	box.add_child(lang_row)
	for code: String in GameDB.locales():
		var pick := UiTheme.button(T.t("lang." + code), SETTING_BUTTON_HEIGHT)
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE)
		pick.add_theme_font_override("font", UiTheme.font_for(code))
		if code == Profile.language():
			UiTheme.primary(pick)
		pick.pressed.connect(_set_language.bind(code))
		lang_row.add_child(pick)
	if DevReload.enabled:
		_settings_section(box, "settings.dev")
		var dev_row := _settings_row(box, "settings.dev_mode")
		var dev_toggle := ToggleSwitch.create(Profile.dev_mode())
		dev_toggle.toggled.connect(func(on: bool) -> void:
			Profile.set_setting("dev_mode", on)
			Sfx.play("click")
			_battle_page.refresh())
		dev_row.add_child(dev_toggle)
	_settings_section(box, "settings.data")
	var name_row := _settings_row(box, "settings.nickname")
	nickname_edit = LineEdit.new()
	nickname_edit.max_length = Profile.NICKNAME_MAX
	nickname_edit.text = str(Profile.data.get("nickname", ""))
	nickname_edit.placeholder_text = T.t("profile.default_name")
	nickname_edit.custom_minimum_size = Vector2(SETTING_CONTROL_WIDTH - 90.0, 52)
	nickname_edit.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE + 2)
	name_row.add_child(nickname_edit)
	var name_save := UiTheme.button(T.t("settings.nickname_save"), 52)
	name_save.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE)
	name_save.custom_minimum_size.x = 84
	name_save.pressed.connect(save_nickname)
	nickname_edit.text_submitted.connect(func(_t: String) -> void: save_nickname())
	name_row.add_child(name_save)
	var reset := UiTheme.button(T.t("settings.reset"), SETTING_BUTTON_HEIGHT)
	reset.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE)
	reset.pressed.connect(_on_reset_pressed.bind(reset))
	reset.visible = not Backend.is_online()
	box.add_child(reset)
	var delete := UiTheme.button(T.t("settings.delete_account"), SETTING_BUTTON_HEIGHT)
	delete.add_theme_font_size_override("font_size", UiTheme.SMALL_SIZE)
	delete.pressed.connect(_on_delete_pressed.bind(delete))
	delete.visible = Backend.is_online()
	box.add_child(delete)
	_settings_section(box, "settings.legal")
	box.add_child(Legal.links(Legal.PAGES.keys(), SETTING_LINK_HEIGHT))
	var business := UiTheme.panel_label(Legal.business_line(), UiTheme.SMALL_SIZE - 4, "dim")
	box.add_child(business)
	box.add_child(UiTheme.panel_label(version_text(), UiTheme.SMALL_SIZE, "dim"))
	var close := UiTheme.button(T.t("settings.close"), 76)
	close.pressed.connect(func() -> void:
		dim.visible = false
		_reset_armed = false
		_delete_armed = false
		reset.text = T.t("settings.reset")
		delete.text = T.t("settings.delete_account"))
	outer.add_child(close)
	dim.visibility_changed.connect(_fit_settings.bind(dim, box))
	return dim


## 설정 창 높이: 내용이 화면(안전 영역 안)보다 길면 스크롤 (개발자 묶음 · 긴 언어에서도 [닫기]가 화면 안에)
func _fit_settings(dim: Control, box: Control) -> void:
	if not dim.visible:
		return
	var room := get_viewport_rect().size.y - float(_safe["top"]) - float(_safe["bottom"]) - SETTINGS_ROOM_MARGIN
	_settings_scroll.custom_minimum_size.y = minf(box.get_combined_minimum_size().y, room)
	_settings_scroll.scroll_vertical = 0


## 설정 창의 묶음 제목 (소리 · 화면 · 조작 · 언어 · 계정)
func _settings_section(box: VBoxContainer, key: String) -> void:
	var title := UiTheme.panel_label(T.t(key), UiTheme.SMALL_SIZE, "accent")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(title)


## 설정 한 줄: 왼쪽 이름, 오른쪽에 부르는 쪽이 조작부를 붙인다
func _settings_row(box: VBoxContainer, key: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var caption := UiTheme.panel_label(T.t(key), UiTheme.FONT_SIZE - 2)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)
	box.add_child(row)
	return row


## 켜고 끄는 설정 한 줄 (Profile 설정 키에 바로 저장)
func _settings_toggle(box: VBoxContainer, key: String, setting: String) -> void:
	var row := _settings_row(box, key)
	var toggle := ToggleSwitch.create(bool(Profile.setting(setting)))
	toggle.toggled.connect(func(on: bool) -> void:
		Profile.set_setting(setting, on)
		Sfx.play("click"))
	row.add_child(toggle)


## 언어를 바꾸면 로비를 새로 만든다 (화면 글자는 만들 때 한 번 정해진다)
func _set_language(code: String) -> void:
	if code == Profile.language() or Router.busy:
		return
	Profile.set_setting("language", code)
	Router.goto(Routes.LOBBY, { "tab": _tab })


## 닉네임 저장 (앞뒤 빈칸 빼고 최대 NICKNAME_MAX 글자, 빈칸이면 기본 이름으로)
func save_nickname() -> void:
	var wanted := nickname_edit.text.strip_edges().left(Profile.NICKNAME_MAX)
	nickname_edit.release_focus()
	Backend.set_nickname(wanted, func(result: Dictionary) -> void:
		if not bool(result["ok"]):
			show_notice(NetText.error(str(result.get("error", ""))))
			return
		Profile.data["nickname"] = wanted
		Profile.save_now()
		nickname_edit.text = wanted
		_refresh_name()
		show_notice(T.t("settings.nickname_saved")))


## 계정 삭제 (서버 모드에서만 보임): 한 번 누르면 확인 글, 한 번 더 누르면 서버에서 지우고 처음부터
func _on_delete_pressed(button: Button) -> void:
	if not _delete_armed:
		_delete_armed = true
		button.text = T.t("settings.delete_confirm")
		return
	_delete_armed = false
	button.disabled = true
	Backend.delete_account(func(result: Dictionary) -> void:
		button.disabled = false
		button.text = T.t("settings.delete_account")
		if not bool(result["ok"]):
			show_notice(NetText.error(str(result.get("error", ""))))
			return
		Router.goto(Routes.LOBBY, { "notice": T.t("settings.delete_done") }))


## 이야기 진행 초기화: 한 번 누르면 확인 글로 바뀌고, 한 번 더 누르면 초기화
func _on_reset_pressed(button: Button) -> void:
	if not _reset_armed:
		_reset_armed = true
		button.text = T.t("settings.reset_confirm")
		return
	_reset_armed = false
	button.text = T.t("settings.reset")
	Profile.reset_story()
	_battle_page.refresh()
	_refresh_name()
	_settings.visible = false
	show_notice(T.t("settings.reset_done"))


func _select_class(id: String) -> void:
	if not GameDB.classes.has(id) or not Profile.has("character", id):
		return
	if id != str(Profile.data.get("selected_class", "")):
		Profile.select_class(id)
	_character_page.mark_selected(id)
	_battle_page.show_hero(id)
	_weapon_page.refresh()
	_refresh_avatar(id)


func _on_weapon_equipped(_class_id: String, _weapon_id: String) -> void:
	_character_page.refresh_look()
	_battle_page.show_hero(Profile.selected_class())


## 지도 옆 [무한 모드]: 열렸으면 「긴 밤」 시작, 아니면 무엇을 깨야 하는지
func start_endless() -> void:
	if not EndlessPlan.unlocked():
		show_notice(T.t("endless.locked", [GameDB.stage_code(str(GameDB.bal("endless.unlock_stage", "")))]))
		return
	var id := Profile.selected_class()
	if id == "" or Router.busy:
		return
	Router.goto(Routes.BATTLE, { "class_id": id, "mode": EndlessPlan.MODE })


func _on_start() -> void:
	var id := Profile.selected_class()
	if id == "":
		show_notice("고를 수 있는 용사가 없어요")
		return
	if Router.busy:
		return
	_battle_page.start_button.disabled = true
	Router.goto(Routes.BATTLE, { "class_id": id, "stage_id": Profile.current_stage() })


## 안내 한 줄: 평소에는 위쪽, 창(설정 · 랭킹 · 출석 · 일일 미션)이 열려 있으면 창 제목을 가리지 않게 아래쪽
func show_notice(text: String) -> void:
	_notice.text = text
	_notice_t = NOTICE_SEC
	var anchor := NOTICE_LOW if overlay_open() else NOTICE_HIGH
	_notice.anchor_top = anchor
	_notice.anchor_bottom = anchor


## 로비 위에 창이 열려 있나
func overlay_open() -> bool:
	return _settings.visible or _ranking.visible or _attendance.visible or _daily.visible or _events.visible or _mail.visible or _invite.visible


func notice_anchor() -> float:
	return _notice.anchor_top


func is_settings_open() -> bool:
	return _settings.visible


## 안드로이드 뒤로 가기: 설정이 열려 있으면 닫고, 다른 탭이면 [전투] 탭으로
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST or _settings == null:
		return
	if _character_page != null and _character_page.art_open():
		_character_page.close_art()
	elif _settings.visible:
		_settings.visible = false
	elif _tab != HOME_TAB:
		select_tab(HOME_TAB)


## 상단 왼쪽 칩: 지금 챕터에서 깬 스테이지 수 / 전체 (예: 4 / 10)
## 프로필 칩 글: 닉네임만
static func badge_text() -> String:
	return Profile.nickname()


## 상단 재화 칩 [+]: 상점 탭을 [재화] 칸으로 연다
func open_currency_shop() -> void:
	select_tab("gacha")
	_shop_page.show_section("currency")


func _refresh_vip() -> void:
	_vip_tag.visible = Profile.has_perk("no_ads")


func _refresh_avatar(class_id: String) -> void:
	_avatar.texture = Portrait.avatar(class_id)


static func progress_text() -> String:
	var chapter := str((GameDB.stages.get(Profile.current_stage(), {}) as Dictionary).get("chapter", ""))
	var ids := GameDB.stage_ids(chapter)
	var cleared := 0
	for id: String in ids:
		if Profile.stage_stars(id) > 0:
			cleared += 1
	return T.t("story.progress", [cleared, ids.size()])


static func version_text() -> String:
	return T.t("settings.version", [str(ProjectSettings.get_setting("application/config/version", "0.0.0"))])
