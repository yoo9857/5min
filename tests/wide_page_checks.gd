## 가로 전용 배치 (docs/DESIGN.md 「가로 화면」): 캐릭터 · 상점 · 무기 · 타워 · 전투가 한 화면에 들어오는지, 돌렸다 돌아오면 세로 배치가 그대로인지,
## 로딩 화면의 로고 · 글 · 막대가 화면 안에서 인물과 겹치지 않는지.
extends RefCounted

const StartStill := preload("res://game/app/start_picture.gd")
const Plan := preload("res://game/app/arrival_wide.gd")
const PORTRAIT := Vector2i(720, 1280)
const SHAPES: Array[Vector2i] = [Vector2i(2276, 1280), Vector2i(2844, 1280), Vector2i(1707, 1280)]
## 세로 화면: 책의 오른쪽 한 쪽 (collection_leaf · tower_leaf). 가로와 같은 검사를 받는다
const TALL: Array[Vector2i] = [Vector2i(720, 1280), Vector2i(720, 1600)]

var _view := SubViewport.new()
var _host := Control.new()


func run(check: Callable, root: Node, parts: Array[String]) -> void:
	_view.add_child(_host)
	root.add_child(_view)
	for part: String in parts:
		await call(part, check)
	_view.queue_free()


## 로비의 위 막대 92 · 왼쪽 막대 150 을 뺀 자리
func _turn(shape: Vector2i) -> void:
	_view.size = shape
	var wide := shape.x > shape.y
	_host.position = Vector2(150, 92) if wide else Vector2(0, 92)
	_host.size = Vector2(shape) - (Vector2(150, 92) if wide else Vector2(0, 92 + 132))
	for i: int in 4:
		await _host.get_tree().process_frame


## 돌렸다 돌아왔을 때 자리가 달라진 칸 (실패 글에 적는다)
var _strays := PackedStringArray()


func _snapshot(page: Control) -> Dictionary:
	var out := {}
	for node: Node in page.find_children("*", "Control", true, false):
		## 배너의 반짝임은 스스로 자리를 옮긴다 → 배치가 아니므로 견주지 않는다
		if (node as Control).is_visible_in_tree() and not is_same(node.get_parent().get("_shine"), node):
			out[node.get_instance_id()] = (node as Control).get_global_rect()
	return out


## 다시 세로로 왔을 때 자리가 달라진 칸 수 (그사이 새로 만들어진 등급 딱지는 견줄 짝이 없어 뺀다)
func _moved(before: Dictionary, after: Dictionary) -> int:
	var count := absi(before.size() - after.size())
	for id: int in after:
		if not before.has(id):
			_strays.append("새로 보임 %s" % (instance_from_id(id) as Node).get_path())
	for id: int in before:
		if not is_instance_id_valid(id):
			continue
		if not after.has(id):
			_strays.append("안 보임 %s" % (instance_from_id(id) as Node).get_path())
		var a: Rect2 = before[id]
		var b: Rect2 = after.get(id, Rect2())
		if not a.position.is_equal_approx(b.position) or (a.size - b.size).length() > 0.6:
			count += 1
			_strays.append("%s %s → %s" % [(instance_from_id(id) as Node).get_path(), a, b])
	return count


func _overflow(page: Control) -> PackedStringArray:
	var out := PackedStringArray()
	for node: Node in page.find_children("*", "ScrollContainer", true, false):
		var scroll := node as ScrollContainer
		if scroll.is_visible_in_tree() and scroll.get_child(0) is Control:
			var need := (scroll.get_child(0) as Control).get_combined_minimum_size()
			if need.y > scroll.size.y + 1.0 or need.x > scroll.size.x + 1.0:
				out.append("%s>%s" % [need.round(), scroll.size.round()])
	return out


func _heroes(check: Callable) -> void:
	await _turn(PORTRAIT)
	var page := CharacterPage.new()
	_host.add_child(page)
	await _turn(PORTRAIT)
	var before := _snapshot(page)
	for shape: Vector2i in SHAPES:
		await _turn(shape)
		var over := _overflow(page._scroll.get_parent_control())
		check.call(over.is_empty() and page.card_count() == GameDB.classes.size(),
				"가로 %d×%d: 용사 %d명이 밀지 않고 모두 보임 %s" % [shape.x, shape.y, page.card_count(), over])
	var first := page._viewing
	for id: String in ["mage", "knight", "druid", first]:
		page.view(id)
		await _still(2)
	var midway := page._picture._melt
	await _host.get_tree().create_timer(1.6).timeout
	var paint: ShaderMaterial = page._picture.material
	check.call(midway < 1.0 and page._picture._melt == 1.0 and paint.get_shader_parameter("before") == null and paint.get_shader_parameter("older") == null,
			"가로: 연달아 바꿔도 원화가 끝까지 번지고 앞 그림을 놓아 준다 (%.2f)" % midway)
	var sieved := _sieved(page)
	check.call(sieved.is_empty(), "펼친 도감: 등급 봉인으로 걸러 보고 접으면 모두 %s" % sieved)
	check.call(page.scale.x > 1.05 and is_equal_approx(page.size.x * page.scale.x, _host.size.x),
			"가로: 캐릭터 화면을 키워도 칸에 꼭 맞음 (%.2f배)" % page.scale.x)
	check.call(_view.oversampling_override > 1.0, "가로: 키운 만큼 글자를 다시 새김")
	await _turn(PORTRAIT)
	var moved := _moved(before, _snapshot(page))
	check.call(page.scale == Vector2.ONE and moved == 0, "가로 → 세로: 캐릭터 화면이 원래 자리로 (달라진 칸 %d / %d) %s" % [moved, before.size(), _strays.slice(-moved) if moved > 0 else PackedStringArray()])
	check.call(is_zero_approx(_view.oversampling_override), "가로 → 세로: 글자 해상도도 원래대로")
	page.queue_free()
	await _host.get_tree().process_frame


func _shop(check: Callable) -> void:
	await _turn(PORTRAIT)
	var page := ShopPage.new()
	_host.add_child(page)
	page.gacha.animate_switch = false
	page.gacha.home.carousel.set_process(false)
	var before := {}
	for id: String in ShopPage.SECTIONS + ["pool"]:
		await _open(page, id)
		before[id] = _snapshot(page)
	for shape: Vector2i in SHAPES:
		await _turn(shape)
		var over := PackedStringArray()
		for id: String in ShopPage.SECTIONS + ["pool"]:
			await _open(page, id)
			for line: String in _overflow(page):
				over.append(id + " " + line)
		check.call(over.is_empty(), "가로 %d×%d: 상점 네 탭과 소환이 밀지 않고 한 화면에 %s" % [shape.x, shape.y, over])
	await _open(page, "currency")
	page.ask_purchase("hero_bundle")
	for i: int in 3:
		await _host.get_tree().process_frame
	check.call(page._dialog.size.y <= page._center.size.y and page.confirm_open(), "가로: 구매 확인 창이 화면 안에")
	page._cancel()
	await _turn(PORTRAIT)
	for id: String in before:
		await _open(page, id)
		var moved := _moved(before[id], _snapshot(page))
		check.call(moved == 0, "가로 → 세로: 상점 %s 가 원래 자리로 (달라진 칸 %d / %d)" % [id, moved, before[id].size()])
	page.queue_free()
	await _host.get_tree().process_frame


func _click(at: Vector2) -> void:
	for down: bool in [true, false]:
		var tap := InputEventMouseButton.new()
		tap.button_index = MOUSE_BUTTON_LEFT
		tap.position = at
		tap.global_position = at
		tap.pressed = down
		_view.push_input(tap, true)


## 손가락으로 누른 채 민다 (폰에서는 터치가 마우스로도 들어온다)
func _swipe(from: Vector2, by: Vector2) -> void:
	const STEPS := 6
	for i: int in STEPS + 2:
		var at := from + by * clampf(float(i) / STEPS, 0.0, 1.0)
		if i == 0 or i > STEPS:
			var tap := InputEventMouseButton.new()
			tap.button_index = MOUSE_BUTTON_LEFT
			tap.position = at
			tap.global_position = at
			tap.pressed = i == 0
			_view.push_input(tap, true)
		else:
			var move := InputEventMouseMotion.new()
			move.button_mask = MOUSE_BUTTON_MASK_LEFT
			move.position = at
			move.global_position = at
			move.relative = by / STEPS
			_view.push_input(move, true)
		await _still(1)


## 도감을 정말로 만져 본다: 휠, 카드 누르기 (위에 덮인 칸이 입력을 가로채면 걸린다)
func _touched(scroll: ScrollContainer, cards: Dictionary, viewing: Callable) -> PackedStringArray:
	var out := PackedStringArray()
	var at := scroll.get_global_rect().get_center()
	scroll.scroll_vertical = 0
	for down: bool in [true, false]:
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
		wheel.position = at
		wheel.global_position = at
		wheel.pressed = down
		_view.push_input(wheel, true)
	await _still(3)
	if scroll.scroll_vertical <= 0:
		out.append("휠이 안 먹음")
	var bar := scroll.get_v_scroll_bar()
	if cards.values().any(func(card: Control) -> bool: return card.is_visible_in_tree() and card.get_global_rect().end.x > bar.get_global_rect().position.x + 1.0):
		out.append("스크롤바가 카드를 덮음")
	scroll.scroll_vertical = 0
	await _still(2)
	var shown := cards.values().filter(func(c: Control) -> bool: return c.is_visible_in_tree() and scroll.get_global_rect().encloses(c.get_global_rect()))
	if bar.max_value > bar.page + 40.0 and not shown.is_empty():
		var before_drag: String = viewing.call()
		await _swipe((shown.back() as Control).get_global_rect().get_center(), Vector2(0, -90))
		if scroll.scroll_vertical <= 0:
			out.append("카드 위에서 손가락으로 밀면 안 밀림")
		if viewing.call() != before_drag:
			out.append("미는 동안 카드가 눌림")
		scroll.scroll_vertical = 0
		await _still(30)
		scroll.scroll_vertical = 0
	for id: String in cards:
		var card: Control = cards[id]
		if id != viewing.call() and card.is_visible_in_tree() and scroll.get_global_rect().encloses(card.get_global_rect()):
			_click(card.get_global_rect().get_center())
			await _still(3)
			if viewing.call() != id:
				out.append("카드가 안 눌림 " + id)
			break
	return out


func _still(frames: int) -> void:
	for i: int in frames:
		await _host.get_tree().process_frame


func _weapons(check: Callable) -> void:
	await _turn(PORTRAIT)
	var page := WeaponPage.new()
	_host.add_child(page)
	await _turn(PORTRAIT)
	page._scroll.scroll_vertical = 0
	var before := _snapshot(page)
	for shape: Vector2i in SHAPES:
		await _turn(shape)
		var card: Control = page.weapon_buttons.values()[0]
		var rows := ceili(float(page.card_count()) / page._grid.columns)
		var seen := page._scroll.size.y / (card.size.y + 8.0)
		check.call(card.size.x >= 110.0 and page._grid.size.x <= page._scroll.size.x + 1.0 and (rows <= seen + 0.1 or fposmod(seen, 1.0) > 0.25),
				"가로 %d×%d: 무기 카드 이름이 읽히고(폭 %d) 더 있으면 다음 줄이 걸쳐 보임 (%d줄 중 %.1f줄)" % [shape.x, shape.y, card.size.x, rows, seen])
		check.call(page.shelf.holder.get_global_rect().end.x <= page._info.get_global_rect().position.x and page.art_view.size.y > page.art_view.size.x * 1.4,
				"가로 %d×%d: 무기 그림이 왼쪽 장에 크게" % [shape.x, shape.y])
	page._open_menu()
	await _still(2)
	check.call(page.slip.is_visible_in_tree() and absf(page.slip.position.x + page.slip.size.x - WeaponPage.WidePage.spot(page, page._sort).end.x) < 1.5, "가로: 정렬 목록이 정렬 단추 바로 아래")
	page._close_menu()
	var first := page.viewing()
	ClickFx.attach(_host)
	var stuck := await _touched(page._scroll, page.weapon_buttons, page.viewing)
	page.view(first)
	check.call(stuck.is_empty(), "가로 무기 도감: 휠로 밀리고 카드가 눌리고 스크롤바가 안 덮는다 %s" % stuck)
	WeaponPage.Layout.Spread.expand(page.shelf, true)
	WeaponPage.Layout.Spread.sift(page.shelf, "legend")
	await _still(2)
	check.call(page.weapon_buttons.keys().all(func(id: String) -> bool: return page.weapon_buttons[id].visible == (Enhance.rarity("weapon", id) == "legend")),
			"펼친 무기 도감: 전설만")
	await _turn(PORTRAIT)
	page._scroll.scroll_vertical = 0
	await _still(2)
	var moved := _moved(before, _snapshot(page))
	check.call(page.scale == Vector2.ONE and moved == 0, "가로 → 세로: 무기 화면이 원래 자리로 (달라진 칸 %d / %d) %s" % [moved, before.size(), _strays.slice(-moved) if moved > 0 else PackedStringArray()])
	page.queue_free()
	await _still(1)


## 가로의 용사 원화 · 무기 전시대 위에는 글도 단추도 얹지 않는다. 그림 밖으로 뺀 글은 모든 언어에서 제 칸에 들어가고 단추는 눌린다
func _clear_art(check: Callable) -> void:
	var was: Variant = Profile.setting("language")
	var kept: Dictionary = Profile.data.duplicate(true)
	for lang: String in GameDB.locales():
		Profile.set_setting("language", lang)
		await _turn(SHAPES[0])
		var hero := CharacterPage.new()
		_host.add_child(hero)
		var arms := WeaponPage.new()
		_host.add_child(arms)
		var wrong := PackedStringArray()
		for shape: Vector2i in SHAPES + TALL:
			arms.hide()
			await _turn(shape)
			for id: String in hero.class_buttons:
				hero.view(id)
				await _still(1)
				wrong.append_array(_on_art(hero, hero.shelf.holder, hero._enhance_fx, "%d %s" % [shape.x, id]))
				if FitText.need(hero._detail_bio, true) > hero._detail_bio.size.y + 0.5:
					wrong.append("%d %s 소개 글 넘침" % [shape.x, id])
				var aside: Control = hero.zoom
				var bless := hero.shelf.aura.get_global_rect()
				var brim := hero._info.get_global_rect().position.x
				if bless.size.y < hero.loadout.enhance_button.get_global_rect().size.y * 0.9 or bless.end.x > brim or not hero.get_global_rect().encloses(bless):
					wrong.append("%d %s 신의 축복 단추 자리 %s" % [shape.x, id, bless])
				if not hero.wide and bless.end.y > hero.loadout.enhance_button.get_global_rect().position.y:
					wrong.append("%d %s 신의 축복 단추가 아래 단추와 겹침" % [shape.x, id])
				if hero.wide and hero.get_global_rect().end.y - bless.end.y < 60.0:
					wrong.append("%d %s 신의 축복 단추가 책의 종이 끝에 붙음 %.0f" % [shape.x, id, hero.get_global_rect().end.y - bless.end.y])
				wrong.append_array(_headed(hero.shelf, hero._crest, hero._level, hero._detail_bio, aside.position.x if hero.wide else hero._info.size.x, "%d %s" % [shape.x, id]))
				for line: Label in [hero._gear_name, hero._return_name, hero._grade, hero._detail_name]:
					if line.is_visible_in_tree() and FitText.need(line, false) > line.size.x + 1.0:
						wrong.append("%d %s 글 넘침 %s" % [shape.x, id, line.text])
			_click(hero._return.get_global_rect().get_center())
			await _still(2)
			if hero._viewing != hero._selected:
				wrong.append("%d 비교 상대가 안 눌림" % shape.x)
			arms.show()
			for id: String in arms.weapon_buttons:
				arms.view(id)
				await _still(1)
				wrong.append_array(_on_art(arms, arms.shelf.holder, arms._enhance_fx, "%d %s" % [shape.x, id]))
				wrong.append_array(_headed(arms.shelf, arms._crest, arms.level_tag, arms.note, arms._info.size.x, "%d %s" % [shape.x, id]))
				for line: Label in [arms.note, arms._worn_name, arms._grade, arms._info._title]:
					if line.is_visible_in_tree() and FitText.need(line, false) > line.size.x + 1.0:
						wrong.append("%d %s 글 넘침 %s" % [shape.x, id, line.text])
		check.call(wrong.is_empty(), "책 %s: 용사 원화와 무기 전시대 위가 비어 있고, 뺀 글이 제 칸에 %s" % [lang, wrong.slice(0, 4)])
		hero.zoom.pressed.emit()
		await _still(1)
		check.call(hero.art_open(), "책 %s: 원화 보기 단추가 원화를 연다" % lang)
		hero.close_art()
		var cramped := PackedStringArray()
		for shape: Vector2i in SHAPES + TALL:
			await _turn(shape)
			hero.open_art()
			for id: String in hero.class_buttons:
				hero.gallery.display(id)
				await _still(1)
				cramped.append_array(_framed(hero.gallery, "%d %s" % [shape.x, id]))
			hero.close_art()
		check.call(cramped.is_empty(), "책 %s: 원화 보기의 글과 단추가 그림을 가리지 않고 화면 안에 %s" % [lang, cramped.slice(0, 4)])
		hero.queue_free()
		arms.queue_free()
		await _still(1)
	Profile.data = kept
	Profile.set_setting("language", was)


## 원화 보기: 이름 · 소개 · 단추가 원화 옆(세로는 아래) 빈자리에 다 들어가는가 (화살표와 세로의 닫기만 그림에 걸친다)
func _framed(gallery: CharacterPage.Gallery, where: String) -> PackedStringArray:
	var out := PackedStringArray()
	var room := gallery.side.size
	var half := room.y * gallery.RATIO * 0.5 * (1.0 - gallery.FEATHER)
	var art := Rect2(room.x * 0.5 - half, 0, half * 2.0, room.y)
	var parts: Array[Control] = [gallery._column, gallery.inspect]
	if room.x > room.y:
		parts.append_array([gallery._count, gallery._close])
	else:
		art = Rect2(0, 0, room.x, gallery._poster.offset_bottom)
	for part: Control in parts:
		var spot := part.get_rect()
		if spot.intersects(art) or not Rect2(Vector2.ZERO, room).encloses(spot):
			out.append("%s 자리 %s" % [where, spot])
	var line := gallery.words.get_theme_font_size("font_size")
	if gallery._column.get_combined_minimum_size().y > gallery._column.size.y or gallery.words.get_line_count() > 7 or line < 18:
		out.append("%s 소개 글 넘침" % where)
	if FitText.need(gallery._title, false) > gallery._title.size.x + 1.0:
		out.append("%s 이름 넘침 %s" % [where, gallery._title.text])
	return out


func _on_art(page: Control, art: Control, fx: Control, where: String) -> PackedStringArray:
	var out := PackedStringArray()
	var free := art.get_global_rect().grow(-2.0)
	for node: Node in page.find_children("*", "Control", true, false):
		var part := node as Control
		if not (part is Label or part is Button or part is CharacterPage.Crest) or not part.is_visible_in_tree() or fx.is_ancestor_of(part):
			continue
		if part.get_global_rect().intersects(free) and not part.get_global_rect().encloses(free):
			out.append("%s 그림 위의 %s" % [where, part])
	return out


func _towers(check: Callable) -> void:
	var was: Variant = Profile.setting("language")
	var kept: Dictionary = Profile.data.duplicate(true)
	for lang: String in GameDB.locales():
		Profile.set_setting("language", lang)
		await _turn(PORTRAIT)
		var page := TowerPage.new()
		_host.add_child(page)
		await _turn(PORTRAIT)
		var before := _snapshot(page)
		var wrong := PackedStringArray()
		for shape: Vector2i in SHAPES + [Vector2i(2048, 1280)] as Array[Vector2i]:
			await _turn(shape)
			wrong.append_array(await _tower_book(page, shape))
		check.call(wrong.is_empty(), "가로 %s: 타워 책 — 도면의 탑 · 이름표 · 부품 카드가 한 화면에, 글이 칸 안에 %s" % [lang, wrong.slice(0, 4)])
		wrong.clear()
		for shape: Vector2i in TALL:
			await _turn(shape)
			wrong.append_array(await _tower_book(page, shape))
		check.call(wrong.is_empty(), "세로 %s: 타워 책 — 큰 탑 옆에 이름표 · 부품 · 능력치, 아래에 부품 카드, 글이 칸 안에 %s" % [lang, wrong.slice(0, 4)])
		page.select_slot("weapon")
		await _turn(PORTRAIT)
		var after := _snapshot(page)
		for shot: Dictionary in [before, after]:
			_forget_moving(page, shot)
		var moved := _moved(before, after)
		check.call(page.scale == Vector2.ONE and moved == 0, "가로 → 세로 %s: 타워 화면이 원래 자리로 (달라진 칸 %d / %d) %s" % [lang, moved, before.size(), _strays.slice(-2)])
		page.queue_free()
		await _still(1)
	Profile.data = kept
	Profile.set_setting("language", was)


## 탑의 부품은 늘 조금씩 흔들리고, 시험 전투의 몬스터는 걸어오고, 특성 이름표는 그때마다 새로 만든다 → 배치가 아니므로 견주지 않는다
func _forget_moving(page: TowerPage, shot: Dictionary) -> void:
	for id: int in shot.keys():
		if not is_instance_id_valid(id) or [page._assembly, page.leaf.changes, page.leaf.draft.tags, page.leaf.draft.trial].any(func(host: Node) -> bool: return host.is_ancestor_of(instance_from_id(id) as Node)):
			shot.erase(id)


func _tower_book(page: TowerPage, view: Vector2i) -> PackedStringArray:
	var shape := view.x if page.wide else view.y
	var out := PackedStringArray()
	var leaf := page.leaf
	var edge := (page.get_global_transform() * Vector2(leaf.album.fold, 0)).x if page.wide else _host.get_global_rect().end.x
	for slot: String in TowerCraft.SLOTS:
		page.select_slot(slot)
		await _still(2)
		if page.wide and page._grid.custom_minimum_size.y > page._grid.scroll.size.y + 1.0:
			out.append("%d %s 부품 카드 넘침" % [shape, slot])
		if page._grid.scroll.size.y < page._grid.cell_size() * 2.0 + 8.0:
			out.append("%d %s 부품 카드가 두 줄도 안 보임" % [shape, slot])
		for id: String in page._grid.item_ids():
			page.open_sheet(id)
			leaf._sync()
			for line: Label in [leaf.title, leaf.note, leaf.grade]:
				var font := line.get_theme_font("font")
				var rows := line.text.split("\n")
				if rows.size() > 2 or Array(rows).any(func(row: String) -> bool: return font.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, line.get_theme_font_size("font_size")).x > line.size.x + 1.0):
					out.append("%d %s 글 넘침 %s" % [shape, id, line.text])
			var name_label: Label = leaf.draft.callouts[slot].get_meta("part")
			if name_label.get_line_count() > 2 or name_label.get_visible_line_count() < name_label.get_line_count() or (name_label.autowrap_mode == TextServer.AUTOWRAP_OFF and FitText.need(name_label, false) > name_label.size.x + 1.0):
				out.append("%d %s 이름표 글 넘침 %s" % [shape, id, name_label.text])
			for row: Control in [leaf.changes, leaf.draft.tags]:
				if row.scale.x < 0.72 or not page.get_global_rect().encloses(row.get_global_rect()):
					out.append("%d %s %s 너무 작거나 벗어남 ×%.2f" % [shape, id, "달라지는 특성" if row == leaf.changes else "특성 줄", row.scale.x])
			for key: String in leaf.values:
				var cell: Dictionary = leaf.values[key]
				var room: float = (cell.box as Control).size.x
				if FitText.need(cell.value, false) + (FitText.need(cell.delta, false) if (cell.delta as Label).visible else 0.0) + (0.0 if page.wide else (cell.caption as Label).position.x + FitText.need(cell.caption, false)) > room:
					out.append("%d %s %s 수치가 겹침" % [shape, id, key])
		page.close_sheet()
	page.show_recipes()
	await _still(2)
	var last: Control = leaf.recipe_cards.values()[-1]
	leaf._journal.ensure_control_visible(last)
	await _still(2)
	if not leaf._journal.get_global_rect().grow(1.0).encloses(last.get_global_rect()):
		out.append("%d 조합 도감의 마지막 칸까지 못 감" % shape)
	page.select_slot("weapon")
	await _still(1)
	for tab: Button in leaf.draft.tabs + [leaf.manual, leaf.browse, leaf.undo, leaf._owned, leaf._sort] as Array[Button]:
		var word: Label = tab.get_meta("word")
		if FitText.need(word, false) > word.size.x + 1.0:
			out.append("%d 탭 글 넘침 %s" % [shape, word.text])
	page.select_slot("weapon")
	await _still(2)
	var tower := page._assembly.get_global_transform() * page._assembly.slot_bounds("weapon").merge(page._assembly.slot_bounds("base"))
	if tower.size.y < _host.size.y * (0.33 if page.wide else 0.2) or tower.end.x > edge or tower.position.x < _host.global_position.x:
		out.append("%d 탑이 작거나 종이를 벗어남 %s" % [shape, tower])
	for slot: String in leaf.draft.callouts:
		var spot := (leaf.draft.callouts[slot] as Control).get_global_rect()
		if spot.intersects(tower.grow(-4.0)) or spot.end.x > edge:
			out.append("%d %s 이름표가 탑이나 접힌 선에 걸림" % [shape, slot])
	_click(page.leaf.draft.stage.get_global_transform() * page._assembly.slot_bounds("base").get_center())
	await _still(2)
	if page._slot != "base":
		out.append("%d 탑의 받침을 눌러도 안 골라짐" % shape)
	_click((leaf.draft.callouts["rune"] as Button).get_global_rect().get_center())
	await _still(2)
	if page._slot != "rune":
		out.append("%d 이름표를 눌러도 안 골라짐" % shape)
	return out


## 도면 위의 조립 (tower_hoist): 고르면 매달리고, 그만두면 되돌아오고, 끼우거나 끌어다 놓으면 맞물려 저장된다
func _assembling(check: Callable) -> void:
	var kept: Dictionary = Profile.data.duplicate(true)
	await _turn(SHAPES[0])
	var page := TowerPage.new()
	_host.add_child(page)
	await _turn(SHAPES[0])
	var hoist := page.leaf._hoist
	var hero := page.hero_id
	var before := Profile.hero_parts(hero)
	page.select_slot("weapon")
	page.open_sheet("weapon_cannon")
	for i: int in 40:
		hoist._process(0.05)
	check.call(",".join(hoist.hanging) == "weapon" and hoist._dye["weapon"] == 0.0 and hoist._offset["weapon"].y < -30.0 and Profile.hero_parts(hero) == before,
			"도면: 고른 부품은 잉크 그림으로 매달리기만 한다 (저장 없음)")
	await _still(1)
	check.call(page.leaf.main.visible and not page.leaf.main.disabled and page.picked_part() == "weapon_cannon", "도면: 비교 창이 탑을 가리지 않는다")
	check.call(page.go_back() and hoist.hanging.is_empty() and hoist.part("weapon") == before["weapon"], "도면: 뒤로 가면 원래 조립으로")
	page.open_sheet("base_stone")
	for i: int in 40:
		hoist._process(0.05)
	check.call(hoist._offset["body"].y < -30.0 and is_equal_approx(hoist._offset["body"].y, hoist._offset["weapon"].y) and (hoist._offset["base"] as Vector2).length() < 0.5, "도면: 받침을 갈 때는 위층이 통째로 들린다")
	page.open_sheet("weapon_cannon")
	check.call(page.leaf.main.pressed.get_connections().size() == 1 and page._slot == "weapon", "도면: 다른 부위의 부품을 고르면 목록도 그 부위로")
	page.leaf.main.pressed.emit()
	check.call(hoist.is_busy() and Profile.hero_parts(hero)["weapon"] == "weapon_cannon", "도면: 조립을 누르면 내려오기 시작하고 저장된다")
	for i: int in 60:
		hoist._process(0.05)
	check.call(not hoist.is_busy() and hoist._offset["weapon"] == Vector2.ZERO and hoist._dye["weapon"] == 1.0 and hoist.hanging.is_empty(), "도면: 맞물린 뒤 물감이 다 차고 제자리에")
	await _still(2)
	var target := "weapon_crossbow"
	var card: Button = null
	for cell: Button in page._grid._cells:
		if cell.visible and cell.get_meta("part_id", "") == target:
			card = cell
	await _haul(card.get_global_rect().get_center(), page.leaf.draft.stage.get_global_rect().get_center())
	check.call(Profile.hero_parts(hero)["weapon"] == target, "도면: 카드를 끌어다 놓으면 조립된다 (%s)" % Profile.hero_parts(hero)["weapon"])
	hoist.finish_swap()
	check.call(page.undo() and Profile.hero_parts(hero)["weapon"] == "weapon_cannon", "도면: 되돌리기")
	hoist.finish_swap()
	await _still(2)
	page.close_sheet()
	for press: int in 2:
		for cell: Button in page._grid._cells:
			if cell.visible and cell.get_meta("part_id", "") == target:
				card = cell
		_click(card.get_global_rect().get_center())
		await _still(1)
		check.call(Profile.hero_parts(hero)["weapon"] == ("weapon_cannon" if press == 0 else target), "도면: 카드를 %d번 누르면 %s" % [press + 1, ["매달리기만", "조립"][press]])
	hoist.finish_swap()
	page.select_preset(1)
	await _still(2)
	check.call(not page.is_sheet_open() and page.leaf.draft.title.text == page.tower_name(), "도면: 특별 타워를 바꾸면 이름과 탑이 바뀐다")
	page.select_preset(0)
	hoist.finish_swap()
	Profile.equip_part(hero, "body", "body_fire")
	Profile.equip_part(hero, "weapon", "weapon_crossbow")
	page._server_changed()
	page.show_recipes()
	page.leaf.pick_recipe("dragon_breath")
	check.call(",".join(hoist.hanging) == "weapon" and page.leaf.recipe == "dragon_breath", "도면: 찾아낸 조합은 바뀌는 부품만 함께 매달린다 %s" % [hoist.hanging])
	page.leaf._sync()
	page.leaf.main.pressed.emit()
	hoist.finish_swap()
	check.call(Profile.hero_parts(hero)["weapon"] == "weapon_cannon" and Profile.hero_parts(hero)["body"] == "body_fire", "도면: 조합 장착")
	page.select_slot("weapon")
	page.open_sheet("weapon_roar")
	var east := page.leaf.draft.trial.side_of({ "side": 1 })
	await _turn(PORTRAIT)
	hoist.finish_swap()
	check.call(not page.wide and hoist.hanging.is_empty() and hoist.part("weapon") == "weapon_cannon" and not page.is_sheet_open(), "도면: 매달아 둔 채 세로로 돌리면 지금 조립으로 돌아온다")
	for press: int in 2:
		for cell: Button in page._grid._cells:
			if cell.visible and cell.get_meta("part_id", "") == target:
				card = cell
		_click(card.get_global_rect().get_center())
		await _still(1)
		check.call(Profile.hero_parts(hero)["weapon"] == ("weapon_cannon" if press == 0 else target), "세로 도면: 카드를 %d번 누르면 %s" % [press + 1, ["매달리기만", "조립"][press]])
	hoist.finish_swap()
	check.call(east > 0.0 and page.leaf.draft.trial.side_of({ "side": 1 }) < 0.0, "세로 도면: 오른쪽에 걸어올 길이 없으면 몬스터는 모두 왼쪽에서 온다")
	page.queue_free()
	Profile.data = kept
	await _still(1)


func _haul(from: Vector2, to: Vector2) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.button_mask = MOUSE_BUTTON_MASK_LEFT
	press.position = from
	press.global_position = from
	_view.push_input(press, true)
	for i: int in 8:
		var move := InputEventMouseMotion.new()
		move.position = from.lerp(to, (i + 1) / 8.0)
		move.global_position = move.position
		move.relative = (to - from) / 8.0
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		_view.push_input(move, true)
		await _still(1)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	release.button_mask = 0 as MouseButtonMask
	release.position = to
	release.global_position = to
	_view.push_input(release, true)
	await _still(1)


## 전투 탭: 모든 언어 · 스테이지에서 글이 칸 안에, 바로 가기는 지도와 겹치지 않고, 실제로 눌린다
func _stories(check: Callable) -> void:
	var was: Variant = Profile.setting("language")
	var kept: Dictionary = Profile.data.duplicate(true)
	for id: String in GameDB.stage_ids("forest") + GameDB.stage_ids("pass"):
		Profile.record_stage(id, true, 3)
	for lang: String in GameDB.locales():
		Profile.set_setting("language", lang)
		await _turn(PORTRAIT)
		var page := BattlePage.new()
		_host.add_child(page)
		await _turn(PORTRAIT)
		page.show_chapter("forest")
		page.select_stage("forest_5")
		await _still(2)
		var before := _off_map(page)
		var wrong := PackedStringArray()
		for shape: Vector2i in SHAPES:
			await _turn(shape)
			wrong.append_array(await _story_shape(page, shape.x))
		check.call(wrong.is_empty(), "가로 %s: 전투 탭의 큰 지도 · 챕터 · 스테이지 카드 · 출전이 한 화면에, 글이 칸 안에 %s" % [lang, wrong.slice(0, 4)])
		page.show_chapter("forest")
		page.select_stage("forest_5")
		await _turn(PORTRAIT)
		var moved := _moved(before, _off_map(page))
		check.call(page.scale == Vector2.ONE and moved == 0 and not page._card.tall and is_equal_approx(page.stage_map._grow, 1.0),
				"가로 → 세로 %s: 전투 화면이 원래 자리로 (달라진 칸 %d / %d)" % [lang, moved, before.size()])
		page.queue_free()
		await _still(1)
	Profile.data = kept
	Profile.set_setting("language", was)


## 지도를 밀어 둔 만큼 움직이는 깃발 · 용사를 뺀 자리들 (지도 크기는 남긴다)
func _off_map(page: BattlePage) -> Dictionary:
	var out := _snapshot(page)
	for part: Node in page.stage_map.get_children():
		out.erase(part.get_instance_id())
	out[page.stage_map.get_instance_id()] = Rect2(Vector2.ZERO, page.stage_map.size)
	return out


func _story_shape(page: BattlePage, width: int) -> PackedStringArray:
	var wrong := PackedStringArray()
	var area := page.get_global_rect().grow(1.0)
	var map := page.stage_map.scroll.get_global_rect()
	var column := page.column.get_global_rect()
	if not area.encloses(map) or not area.encloses(page.start_button.get_global_rect()) or map.intersects(column):
		wrong.append("%d 지도 · 출전 자리" % width)
	var frame := page.map_row.get_global_rect()
	for side: Button in page.side_buttons.values():
		var hit := side.get_global_rect()
		if hit.intersects(frame) or hit.intersects(column) or not area.encloses(hit) or side.size.y < 88.0:
			wrong.append("%d 바로 가기가 지도 · 정보와 겹치거나 작음 %s" % [width, hit])
	var rail := page.wings.get_global_rect()
	var pitch := (_host.size.y - 32.0) / 5.0
	for i: int in BattlePage.Layout.RAIL.size():
		var slot := (page.side_buttons[BattlePage.Layout.RAIL[i]] as Button).get_global_rect()
		if absf(slot.get_center().y - _host.global_position.y - 16.0 - pitch * (i + 0.5)) > 1.0 or not is_equal_approx(rail.size.x, 150.0):
			wrong.append("%d 오른쪽 막대가 왼쪽 탭 막대와 짝이 안 맞음 %s" % [width, slot])
	var last := page.start_button.get_global_rect()
	for id: String in BattlePage.Layout.MODES:
		var hit := (page.side_buttons[id] as Button).get_global_rect()
		if absf(hit.position.y - last.position.y) > 1.0 or absf(hit.end.y - last.end.y) > 1.0:
			wrong.append("%d 도전 배너가 출전 단추와 한 줄이 아님 %s" % [width, hit])
	if page.stage_map.size.y < page.stage_map.scroll.size.y - 1.0:
		wrong.append("%d 지도 아래가 빔" % width)
	if page.stage_map.scroll.size.y < page.stage_map.size.y * 0.45:
		wrong.append("%d 지도가 %.2f 만 보임" % [width, page.stage_map.scroll.size.y / page.stage_map.size.y])
	var head := page._head_text
	if head.get_combined_minimum_size().y > page._head_box.size.y + 6.0:
		wrong.append("%d 챕터 머리 넘침 %.0f > %.0f" % [width, head.get_combined_minimum_size().y, page._head_box.size.y])
	for chapter: String in GameDB.chapter_ids():
		page.show_chapter(chapter)
		await _still(1)
		for id: String in GameDB.stage_ids(chapter):
			page.select_stage(id)
			for section: int in 3:
				page._change_section(section)
				var need := FitText.need(page._stage_text, true)
				if need > page._text_box.size.y + 0.5:
					wrong.append("%d %s-%d 글 %.0f > %.0f" % [width, id, section, need, page._text_box.size.y])
				var bold := FitText.need(page._stage_name, false)
				if bold > page._stage_name.size.x + 1.0:
					wrong.append("%d %s-%d 이름 %.0f > %.0f" % [width, id, section, bold, page._stage_name.size.x])
				for line: Label in [page._threat_name, page._stage_note]:
					if line.is_visible_in_tree() and FitText.need(line, false) > line.size.x + 1.0:
						wrong.append("%d %s-%d 칸을 넘는 글 %s" % [width, id, section, line.text])
		var caption := page.start_button.get_theme_font("font").get_string_size(page.start_button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, page.start_button.get_theme_font_size("font_size")).x
		if caption > page.start_button.size.x - 60.0:
			wrong.append("%d %s 출전 글자 넘침" % [width, chapter])
	page.show_chapter("forest")
	page.select_stage("forest_5")
	page._change_section(0)
	page.stage_map._follow_t = 0.0
	page.stage_map.scroll.scroll_vertical = int(page.stage_map.node_at(5).y - page.stage_map.scroll.size.y * 0.5)
	await _still(2)
	var next: Button = page.stage_map._buttons["forest_6"]
	_click(next.get_global_rect().get_center())
	await _still(1)
	if page.stage_id != "forest_6":
		wrong.append("%d 깃발이 안 눌림" % width)
	var opened: Array[bool] = [false]
	page.daily_requested.connect(func() -> void: opened[0] = true, CONNECT_ONE_SHOT)
	_click((page.side_buttons["daily"] as Button).get_global_rect().get_center())
	await _still(1)
	if not opened[0]:
		wrong.append("%d 일일 미션이 안 눌림" % width)
	opened[0] = false
	page.boss_requested.connect(func() -> void: opened[0] = true, CONNECT_ONE_SHOT)
	_click((page.side_buttons["boss"] as Button).get_global_rect().get_center())
	await _still(1)
	if not opened[0]:
		wrong.append("%d 보스 배너가 안 눌림" % width)
	return wrong


## 글이 긴 언어에서도 상점 단이 화면 밖으로 밀리지 않는다 (가장 좁은 태블릿 비율과 16:9)
func _languages(check: Callable) -> void:
	var was: Variant = Profile.setting("language")
	for lang: String in GameDB.locales():
		Profile.set_setting("language", lang)
		await _turn(SHAPES[2])
		var page := ShopPage.new()
		_host.add_child(page)
		page.gacha.animate_switch = false
		var over := PackedStringArray()
		for shape: Vector2i in [SHAPES[2], SHAPES[0]]:
			await _turn(shape)
			for id: String in ShopPage.SECTIONS + ["pool"]:
				await _open(page, id)
				for line: String in _overflow(page):
					over.append("%s %d %s" % [id, shape.x, line])
		check.call(over.is_empty(), "가로 %s: 상점의 모든 단이 화면 안에 %s" % [lang, over])
		page.queue_free()
		await _host.get_tree().process_frame
	Profile.set_setting("language", was)


## 책의 글자: 네 언어 · 세 비율(16:9 · 스팀 덱 16:10 · 4:3)에서 잘리거나 옆 글에 겹치지 않는다
func _lettering(check: Callable) -> void:
	var was: Variant = Profile.setting("language")
	for lang: String in GameDB.locales():
		Profile.set_setting("language", lang)
		var wrong := PackedStringArray()
		for kind: Script in [CharacterPage, WeaponPage]:
			await _turn(SHAPES[0])
			var page: Control = kind.new()
			_host.add_child(page)
			for shape: Vector2i in [SHAPES[0], Vector2i(2048, 1280), SHAPES[2]] + TALL:
				await _turn(shape)
				await _still(2)
				for line: String in _cut_words(page):
					wrong.append("%d %s" % [shape.x, line])
			page.queue_free()
			await _host.get_tree().process_frame
		check.call(wrong.is_empty(), "책 %s: 캐릭터 · 무기 책의 글자가 잘리거나 겹치지 않는다 (%d) %s" % [lang, wrong.size(), wrong.slice(0, 12)])
	Profile.set_setting("language", was)


func _cut_words(page: Control) -> PackedStringArray:
	var out := PackedStringArray()
	for node: Node in page.find_children("*", "Label", true, false):
		var label := node as Label
		if not label.is_visible_in_tree() or label.text == "" or label.autowrap_mode != TextServer.AUTOWRAP_OFF or label.text.contains("\n"):
			continue
		var need := FitText.need(label, false)
		if label.clip_text and need > label.size.x + 1.0:
			out.append("잘림 %s (%d > %d)" % [label.text, need, label.size.x])
	var detail: Control = page.get("_info")
	var strike: Label = detail.get("_strike")
	var damage: Label = detail.get("_damage")
	if strike.is_visible_in_tree() and strike.get_global_rect().position.x < damage.get_global_rect().position.x + FitText.need(damage, false) * damage.get_global_transform().get_scale().x:
		out.append("겹침 %s · %s" % [damage.text, strike.text])
	return out


func _open(page: ShopPage, id: String) -> void:
	page.show_section("gacha" if id == "pool" else id)
	if page._switch != null:
		page._switch.custom_step(1.0)
	if id == "pool":
		page.gacha.open_pool("weapon")
	elif id == "gacha":
		page.gacha.show_home(false)
	for i: int in 3:
		await _host.get_tree().process_frame


## 켜는 순간부터 설정한 방향: 엔진이 읽는 시작 파일과 그 그림. 그림은 「keep」 으로 가져와야 내보낸 빌드에 원본이 들어간다 (빠지면 엔진 로고가 뜬다)
func _startup(check: Callable) -> void:
	check.call(ProjectSettings.get_setting("application/config/project_settings_override") == ScreenMode.START,
			"켤 때: 엔진이 창을 만들기 전에 시작 파일을 읽는다")
	for window: Vector2i in [Vector2i(1280, 720), Vector2i(450, 800)]:
		var file := ScreenMode.start_file(window)
		var path := str(file.get_value("application", "boot_splash/image.template"))
		var image := StartStill.load_image(path)
		var same := true
		for build: String in ["", ".template"]:
			same = same and file.get_value("display", "window/size/window_width_override" + build) == window.x \
					and file.get_value("display", "window/size/window_height_override" + build) == window.y
		var kept := FileAccess.get_file_as_string(path + ".import").contains("importer=\"keep\"")
		check.call(same and kept and image != null and (image.get_width() > image.get_height()) == (window.x > window.y),
				"켤 때: %d×%d 창에 같은 모양의 시작 그림" % [window.x, window.y])
	var first := str(ProjectSettings.get_setting("autoload/StartPicture"))
	check.call(first.ends_with("start_picture.gd") and int(ProjectSettings.get_setting("application/boot_splash/stretch_mode")) == RenderingServer.SPLASH_STRETCH_MODE_COVER,
			"켤 때: 시작 파일이 없어도 창 모양을 보고 그림을 고르고, 그림은 늘 창을 가득 덮는다")
	## 덮은 그림 속 별자리의 크기 = 바로 이어지는 움직이는 별자리의 크기 (다르면 넘어갈 때 튄다)
	for window: Vector2 in [Vector2(1920, 1080), Vector2(2400, 1080), Vector2(1024, 768), Vector2(720, 1280), Vector2(720, 1600), Vector2(768, 1024)]:
		var still := StartStill.load_image(StartStill.path_for(window))
		var full := Vector2(still.get_size())
		var cover := maxf(window.x / full.x, window.y / full.y)
		var shown := minf(full.x, full.y * StartStill.TURN) * cover
		var live := minf(window.x, window.y * StartStill.TURN)
		check.call(absf(shown - live) <= live * 0.01, "켤 때: %d×%d 에서 멈춘 별자리와 움직이는 별자리가 같은 크기 (%.0f · %.0f)" % [window.x, window.y, shown, live])
	for wide: bool in [true, false]:
		var phone := ScreenMode.phone_file(wide)
		check.call(phone.get_value("application", "boot_splash/image.mobile") == (StartStill.WIDE if wide else StartStill.TALL)
				and phone.get_value("display", "window/handheld/orientation") == (DisplayServer.SCREEN_SENSOR_LANDSCAPE if wide else DisplayServer.SCREEN_PORTRAIT),
				"켤 때: 폰도 설정한 방향(%s)과 그 모양의 그림으로 열린다" % ("가로" if wide else "세로"))


func _loading(check: Callable) -> void:
	var logo := Vector2(779, 644)
	for shape: Vector2i in SHAPES + [Vector2i(1920, 1200)]:
		var span := Vector2(1180.0 * shape.x / shape.y, 1180)
		var plan := Plan.new()
		plan.fit(span, 70, 0, true)
		var width := plan.logo_width(logo)
		var badge := Rect2(plan.badge - Vector2(width, width * logo.y / logo.x) * 0.5, Vector2(width, width * logo.y / logo.x))
		var bar := Rect2(plan.gauge - Vector2(Plan.GAUGE_HALF * plan.gauge_scale, 16), Vector2(Plan.GAUGE_HALF * 2.0 * plan.gauge_scale, 90))
		var screen := Rect2(Vector2(70, 0), span - Vector2(70, 0))
		check.call(screen.encloses(badge) and screen.encloses(bar) and not badge.intersects(bar) and width > 380,
				"로딩 %d×%d: 로고와 막대가 화면 안에서 겹치지 않음 (로고 %d)" % [shape.x, shape.y, width])
		var art := plan.picture(Vector2(1.919, 1))
		check.call(art.position.x <= 0.0 and art.end.x >= span.x - 0.5 and badge.end.x <= art.position.x + art.size.x * 0.39,
				"로딩 %d×%d: 키아트가 화면을 덮고 로고가 용사를 가리지 않음" % [shape.x, shape.y])
		plan.fit(span, 70, 0, false)
		var figure := plan.figure(Vector2(408, 612), Vector2(0.5, 0.25))
		check.call(figure.position.y <= 0.0 and figure.end.y >= 1179.0 and plan.gauge.y + 66 < 1180.0
				and plan.words.x + Plan.GAUGE_HALF * 2.0 * plan.gauge_scale < figure.get_center().x,
				"로딩 %d×%d: 출전 글과 막대가 용사 얼굴 왼쪽에" % [shape.x, shape.y])


## 펼친 도감: 등급 봉인을 누르면 그 등급만, 접으면 모두 돌아온다
func _sieved(page: CharacterPage) -> PackedStringArray:
	var out := PackedStringArray()
	var all := page._visible_ids.size()
	CharacterPage.Layout.Spread.expand(page.shelf, true)
	for b: Button in page.shelf.sieve.get_children():
		var grade := str(b.get_meta("grade"))
		b.pressed.emit()
		var wrong := page._visible_ids.filter(func(id: String) -> bool: return Enhance.rarity("character", id) != grade)
		if page._visible_ids.is_empty() or not wrong.is_empty():
			out.append("%s: %d명, 다른 등급 %s" % [grade, page._visible_ids.size(), wrong])
		b.pressed.emit()
		if page._visible_ids.size() != all:
			out.append(grade + " 다시 눌러도 모두 돌아오지 않음")
	page.shelf.sieve.get_child(0).pressed.emit()
	CharacterPage.Layout.Spread.expand(page.shelf, false)
	if page._visible_ids.size() != all or page.shelf.sieve.visible or page.shelf.only_grade != "":
		out.append("접은 뒤 %d / %d명" % [page._visible_ids.size(), all])
	return out


## 펼친 책의 이름 줄: 봉인 → 이름 → 강화 단계 → [날개][원화 보기] 가 겹치지 않고, 소개까지 탭 위에서 끝나며, 원화가 왼쪽 장 안에
func _headed(shelf: CharacterPage.Shelf, crest: Control, level: Label, note: Label, aside: float, where: String) -> PackedStringArray:
	var out := PackedStringArray()
	var title: Label = shelf.info._title
	var ends := title.position.x + FitText.need(title, false)
	if crest.get_rect().end.x > title.position.x or title.position.x - crest.get_rect().end.x > 20.0:
		out.append(where + " 봉인이 이름 앞이 아님")
	if level.visible:
		if level.position.x < ends or level.position.x > ends + 20.0:
			out.append(where + " 강화 단계가 이름 뒤가 아님")
		ends = level.get_rect().end.x
	if ends > aside:
		out.append(where + " 이름이 단추와 겹침")
	if maxf(note.get_rect().end.y, crest.get_rect().end.y) > shelf.info._tab_bar.position.y:
		out.append(where + " 소개가 탭과 겹침")
	var print_area := shelf.album.picture
	if shelf.page.size.x < shelf.page.size.y:
		var sheet := CharacterPage.Shelf.Album.single(shelf.page.size)
		if not sheet.grow(0.5).encloses(print_area) or print_area.size.x < shelf.page.size.x * 0.37:
			out.append(where + " 그림이 종이 밖이거나 작음 %s" % print_area)
		for part: Control in [shelf.controls, shelf.head, shelf.scroll]:
			if not sheet.grow(9.0).encloses(shelf.page.get_global_transform().affine_inverse() * part.get_global_rect()):
				out.append(where + " 종이 밖으로 나간 " + str(part))
		return out
	if print_area.position.x < 36.0 or print_area.end.x > shelf.album.fold - 8.0 or print_area.position.y < 14.0 or print_area.end.y > shelf.page.size.y - 36.0:
		out.append(where + " 그림이 왼쪽 장 밖으로 %s" % print_area)
	return out


## 용사가 늘어도 (지금 14 → 40 이상): 두 줄에 다 못 들어가면 카드 크기를 지키고 밀며, 펼치면 48명까지 한눈에
func _crowd(check: Callable) -> void:
	var small := PackedStringArray()
	for room: Vector2 in [Vector2(730, 262), Vector2(1080, 262), Vector2(600, 420)]:
		for count: int in range(8, 90):
			var look := CharacterPage.Layout.grid(room, count)
			var columns := int(look["columns"])
			var wide := (room.x - 8.0 * (columns - 1)) / columns
			var seen := (room.y + 8.0) / (float(look["height"]) + 8.0)
			var rows := ceilf(float(count) / columns)
			if wide < 78.0 or float(look["height"]) < 80.0 or (rows > seen + 0.05 and fposmod(seen, 1.0) < 0.25):
				small.append("%s %d명: %d열 %.0f×%.0f %.2f줄" % [room, count, columns, wide, look["height"], seen])
	check.call(small.is_empty(), "용사 8~89명: 카드가 읽히는 크기를 지키고, 더 있으면 다음 줄이 걸쳐 보임 %s" % small.slice(0, 3))
	check.call(bool(CharacterPage.Layout.grid(Vector2(730, 262), 14)["all"]) and bool(CharacterPage.Layout.grid(Vector2(730, 634), 48, CharacterPage.Layout.CARD_LOW_ALL)["all"]),
			"용사 14명은 두 줄에, 48명은 펼친 도감에 밀지 않고 모두")
	await _host.get_tree().process_frame
