## 전투 탭의 배치. 세로 = 챕터 머리 → 별 막대 → 지도 → 스테이지 카드 → 출전이 위에서 아래로.
## 가로: 지도(위에 아무것도 올리지 않는다) → 정보 단(챕터 판 → 스테이지 카드) → 화면 오른쪽 끝의 바로 가기 막대.
## 맨 아랫줄 = 싸우러 가는 곳: 무한 · 보스 · 랭킹 배너와 출전 단추. 매일 받는 것 다섯은 막대에 — 로비 왼쪽 탭 막대(다섯 칸)의 거울 짝.
## 두 배치는 같은 부품을 옮겨 쓴다.
extends RefCounted

const ShortcutButton := preload("res://game/app/pages/story_shortcut.gd")
const Brief := preload("res://game/app/pages/stage_brief.gd")
const Paint := preload("res://game/app/pages/summon_skin.gd")
const Trim := preload("res://game/ui/side_trim.gd")
const Look := preload("res://game/app/pages/shortcut_look.gd")
const NIGHT := Color("0a1026")
const GOLD := Color("eac183")
const PAD := 14.0
const GAP := 14.0
const RAIL: Array[String] = ["attendance", "daily", "event", "mail", "invite"]
const MODES: Array[String] = ["endless", "boss", "ranking"]
## 챕터 판: 머리 · 별 막대 높이와 둘 사이, 별 막대의 좌우 · 아래 여백
const HEAD := 108.0
const TRACK := 78.0
const STEP := 8
const TRACK_PAD := Vector2(20, 16)
const ARROW := Vector2(94, 76)
## 챕터 글이 판의 위 테두리에 닿지 않게 내리는 만큼
const DROP := 14.0
const START := 96.0
## 깃발이 세로 화면과 같은 크기로 보이는 지도 폭. 지도가 더 넓으면 깃발 · 발자국 · 용사도 같이 커진다
const MAP_USUAL := 800.0
## 긴 폰에서 지도가 이보다 넓으면 위아래로 보이는 스테이지가 줄어든다 → 남는 폭은 정보 단이 쓴다
const MAP_MOST := 950.0
const RIGHT := Rect2(1, 0, 0, 1)


static func arrange(page: BattlePage, on: bool) -> void:
	var board: Control = page
	if not on:
		board = page.column
	page.map_row.reparent(board, false)
	_shortcuts(page, on)
	if not on:
		page.column.move_child(page.map_row, page._track.get_index() + 1)
		ShopSkin.pin(page.column, BattlePage.SIDE, 0, -BattlePage.SIDE, -10)
		page.stage_map.enlarge(1.0, false)
		page._track.show()
	page.wings.visible = on
	page.modes.visible = on
	page._headline.vertical = on
	page._headline.add_theme_constant_override("separation", 0 if on else int(BattlePage.HEAD_GAP))
	page._tag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if on else Control.SIZE_FILL
	page._track.custom_minimum_size.y = TRACK if on else StarTrack.HEIGHT
	page._track.pad = TRACK_PAD if on else Vector2.ZERO
	page._head_text.offset_top = DROP if on else 0.0
	_head(page, HEAD if on else BattlePage.HEAD_HEIGHT)
	for arrow: Button in [page._prev, page._next]:
		arrow.custom_minimum_size = ARROW if on else BattlePage.ARROW_SIZE
		page.dress_arrow(arrow, on)
	page._card.size_flags_vertical = Control.SIZE_EXPAND_FILL if on else Control.SIZE_SHRINK_END
	page._card.tall = on
	page._fill_card()
	page.start_button.clip_text = on
	page.stage_map.set_selected(page.stage_id)
	page.queue_redraw()
	page.column.queue_redraw()


static func _shortcuts(page: BattlePage, on: bool) -> void:
	for side: Control in page.sides:
		side.visible = not on
	if not on:
		_dress(page, BattlePage.SIDE_LEFT, page.sides[0], ShortcutButton.Shape.MAP)
		_dress(page, BattlePage.SIDE_RIGHT, page.sides[1], ShortcutButton.Shape.MAP)
		for side: Control in page.sides:
			page._place_shortcuts(side)
		return
	_dress(page, RAIL, page.wings, ShortcutButton.Shape.RAIL)
	_dress(page, MODES, page.modes, ShortcutButton.Shape.BANNER)


static func _dress(page: BattlePage, ids: Array[String], host: Control, shape: ShortcutButton.Shape) -> void:
	for id: String in ids:
		var b: ShortcutButton = page.side_buttons[id]
		b.reparent(host, false)
		b.shape = shape
		b.view = load(str(Look.SCENES[id][0])) as Texture2D if shape == ShortcutButton.Shape.BANNER else null
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.queue_redraw()


## 배너의 둘째 줄: 잠겼으면 여는 조건, 기록이 있으면 내 기록, 없으면 겨루는 기준. 좁은 화면을 위해 짧은 글도 함께
static func tell(page: BattlePage) -> void:
	var best := EndlessPlan.clock(Profile.raid_best_ms() / 1000.0)
	var sec := Profile.endless_best_sec()
	var lines: Dictionary[String, Array] = {
		"endless": [T.t("endless.best", [EndlessPlan.clock(sec), Profile.endless_best_ring()]), EndlessPlan.clock(sec)],
		"boss": [T.t("boss.ready.best") + " " + best, best],
		"ranking": ["%s %d" % [T.t("ranking.stars"), Profile.total_stars()]],
	}
	if sec <= 0.0:
		lines["endless"] = [T.t("ranking.endless_note")]
	if Profile.raid_best_ms() <= 0:
		lines["boss"] = [T.t("ranking.boss_note")]
	if not EndlessPlan.unlocked():
		lines["endless"] = _opens("endless.unlock_stage")
	if not ShortcutButton.boss_unlocked():
		lines["boss"] = _opens("boss.unlock_stage") if bool(GameDB.bal("boss.enabled", false)) else [T.t("boss.closed")]
	for id: String in MODES:
		var b: ShortcutButton = page.side_buttons[id]
		b.notes.assign(lines[id])
		b.queue_redraw()


static func _opens(key: String) -> Array:
	var code := GameDB.stage_code(str(GameDB.bal(key, "")))
	return [T.t("boss.locked", [code, ""]).replace("  ", " "), code]


static func _head(page: BattlePage, height: float) -> void:
	page._head_box.custom_minimum_size.y = height
	page._head_row.custom_minimum_size.y = height


## 챕터 머리 = 꼬리표 · 이름 · 부제 세 줄. 줄이 높은 글꼴(일본어)에서는 그만큼 키운다.
## 별 막대가 없는 닫힌 챕터는 머리가 그 자리까지 차지해, 챕터를 넘겨도 아래 카드가 움직이지 않는다
static func seat(page: BattlePage) -> void:
	var need := page._tag.get_combined_minimum_size().y + 4.0
	for line: Array in [[page._title, BattlePage.TITLE_SIZES[0]], [page._subtitle, BattlePage.SUBTITLE_SIZES[0]]]:
		var label: Label = line[0]
		need += label.get_theme_font("font").get_height(int(line[1]))
	var starry := page._track.modulate.a > 0.0
	page._track.visible = starry
	_head(page, maxf(HEAD, need) + (0.0 if starry else TRACK + STEP))
	page.column.queue_redraw()


static func fit(page: BattlePage) -> void:
	seat(page)
	var k := page.scale.x
	var bar := Look.Nav.BAR_HEIGHT / k
	var side := clampf(maxf(page.size.x * 0.335, page.size.x - bar - PAD * 2.0 - GAP - MAP_MOST), 424.0, 720.0)
	var edge := -bar - PAD - GAP - side
	ShopSkin.pin(page.map_row, PAD, PAD, edge, -PAD - START - STEP)
	ShopSkin.pin(page.modes, PAD, -PAD - START, edge, -PAD, Rect2(0, 1, 1, 0))
	ShopSkin.pin(page.column, -bar - PAD - side, PAD, -bar - PAD, -PAD, RIGHT)
	ShopSkin.pin(page.wings, -bar, 0, 0, 0, RIGHT)
	var step := Look.step(page.size.y, k, RAIL.size())
	for i: int in RAIL.size():
		var b: ShortcutButton = page.side_buttons[RAIL[i]]
		b.unit = k
		var top := Look.Nav.RAIL_PAD / k + step * i
		ShopSkin.pin(b, 0, top, bar, top + step, Rect2())
	page.column.add_theme_constant_override("separation", STEP)
	page._card.custom_minimum_size.y = 0
	page.start_button.custom_minimum_size.y = START
	page.stage_map.enlarge(clampf((page.size.x - bar - PAD * 2.0 - GAP - side) / MAP_USUAL, 1.0, 1.35), true)
	page.fit_start()
	page.queue_redraw()
	page.wings.queue_redraw()


## 바탕 = 지금 챕터의 지도 그림을 밤빛으로 가라앉힌 것
static func backdrop(page: BattlePage) -> void:
	var area := Rect2(Vector2.ZERO, page.size)
	page.draw_rect(area, NIGHT)
	_scenery(page, page, area, 0.5, Color("27355a"), 0.0)
	Paint.vignette(page, area, Color(NIGHT, 0.2), Color(NIGHT, 0.72))


## cut = 깎인 모서리 (금테 안의 판은 테두리와 같은 팔각형으로 오린다)
static func _scenery(page: BattlePage, c: Control, area: Rect2, at: float, tint: Color, cut: float) -> void:
	if page.scenery == null:
		return
	var full := page.scenery.get_size()
	var crop := area.size * minf(full.x / area.size.x, full.y / area.size.y)
	var from := (full - crop) * Vector2(0.5, at)
	if cut <= 0.0:
		c.draw_texture_rect_region(page.scenery, area, Rect2(from, crop), tint)
		return
	var shape := Look.octagon(area, cut)
	var uv := PackedVector2Array()
	for p: Vector2 in shape:
		uv.append((from + (p - area.position) / area.size * crop) / full)
	c.draw_colored_polygon(shape, tint, uv, page.scenery)


## 챕터 판: 스테이지 카드와 같은 금테 안에 챕터의 풍경을 옅게 깔고, 넘김 화살표 뒤에는 둥근 받침
static func plaque(page: BattlePage) -> void:
	var c := page.column
	var last: Control = page._track if page._track.visible else page._head_row
	var area := Rect2(0, 0, c.size.x, last.get_rect().end.y)
	if area.size.y < 60.0:
		return
	Brief.frame(c, area)
	var inside := area.grow(-10.0)
	_scenery(page, c, inside, 0.12, Color("6579ab"), 13.0)
	Trim.band(c, inside, 13.0, Color(NIGHT, 0.2), Color(NIGHT, 0.88))
	var half := Vector2(inside.size.x * 0.5, inside.size.y)
	Paint.vignette(c, Rect2(inside.position, half), Color(NIGHT, 0.0), Color(NIGHT, 0.62), true)
	Paint.vignette(c, Rect2(inside.position + Vector2(half.x, 0), half), Color(NIGHT, 0.62), Color(NIGHT, 0.0), true)
	for arrow: Button in [page._prev, page._next]:
		var at := page._head_row.position + arrow.get_rect().get_center()
		var ink := 0.35 if arrow.disabled else 1.0
		c.draw_circle(at, 29.0, Color(NIGHT, 0.55 + 0.35 * ink), true, -1, true)
		c.draw_arc(at, 29.0, 0, TAU, 48, Color(GOLD, 0.95 * ink), 2.0, true)
		c.draw_arc(at, 25.0, 0, TAU, 48, Color(GOLD, 0.3 * ink), 1.0, true)


static func rail(page: BattlePage) -> void:
	Look.bar(page.wings, page.scale.x, RAIL.size())
