## 로비 위에 뜨는 창들을 달고 신호를 잇는다 (설정 · 랭킹 · 보스 준비 · 출석 · 미션 · 이벤트 · 우편함 · 초대 · 계정 · 동의 · 알림 줄).
## 창 하나가 한 단계다: 로딩 화면이 도는 동안 한 프레임에 하나씩 달아 멈칫하지 않는다 (core/slices.gd, 순서는 lobby_entry.gd)
extends RefCounted

const Slices := preload("res://core/slices.gd")


static func controls(host: Lobby) -> void:
	host._take_gacha()
	Slices.build([_settings.bind(host), _ranking.bind(host), _boss.bind(host)])


static func rewards(host: Lobby) -> void:
	Slices.build([_attendance.bind(host), _daily.bind(host), _events.bind(host), _mail.bind(host), _invite.bind(host)])


static func session(host: Lobby) -> void:
	Slices.build([_account.bind(host), _consent.bind(host), _notices.bind(host)])


## 숨긴 채로 로비 맨 위에 단다
static func _hang(host: Lobby, sheet: Control) -> void:
	sheet.visible = false
	sheet.z_index = Lobby.OVERLAY_Z
	host.add_child(sheet)


## 받은 것이 있으면 재화와 빨간 점을 다시 그린다
static func _count_again(host: Lobby) -> void:
	host._refresh_wallet()
	host._refresh_attendance_dot()


static func _settings(host: Lobby) -> void:
	var sheet := SettingsSheet.new(host.open_mail)
	host._settings = sheet
	sheet.notice_requested.connect(host.show_notice)
	sheet.progress_changed.connect(func() -> void:
		host._battle_page.refresh()
		host._refresh_attendance_dot()
		host._refresh_name())
	sheet.account_requested.connect(host.open_account)
	sheet.language_changed.connect(func() -> void: Router.goto(Routes.LOBBY, { "tab": host._tab }))
	_hang(host, sheet)


static func _ranking(host: Lobby) -> void:
	host._ranking = RankingSheet.new()
	_hang(host, host._ranking)


static func _boss(host: Lobby) -> void:
	host._boss = Lobby.BossSheet.new()
	host._boss.edit_requested.connect(host.select_tab)
	host._boss.launch_requested.connect(host._start_boss)
	_hang(host, host._boss)


static func _attendance(host: Lobby) -> void:
	var sheet := AttendanceSheet.new()
	host._attendance = sheet
	sheet.notice_requested.connect(host._side_notice.bind(sheet))
	sheet.claimed.connect(_count_again.bind(host).unbind(1))
	_hang(host, sheet)
	sheet.visibility_changed.connect(host._return_after_attendance)


## 줄 일곱 개는 여기서 미리 채운다: 처음 여는 순간 만들면 창이 뜨기 전에 멈칫한다
static func _daily(host: Lobby) -> void:
	var sheet := DailySheet.new()
	host._daily = sheet
	sheet.notice_requested.connect(host._side_notice.bind(sheet))
	sheet.claimed.connect(_count_again.bind(host))
	sheet.go_requested.connect(host._go_mission.bind(sheet.open))
	_hang(host, sheet)
	Slices.build([sheet.refresh])


static func _events(host: Lobby) -> void:
	var sheet := EventSheet.new()
	host._events = sheet
	sheet.notice_requested.connect(host._side_notice.bind(sheet))
	sheet.claimed.connect(_count_again.bind(host))
	sheet.go_requested.connect(host._go_mission.bind(host._reopen_event))
	_hang(host, sheet)


static func _mail(host: Lobby) -> void:
	var sheet := MailSheet.new()
	host._mail = sheet
	sheet.notice_requested.connect(host._side_notice.bind(sheet))
	sheet.wings_gained.connect(func() -> void:
		host.open_wings()
		host._wings.unveil())
	sheet.claimed.connect(_count_again.bind(host))
	_hang(host, sheet)


static func _invite(host: Lobby) -> void:
	var sheet := InviteSheet.new()
	host._invite = sheet
	sheet.notice_requested.connect(host._side_notice.bind(sheet))
	sheet.redeemed.connect(host._refresh_attendance_dot)
	sheet.mail_requested.connect(host.open_mail)
	_hang(host, sheet)


static func _account(host: Lobby) -> void:
	var sheet := AccountSheet.new()
	host._account = sheet
	sheet.notice_requested.connect(host._side_notice.bind(sheet))
	sheet.changed.connect(host._on_account_changed)
	sheet.hidden.connect(host._settings.refresh_session)
	_hang(host, sheet)
	Backend.account_lost.connect(host._on_account_lost)


static func _consent(host: Lobby) -> void:
	host.consent = ConsentSheet.new()
	host.consent.agreed.connect(host._maybe_auto_attendance)
	host.consent.load_requested.connect(host.open_account)
	host.consent.login_requested.connect(host._account.link)
	_hang(host, host.consent)


static func _notices(host: Lobby) -> void:
	host._busy_hint = UiTheme.label(T.t("net.connecting"), UiTheme.SMALL_SIZE, UiTheme.TEXT)
	host._busy_hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT if ScreenMode.landscape(host) else Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 100)
	host._busy_hint.offset_top = float(host._safe["top"]) + Lobby.TOP_BAR_HEIGHT + 6
	host._busy_hint.add_theme_constant_override("outline_size", 6)
	host._busy_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	host._busy_hint.visible = false
	host._busy_hint.z_index = Lobby.OVERLAY_Z
	host.add_child(host._busy_hint)
	Backend.busy_changed.connect(host._on_backend_busy)
	host._notice = UiTheme.label("", 23, Color("fff2b0"))
	host._notice.add_theme_constant_override("outline_size", 3)
	host._notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host._notice.add_theme_stylebox_override("normal", UiTheme.box(Color("0e1935f7"), Color("edba6d"), 2, 13, 16))
	host._notice.grow_vertical = Control.GROW_DIRECTION_BEGIN
	host._notice.set_anchors_preset(Control.PRESET_CENTER_TOP)
	host._notice.anchor_top = Lobby.NOTICE_HIGH
	host._notice.anchor_bottom = Lobby.NOTICE_HIGH
	host._notice.offset_left = -298
	host._notice.offset_right = 298
	host._notice.modulate.a = 0.0
	host._notice.z_index = Lobby.OVERLAY_Z + 1
	host.add_child(host._notice)
