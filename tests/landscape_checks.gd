## 가로 화면 (game/app/screen_mode.gd · docs/DESIGN.md 「가로 화면」): 로비 탭 막대가 가로 = 왼쪽 세로 막대 · 세로 = 아래 막대로
## 바뀌고 화면을 돌리면 다시 맞추는지, 가운데 띠, 편집기 · 테스트 첫 실행은 세로 그대로인지, 설정 글자.
extends RefCounted

const NavBar := preload("res://game/app/lobby_nav.gd")
const TABS: Array[Dictionary] = [
	{ "id": "character", "label": "nav.character" }, { "id": "tower", "label": "nav.tower" },
	{ "id": "battle", "label": "nav.battle" }, { "id": "weapon", "label": "nav.weapon" }, { "id": "gacha", "label": "nav.gacha" },
]


func run(check: Callable, root: Node) -> void:
	await _nav(check, root)
	_band(check)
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
	nav.place(page, top_row, 92.0)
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
	view.queue_free()


func _band(check: Callable) -> void:
	var row := Control.new()
	ScreenMode.band(row, true, 0.3)
	var wide := is_equal_approx(row.anchor_left, 0.2) and is_equal_approx(row.anchor_right, 0.8)
	ScreenMode.band(row, false, 0.3)
	check.call(wide and row.anchor_left == 0.0 and row.anchor_right == 1.0, "가로 화면: 가운데 띠 = 화면 너비 20~80%, 세로는 끝까지")
	row.free()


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

