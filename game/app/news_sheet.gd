## 「새 소식」 창 (로비, http 모드): 새 버전 · 점검 예고 · 공지와 바뀐 점. 아직 못 본 소식이 있으면 한가할 때 한 번 저절로 뜨고, 설정 → 언어 · 지원에서 다시 연다.
## 받아 둔 데이터 패치(LiveFeed.patch)를 갈아 끼우는 것도 여기서: 열린 창 · 연출이 없을 때 표를 바꾸고 로비를 다시 연다 (전투 중에는 하지 않는다).
class_name NewsSheet
extends ColorRect

const Opt := preload("res://game/ui/option_skin.gd")
const BUTTON_HEIGHT := 78.0
const LIST_HEIGHT := 620.0
const DAY := 86400

var feed: LiveFeed
var close_button: Button
var update_button: Button
## 디스코드를 열기 전에는 null
var discord_button: Button
var list: VBoxContainer
var _lobby: Lobby
var _calm_t := 0.0
## 점검까지 남은 분 중 이미 알린 가장 작은 것
var _warned := 1 << 30


static func attach(lobby: Lobby) -> NewsSheet:
	if Backend.live == null:
		return null
	var sheet := NewsSheet.new()
	sheet.feed = Backend.live
	sheet._lobby = lobby
	sheet.hide()
	sheet.z_index = Lobby.OVERLAY_Z
	lobby.add_child(sheet)
	return sheet


func _ready() -> void:
	var outer := Opt.mount(self, "settings", T.t("news.title"))
	list = Opt.scroll(outer, LIST_HEIGHT)
	list.add_theme_constant_override("separation", 14)
	close_button = Opt.action(T.t("news.ok"), BUTTON_HEIGHT, true)
	close_button.pressed.connect(func() -> void:
		Sfx.play("click")
		hide())
	discord_button = Community.button(BUTTON_HEIGHT)
	if discord_button != null:
		outer.add_child(discord_button)
	outer.add_child(close_button)
	_lobby._settings.news_requested.connect(open)
	feed.changed.connect(func() -> void:
		if visible:
			_fill())
	LivePatch.settled()


## 닫을 것이 있었나 (뒤로 가기)
func close() -> bool:
	var was := visible
	hide()
	return was


func open() -> void:
	_fill()
	show()
	Profile.set_setting("news_seen", maxi(int(Profile.setting("news_seen")), _latest_id()))
	Profile.set_setting("news_shut", int((feed.news["maintenance"] as Dictionary).get("from", 0)))
	if feed.news["latest"] != "":
		Profile.set_setting("news_update", _update_mark())


## 저절로 띄울 소식이 있나: 못 본 공지 (popup) · 새 점검 예고 · 새 버전 (버전마다 하루에 한 번)
func fresh() -> bool:
	var seen := int(Profile.setting("news_seen"))
	for notice: Dictionary in feed.news["notices"]:
		if bool(notice.get("popup", false)) and int(notice.get("id", 0)) > seen:
			return true
	var from := int((feed.news["maintenance"] as Dictionary).get("from", 0))
	if from > feed.now() and from != int(Profile.setting("news_shut")):
		return true
	return feed.news["latest"] != "" and str(Profile.setting("news_update")) != _update_mark()


func _latest_id() -> int:
	var top := 0
	for notice: Dictionary in feed.news["notices"]:
		top = maxi(top, int(notice.get("id", 0)))
	return top


func _update_mark() -> String:
	return "%s|%d" % [feed.news["latest"], floori(float(feed.now()) / DAY)]


## 로비가 한가한가: 창 · 연출 · 알림 · 전환이 없고 문이 열려 있다
func _idle() -> bool:
	return not (visible or Router.busy or Backend.busy() or not Backend.gate.is_empty() or _lobby.consent.visible or _lobby.overlay_open()
			or _lobby._notice_t > 0.0 or _lobby._battle_page.stage_map.is_celebrating() or _lobby._gacha_page.reveal.is_playing())


func _process(delta: float) -> void:
	_warn()
	_calm_t = _calm_t + delta if _idle() else 0.0
	if _calm_t < float(GameDB.bal("live.idle_sec", 1.0)):
		return
	if not feed.patch.is_empty() and (feed.urgent or _lobby.current_tab() == Lobby.HOME_TAB):
		_swap()
	elif _lobby.current_tab() == Lobby.HOME_TAB and fresh():
		open()


## 표를 갈아 끼우고 지금 보던 탭으로 로비를 다시 연다
func _swap() -> void:
	set_process(false)
	var ok := feed.apply()
	Router.goto(Routes.LOBBY, { "tab": _lobby.current_tab(), "notice": T.t("live.applied") if ok else "" })


## 점검이 다가오면 남은 시간을 몇 번 알린다 (balance live.warn_min)
func _warn() -> void:
	var from := int((feed.news["maintenance"] as Dictionary).get("from", 0))
	var left := from - feed.now()
	if from == 0 or left <= 0:
		return
	var mark := 1 << 30
	for minutes: Variant in GameDB.bal("live.warn_min", []):
		if left <= int(minutes) * 60:
			mark = mini(mark, int(minutes))
	if mark < _warned:
		_warned = mark
		_lobby.show_notice(T.t("live.soon", [ceili(left / 60.0)]))


func _fill() -> void:
	for old: Node in list.get_children():
		list.remove_child(old)
		old.queue_free()
	update_button = null
	var bias := int(Time.get_time_zone_from_system()["bias"])
	var shut: Dictionary = feed.news["maintenance"]
	if int(shut.get("from", 0)) > feed.now():
		var when := GateSheet.clock(int(shut["from"]), feed.now(), bias)
		var until := GateSheet.clock(int(shut["until"]), feed.now(), bias)
		_card(Opt.Mark.TOOLS, T.t("news.shut.title"), T.t("news.shut.body", [when + (" ~ " + until if until != "" else "")]), "")
	if feed.news["latest"] != "" or feed.needs_app:
		var card := _card(Opt.Mark.PLAY, T.t("gate.update.title"), T.t("gate.update.body"), str(feed.news["latest"]))
		update_button = Opt.action(T.t("gate.update.go"), BUTTON_HEIGHT, true)
		update_button.pressed.connect(func() -> void:
			Sfx.play("click")
			OS.shell_open(GateSheet.update_url()))
		card.add_child(update_button)
	for notice: Dictionary in feed.news["notices"]:
		var at := Time.get_datetime_dict_from_unix_time(HttpBackend.unix_of(str(notice.get("at", ""))) + bias * 60)
		_card(Opt.Mark.TOOLS if str(notice.get("kind", "")) == "update" else Opt.Mark.STONE, MailSheet.render(notice.get("title")), MailSheet.render(notice.get("body")), "%d/%d" % [at["month"], at["day"]])
	if list.get_child_count() == 0:
		var none := Opt.ink(T.t("news.empty"), 25)
		none.custom_minimum_size.y = 220
		none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list.add_child(none)


func _card(mark: int, title: String, body: String, tag: String) -> VBoxContainer:
	var plate := Opt.Plate.new(20)
	list.add_child(plate)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	plate.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	box.add_child(head)
	head.add_child(Opt.icon(mark, 48))
	var name_label := Opt.ink(title, 27, true)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	if tag != "":
		head.add_child(Opt.ink(tag, 21))
	var lines := UiTheme.label(Guide.keep(body), 24, Opt.IVORY)
	lines.add_theme_constant_override("outline_size", 0)
	lines.add_theme_constant_override("line_spacing", 6)
	lines.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lines.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(lines)
	return box
