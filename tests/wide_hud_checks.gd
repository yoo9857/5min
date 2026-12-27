## 가로 화면의 전투 HUD (docs/HUD_LAYOUT.md 「가로 화면」): 화면비마다 구역이 겹치지 않고 화면 안에 있는지, 가운데 전장이 비어 있는지,
## 누르는 칸이 충분히 큰지, 실제로 눌리는지, 창이 네 언어에서 화면에 들어오는지, 돌렸다 돌아오면 세로 배치가 그대로인지.
extends RefCounted

const Portrait := preload("res://game/ui/hud/result_portrait.gd")
const Plate := preload("res://game/ui/gilt_plate.gd")
const Frame := preload("res://game/ui/hud/hud_frame.gd")
const PORTRAIT := Vector2i(720, 1280)
const SHAPES: Array[Vector2i] = [Vector2i(2276, 1280), Vector2i(2844, 1280), Vector2i(1707, 1280), Vector2i(1536, 1280)]
## 논리 높이 1280 에서 누르는 칸의 가장 짧은 변 (폰을 눕혔을 때 4.4mm 이상)
const TOUCH := 76.0
## 언제나 비어 있어야 하는 전장 가운데 (화면 비율)
const HEART := Rect2(0.3, 0.2, 0.4, 0.52)

var _check: Callable
var _view := SubViewport.new()
var _battle: Battle
var _hud: Hud


func run(check: Callable, root: Node) -> void:
	_check = check
	_view.own_world_3d = true
	_view.size = PORTRAIT
	root.add_child(_view)
	var locale := TranslationServer.get_locale()
	await _start({ "class_id": "swordsman" })
	await _field()
	await _gates()
	await _touch()
	await _windows()
	await _supply()
	await _turn_open_window()
	await _picture()
	await _plates()
	await _live()
	await _stop()
	await _start({ "class_id": "swordsman", "mode": "boss", "stage_id": "forest_3" })
	await _raid()
	await _stop()
	TranslationServer.set_locale(locale)
	_view.queue_free()


func _start(route: Dictionary) -> void:
	_battle = (load(Routes.BATTLE) as PackedScene).instantiate() as Battle
	_battle.enter(route)
	_view.add_child(_battle)
	await _frames(3)
	_battle.set_process(false)
	_battle.set_physics_process(false)
	_hud = _battle._hud
	_hud.notices.update_warnings(INF)
	_hud.notices.banner_t = 0.0
	_hud.notices.band.hide()


func _stop() -> void:
	_view.get_tree().paused = false
	_battle.queue_free()
	await _frames(2)


func _frames(count: int) -> void:
	for i: int in count:
		await _view.get_tree().process_frame


func _turn(shape: Vector2i) -> void:
	_view.size = shape
	await _frames(4)


func _tap(at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		_view.push_input(event, true)


## 화면 위에 실제로 보이는 구역 (넓은 영역 · 숨은 안내 띠 · 빈 한 줄 설명은 뺀다)
func _zones() -> Array[Dictionary]:
	return _hud.layout_zones().filter(func(z: Dictionary) -> bool:
		if str(z["group"]) == "area" or (z["id"] == "banner" and not _hud.notices.band.visible):
			return false
		return z["id"] != "hint")


func _faults(zones: Array[Dictionary]) -> PackedStringArray:
	var out := PackedStringArray()
	var screen := Rect2(Vector2.ZERO, _view.size)
	for i: int in zones.size():
		var a: Rect2 = zones[i]["rect"]
		if not screen.encloses(a):
			out.append("%s 화면 밖" % zones[i]["id"])
		if str(zones[i]["group"]) == "action" and minf(a.size.x, a.size.y) < TOUCH:
			out.append("%s 작음 %d" % [zones[i]["id"], roundi(minf(a.size.x, a.size.y))])
		for j: int in range(i + 1, zones.size()):
			if a.grow(-1.0).intersects(zones[j]["rect"]):
				out.append("%s × %s" % [zones[i]["id"], zones[j]["id"]])
	return out


func _snapshot() -> Dictionary:
	var out := {}
	for node: Node in _hud.find_children("*", "Control", true, false):
		var ctrl := node as Control
		if ctrl.is_visible_in_tree():
			out[ctrl.get_instance_id()] = ctrl.get_global_rect()
	return out


func _moved(before: Dictionary, after: Dictionary) -> int:
	var count := absi(before.size() - after.size())
	for id: int in before:
		var a: Rect2 = before[id]
		var b: Rect2 = after.get(id, Rect2())
		if not a.position.is_equal_approx(b.position) or not a.size.is_equal_approx(b.size):
			count += 1
	return count


func _field() -> void:
	_hud._on_circle_hp(640.0, 1000.0)
	_hud.header.on_time(270.0, 300.0)
	_hud.hero.place_skill_buttons()
	for slot: int in _hud.hero.skill_buttons.size():
		_hud.set_skill(slot, "기술")
	await _frames(2)
	var before := _snapshot()
	for shape: Vector2i in SHAPES:
		await _turn(shape)
		_hud.hero.place_skill_buttons()
		for slot: int in _hud.hero.skill_buttons.size():
			_hud.set_skill(slot, "기술")
		var name := "가로 %d×%d: " % [shape.x, shape.y]
		var faults := _faults(_zones())
		_check.call(faults.is_empty(), name + "전투 HUD 구역이 화면 안에서 겹치지 않고 누를 만큼 큼 %s" % faults)
		var heart := Rect2(HEART.position * Vector2(shape), HEART.size * Vector2(shape))
		var inside := _zones().filter(func(z: Dictionary) -> bool: return heart.intersects(z["rect"])).map(func(z: Dictionary) -> String: return z["id"])
		_check.call(inside.is_empty(), name + "전장 가운데가 비어 있음 %s" % str(inside))
		var chest := _hud.build_bar.chest.get_global_rect()
		var last: Rect2 = (_hud.build_bar.basic_row.get_child(-1) as Control).get_global_rect()
		var yard := _hud.build_bar.yard.get_global_rect()
		_check.call(chest.position.x >= last.end.x - 1.0 and yard.grow(1.0).encloses(chest) and absf(yard.get_center().x - shape.x * 0.5) < shape.x * 0.02,
				name + "건설 터가 화면 가운데에, 금화 상자는 마지막 타워 옆 같은 그림 안에")
		_hud._on_boss_spawned("golem_boss")
		await _view.get_tree().create_timer(0.45).timeout
		faults = _faults(_zones())
		var boss := _hud.header.boss_row.get_global_rect()
		var stone := _hud.header.circle_row.get_global_rect()
		_check.call(faults.is_empty() and is_equal_approx(boss.position.y, stone.position.y) and is_equal_approx(boss.size.x, stone.size.x) and absf((stone.position.x + boss.end.x) * 0.5 - shape.x * 0.5) < 1.0,
				name + "보스 체력이 시계 오른쪽 날개로, 좌우 대칭 (약점 · 안내 띠 · 다음 적과도 안 겹침) %s" % faults)
		_hud.header.on_boss_hp(0.0, 100.0)
		_hud.header.tick_boss(10.0)
		_hud.notices.banner_t = 0.0
		_hud.notices.fade(0.0)
		_hud.notices.band.hide()
		_hud.toggle_minimap()
		await _frames(1)
		faults = _faults(_zones())
		_check.call(faults.is_empty(), name + "펼친 미니맵이 아무것도 덮지 않음 %s" % faults)
		_hud.toggle_minimap()
	_check.call(_hud._root.theme.default_font != _hud._theme.default_font, "가로: 키운 만큼 또렷하게 새긴 글꼴을 HUD 에만 씀")
	await _turn(PORTRAIT)
	_hud.hero.place_skill_buttons()
	for slot: int in _hud.hero.skill_buttons.size():
		_hud.set_skill(slot, "기술")
	await _frames(1)
	var moved := _moved(before, _snapshot())
	_check.call(moved == 0 and _hud._root.scale == Vector2.ONE and _hud._root.theme == _hud._theme,
			"가로 → 세로: 전투 HUD 가 원래 자리로 (달라진 칸 %d / %d)" % [moved, before.size()])
	for slot: int in _hud.hero.skill_buttons.size():
		_hud.set_skill(slot, "")


func _gates() -> void:
	for shape: Vector2i in SHAPES:
		await _turn(shape)
		_hud.notices.update_warnings(INF)
		_battle._spawner._warn({ "gate": MapLayout.GATE_ALL, "start": 4.0 }, 0.0)
		_hud.notices.update_warnings(0.0)
		await _frames(1)
		_hud.notices.update_warnings(0.0)
		var boxes: Array[Rect2] = []
		for zone: Dictionary in _zones():
			boxes.append(zone["rect"])
		var fixed := boxes.size()
		for warning: Dictionary in _hud.notices.warnings:
			var arrow: Control = warning["arrow"]
			if arrow.visible:
				boxes.append(arrow.get_global_transform() * Rect2(-Vector2.ONE * 26.0, Vector2.ONE * 52.0))
				boxes.append((warning["tag"] as Control).get_global_rect())
		var hits := 0
		var screen := Rect2(Vector2.ZERO, _view.size)
		for i: int in range(fixed, boxes.size()):
			hits += 0 if screen.encloses(boxes[i]) else 1
			for j: int in i:
				hits += 1 if boxes[i].grow(-1.0).intersects(boxes[j].grow(-1.0)) else 0
		_check.call(hits == 0 and boxes.size() > fixed, "가로 %d×%d: 관문 표시 %d개가 머리줄 · 미니맵 · 안내 띠 · 설치 판과 겹치지 않음 (겹침 %d)" % [
				shape.x, shape.y, (boxes.size() - fixed) / 2, hits])
	_hud.notices.update_warnings(INF)
	_hud.notices.banner_t = 0.0
	_hud.notices.band.hide()


func _touch() -> void:
	await _turn(SHAPES[0])
	Events.gold_changed.emit(500)
	_hud.set_build_available(true)
	var card: Button = _hud.build_bar.buttons["cannon"]
	_tap(card.get_global_rect().get_center())
	_check.call(_hud.selected_tower() == "cannon", "가로: 타워 칸을 누른 자리에서 골라짐")
	_hud.build_bar.select("")
	_tap(_hud.build_bar.swap_button.get_global_rect().get_center())
	_check.call(_hud.is_special_deck(), "가로: 묶음 교체 단추가 눌림")
	_hud.swap_deck()
	_battle.state = Battle.State.RUNNING
	_tap(_hud.header.pause_button.get_global_rect().get_center())
	await _frames(3)
	_check.call(_hud.is_modal_open() and not _hud._safe_frame.visible and not _hud.build_bar.yard.is_visible_in_tree(), "가로: 창이 열리면 HUD 를 걷고 창만 남음")
	var resume: Button = null
	for node: Node in _hud.modal.content.find_children("*", "Button", true, false):
		if resume == null and (node as Button).is_visible_in_tree():
			resume = node as Button
	_tap(resume.get_global_rect().get_center())
	await _frames(2)
	_check.call(not _hud.is_modal_open() and _hud._safe_frame.visible and _hud.build_bar.yard.is_visible_in_tree(), "가로: [계속하기] 를 누르면 HUD 가 돌아옴")
	var stick := _hud.hero.joystick
	_check.call(is_equal_approx(stick.get_global_transform().get_scale().x, Frame.zoom(Vector2(SHAPES[0]))) and is_equal_approx(Frame.zoom_of(_battle), Frame.zoom(Vector2(SHAPES[0]))),
			"가로: 조이스틱 원과 이동 입력이 같은 배율")


func _fits(label: String, smallest := 0.999) -> String:
	var screen := Rect2(Vector2.ZERO, _view.size)
	var rect := _hud.modal._stack.get_global_rect()
	var k := _hud.modal._center.scale.x
	return "" if screen.encloses(rect) and k >= smallest else "%s %s ×%.2f" % [label, rect.size.round(), k]


func _windows() -> void:
	for lang: String in GameDB.locales():
		TranslationServer.set_locale(lang)
		for shape: Vector2i in SHAPES:
			await _turn(shape)
			var bad := PackedStringArray()
			var least := 0.999 if shape.x > 1600 else 0.95
			_hud.pause.show("04:12", "64%", false, 1)
			await _frames(3)
			bad.append(_fits("일시정지", least))
			_hud.show_details(BattleLedger.of(_battle))
			await _frames(3)
			bad.append(_fits("전투 정보", least))
			var table: Control = _hud.modal._pair.get_child(0)
			bad.append("" if table.find_children("*", "ScrollContainer", true, false).is_empty() else "타워 표 스크롤")
			_hud.result.show(true, "", { "stage": "forest_5", "stars": 2, "circle_ratio": 0.64, "reward": 250, "next": "forest_6", "survived_sec": 300, "kills": 214, "gold_earned": 486 })
			await _frames(3)
			bad.append(_fits("결과", least))
			_hud.result.show(false, "", { "mode": "boss", "outcome": "stone", "survived_sec": 139, "circle_ratio": 0.0, "echoes": 3, "attempts": 8, "phase": 2, "boss_hp": 2056 })
			await _frames(3)
			bad.append(_fits("레이드 결과", least))
			_hud.close_modal()
			bad = PackedStringArray(Array(bad).filter(func(line: String) -> bool: return line != ""))
			_check.call(bad.is_empty(), "가로 %d×%d %s: 창이 (거의) 줄지 않고 화면에 들어옴 %s" % [shape.x, shape.y, lang, bad])


func _supply() -> void:
	await _turn(SHAPES[0])
	var bare: Array = GameDB.upgrades.filter(func(card: Dictionary) -> bool: return not ResourceLoader.exists(HudUpgradeSheet.CARD_ART % card["id"])).map(func(card: Dictionary) -> String: return card["id"])
	_check.call(bare.is_empty(), "보급 카드 %d장이 저마다 제 그림을 가짐 %s" % [GameDB.upgrades.size(), bare])
	var picked: Array = []
	var keep := func(card: Dictionary) -> void: picked.append(card)
	_hud.upgrade_chosen.connect(keep)
	for lang: String in GameDB.locales():
		TranslationServer.set_locale(lang)
		var cards: Array = GameDB.upgrades.slice(0, 3)
		_hud.show_upgrade(cards, 10.0)
		await _frames(30)
		var spots := _hud.modal.content.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return (b as Button).is_visible_in_tree())
		var row := spots.size() == 3
		var cut := 0
		for i: int in spots.size():
			var spot: Rect2 = (spots[i] as Button).get_global_rect()
			row = row and is_equal_approx(spot.position.y, (spots[0] as Button).global_position.y) and (i == 0 or spot.position.x > (spots[i - 1] as Button).get_global_rect().end.x)
			for line: Label in spots[i].find_children("*", "Label", true, false):
				if line.autowrap_mode != TextServer.AUTOWRAP_OFF and FitText.need(line, true) > line.size.y + 1.0:
					cut += 1
		_check.call(row and cut == 0 and _fits("보급") == "", "가로 %s: 보급 카드 세 장이 나란히, 효과 글이 잘리지 않음 (잘린 글 %d)" % [lang, cut])
		_tap((spots[2] as Button).get_global_rect().get_center())
		await _frames(1)
		_check.call(picked.size() > 0 and picked.back() == cards[2] and not _hud.is_modal_open(), "가로 %s: 셋째 카드를 누르면 셋째 카드를 받음" % lang)
	_hud.upgrade_chosen.disconnect(keep)


## 창이 열린 채 돌려도 (PC 에서 창 모양을 바꿀 때) 창이 화면 안에 남고, 닫으면 HUD 가 돌아온다
func _turn_open_window() -> void:
	await _turn(SHAPES[0])
	_hud.pause.show("04:12", "64%", false, 1)
	await _turn(PORTRAIT)
	_check.call(_fits("일시정지", 0.6) == "" and _hud._safe_frame.visible, "창을 연 채 가로 → 세로: 창이 화면 안에 %s" % _fits("일시정지", 0.6))
	await _turn(SHAPES[0])
	_check.call(_fits("일시정지", 0.6) == "" and not _hud._safe_frame.visible, "창을 연 채 세로 → 가로: 창이 화면 안에 %s" % _fits("일시정지", 0.6))
	_hud.close_modal()
	_check.call(_hud._safe_frame.visible and _hud.build_bar.yard.is_visible_in_tree(), "돌린 창을 닫으면 HUD 가 돌아옴")


## 결과 창의 큰 그림: 가로는 왼쪽에, 세로는 맨 위 왼쪽에. 글이나 단추와 겹치지 않는다. 가로에서 연 창을 세로로 돌리면 걷고 다시 돌리면 돌아온다
func _picture() -> void:
	for win: bool in [true, false]:
		for shape: Vector2i in SHAPES:
			await _turn(shape)
			_hud.result.show(win, "", { "stage": "forest_5", "stars": 2, "circle_ratio": 0.64, "reward": 250, "next": "forest_6", "survived_sec": 300, "kills": 214, "gold_earned": 486 })
			await _frames(3)
			var art := _hud.modal._picture
			var narrow := win and shape.x < 1600
			_check.call((art == null) == narrow, "가로 %d×%d 결과(%s): 용사 그림 %s" % [shape.x, shape.y, win, "없이 두 칸" if narrow else "을 왼쪽에"])
			if art != null:
				var frame := art.get_global_rect()
				_check.call(frame.size.x >= 370.0 and not frame.intersects(_hud.modal.foot.get_global_rect()), "가로 %d×%d 결과(%s): 그림이 글 · 단추와 겹치지 않음 %s" % [shape.x, shape.y, win, frame.size.round()])
	await _turn(PORTRAIT)
	_check.call(not _hud.modal._picture.visible and _fits("결과", 0.6) == "", "결과 창을 연 채 세로로: 그림을 걷고 화면 안에 %s" % _fits("결과", 0.6))
	await _turn(SHAPES[0])
	_check.call(_hud.modal._picture.visible, "다시 가로로: 그림이 돌아옴")
	_hud.close_modal()
	await _turn(PORTRAIT)
	for lang: String in GameDB.locales():
		TranslationServer.set_locale(lang)
		_hud.pause.show("04:12", "64%", false, 1)
		await _frames(3)
		var volume := _hud.modal.content.find_children("*", "HSlider", true, false)[0].get_parent_control().get_child(1) as Label
		_check.call(_fits("일시정지", 0.999) == "" and (lang != "ko" or volume.get_line_count() == 1), "%s 세로 일시정지: 줄지 않고 화면 안에, 한국어 소리 크기는 한 줄 %s" % [lang, _fits("일시정지", 0.999)])
		_hud.show_details(BattleLedger.of(_battle))
		await _frames(4)
		var list: ScrollContainer = _hud.details.scroll_box.get_parent_control()
		_check.call(_fits("전투 정보", 0.999) == "" and _hud.details.scroll_box.size.y <= list.size.y + 1.0, "%s 세로 전투 정보: 카드를 고르기 전에는 스크롤 없이 한눈에 %s" % [lang, _fits("전투 정보", 0.999)])
		for win: bool in [true, false]:
			_hud.result.show(win, "", { "stage": "forest_5", "stars": 2, "circle_ratio": 0.64, "reward": 250, "next": "forest_6", "survived_sec": 300, "kills": 214, "gold_earned": 486 })
			await _frames(3)
			var art := _hud.result._sides[0].get_parent_control().get_child(0) as Control
			_check.call(art is Portrait and art.size.x >= 236.0 and not art.get_global_rect().intersects(_hud.result._sides[0].get_global_rect()) and _fits("결과", 0.97) == "", "%s 세로 결과(%s): 그림과 글이 나란히, 창이 화면 안에 %s" % [lang, win, _fits("결과", 0.97)])
	TranslationServer.set_locale("ko")
	_hud.close_modal()


## 결과 창의 버튼 · 숫자 칸: 모든 언어 · 화면에서 글이 잎사귀 사이와 칸 안에 들고, 나란한 버튼의 글 크기가 같고, 누르면 들어갔다 돌아온다
func _plates() -> void:
	var shapes: Array[Vector2i] = SHAPES.duplicate()
	shapes.append(PORTRAIT)
	for lang: String in GameDB.locales():
		TranslationServer.set_locale(lang)
		for shape: Vector2i in shapes:
			await _turn(shape)
			var bad := PackedStringArray()
			for boss: bool in [false, true]:
				_hud.result.show(false, "", { "mode": "boss" if boss else "", "stage": "forest_5", "survived_sec": 3599, "kills": 12345, "echoes": 10, "attempts": 12, "circle_ratio": 1.0, "gold_earned": 140 })
				await _frames(3)
				var sizes := {}
				for node: Node in _hud.modal.content.find_children("*", "Button", true, false):
					var key := node as Plate.Press
					if key != null and key.is_visible_in_tree():
						sizes[key.get_theme_font_size("font_size")] = true
						if not key.holds(key.get_theme_font_size("font_size"), true):
							bad.append("%s %d<" % [key.text, roundi(key.room())])
				for node: Node in _hud.modal.content.find_children("*", "Label", true, false):
					var text := node as Label
					if text.is_visible_in_tree() and text.autowrap_mode == TextServer.AUTOWRAP_OFF and not text.clip_text and not text.text.is_empty():
						var wide := text.get_theme_font("font").get_string_size(text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, text.get_theme_font_size("font_size")).x
						if wide > text.size.x + 1.0 or not _hud.modal.frame.get_global_rect().encloses(text.get_global_rect()):
							bad.append(text.text)
				if sizes.size() > (2 if boss else 1):
					bad.append("글 크기 %s" % [sizes.keys()])
			_check.call(bad.is_empty(), "%s %d×%d 결과 창의 버튼 · 숫자 칸에 글이 듦 %s" % [lang, shape.x, shape.y, ", ".join(bad)])
	TranslationServer.set_locale("ko")
	_hud.result.show(false, "", { "stage": "forest_5", "survived_sec": 201, "kills": 88, "gold_earned": 140 })
	await _frames(2)
	var again := _hud.result._exits[1]
	again.button_down.emit()
	await _view.get_tree().create_timer(0.12, true, false, true).timeout
	var pushed := again.scale.x
	again.button_up.emit()
	await _view.get_tree().create_timer(0.4, true, false, true).timeout
	_check.call(pushed < 0.97 and is_equal_approx(again.scale.x, 1.0), "결과 버튼: 누르면 %.2f 배로 들어갔다 제자리로" % pushed)
	_hud.close_modal()


## 전투의 반응 (가로 · 세로): 금화는 상한까지만 날아 골드 칸으로 들어가고, 수호석이 위험할 때만 가장자리가 붉고, 마지막 10초에만 시계가 두근거린다
func _live() -> void:
	var at := _battle._players[0].global_position
	var live := _hud._live
	for shape: Vector2i in [PORTRAIT, SHAPES[0]]:
		var name := "세로" if shape == PORTRAIT else "가로"
		await _turn(shape)
		_hud._on_circle_hp(900.0, 1000.0)
		for i: int in 40:
			live._gap = 0.0
			Events.monster_killed.emit("slime", at, 60)
		await _frames(2)
		_check.call(live.flying() == live.MOST and not live.edge.visible, "%s: 한꺼번에 40마리를 쓰러뜨려도 금화는 %d개까지" % [name, live.flying()])
		await _view.get_tree().create_timer(1.3).timeout
		_check.call(live.flying() == 0, "%s: 금화가 모두 골드 칸으로 들어감" % name)
		_hud._on_circle_hp(150.0, 1000.0)
		await _frames(2)
		var alarmed := live.edge.visible
		_hud._on_circle_hp(900.0, 1000.0)
		await _frames(2)
		_check.call(alarmed and not live.edge.visible, "%s: 수호석이 위험할 때만 화면 가장자리가 붉음" % name)
		_hud._on_time(60.0, 300.0)
		var calm := _hud.header.time_label.scale.x
		_hud._on_time(8.0, 300.0)
		await _frames(2)
		_check.call(is_equal_approx(calm, 1.0) and _hud.header.time_label.scale.x > 1.0, "%s: 마지막 10초에만 시계가 두근거림" % name)
		var tag := _hud.header.next_tag
		_hud._on_boss_spawned("golem_boss")
		_hud._on_time(299.0, 300.0)
		await _frames(2)
		var words := HudKit.text_width(tag.word)
		var from := tag.word.position.x + (0.0 if tag.word.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT else (tag.word.size.x - words) * 0.5)
		_check.call(tag.visible and tag.face != null and from >= tag.PAD - 3.0 + tag.FACE and from + words < tag.time.get_rect().end.x - HudKit.text_width(tag.time) and tag.size.x - tag.time.get_rect().end.x >= 8.0,
				"%s: 다음 적 쪽지의 얼굴 · 이름 · 시간이 겹치지 않고 테에서 떨어져 있음" % name)
		_hud.header.on_boss_hp(0.0, 100.0)
		_hud.header.tick_boss(10.0)


func _raid() -> void:
	_hud.visible = true
	await _turn(PORTRAIT)
	var before := _snapshot()
	for shape: Vector2i in SHAPES:
		await _turn(shape)
		var header := _hud.header
		var clock := header.time_plate.get_global_rect()
		var stone := header.circle_row.get_global_rect()
		var dragon := header.boss_row.get_global_rect()
		var faults := _faults(_zones())
		_check.call(faults.is_empty() and stone.end.x <= clock.position.x + 8.0 and dragon.position.x >= clock.end.x - 8.0,
				"가로 %d×%d 레이드: 수호석 | 시계 | 용의 체력이 한 줄 %s" % [shape.x, shape.y, faults])
		_check.call(maxf(clock.end.y, dragon.end.y) < shape.y * 0.11, "가로 %d×%d 레이드: 머리줄이 용의 얼굴 위에서 끝남 (%d)" % [shape.x, shape.y, roundi(maxf(clock.end.y, dragon.end.y))])
		var panel := header.cue.get_global_rect()
		_check.call(absf(panel.get_center().x - shape.x * 0.5) < 1.0 and panel.position.y > clock.end.y and panel.end.y < shape.y * 0.175,
				"가로 %d×%d 레이드: 패턴 판이 시계 바로 아래 가운데, 용의 얼굴 위에서 끝남 (%d)" % [shape.x, shape.y, roundi(panel.end.y)])
	await _turn(PORTRAIT)
	var moved := _moved(before, _snapshot())
	_check.call(moved == 0, "가로 → 세로: 레이드 HUD 가 원래 자리로 (달라진 칸 %d / %d)" % [moved, before.size()])
