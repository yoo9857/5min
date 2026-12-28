## 설정: 용사 · 무기 · 타워 · 가이드북과 같은 책 한 권 (book_sheet.gd). 왼쪽 장 = 차례, 오른쪽 장 = 고른 장. 세로 화면은 오른쪽 장 한 쪽.
## 로비 톱니는 게임 설정으로, 프로필은 내 계정으로 바로 연결한다. 조작부의 모양은 paper_form.gd.
class_name SettingsSheet
extends "res://game/app/pages/book_sheet.gd"

## [새 소식] (NewsSheet 가 듣는다)
const Slices := preload("res://core/slices.gd")
signal news_requested
signal book_requested
signal notice_requested(text: String)
signal progress_changed
signal account_requested
signal language_changed

const StoreDoor := preload("res://game/net/store_door.gd")
const TypeLine := preload("res://game/ui/type_line.gd")
const Rows := preload("res://game/app/settings_rows.gd")
const VipPass := preload("res://game/app/vip_pass.gd")
const Paper := preload("res://game/app/pages/paper_form.gd")
const Opt := Paper.Opt
const Portrait := preload("res://game/app/pages/collection_art.gd")
const Coupon := preload("res://game/app/coupon_panel.gd")
const NicknameRules := preload("res://game/net/nickname_rules.gd")
const TAB_KEYS := ["settings.game", "settings.sound", "settings.profile", "coupon.tab", "settings.help"]
## 차례의 그림 · 제목 아래 한 줄 · 머리 띠의 삽화 (쿠폰 띠는 coupon_panel.gd 가 그린다)
const IDS: Array[String] = ["game", "sound", "profile", "coupon", "help"]
const SYMBOLS: Array[int] = [Opt.Mark.GAME, Opt.Mark.MUSIC, Opt.Mark.ACCOUNT, Opt.Mark.COUPON, Opt.Mark.LANGUAGE]
const GUIDE_ART := "res://art/ui/settings/guide.jpg"
const ACCOUNT_ART := "res://art/ui/settings/account.jpg"
const WORLD_ART := "res://art/ui/settings/world.jpg"
const DESK_ART := "res://art/ui/settings/desk.jpg"
## 두 칸으로 나눈 줄 사이 · 왼쪽 장 삽화의 가장 큰 크기
const GUTTER := 34
const DESK := 262.0
## 계정 상태 글이 늘 차지하는 높이 (서버 답이 와도 아래 단추가 움직이지 않는다)
const FIELD_NOTE := 54.0
enum Page { GAME, SOUND, PROFILE, COUPON, HELP }

var nickname_edit: TypeLine
var coupon: Coupon
## 가이드북을 펴는 띠 (첫 장의 맨 위)
var book: Button
## 드롭박스들 { 설정 이름: 칸 } · 전체 화면 스위치 · 「전투」 묶음
var choices := {}
var full: ToggleSwitch
var battle_box: VBoxContainer
var _tabs: Array[Button] = []
var _pages: Array[VBoxContainer] = []
var _page := Page.GAME
## 가로에서는 두 칸, 세로에서는 한 칸으로 놓이는 묶음들 · 머리 띠들 · 줄 수가 달라지는 격자들
var _halves: Array[BoxContainer] = []
var _bands: Array[Control] = []
var _grids: Array[GridContainer] = []
var _content := VBoxContainer.new()
var _desk: TextureRect
var _edition: Label
var _book_note: Label
var _profile_body: VBoxContainer
var _vip: VipPass
var _speed: ToggleSwitch
var _speed_row: HBoxContainer
var _session_ready := false
var _box: VBoxContainer
var _avatar: TextureRect
var _face_mask: Panel
var _ring: VipPass.Nameplate
var _crest_margin: Control
var _identity: HBoxContainer
var _details: VBoxContainer
var _name_label: Label
var _stars: Label
var _count: Label
var _save: Button
var _undo: Button
var _manage: Button
var _danger: Button
var _session: Label
var _detail: Label
var _retry: Button
var _records: GridContainer
var _request := 0
var _dirty := false
var _waiting := false
var _confirm: VBoxContainer
var _warning: Label
var _accept: Button
var _cancel: Button
var _confirmed: Callable
## 가이드북을 펴며 닫는 중: 같은 책 그림을 이어 쓰므로 놓지 않는다
var _handing := false
## 쿠폰 보상을 보러 우편함 열기 (로비가 new() 에 넘긴다 — 우편함 창이 설정 위에 열리고, 닫으면 쿠폰 탭으로 돌아온다)
var _open_mail: Callable


func _init(open_mail := Callable()) -> void:
	super()
	_open_mail = open_mail


func _ready() -> void:
	step_most = 68.0
	row = 5
	token = 88.0
	_bind(T.t("settings.title"), IDS)
	_tabs.assign(marks.values())
	_tabs[Page.COUPON].visible = Coupon.available()
	close_button.pressed.connect(close_sheet)
	_desk = Paper.plate(load(DESK_ART) as Texture2D)
	_edition = Kit.line(version_text(), 16, Kit.FAINT)
	_edition.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage.add_child(_desk)
	_stage.add_child(_edition)
	scroll.follow_focus = true
	scroll.add_child(_content)
	var steps: Array[Callable] = []
	for idx: int in IDS.size():
		steps.append(_build_page.bind(idx))
	steps.append(_finish)
	Slices.build(steps)


func _build_page(idx: int) -> void:
	_box = Kit.column(14, _content)
	_pages.append(_box)
	match idx:
		Page.GAME: _build_game()
		Page.SOUND: _bands.append(Rows.sound(self, _box, _pair))
		Page.PROFILE: _build_profile()
		Page.COUPON:
			coupon = Coupon.new()
			coupon.redeemed.connect(progress_changed.emit)
			coupon.host = self
			coupon.mail_requested.connect(_on_coupon_mail)
			_box.add_child(coupon)
			set_meta("reward_end", coupon.letterbox)
			_bands.append(coupon.band)
		Page.HELP: Slices.build([_build_help, _build_words])


func _finish() -> void:
	for edit: LineEdit in [nickname_edit, coupon.code_edit]:
		edit.focus_entered.connect(func() -> void: set_process(DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD)))
		edit.focus_exited.connect(_end_entry)
	set_process(false)
	refresh_perks()
	_build_confirmation(_pages[Page.PROFILE])
	visibility_changed.connect(_visibility)
	if visible:
		_visibility()


## 글칸을 쓰는 동안만: 폰의 글자판이 올라온 만큼 책을 밀어 올린다
func _process(_delta: float) -> void:
	raise_over(coupon.code_edit if coupon.code_edit.has_focus() else nickname_edit, TypeLine.keyboard(self))


func _end_entry() -> void:
	set_process(false)
	raise_over(null, 0.0)


func _caption(id: String) -> String:
	return T.t(TAB_KEYS[IDS.find(id)])


func _subtitle(id: String) -> String:
	return T.t("settings.%s.sub" % id)


func _picture(id: String) -> Texture2D:
	return Opt.MARKS[SYMBOLS[IDS.find(id)]]


## 새 장이 열린 가이드북이 이 장 안에 있다
func _adorn(b: Button, id: String) -> void:
	if id == "game" and not Guide.new_chapters().is_empty():
		Kit.dot(b, Vector2(b.size.x - 14.0, 14.0))


func turn_to(to: String) -> void:
	_select(IDS.find(to))


## 왼쪽 장의 차례 아래: 작업대의 음악 상자와 게임 버전
func _furnish(rest: Rect2) -> void:
	var side := minf(minf(rest.size.x + 24.0, rest.size.y - 44.0), DESK)
	_desk.visible = side > 120.0
	_edition.visible = _desk.visible
	if _desk.visible:
		_put(_desk, Rect2(rest.get_center().x - side * 0.5, rest.end.y - side - 30.0, side, side))
		_put(_edition, Rect2(rest.position.x, rest.end.y - 28.0, rest.size.x, 24))


## 장은 한 번 지어 두고 놓는 모양만 바꾼다 (쓰던 이름 · 코드가 화면을 돌려도 남는다)
func _lay_leaf() -> void:
	chapter = IDS[_page]
	_announce()
	_content.custom_minimum_size.x = _seat.size.x - Kit.Album.BAR - 6.0
	for half: BoxContainer in _halves:
		half.vertical = not _wide
		half.add_theme_constant_override("separation", GUTTER if _wide else 14)
	for band: Control in _bands:
		Paper.fit_band(band, _wide)
	for grid: GridContainer in _grids:
		grid.columns = (grid.get_meta("across") as Vector2i)[0 if _wide else 1]


## 두 묶음을 나란히 (세로에서는 위아래로)
func _pair(parent: Control) -> Array[VBoxContainer]:
	var half := BoxContainer.new()
	parent.add_child(half)
	_halves.append(half)
	var out: Array[VBoxContainer] = []
	for i: int in 2:
		var side := Kit.column(12, half)
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side.size_flags_stretch_ratio = 1.0
		out.append(side)
	return out


## across = 한 줄에 놓는 칸 수 (가로, 세로)
func _grid(parent: Control, across := Vector2i(4, 2)) -> GridContainer:
	var grid := GridContainer.new()
	grid.set_meta("across", across)
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	parent.add_child(grid)
	_grids.append(grid)
	return grid


func _visibility() -> void:
	if visible:
		Kit.Album.BookArt.tex(Kit.Album.BookArt.BOOK)
		Sfx.play("paper_open")
		_cancel_confirmation()
		if full != null:
			full.set_on(ScreenMode.filled())
		_page = Page.GAME
		_fit()
		_show_page(Page.GAME)
	else:
		_fold_choices()
		if not _handing:
			WidePage.release_book()
		_request += 1
		_confirmed = Callable()
		_confirm.hide()
		coupon.clear_code()
		nickname_edit.release_focus()
		_dirty = false


func _on_coupon_mail() -> void:
	if _open_mail.is_valid():
		_open_mail.call()


func open_nickname() -> void:
	show()
	_select(Page.PROFILE)


## 펴 둔 드롭박스를 접는다. 접은 것이 있으면 true
func _fold_choices() -> bool:
	var any := false
	for pick: Control in choices.values():
		any = any or pick.visible
		pick.call("fold")
	return any


func close_sheet() -> void:
	if _waiting or coupon.is_waiting() or _fold_choices():
		return
	if _confirm.visible:
		_cancel_confirmation()
	elif _dirty:
		_ask("settings.discard", "settings.discard_ok", hide)
	else:
		hide()


func _select(idx: int) -> void:
	if _waiting or coupon.is_waiting() or _confirm.visible or idx == _page:
		return
	if _dirty:
		_ask("settings.discard", "settings.discard_ok", _turn_page.bind(idx))
	else:
		_turn_page(idx)


func _turn_page(idx: int) -> void:
	Sfx.play("page_turn")
	_show_page(idx)
	_slide_in()


func _show_page(idx: int) -> void:
	_page = idx
	refresh_perks()
	_request += 1
	for i: int in _pages.size():
		_pages[i].visible = i == idx
	_dirty = false
	_lay_leaf()
	if idx == Page.GAME:
		_tell_guide()
	if idx == Page.PROFILE:
		_avatar.texture = Portrait.avatar(Profile.selected_class())
		_restore_name()
		_tell_records()
		refresh_session()
	elif idx == Page.COUPON:
		coupon.refresh()
		coupon.play_highlight()


func _group(key: String, parent: Control = null) -> VBoxContainer:
	return Paper.group(parent if parent != null else _box, key)


## 가이드북을 펴는 띠: 설정을 열면 맨 먼저 보인다. 삽화까지 통째로 눌린다
func _build_book() -> void:
	var words := Paper.band(_box, load(GUIDE_ART) as Texture2D)
	_bands.append(words)
	var open := Paper.press(T.t("guidebook.read"), Paper.Tone.NAVY, 56, 210)
	open.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book_note = Paper.lead(words, T.t("guidebook.name"), T.t("guide.open_note"), open)
	book = Button.new()
	book.accessibility_name = T.t("guide.open")
	book.focus_mode = Control.FOCUS_NONE
	book.set_meta(ClickFx.KEEP_SCALE, true)
	ClickFx.sounds(book, "page_turn")
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		book.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var band: Control = words.get_meta("band")
	for state: Signal in [book.mouse_entered, book.mouse_exited, book.button_down, book.button_up]:
		state.connect(func() -> void: band.modulate = Color(0.93, 0.93, 0.93) if book.button_pressed else Color(1.05, 1.05, 1.05) if book.is_hovered() else Color.WHITE)
	book.pressed.connect(func() -> void:
		_handing = true
		close_sheet()
		_handing = false
		if not visible:
			book_requested.emit())
	band.add_sibling(book)
	(_box as Container).sort_children.connect(_cover.bind(book, band))


## 띠를 덮는 투명한 단추 (띠는 줄 상자라 단추를 품으면 옆 칸이 된다). 줄이 다시 놓일 때마다 단추도 제 줄로 밀려나므로 그때마다 덮는다
static func _cover(over: Control, under: Control) -> void:
	over.position = under.position
	over.size = under.size


## 새 장이 열렸으면 무엇이 열렸는지, 아니면 책에 든 것
func _tell_guide() -> void:
	var fresh := Guide.new_chapters()
	_book_note.text = Guide.keep(T.t("guide.open_note") if fresh.is_empty() else T.t("guidebook.fresh", [" · ".join(fresh.map(GuideBook.title_of))]))
	_book_note.add_theme_color_override("font_color", Kit.FAINT if fresh.is_empty() else Kit.RED)


func _build_game() -> void:
	_build_book()
	var sides := _pair(_box)
	Rows.game(self, sides)
	_speed_row = Paper.row(battle_box, "battle_speed_x2", Opt.Mark.SPEED)
	_speed = Paper.add_switch(_speed_row, "battle_speed_x2")
	_speed.toggled.connect(func(_value: bool) -> void: refresh_perks())
	if DevReload.enabled:
		var dev := Paper.toggle(_group("settings.dev", sides[1]), "dev_mode", Opt.Mark.TOOLS)
		dev.toggled.connect(func(_value: bool) -> void: progress_changed.emit())


func _style_identity(member: bool) -> void:
	var art := VipPass.BADGE if member else VipPass.STANDARD
	if _ring.texture == art:
		return
	_ring.texture = art
	_face_mask.position = Vector2(9, 5 if member else 9)
	_crest_margin.visible = member
	_identity.add_theme_constant_override("separation", 26 if member else 16)
	if member:
		_details.add_theme_constant_override("separation", -3)
	else:
		_details.remove_theme_constant_override("separation")
	_name_label.add_theme_font_size_override("font_size", 27 if member else 31)
	_session.add_theme_font_size_override("font_size", 19 if member else 21)
	_name_label.add_theme_color_override("font_color", Color("fff5cc") if member else Kit.INK)
	_session.add_theme_color_override("font_color", Color("a4dfef") if member else Kit.FAINT)
	_stars.add_theme_color_override("font_color", UiTheme.GOLD if member else Kit.RED)


func refresh_perks() -> void:
	var member := VipPass.member()
	_style_identity(member)
	var enabled := Profile.has_perk("speed_x2")
	var fast := bool(Profile.setting("battle_speed_x2"))
	_speed_row.visible = enabled
	_speed.on = fast
	if _vip == null and member:
		_vip = VipPass.new()
		Opt.decorate(_vip.speed)
		_vip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_vip.speed.toggled.connect(_speed.set_on)
		_profile_body.add_child(_vip)
		_profile_body.move_child(_vip,0)
	if _vip != null:
		_vip.refresh(enabled,fast)


func _build_help() -> void:
	var words := Paper.band(_box, load(WORLD_ART) as Texture2D)
	_bands.append(words)
	if Backend.live != null:
		var news := Paper.press(T.t("news.title"), Paper.Tone.NAVY)
		news.pressed.connect(func() -> void:
			close_sheet()
			news_requested.emit())
		words.add_child(news)
	if Community.invite() != "":
		var talk := Paper.press(T.t("community.discord"), Paper.Tone.NAVY)
		talk.pressed.connect(Community.visit.bind(Community.invite))
		words.add_child(talk)
	var home := Paper.press(T.t("community.site"))
	home.pressed.connect(Community.visit.bind(Community.site))
	words.add_child(home)


func _build_words() -> void:
	var langs := _grid(_group("settings.language"))
	for code: String in GameDB.locales():
		var pick := Paper.pick(T.t("lang." + code), code == Profile.language())
		(pick.get_meta("word") as Label).add_theme_font_override("font", UiTheme.font_for(code))
		pick.pressed.connect(_set_language.bind(code))
		langs.add_child(pick)
	Rows.support(self, _grid(_group("settings.support"), Vector2i(2, 2)))
	var legal := _group("settings.legal")
	var links := _grid(legal)
	for page: String in Legal.PAGES:
		var link := Paper.press(T.t("legal." + page))
		link.pressed.connect(Legal.open.bind(page))
		links.add_child(link)
	var licenses := Paper.press(T.t("legal.licenses"))
	licenses.pressed.connect(func() -> void: LicenseSheet.open(self))
	links.add_child(licenses)
	legal.add_child(Kit.space(10))
	legal.add_child(Kit.text(Legal.business_line(), 17, Kit.FAINT, HORIZONTAL_ALIGNMENT_CENTER))
	legal.add_child(Kit.text(version_text(), 17, Kit.FAINT, HORIZONTAL_ALIGNMENT_CENTER))


static func version_text() -> String:
	return T.t("settings.version", [str(ProjectSettings.get_setting_with_override("application/config/version"))])


func _set_language(code: String) -> void:
	if code == Profile.language() or Router.busy:
		return
	Profile.set_setting("language", code)
	language_changed.emit()


func _build_profile() -> void:
	var words := Paper.band(_box, load(ACCOUNT_ART) as Texture2D)
	_bands.append(words)
	_identity = Kit.row(16, words)
	_identity.custom_minimum_size.y = 104
	var portrait := Control.new()
	portrait.custom_minimum_size = Vector2(96, 96)
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_identity.add_child(portrait)
	_face_mask = Panel.new()
	_face_mask.add_theme_stylebox_override("panel", UiTheme.box(Color.WHITE, Color.TRANSPARENT, 0, 0, 48))
	_face_mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	portrait.add_child(_face_mask)
	_face_mask.size = Vector2(78, 78)
	_avatar = Kit.picture(null, 78)
	_face_mask.add_child(_avatar)
	_avatar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ring = VipPass.Nameplate.new()
	ShopSkin.place(portrait, _ring, -10, -10, 106, 106, Rect2())
	_identity.resized.connect(func() -> void: _ring.offset_right = _identity.size.x + 6)
	_details = Kit.column(4, _identity)
	_details.alignment = BoxContainer.ALIGNMENT_CENTER
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label = Kit.line("", 31)
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.clip_text = true
	_details.add_child(_name_label)
	_session = Kit.line("", 21, Kit.FAINT)
	_details.add_child(_session)
	_stars = Kit.line("", 25, Kit.RED)
	_identity.add_child(_stars)
	_crest_margin = Control.new()
	_crest_margin.custom_minimum_size.x = 14
	_identity.add_child(_crest_margin)
	_profile_body = Kit.column(14, _box)
	_box = _profile_body
	var sides := _pair(_box)
	_build_name(_group("settings.nickname", sides[0]))
	_build_session(_group("settings.session", sides[1]))
	Paper.toggle(_group("settings.care", sides[1]), "ask_gems", Opt.Mark.GEM)
	var records := _group("settings.records")
	records.add_child(Kit.space(4))
	_records = _grid(records, Vector2i(5, 3))
	_restore_name()


func _build_name(editor: VBoxContainer) -> void:
	editor.add_theme_constant_override("separation", 10)
	var line := Kit.row(10, editor)
	nickname_edit = TypeLine.new()
	nickname_edit.max_length = Profile.NICKNAME_MAX
	nickname_edit.placeholder_text = T.t("profile.default_name")
	nickname_edit.accessibility_name = T.t("settings.nickname")
	nickname_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Paper.input(nickname_edit)
	nickname_edit.typed.connect(_edited)
	nickname_edit.text_submitted.connect(func(_t: String) -> void: save_nickname())
	line.add_child(nickname_edit)
	_count = Kit.line("", 20, Kit.FAINT)
	_count.custom_minimum_size.x = 48
	line.add_child(_count)
	var acts := Kit.row(10, editor)
	_undo = Paper.press(T.t("settings.revert"))
	_undo.pressed.connect(_restore_name)
	acts.add_child(_undo)
	_save = Paper.press(T.t("settings.nickname_save"), Paper.Tone.NAVY)
	_save.pressed.connect(save_nickname)
	acts.add_child(_save)
	editor.add_child(Kit.text(T.t("settings.name_hint", [T.t("profile.default_name")]), 18, Kit.FAINT))


## 지금까지의 기록: 별 · 용사 · 무기 · 찾아낸 조합 · 무한 모드
func _tell_records() -> void:
	for tile: Node in _records.get_children():
		_records.remove_child(tile)
		tile.queue_free()
	var have := func(pool: String) -> String: return "%d / %d" % [Guide.items(pool).filter(func(id: String) -> bool: return Profile.has(pool, id)).size(), Guide.items(pool).size()]
	var found := GameDB.part_sets.filter(func(recipe: Dictionary) -> bool: return Profile.recipe_known(str(recipe.id))).size()
	var best := Profile.endless_best_sec()
	for line: Array in [["stars", "res://art/story/star_on.png", "%d / %d" % [Profile.total_stars(), GameDB.stage_ids().size() * 3]],
			["heroes", "res://art/ui/icons/character.png", have.call("character")], ["weapons", "res://art/ui/icons/weapon.png", have.call("weapon")],
			["recipes", "res://art/ui/icons/tower.png", "%d / %d" % [found, GameDB.part_sets.size()]],
			["endless", "res://art/ui/shortcuts/endless.png", T.clock(best) if best > 0.0 else "–"]]:
		var tile := Kit.plate(Vector2(10, 7), Color("b08a45"), 0.13)
		_records.add_child(tile)
		var row_of := Kit.row(9, tile)
		row_of.add_child(Kit.art(str(line[1]), 46))
		var words := Kit.column(-2, row_of)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var title := Kit.line(T.t("settings.record.%s" % line[0]), 17, Kit.FAINT)
		title.clip_text = true
		words.add_child(title)
		ShopSkin.fit(title, 17, 11)
		words.add_child(Kit.line(str(line[2]), 22, Kit.INK))


func _build_session(session: VBoxContainer) -> void:
	session.add_theme_constant_override("separation", 10)
	_detail = Kit.text("", 20)
	_detail.custom_minimum_size.y = FIELD_NOTE
	session.add_child(_detail)
	_retry = Paper.press(T.t("invite.retry"))
	_retry.pressed.connect(refresh_session)
	session.add_child(_retry)
	if Backend.is_online():
		_manage = Paper.press(T.t("settings.account_manage"), Paper.Tone.NAVY)
		_manage.pressed.connect(_open_account)
		session.add_child(_manage)
	if StoreDoor.on():
		var again := Paper.press(T.t("shop.restore"), Paper.Tone.NAVY)
		again.pressed.connect(_restore_purchases.bind(again))
		session.add_child(again)
	_danger = Paper.press(T.t("settings.delete_account") if Backend.is_online() else T.t("settings.reset"), Paper.Tone.DANGER)
	_danger.pressed.connect(_ask_danger)
	session.add_child(_danger)


## 산 것 복원 (App Store 심사 필수): 새 폰 · 새 계정에서 한 번만 사는 것을 되살린다
func _restore_purchases(button: Button) -> void:
	button.disabled = true
	Backend.restore_purchases(func(r: Dictionary) -> void:
		if is_instance_valid(button):
			button.disabled = false
		var error := str(r.get("error", ""))
		var known := { Backend.ERR_STORE: "shop.store_soon", "pay_cancelled": "shop.pay_cancelled", "pay_failed": "shop.pay_failed" }
		var words := T.t("shop.restore_none")
		if error != "":
			words = T.t(known[error]) if known.has(error) else NetText.error(error)
		elif int(r.get("count", 0)) > 0:
			words = T.t("shop.restore_done", [int(r["count"])])
			refresh_perks()
			progress_changed.emit()
		notice_requested.emit(words))


func _open_account() -> void:
	if not _dirty and not _waiting:
		_request += 1
		account_requested.emit()


func refresh_session() -> void:
	if not visible or _page != Page.PROFILE:
		return
	_session.show()
	_retry.hide()
	if not Backend.is_online():
		_session_ready = true
		_session.text = T.t("settings.local")
		_detail.text = T.t("settings.local_note")
		return
	_request += 1
	var ticket := _request
	_session_ready = false
	_session.text = T.t("mail.loading")
	_detail.text = ""
	_danger.disabled = true
	Backend.account_info(func(result: Dictionary) -> void:
		if ticket != _request:
			return
		var account: Dictionary = result.get("account", {})
		if not result.get("ok", false) or account.is_empty():
			_session.hide()
			_detail.text = T.t("account.offline")
			_retry.show()
			return
		_session_ready = true
		_session.text = T.t("settings.guest") if account.get("guest", true) else T.t("account.linked_tag")
		_detail.text = AccountSheet.summary(account)
		_danger.disabled = _dirty or _waiting)


func _restore_name() -> void:
	nickname_edit.settle()
	_dirty = false
	refresh_nickname()


func refresh_nickname() -> void:
	_name_label.text = Profile.nickname()
	_stars.text = T.t("account.summary.stars", [Profile.total_stars()])
	if not _dirty and not nickname_edit.has_focus():
		nickname_edit.text = str(Profile.data.get("nickname", ""))
	_edited(nickname_edit.text)


func _edited(value: String) -> void:
	_dirty = value.strip_edges() != str(Profile.data.get("nickname", ""))
	_count.text = "%d/%d" % [mini(value.length(), Profile.NICKNAME_MAX), Profile.NICKNAME_MAX]
	_save.disabled = _waiting or not _dirty
	_undo.disabled = _save.disabled
	if _manage != null:
		_manage.disabled = _dirty or _waiting
	_danger.disabled = _waiting or _dirty or (Backend.is_online() and not _session_ready)


func _lock(on: bool) -> void:
	_waiting = on
	nickname_edit.editable = not on
	close_button.disabled = on
	_cancel.disabled = on
	_accept.disabled = on
	for tab: Button in _tabs:
		tab.disabled = on
	_edited(nickname_edit.text)


func save_nickname() -> void:
	var wanted := nickname_edit.settle().strip_edges().left(Profile.NICKNAME_MAX)
	if _waiting or wanted == str(Profile.data.get("nickname", "")):
		return
	if NicknameRules.banned(wanted):
		_show_error(Backend.ERR_NICKNAME_BANNED)
		return
	_lock(true)
	Backend.set_nickname(wanted, func(result: Dictionary) -> void:
		_lock(false)
		if not bool(result["ok"]):
			_show_error(str(result.get("error", "")))
			return
		_restore_name()
		progress_changed.emit()
		notice_requested.emit(T.t("settings.nickname_saved")))


func _show_error(code: String) -> void:
	notice_requested.emit(T.t("settings.save_error") if code == "save_failed" else NetText.error(code))


func _build_confirmation(content: VBoxContainer) -> void:
	_confirm = Kit.column(22, content)
	_confirm.custom_minimum_size.y = 338
	_confirm.alignment = BoxContainer.ALIGNMENT_CENTER
	var emblem := Kit.picture(Opt.MARKS[Opt.Mark.STONE], 84)
	emblem.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_confirm.add_child(emblem)
	_warning = Kit.text("", 24, Kit.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_confirm.add_child(_warning)
	var actions := Kit.row(14, _confirm)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	_cancel = Paper.press(T.t("account.cancel"), Paper.Tone.QUIET, 60, 282)
	_cancel.pressed.connect(_cancel_confirmation)
	actions.add_child(_cancel)
	_accept = Paper.press("", Paper.Tone.DANGER, 60, 282)
	_accept.pressed.connect(_accept_confirmation)
	actions.add_child(_accept)
	_confirm.hide()


func _ask_danger() -> void:
	if _dirty or _waiting or _danger.disabled:
		return
	if Backend.is_online():
		_ask("settings.delete_warn", "settings.delete_account", _erase_account)
	else:
		_ask("settings.reset_warn", "settings.reset", _reset_story)


func _ask(message: String, action: String, callback: Callable) -> void:
	nickname_edit.release_focus()
	_warning.text = Guide.keep(T.t(message))
	_accept.text = T.t(action)
	_confirmed = callback
	_profile_body.hide()
	for tab: Button in _tabs:
		tab.disabled = true
	_confirm.show()
	scroll.scroll_vertical = 0


func _cancel_confirmation() -> void:
	_confirmed = Callable()
	_confirm.hide()
	_profile_body.show()
	for tab: Button in _tabs:
		tab.disabled = false
	scroll.scroll_vertical = 0


func _accept_confirmation() -> void:
	if _waiting or not _confirmed.is_valid():
		return
	var callback := _confirmed
	_cancel_confirmation()
	callback.call()


func _erase_account() -> void:
	if not Backend.is_online():
		return
	_lock(true)
	Backend.delete_account(func(result: Dictionary) -> void:
		_lock(false)
		if not bool(result["ok"]):
			_show_error(str(result.get("error", "")))
			return
		Router.goto(Routes.LOBBY, { "notice": T.t("settings.delete_done") }))


func _reset_story() -> void:
	if Backend.is_online():
		return
	Profile.reset_story()
	hide()
	progress_changed.emit()
	notice_requested.emit(T.t("settings.reset_done"))
