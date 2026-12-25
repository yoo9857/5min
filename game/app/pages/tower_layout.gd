## 타워 탭의 배치. 세로 = 작업대 → 부위 칸 → 보관함이 위에서 아래로.
## 가로 = 타워 책: 왼쪽 장은 조립 도면(tower_draft), 오른쪽 장은 부품을 읽고 고르는 자리(tower_leaf). 탑 모형 · 보관함 · 추천 장착은 같은 것을 옮겨 쓴다.
extends RefCounted

const Forge := preload("res://game/app/pages/tower_skin.gd")
const Album := preload("res://game/app/pages/collection_album.gd")
const Action := preload("res://game/ui/lobby_button.gd")


static func arrange(page: TowerPage, on: bool) -> void:
	page._sheet.dismiss()
	page._book.dismiss()
	if page.leaf == null:
		page.leaf = TowerPage.Leaf.new()
		page.leaf.setup(page)
	var leaf := page.leaf
	if on:
		Album.BookArt.open()
		leaf.draft.bonded.dress()
	page._column.visible = not on
	page._stage.reparent((leaf.draft as Control) if on else page._bench, false)
	page._inventory.reparent((leaf.shelf as Control) if on else page._column, false)
	page._auto.reparent((leaf.actions as Control) if on else page._preset_choices, false)
	page._guide.visible = not on
	page._grid.broad = on
	Album.dress_bar(page._grid.scroll.get_v_scroll_bar(), on)
	page._auto.paper = on
	page._auto.side_mark = "recommend" if on else ""
	if on:
		leaf.draft.move_child(page._stage, leaf.draft._rope.get_index() + 1)
		leaf.actions.move_child(page._auto, 0)
		ShopSkin.pin(page._inventory, 0, 0, 0, 0)
		page._auto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page._auto.display(Action.Face.ENHANCE, T.t("tower.auto"), Forge.RECOMMEND)
	else:
		page._bench.move_child(page._stage, 1)
		page._column.move_child(page._inventory, page._toolbar.get_index() + 1)
		Forge.scrollbar(page._grid.scroll.get_v_scroll_bar())
		Forge.action(page._auto, false, T.t("tower.auto"), Forge.RECOMMEND)
		ShopSkin.pin(page._stage, 10, 9, 10, -27, Rect2(0, 0, 0.42, 1))
	leaf.open(on)
	page._clear_filters()


static func fit(page: TowerPage) -> void:
	if page.wide:
		page.leaf.fit()
		return
	fit_bench(page)
	var compact := page.tight()
	page._column.add_theme_constant_override("separation", 6 if compact else 9)
	page._tools.custom_minimum_size.y = 48 if compact else 54
	page._slot_strip.custom_minimum_size.y = 77 if compact else 89
	page._toolbar.custom_minimum_size.y = 47 if compact else 51
	page._book.compact(compact)
	page._info.add_theme_constant_override("separation", 4 if compact else 9)
	page._headline.add_theme_font_size_override("font_size", 27 if compact else 32)


## 세로 작업대의 높이: 능력치 글이 다 들어가게
static func fit_bench(page: TowerPage) -> void:
	page._bench.custom_minimum_size.y = maxf(page._info.get_combined_minimum_size().y + 28., clampf(roundf(page.size.y * 0.279), 232., 375.))


## 세로 작업대: 고른 부위의 이름표와 그 부위를 잇는 선
static func guide(page: TowerPage) -> void:
	var board := page._guide
	if page._book.visible or page._assembly.is_busy() or page._stage.size.x < 160.:
		return
	var bounds := page._assembly.slot_bounds(page._slot)
	var target := bounds.get_center()
	var y := clampf(target.y,24.,page._stage.size.y-30.)
	var x := maxf(70.,bounds.position.x-9.)
	var start := Vector2(60.,y)
	var end := Vector2(x,y)
	board.draw_line(start,end,Forge.INK,4.,true)
	board.draw_line(start,end,Forge.GOLD,1.5,true)
	board.draw_circle(end,4.5,Forge.GOLD,true,-1.,true)
	var title := T.t(TowerPage.SLOT_KEYS[page._slot])
	var width := board.get_theme_default_font().get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
	var rect := Rect2(2,y-17.,clampf(width+18.,62.,minf(86.,x-9.)),34.)
	Forge.Trim.band(board,rect,8.,Forge.GOLD,Forge.METAL)
	Forge.Trim.band(board,rect.grow(-1.5),7.,Color("253e64"),Forge.INK)
	Forge.stamp(board,title,rect.grow(-6.),17,Forge.LIGHT)
