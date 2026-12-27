## 가로 화면 (game/app/screen_mode.gd · docs/DESIGN.md 「가로 화면」): 로비 탭 막대가 가로 = 왼쪽 세로 막대 · 세로 = 아래 막대로
## 바뀌고 화면을 돌리면 다시 맞추는지, 편집기 · 테스트 첫 실행은 세로 그대로인지, 설정 글자.
extends RefCounted

const NavBar := preload("res://game/app/lobby_nav.gd")
const TABS: Array[Dictionary] = [
	{ "id": "character", "label": "nav.character" }, { "id": "tower", "label": "nav.tower" },
	{ "id": "battle", "label": "nav.battle" }, { "id": "weapon", "label": "nav.weapon" }, { "id": "gacha", "label": "nav.gacha" },
]


func run(check: Callable, root: Node) -> void:
	await _nav(check, root)
	_gacha_cards(check)
	check.call(not bool(Profile.setting("landscape")), "가로 화면: 편집기 · 테스트에서는 첫 실행도 세로 (내보낸 PC 빌드만 가로로 시작)")
	check.call(T.t("settings.landscape") != "settings.landscape", "가로 화면: 설정 줄 글자가 있다")


func _nav(check: Callable, root: Node) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(2276, 1280)
	root.add_child(view)
	var host := Control.new()
	host.size = Vector2(view.size)
	view.add_child(host)
	var page := Control.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(page)
	var top_row := Control.new()
	top_row.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	host.add_child(top_row)
	var nav := NavBar.new()
	nav.setup(TABS, SafeArea.margins(view), func(_id: String) -> void: pass)
	host.add_child(nav)
	var backing := Control.new()
	host.add_child(backing)
	nav.place(page, top_row, backing, 92.0)
	nav.select("battle", false)
	await root.get_tree().process_frame
	var cells: Array = nav.cells.values().map(func(n: Dictionary) -> Button: return n["cell"])
	var first: Button = cells[0]
	var last: Button = cells[cells.size() - 1]
	var labels := nav.cells.values().filter(func(n: Dictionary) -> bool: return (n["label"] as Label).visible).size()
	check.call(nav.size.x == NavBar.BAR_HEIGHT and last.position.y > first.position.y and is_equal_approx(first.position.x, last.position.x),
			"가로 화면: 로비 탭이 왼쪽 세로 막대 (폭 %d, 칸이 위에서 아래로)" % nav.size.x)
	check.call(page.offset_left == NavBar.BAR_HEIGHT and page.offset_bottom == 0.0 and labels == TABS.size(),
			"가로 화면: 페이지는 막대 오른쪽 전부 · 칸 이름 %d개 모두 보임" % labels)
	view.size = Vector2i(720, 1280)
	host.size = Vector2(view.size)
	await root.get_tree().process_frame
	labels = nav.cells.values().filter(func(n: Dictionary) -> bool: return (n["label"] as Label).visible).size()
	check.call(nav.size.y == NavBar.BAR_HEIGHT and last.position.x > first.position.x and page.offset_left == 0.0
			and page.offset_bottom == -NavBar.BAR_HEIGHT and labels == 1,
			"가로 화면: 세로로 돌리면 아래 막대 · 페이지는 막대 위 · 이름은 고른 칸만")
	SafeArea.pretend = { "short": 393.0, "top": 59.0, "bottom": 34.0, "side": 59.0, "wide_bottom": 21.0 }
	await _shape(view, host, Vector2i(720, 1560))
	var notch := page.offset_top
	await _shape(view, host, Vector2i(2776, 1280))
	check.call(notch > 190.0 and page.offset_top == 92.0 and top_row.offset_top == NavBar.TOP_ROW_DOWN and backing.offset_bottom == 92.0 and nav.offset_top == 92.0,
			"가로 화면: 노치 폰을 세로에서 돌리면 위의 노치 여백이 사라진다 (%.0f → %.0f)" % [notch, page.offset_top])
	check.call(-page.offset_bottom < 25.0 and page.offset_left - NavBar.BAR_HEIGHT > 145.0, "가로 화면: 아래에 빈 띠를 남기지 않고 (%.0f) 옆의 노치는 비킨다" % -page.offset_bottom)
	await _shape(view, host, Vector2i(720, 1560))
	check.call(is_equal_approx(page.offset_top, notch), "가로 화면: 다시 세로로 돌리면 노치 여백도 돌아온다")
	SafeArea.pretend = {}
	view.queue_free()


func _shape(view: SubViewport, host: Control, shape: Vector2i) -> void:
	view.size = shape
	host.size = Vector2(shape)
	for i: int in 3:
		await view.get_tree().process_frame


## 10회 뽑기 카드: 가로 화면에서도 세로 화면과 같은 비율 (폭으로만 재면 카드가 넓어져 겹치고 잘렸다)
func _gacha_cards(check: Callable) -> void:
	var Card := preload("res://game/app/pages/summon_card.gd")
	var view := Vector2(2276, 1280)
	var a: Rect2 = Card.grid_slot(view, view * 0.5, 10, 0)
	var b: Rect2 = Card.grid_slot(view, view * 0.5, 10, 1)
	var tall: Rect2 = Card.grid_slot(Vector2(720, 1280), Vector2(360, 640), 10, 0)
	check.call(a.size.y >= a.size.x * 1.6 and not a.intersects(b) and a.position.y >= 0.0 and a.end.y <= view.y,
			"가로 화면: 10회 뽑기 카드가 세로 비율 · 겹치지 않음 %s" % a.size)
	check.call(tall.size.x < 720.0 * 0.2, "가로 화면: 세로 화면의 뽑기 카드 폭은 그대로 %s" % tall.size)

