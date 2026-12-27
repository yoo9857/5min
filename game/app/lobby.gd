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
const PAGE_SLIDE_SEC := 0.18
const PAGE_SLIDE_PX := 80.0
const LobbyButton := preload("res://game/ui/lobby_button.gd")
const BossSheet := preload("res://game/app/boss_sheet.gd")
const Top := preload("res://game/app/lobby_top.gd")
const LobbyRail := preload("res://game/ui/lobby_rail.gd")
const VipPass := preload("res://game/app/vip_pass.gd")
const Portrait := preload("res://game/app/pages/collection_art.gd")
## 설정 창이 페이지 안의 겹쳐 그린 것(용사 그림의 무기 · 모자 층)보다 위에 오게
const OVERLAY_Z := 100

var _params: Dictionary = {}
var entry := preload("res://game/app/lobby_entry.gd").new()
var _pages: Dictionary = {}
var _nav: Dictionary = {}
var _nav_bar: NavBar
var _top_row: HBoxContainer
var _rail: LobbyRail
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
var _settings: SettingsSheet
var _ranking: RankingSheet
var _community: ColorRect  ## 이 넷은 처음 열 때 만든다
var _elements: ElementSheet
var _wings: ColorRect
var _aura: ColorRect
var _boss: BossSheet
var _attendance: AttendanceSheet
## 처음 동의 창 (약관 버전에 아직 동의하지 않았으면 다른 창보다 먼저)
var consent: ConsentSheet
var _daily: DailySheet
var _events: EventSheet
var _mail: MailSheet
var _invite: InviteSheet
## 계정 창 (설정 창 [계정 연결] · 처음 동의 창 [이전 계정 불러오기])
var _account: AccountSheet
## 출석 창을 저절로 연 날 (하루 한 번)
static var _attendance_auto_day := ""
## 왼쪽 위 프로필 칩: 출전 용사 얼굴 + 닉네임 (깬 스테이지 / 전체)
var _profile_button: LobbyButton
var _wallet_buttons := {}
var _avatar: TextureRect
var _vip_tag: VipPass.Nameplate
var _portrait_ring: TextureRect
var _face_mask: Panel
var _notice: Label
var _notice_t := 0.0
var _badge_day := ""
var _day_tick := 1.0
var _return_mission: Callable
var leaving := preload("res://game/app/leave_game.gd").new()
var _refresh_after_batch := false
## 서버 요청이 busy_hint_sec 넘게 걸리면 보이는 '연결 중' 한 줄
var _busy_hint: Label
var _busy_t := -1.0
var _progress_label: Label
## 눌림 연출 (이 화면의 모든 단추에 붙는다)
var click_fx: ClickFx
var _chip_rows: Array[HBoxContainer] = []
var _coin_label: Label
var _gem_label: Label
var _safe := { "top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0 }


func enter(params: Dictionary) -> void:
	_params = params


func _ready() -> void:
	theme = UiTheme.get_theme()
	SpikeLog.attach_if_debug(self)
	SpriteVisual.keep_monster_art([])
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe = SafeArea.margins(get_viewport())
	_build_background()
	_page_host = Control.new()
	_page_host.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page_host.offset_top = float(_safe["top"]) + TOP_BAR_HEIGHT
	_page_host.clip_contents = true
	_page_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page_host)
	entry.pages(self)
	_pages = { "character":_character_page, "battle":_battle_page, "tower":_tower_page, "weapon":_weapon_page, "gacha":_shop_page }
	if not entry.staged:
		while not entry.advance(self):
			pass


func _mount_controls() -> void:
	_gacha_page = _shop_page.gacha
	_gacha_page.free_changed.connect(_refresh_gacha_badge)
	_settings = SettingsSheet.new(open_mail)
	_settings.visible = false
	_settings.z_index = OVERLAY_Z
	_settings.notice_requested.connect(show_notice)
	_settings.progress_changed.connect(func() -> void:
		_battle_page.refresh()
		_refresh_attendance_dot()
		_refresh_name())
	_settings.account_requested.connect(open_account)
	_settings.language_changed.connect(func() -> void: Router.goto(Routes.LOBBY, { "tab": _tab }))
	add_child(_settings)
	_ranking = RankingSheet.new()
	_ranking.visible = false
	_ranking.z_index = OVERLAY_Z
	add_child(_ranking)
	_boss = BossSheet.new()
	_boss.hide()
	_boss.z_index = OVERLAY_Z
	_boss.edit_requested.connect(select_tab)
	_boss.launch_requested.connect(_start_boss)
	add_child(_boss)


func _mount_rewards() -> void:
	_attendance = AttendanceSheet.new()
	_attendance.visible = false
	_attendance.z_index = OVERLAY_Z
	_attendance.notice_requested.connect(_side_notice.bind(_attendance))
	_attendance.claimed.connect(func(_day: int) -> void:
		_refresh_wallet()
		_refresh_attendance_dot())
	add_child(_attendance)
	_attendance.visibility_changed.connect(_return_after_attendance)
	_daily = DailySheet.new()
	_daily.visible = false
	_daily.z_index = OVERLAY_Z
	_daily.notice_requested.connect(_side_notice.bind(_daily))
	_daily.claimed.connect(func() -> void:
		_refresh_wallet()
		_refresh_attendance_dot())
	_daily.go_requested.connect(_go_mission.bind(_daily.open))
	add_child(_daily)
	_events = EventSheet.new()
	_events.visible = false
	_events.z_index = OVERLAY_Z
	_events.notice_requested.connect(_side_notice.bind(_events))
	_events.claimed.connect(func() -> void:
		_refresh_wallet()
		_refresh_attendance_dot())
	_events.go_requested.connect(_go_mission.bind(_reopen_event))
	add_child(_events)
	_mail = MailSheet.new()
	_mail.visible = false
	_mail.z_index = OVERLAY_Z
	_mail.notice_requested.connect(_side_notice.bind(_mail))
	_mail.wings_gained.connect(func() -> void:
		open_wings()
		_wings.unveil())
	_mail.claimed.connect(func() -> void:
		_refresh_wallet()
		_refresh_attendance_dot())
	add_child(_mail)
	_invite = InviteSheet.new()
	_invite.visible = false
	_invite.z_index = OVERLAY_Z
	_invite.notice_requested.connect(_side_notice.bind(_invite))
	_invite.redeemed.connect(_refresh_attendance_dot)
	_invite.mail_requested.connect(open_mail)
	add_child(_invite)


func _mount_session() -> void:
	_account = AccountSheet.new()
	_account.visible = false
	_account.z_index = OVERLAY_Z
	_account.notice_requested.connect(_side_notice.bind(_account))
	_account.changed.connect(_on_account_changed)
	_account.hidden.connect(_settings.refresh_session)
	add_child(_account)
	Backend.account_lost.connect(_on_account_lost)
	consent = ConsentSheet.new()
	consent.visible = false
	consent.z_index = OVERLAY_Z
	consent.agreed.connect(_maybe_auto_attendance)
	consent.load_requested.connect(open_account)
	consent.login_requested.connect(_account.link)
	add_child(consent)
	_busy_hint = UiTheme.label(T.t("net.connecting"), UiTheme.SMALL_SIZE, UiTheme.TEXT)
	_busy_hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT if ScreenMode.landscape(self) else Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 100)
	_busy_hint.offset_top = float(_safe["top"]) + TOP_BAR_HEIGHT + 6
	_busy_hint.add_theme_constant_override("outline_size", 6)
	_busy_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_busy_hint.visible = false
	_busy_hint.z_index = OVERLAY_Z
	add_child(_busy_hint)
	Backend.busy_changed.connect(_on_backend_busy)
	_notice = UiTheme.label("", 23, Color("fff2b0"))
	_notice.add_theme_constant_override("outline_size", 3)
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.add_theme_stylebox_override("normal", UiTheme.box(Color("0e1935f7"), Color("edba6d"), 2, 13, 16))
	_notice.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_notice.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_notice.anchor_top = NOTICE_HIGH
	_notice.anchor_bottom = NOTICE_HIGH
	_notice.offset_left = -298
	_notice.offset_right = 298
	_notice.modulate.a = 0.0
	_notice.z_index = OVERLAY_Z + 1
	add_child(_notice)


func _enter_home() -> void:
	Profile.currency_changed.connect(func(_k: String, _v: int) -> void: _refresh_wallet())
	Profile.server_state_applied.connect(_on_server_state)
	Profile.keeper.stuck.connect(func() -> void: show_notice(T.t("save.failed")))
	_refresh_wallet()
	_refresh_attendance_dot()
	Backend.sync()
	_maybe_consent()
	if bool(_params.get("boss_ready", false)):
		_boss.open()
	_maybe_auto_attendance()
	var notice := str(_params.get("notice", ""))
	if notice == "" and Profile.recovered_notice != "":
		notice = T.t(Profile.recovered_notice)
		Profile.recovered_notice = ""
	if notice != "":
		show_notice(notice)
	_select_class(Profile.selected_class())
	_battle_page.celebrate(str(_params.get("cleared", "")))
	select_tab(str(_params.get("tab", HOME_TAB)), false)
	_refresh_gacha_badge()
	click_fx = ClickFx.attach(self, true)


func _process(delta: float) -> void:
	if _refresh_after_batch and (not _daily.collecting() or not _daily.visible):
		_on_server_state()
	_day_tick -= delta
	if _day_tick <= 0.0:
		_day_tick = 1.0
		if Gacha.today() != _badge_day:
			_refresh_attendance_dot()
			_refresh_gacha_badge()
			if _boss.visible:
				_boss.refresh()
	if _notice_t > 0.0:
		_notice_t -= delta
		_notice.modulate.a = clampf(_notice_t, 0.0, 1.0)
	if _busy_t > 0.0:
		_busy_t -= delta
		_busy_hint.visible = _busy_t <= 0.0 and Backend.busy()


## 서버가 보낸 값이 들어왔다 (켤 때 · 앱 복귀 · 요청 응답): 지갑 · VIP · 닉네임 · 진행 · 상점을 다시 그린다
func _on_server_state() -> void:
	_refresh_wallet()
	_refresh_after_batch = _daily.collecting() and _daily.visible
	if _refresh_after_batch:
		_daily.refresh()
		return
	_refresh_vip()
	_settings.refresh_nickname()
	if _boss.visible:
		_boss.refresh()
	elif not _boss.returning and not _battle_page.stage_map.is_celebrating():
		_battle_page.refresh()
	_shop_page.refresh()
	_character_page.refresh_look()
	_refresh_gacha_badge()
	_refresh_attendance_dot()
	if _attendance.visible:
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


## 화면을 열거나 보상을 받으면 바로 갱신한다. 열려 있는 목록은 각 창이 갱신한다.
func _refresh_attendance_dot() -> void:
	_badge_day = Gacha.today()
	_battle_page.refresh_badges()
	if _shop_page.earn != null:
		_shop_page.earn.refresh()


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


func open_community() -> void:
	_community = _raise_sheet(_community, CommunitySheet)


## 속성표 (타워 탭의 속성 이름표). element = 처음에 고를 속성
func open_elements(element := "") -> void:
	_elements = _raise_sheet(_elements, ElementSheet)
	_elements.pick(element)


func open_wings() -> void:
	_wings = _raise_sheet(_wings, WingSheet)


## 드물게 여는 창은 처음 열 때 만든다
func _raise_sheet(sheet: ColorRect, kind: GDScript) -> ColorRect:
	if sheet == null:
		sheet = kind.new()
		add_child(sheet)
	sheet.z_index = OVERLAY_Z
	sheet.show()
	return sheet


func open_invite() -> void:
	_invite.open()


func invite_open() -> bool:
	return _invite.visible


func open_account() -> void:
	_account.open()


func account_open() -> bool:
	return _account.visible


## 이 기기가 다른 계정이 됐다 (불러오기 · 합치기) → 로비를 그 계정으로 새로
func _on_account_changed(notice: String) -> void:
	Router.goto(Routes.LOBBY, { "notice": notice, "tab": _tab })


## 다른 기기가 인계 코드로 이 계정을 가져갔다 (또는 지워졌다) → 새 게스트로 새로 열고 안내
func _on_account_lost() -> void:
	Router.goto(Routes.LOBBY, { "notice": T.t("account.moved_away") })


## 미션에서 출석으로 이동했을 때만 닫은 뒤 원래 목록을 다시 연다.
func _return_after_attendance() -> void:
	if not _attendance.visible and _return_mission.is_valid() and is_inside_tree():
		var resume := _return_mission
		_return_mission = Callable()
		resume.call()


func _reopen_event() -> void:
	_events.open(_events.selected)


func _go_mission(event: String, resume: Callable) -> void:
	match event:
		"attendance":
			_return_mission = resume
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
	if not auto_popups() or consent.visible or overlay_open() or not Profile.attendance_ready() or _attendance_auto_day == Gacha.today() or _params.has("cleared"):
		return
	_attendance_auto_day = Gacha.today()
	open_attendance()


## 지금 약관 버전에 아직 동의하지 않았으면 처음 동의 창 (저절로 뜨는 창과 같은 조건)
func _maybe_consent() -> void:
	if Legal.pending():
		consent.visible = true


## 저절로 뜨는 창을 띄울까: 출시 빌드 · 폰에서 도는 빌드 (디버그여도 출시판과 같게) · dev_run 으로 켠 개발 실행
static func auto_popups() -> bool:
	return Legal.live()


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
	if id == HOME_TAB and _tab != "":
		_refresh_attendance_dot()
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
	if id == HOME_TAB and _boss.returning:
		_boss.open()


func _tab_index(id: String) -> int:
	for i: int in TABS.size():
		if TABS[i]["id"] == id:
			return i
	return -1


func _build_nav() -> void:
	_nav_bar = NavBar.new()
	_nav_bar.setup(TABS, _safe, select_tab)
	_nav = _nav_bar.cells
	add_child(_nav_bar)
	_nav_bar.place(_page_host, _top_row, _rail, TOP_BAR_HEIGHT)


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
	_rail = LobbyRail.new()
	ShopSkin.place(self, _rail, -1, -1, 1, float(_safe["top"]) + TOP_BAR_HEIGHT, Rect2(0, 0, 1, 0))
	_top_row = HBoxContainer.new()
	var bar := _top_row
	bar.add_theme_constant_override("separation", Top.GAP)
	var y := float(_safe["top"]) + 12
	ShopSkin.place(self, bar, 16, y, -16, y + TOP_BAR_HEIGHT - 24, Rect2(0, 0, 1, 0))
	_profile_button = LobbyButton.new()
	_profile_button.display(LobbyButton.Face.PROFILE)
	_profile_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_profile_button.pressed.connect(func() -> void: _settings.open_nickname())
	bar.add_child(_profile_button)
	_face_mask = ShopSkin.panel(Color.WHITE, Color.TRANSPARENT, 32, 0)
	_face_mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	ShopSkin.place(_profile_button, _face_mask, 5, -32, 67, 30, Rect2(0, 0.5, 0, 0))
	_avatar = TextureRect.new()
	_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_avatar.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ShopSkin.place(_face_mask, _avatar, 0, 0, 0, 0)
	_portrait_ring = TextureRect.new()
	_portrait_ring.texture = VipPass.STANDARD
	_portrait_ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_ring.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ShopSkin.place(_profile_button, _portrait_ring, -9, -46, 81, 44, Rect2(0, 0.5, 0, 0))
	_progress_label = ShopSkin.text("", 23, ShopSkin.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	_progress_label.add_theme_constant_override("outline_size", 3)
	_progress_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ShopSkin.place(_profile_button, _progress_label, 81, 0, -14, -2)
	_progress_label.resized.connect(_fit_name)
	_vip_tag = VipPass.badge()
	_vip_tag.hide()
	_profile_button.vip_badge = _vip_tag
	ShopSkin.place(_profile_button, _vip_tag, -9, -46, 0, 44, Rect2(0, 0.5, 1, 0))
	_profile_button.move_child(_progress_label, -1)
	ShopSkin.place(_vip_tag, VipPass.Glint.new(true), 0, 0, 0, 0)
	_refresh_vip()
	_chip_rows.assign([Top.chip(self, bar, "coin"), Top.chip(self, bar, "gem")])
	_coin_label = _chip_rows[0].get_child(1)
	_gem_label = _chip_rows[1].get_child(1)
	Top.tool(bar, LobbyButton.Face.COMMUNITY, "community.title", open_community)
	entry.gear = Top.tool(bar, LobbyButton.Face.SETTINGS, "top.settings", func() -> void: _settings.visible = true)


func _refresh_name() -> void:
	_progress_label.text = badge_text()
	var action := T.t("settings.nickname")
	if _vip_tag != null and _vip_tag.visible:
		action = T.t("settings.vip_title")+" · "+action
	_profile_button.accessibility_name = badge_text() + ", " + action
	_profile_button.tooltip_text = action
	_fit_name()


func _fit_name() -> void:
	var font := _progress_label.get_theme_font("font")
	var px := 23
	var width := _progress_label.size.x
	while width > 0 and px > 14 and font.get_string_size(_progress_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width - 2:
		px -= 1
	if _progress_label.get_theme_font_size("font_size") != px:
		_progress_label.add_theme_font_size_override("font_size", px)


func _refresh_wallet() -> void:
	_set_amount(_wallet_buttons["coin"], _coin_label, Profile.currency("coins"), "shop.coins")
	_set_amount(_wallet_buttons["gem"], _gem_label, Profile.currency("gems"), "shop.gems")


func _set_amount(button: LobbyButton, label: Label, amount: int, key: String) -> void:
	var exact := T.t(key, [T.number(amount)])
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


func _select_class(id: String) -> void:
	if not GameDB.classes.has(id) or not Profile.has("character", id):
		return
	if id != str(Profile.data.get("selected_class", "")):
		Profile.select_class(id)
	_character_page.mark_selected(id)
	_battle_page.show_hero(id)
	_weapon_page.refresh()
	_avatar.texture = Portrait.avatar(id)


func _on_weapon_equipped(_class_id: String, _weapon_id: String) -> void:
	_character_page.refresh_look()
	_battle_page.show_hero(Profile.selected_class())


func _start_boss() -> void:
	if not _boss.visible or _boss.launch_button.disabled or Router.busy or Backend.raid_pending():
		return
	if _daily.collecting():
		show_notice(T.t("daily.collecting"))
		return
	var id := Profile.selected_class()
	if id != "" and BattlePage.ShortcutButton.boss_unlocked():
		Router.goto(Routes.BATTLE, { "class_id": id, "mode": "boss" })


## 지도 옆 [무한 모드]: 열렸으면 「긴 밤」 시작, 아니면 무엇을 깨야 하는지
func start_endless() -> void:
	if not EndlessPlan.unlocked():
		show_notice(T.t("endless.locked", [GameDB.stage_code(str(GameDB.bal("endless.unlock_stage", "")))]))
		return
	if _daily.collecting():
		show_notice(T.t("daily.collecting"))
		return
	var id := Profile.selected_class()
	if id == "" or Router.busy:
		return
	Router.goto(Routes.BATTLE, { "class_id": id, "mode": EndlessPlan.MODE })


func _on_start() -> void:
	if _daily.collecting():
		show_notice(T.t("daily.collecting"))
		return
	var id := Profile.selected_class()
	if id == "":
		show_notice(T.t("lobby.no_hero"))
		return
	if Router.busy:
		return
	var stage := _battle_page.prepare_stage()
	if stage == "":
		return
	_battle_page.start_button.disabled = true
	Router.goto(Routes.BATTLE, { "class_id": id, "stage_id": stage })


func _side_notice(text: String, sheet: Control) -> void:
	if sheet.is_visible_in_tree():
		var frame: Control = sheet.get_meta("side_frame")
		if frame.feedback(text, NOTICE_SEC):
			_notice_t = 0.0
			_notice.modulate.a = 0.0
			return
	show_notice(text)


## 창이 닫힌 뒤 오는 응답과 긴 안내는 별도 말풍선에 표시한다.
func show_notice(text: String) -> void:
	_notice.text = text
	_notice_t = NOTICE_SEC
	_notice.modulate.a = 1.0
	var anchor := NOTICE_LOW if overlay_open() else NOTICE_HIGH
	if _daily.visible or _events.visible:
		anchor = 0.83
	_notice.offset_top = 0
	_notice.offset_bottom = 0
	_notice.anchor_top = anchor
	_notice.anchor_bottom = anchor


## 로비 위에 창이 열려 있나
func overlay_open() -> bool:
	return (entry.guide != null and entry.guide.reading()) or _settings.visible or _ranking.visible or _boss.visible or _attendance.visible or _daily.visible or _events.visible or _mail.visible or _invite.visible or _account.visible or [_community, _elements, _wings, _aura].any(func(sheet: Control) -> bool: return sheet != null and sheet.visible)


func notice_anchor() -> float:
	return _notice.anchor_top


func is_settings_open() -> bool:
	return _settings.visible


func _close_side_menu() -> bool:
	if _account != null and _account.visible:
		if _account.choose_view.visible:
			_account.cancel_choice()
		else:
			_account.close_sheet()
		return true
	if _settings != null and _settings.visible:
		_settings.close_sheet()
		return true
	for sheet: Control in [_community, _elements, _wings, _aura, _invite, _mail, _events, _daily, _attendance, _boss, _ranking]:
		if sheet != null and sheet.visible:
			sheet.hide()
			return true
	var page: Control = { "character": _character_page, "tower": _tower_page, "weapon": _weapon_page, "gacha": _shop_page }.get(_tab)
	return page != null and bool(page.call("go_back"))


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		go_back()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()


## 안드로이드 뒤로 가기 · PC 의 Esc: 맨 앞에 열린 창부터 닫고, 전투 탭으로 돌아가고, 더 돌아갈 곳이 없으면 두 번 눌러 게임을 끝낸다
## (엔진이 뒤로 가기에 바로 꺼지지 않게 project.godot 의 quit_on_go_back 을 꺼 둔다)
func go_back() -> void:
	if _settings == null:
		return
	var shut := not Backend.gate.is_empty()
	if not shut and (entry.close_news() or _close_side_menu()):
		return
	if not shut and _tab != HOME_TAB:
		select_tab(HOME_TAB)
	elif leaving.again(NOTICE_SEC):
		show_notice(T.t("lobby.leave_again"))


## 프로필 칩 글: 닉네임만
static func badge_text() -> String:
	return Profile.nickname()


func open_currency_shop(kind := "gem") -> void:
	select_tab("gacha")
	_shop_page.show_currency(kind)


func _refresh_vip() -> void:
	var member := VipPass.member()
	_portrait_ring.visible = not member
	_face_mask.offset_top = -35 if member else -32
	_face_mask.offset_bottom = 27 if member else 30
	_vip_tag.visible = member
	_profile_button.queue_redraw()
	_progress_label.offset_right = -23 if member else -14
	_progress_label.add_theme_color_override("font_color",Color("fff2b9") if member else ShopSkin.IVORY)
	_refresh_name()
	if _settings != null:
		_settings.refresh_perks()
