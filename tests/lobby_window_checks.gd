## 로비 창(설정 · 랭킹 · 미션 · 우편 · 초대 …)의 공통 틀 (game/ui/side_skin.gd · docs/DESIGN.md 「로비 창」): 설정의 네 탭은 창 크기 · 탭 크기 · 글자 크기가 같은지,
## 가로에서는 창이 커지고 세로로 돌아오면 제자리인지, 옆 금장식의 줄기가 테의 선 위에 있는지.
## 일일 미션 · 이벤트는 가로에서 두 칸 (game/ui/window_halves.gd): 스크롤 없이 한눈에 · 탭을 바꿔도 같은 크기 · 돌리는 중에 받아도 그대로.
extends RefCounted

const Settings := preload("res://game/app/settings_sheet.gd")
const Rails := preload("res://game/ui/gilt_rails.gd")
const SideSkin := preload("res://game/ui/side_skin.gd")
const PORTRAIT := Vector2i(720, 1280)
const SHAPES: Array[Vector2i] = [PORTRAIT, Vector2i(720, 960), Vector2i(2276, 1280), Vector2i(2844, 1280), Vector2i(1536, 1280)]

var _view := SubViewport.new()


func run(check: Callable, root: Node) -> void:
	root.add_child(_view)
	var before := Profile.language()
	for code: String in GameDB.locales():
		Profile.set_setting("language", code)
		await _settings(check, code)
	Profile.set_setting("language", before)
	await _others(check)
	_ornament(check)
	await _halves(check)
	_view.queue_free()


func _turn(shape: Vector2i) -> void:
	_view.size = shape
	for i: int in 4:
		await _view.get_tree().process_frame


func _settings(check: Callable, code: String) -> void:
	await _turn(PORTRAIT)
	var sheet := Settings.new()
	_view.add_child(sheet)
	var first := Rect2()
	for shape: Vector2i in SHAPES:
		await _turn(shape)
		sheet._fit()
		var seats := {}
		var past := []
		for idx: int in sheet._tabs.size():
			sheet._show_page(idx)
			for i: int in 3:
				await _view.get_tree().process_frame
			seats[sheet._book.get_global_rect()] = true
			if sheet._content.size.x > sheet.scroll.size.x + 1.0:
				past.append(idx)
		var widths := sheet._tabs.map(func(tab: Button) -> int: return roundi(tab.size.x))
		if shape == PORTRAIT:
			first = seats.keys()[0]
		var page: Rect2 = sheet.scroll.get_global_rect()
		check.call(seats.size() == 1 and Rect2(Vector2.ZERO, shape).encloses(page), "로비 창 %s %s: 설정 책의 네 장이 같은 자리 · 내용은 화면 안 %s %s" % [code, shape, seats.keys(), page])
		check.call(past.is_empty(), "로비 창 %s %s: 어느 장도 책 밖으로 넓어지지 않는다 %s" % [code, shape, past])
		check.call(widths.max() - widths.min() <= 1, "로비 창 %s %s: 차례 네 칸의 폭이 같음 %s" % [code, shape, widths])
	await _turn(PORTRAIT)
	sheet._fit()
	check.call(sheet._book.get_global_rect().is_equal_approx(first), "로비 창 %s: 가로로 돌렸다 와도 세로 책은 제자리" % code)
	sheet.queue_free()


func _others(check: Callable) -> void:
	for name: String in ["ranking", "daily", "mail", "invite", "event", "attendance", "boss"]:
		await _turn(PORTRAIT)
		var sheet: ColorRect = load("res://game/app/%s_sheet.gd" % name).new()
		_view.add_child(sheet)
		var frame: Control = sheet.get_meta("side_frame")
		await _turn(PORTRAIT)
		var small := frame.get_global_transform().get_scale().x
		var tall := frame.get_global_rect().end.y <= PORTRAIT.y
		await _turn(Vector2i(720, 960))
		for i: int in 6:
			await _view.get_tree().process_frame
		var low := frame.get_global_rect()
		check.call(low.position.y >= 0.0 and low.end.y <= 960.0, "로비 창 %s: 화면이 낮아지면 창도 따라 낮아짐 %s" % [name, low])
		await _turn(Vector2i(2276, 1280))
		var window := frame.get_global_rect()
		check.call(is_equal_approx(small, 1.0) and tall and frame.get_global_transform().get_scale().x > 1.2
				and window.position.y >= 0.0 and window.end.y <= 1280.0 and absf(window.get_center().x - 1138.0) < 2.0,
				"로비 창 %s: 가로에서는 글자까지 커지고 화면 안 가운데 %s" % [name, window])
		sheet.queue_free()


func _halves(check: Callable) -> void:
	var saved: Dictionary = Profile.data.duplicate(true)
	Gacha.date_override = "2026-12-14"
	Profile.data["daily"] = {}
	Profile.data["events"] = {}
	for code: String in GameDB.locales():
		Profile.set_setting("language", code)
		await _daily_halves(check, code)
		await _event_halves(check, code)
	Gacha.date_override = ""
	Profile.data = saved
	Profile._apply_settings()
	Profile.save_now()


func _daily_halves(check: Callable, code: String) -> void:
	Profile.data["daily"] = {}
	Profile.daily_bump("pull", 3)
	Profile.daily_bump("win", 5)
	await _turn(PORTRAIT)
	var sheet := DailySheet.new()
	_view.add_child(sheet)
	sheet.open()
	await _turn(PORTRAIT)
	var before := _places(sheet)
	for shape: Vector2i in [Vector2i(2276, 1280), Vector2i(2844, 1280), Vector2i(1536, 1280)]:
		await _turn(shape)
		var list: ScrollContainer = sheet._list.get_meta("scroll")
		var chests := sheet.chest_buttons[0].get_global_rect().merge(sheet.chest_buttons.back().get_global_rect())
		check.call(chests.end.x < list.get_global_rect().position.x and sheet.claim_all_button.get_global_rect().end.x < list.get_global_rect().position.x
				and sheet._list.size.y <= list.size.y + 1.0 and chests.size.y > chests.size.x,
				"일일 미션 가로 %s %s: 왼쪽에 쌓은 상자와 단추 · 오른쪽에 미션 전부 (스크롤 없음)" % [code, shape])
	sheet.claim("pulls")
	check.call(Profile.daily_claimed("pulls") and (sheet.buttons["pulls"] as Button).disabled, "일일 미션 가로 %s: 두 칸에서도 [받기]" % code)
	await _turn(PORTRAIT)
	var fresh := DailySheet.new()
	_view.add_child(fresh)
	fresh.open()
	await _turn(PORTRAIT)
	check.call(before.size() == _places(sheet).size() and _places(sheet) == _places(fresh), "일일 미션 %s: 세로로 돌아오면 새로 연 창과 같은 자리" % code)
	sheet.queue_free()
	fresh.queue_free()


func _event_halves(check: Callable, code: String) -> void:
	await _turn(PORTRAIT)
	var sheet := EventSheet.new()
	_view.add_child(sheet)
	sheet.open()
	var cards := EventSheet.cards()
	var tall := {}
	for height: int in [1280, 960]:
		await _turn(Vector2i(720, height))
		var shown := (sheet._body.get_meta("scroll") as Control).size.y
		check.call(shown > 300.0, "이벤트 %s: 처음 연 탭의 목록이 보임 (높이 %d 화면에서 %d)" % [code, height, shown])
	for shape: Vector2i in [PORTRAIT, Vector2i(2276, 1280), Vector2i(2844, 1280), Vector2i(1536, 1280), PORTRAIT]:
		await _turn(shape)
		var frame: Control = sheet.get_meta("side_frame")
		var sizes := {}
		var apart := true
		var whole := true
		for card: String in cards:
			sheet.select(card)
			await _turn(shape)
			sizes[frame.get_global_rect().size.round()] = true
			var list: ScrollContainer = sheet._body.get_meta("scroll")
			apart = apart and sheet._banner.get_global_rect().end.x < list.get_global_rect().position.x
			whole = whole and sheet._body.size.y <= list.size.y + 1.0 and sheet._desc.get_line_count() <= 2
			if shape == PORTRAIT:
				if tall.has(card):
					check.call(tall[card] == _places(sheet), "이벤트 %s %s: 세로로 돌아오면 제자리" % [code, card])
				tall[card] = _places(sheet)
		check.call(sizes.size() == 1, "이벤트 %s %s: 탭을 바꿔도 창이 같은 크기 %s" % [code, shape, sizes.keys()])
		if shape != PORTRAIT:
			check.call(apart and whole, "이벤트 가로 %s %s: 왼쪽 배너 · 오른쪽 내용이 스크롤 없이 한눈에" % [code, shape])
	sheet.queue_free()


## 보이는 칸들의 자리 (남은 시간 글은 초마다 달라 뺀다)
func _places(sheet: Control) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	for part: Control in sheet.find_children("*", "Control", true, false):
		if part.is_visible_in_tree() and part.get_script() == null and not part is HBoxContainer:
			var label := part as Label
			if label != null and label.text.contains(":"):
				continue
			out.append(Rect2i(part.get_global_rect()))
	return out


## 줄기가 테의 선 위에 오고(바깥으로 떨어지지 않고), 안쪽 절반은 내용에 닿지 않는다
func _ornament(check: Callable) -> void:
	var half := Rails.SIDE.get_width() * 0.5 * Rails.SCALE * SideSkin.RIM.x / Rails.SIDE_ROOM
	check.call(half <= SideSkin.RIM.x + 3.0, "로비 창: 옆 금장식이 테 안쪽 여백에 들어감 (%.1f / %.1f)" % [half, SideSkin.RIM.x])
