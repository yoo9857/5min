## 스팀판 [재화] 탭의 「보석 모으기」: 보석을 팔지 않으므로, 게임에서 보석을 주는 곳을 그림 카드로 보여 주고 그 창을 연다.
## 카드 = 출석 체크 · 일일 미션 · 지금 열린 이벤트 중 받을 보석이 남은 것. 양은 표에서 센다 (attendance · missions · event_*.csv).
extends VBoxContainer

signal opened(id: String)

const LobbyButton := preload("res://game/ui/lobby_button.gd")
const SummonSkin := preload("res://game/app/pages/summon_skin.gd")
const GAP := 12
const COLUMNS := 2
const CARD_HEIGHT := 176.0
const DAY := 86400

var cards: Dictionary[String, Card] = {}
var _ids: Array[String] = []


## 그림을 가득 채우고, 위에는 지금 상태, 아래에는 이름 · 양 · 단추
class Card extends Control:
	const INK := Color("090f20")
	const SUBJECT := Vector2(0.72, 0.45)
	var go := LobbyButton.new()
	var _art: Texture2D
	var _title := ShopSkin.text("", 30, ShopSkin.GOLD)
	var _gems := ShopSkin.text("", 27)
	var _when := ShopSkin.text("", 21, ShopSkin.MUTED)
	var _open := ShopSkin.badge("")
	var _wait := ShopSkin.badge("", false)

	func _init(art: String) -> void:
		_art = load(art) as Texture2D
		custom_minimum_size.y = CARD_HEIGHT
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		for tag: Control in [_open, _wait]:
			ShopSkin.place(self, tag, 16, 14, 16, 44, Rect2())
		_title.add_theme_constant_override("outline_size", 5)
		_title.add_theme_color_override("font_outline_color", INK)
		ShopSkin.place(self, _title, 18, -148, -18, -106, Rect2(0, 1, 1, 0))
		var purse := HBoxContainer.new()
		purse.mouse_filter = Control.MOUSE_FILTER_IGNORE
		purse.add_theme_constant_override("separation", 7)
		ShopSkin.place(self, purse, 18, -108, -18, -72, Rect2(0, 1, 1, 0))
		purse.add_child(IconView.create("gem", 34, Color.WHITE, false))
		for label: Label in [_gems, _when]:
			label.clip_text = false
			purse.add_child(label)
		ShopSkin.place(self, go, 16, -68, -16, -12, Rect2(0, 1, 1, 0))
		resized.connect(_fit)

	func tell(row: Dictionary) -> void:
		var claim: bool = row["ready"]
		_title.text = row["title"]
		_when.text = row["when"]
		_gems.text = ShopPage.grouped(int(row["gems"]))
		_open.visible = claim
		_wait.visible = not claim
		(_open.get_child(0) as Label).text = T.t("shop.earn.ready")
		(_wait.get_child(0) as Label).text = str(row["note"])
		go.display(LobbyButton.Face.DEPLOY if claim else LobbyButton.Face.ENHANCE, T.t("daily.claim" if claim else "daily.go"))
		go.accessibility_name = _title.text + " · " + go.text
		_fit()

	func _fit() -> void:
		if size.x > 0.0:
			ShopSkin.fit_now(_title, 30)
		queue_redraw()

	func _draw() -> void:
		if size.x < 120 or size.y < 100:
			return
		SummonSkin.border(self)
		var area := Rect2(Vector2.ZERO, size).grow(-6)
		var whole := _art.get_size()
		var part := area.size * minf(whole.x / area.size.x, whole.y / area.size.y)
		var from := (SUBJECT * whole - part * Vector2(0.5, 0.42)).clamp(Vector2.ZERO, whole - part)
		draw_texture_rect_region(_art, area, Rect2(from, part))
		var y := maxf(area.position.y, area.end.y - 196.0)
		for step: Array in [[y, 0.0, 0.55, 0.72], [lerpf(y, area.end.y, 0.55), 0.72, 1.0, 0.96]]:
			var low := lerpf(y, area.end.y, float(step[2]))
			draw_polygon(PackedVector2Array([Vector2(area.position.x, step[0]), Vector2(area.end.x, step[0]), Vector2(area.end.x, low), Vector2(area.position.x, low)]),
					PackedColorArray([Color(INK, step[1]), Color(INK, step[1]), Color(INK, step[3]), Color(INK, step[3])]))


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_stretch_ratio = 2.0
	add_theme_constant_override("separation", GAP)
	visibility_changed.connect(refresh)


## 보석 상품이 놓일 자리(grid)를 대신한다
static func instead(grid: Control, page: ShopPage) -> Control:
	page.earn = new()
	page.earn.opened.connect(page.earn_requested.emit)
	grid.replace_by(page.earn)
	grid.free()
	return page.earn


## 보이는 동안만 (그림도 처음 볼 때 읽는다). 로비가 보상을 받을 때마다 부른다
func refresh() -> void:
	if not is_visible_in_tree():
		return
	var rows := sources()
	var ids: Array[String] = []
	ids.assign(rows.map(func(row: Dictionary) -> String: return row["id"]))
	if ids != _ids:
		_ids = ids
		_lay(rows)
	for row: Dictionary in rows:
		cards[row["id"]].tell(row)


## 두 칸씩, 홀수면 마지막 카드가 한 줄을 다 쓴다
func _lay(rows: Array[Dictionary]) -> void:
	cards.clear()
	for old: Node in get_children():
		remove_child(old)
		old.queue_free()
	var line: HBoxContainer
	for i: int in rows.size():
		if i % COLUMNS == 0:
			line = HBoxContainer.new()
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.size_flags_vertical = Control.SIZE_EXPAND_FILL
			line.add_theme_constant_override("separation", GAP)
			add_child(line)
		var id: String = rows[i]["id"]
		var card := Card.new(rows[i]["art"])
		card.go.pressed.connect(func() -> void:
			Sfx.play("click")
			opened.emit(id))
		line.add_child(card)
		cards[id] = card


## 지금 보석을 얻을 수 있는 곳: { id, art, title, when, gems, ready, note }
static func sources() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append({ "id": "attendance", "art": "res://art/ui/social/attendance.png", "title": T.t("attendance.title"), "when": T.t("shop.earn.days", [GameDB.attendance.size()]),
			"gems": _gems(GameDB.attendance), "ready": Profile.attendance_ready(), "note": T.t("shop.earn.tomorrow") })
	var missions := GameDB.mission_ids()
	out.append({ "id": "daily", "art": "res://art/gacha/pool_character.jpg", "title": T.t("daily.title"), "when": T.t("shop.earn.daily"),
			"gems": _gems(GameDB.missions.values()) + _gems(GameDB.bal("missions.chests", [])), "ready": Profile.daily_claimable(),
			"note": T.t("shop.earn.today", [missions.filter(Profile.daily_done).size(), missions.size()]) })
	for id: String in Profile.events_open():
		var row: Dictionary = GameDB.events[id]
		var days := roundi(float(Time.get_unix_time_from_datetime_string(str(row["end"]) + "T00:00:00") - Time.get_unix_time_from_datetime_string(Gacha.today() + "T00:00:00")) / DAY)
		var left := event_gems(id, days)
		if left > 0:
			var art := str(row.get("art", ""))
			out.append({ "id": id, "art": "res://art/gacha/%s.jpg" % (art if art != "" else "free"), "title": T.t("event.%s.name" % id), "when": T.t("shop.earn.left"),
					"gems": left, "ready": Profile.event_claimable(id), "note": T.t("gacha.season.left", [days]) })
	return out


## 이벤트에서 아직 받을 수 있는 보석. 출석 이벤트는 남은 날 안에 채울 수 있는 칸까지만. days = 오늘 뒤로 남은 날 수
static func event_gems(id: String, days: int) -> int:
	if str((GameDB.events[id] as Dictionary)["kind"]) == "login":
		var from := Profile.event_login_count(id)
		return _gems((GameDB.event_login.get(id, []) as Array).slice(from, from + days + (1 if Profile.event_login_ready(id) else 0)))
	return _gems((GameDB.event_missions.get(id, []) as Array).filter(func(row: Dictionary) -> bool: return not Profile.event_mission_claimed(id, str(row["id"]))))


static func _gems(rows: Array) -> int:
	return rows.reduce(func(sum: int, row: Dictionary) -> int: return sum + int(row.get("gems", 0)), 0)
