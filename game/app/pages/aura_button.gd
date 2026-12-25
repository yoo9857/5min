## 용사 · 무기 탭의 「신의 축복」 단추. [강화] · [출전] 과 같은 큰 단추이고 날개 뒤에서 빛살이 천천히 돈다.
## 가로 = 왼쪽 장의 그림 바로 아래, 세로 = 행동 단추 바로 위의 한 줄. 누르면 그 탭의 칸이 골라진 채 창이 열리고, 지금 올릴 수 있는 칸이 있으면 빨간 점이 뜬다
extends RefCounted

const Shelf := preload("res://game/app/pages/collection_layout.gd")
const LobbyButton := preload("res://game/ui/lobby_button.gd")
const TALL := 66.0
const TALL_COMPACT := 56.0
## 책: 높이 · 책 아래에서 떨어진 만큼 · 폭 (그림 폭의 몫, 가장 좁게 · 넓게)
const BOOK_HIGH := 66.0
const BOOK_FOOT := 66.0
const BOOK_WIDE := Vector3(0.84, 270.0, 400.0)


class Entry extends LobbyButton:
	const DOT := Color("ed3759")
	const RAYS := 9
	const BEAT := 0.04
	const SPARK := Color("ffe2a0")
	const WARM := Color("ffa836")
	## 지금 올릴 수 있는 칸이 있나
	var ready_now: Callable
	var lit := false
	var _halo := Control.new()
	var _mark_dot := Control.new()
	var _time := 0.0
	var _wait := 0.0

	func _init(p_ready: Callable) -> void:
		super()
		ready_now = p_ready
		side_mark = "wings"
		symbol_size = 54
		var glow := CanvasItemMaterial.new()
		glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_halo.material = glow
		_halo.clip_contents = true
		for part: Control in [_halo, _mark_dot]:
			part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ShopSkin.place(self, _halo, 12, 7, -12, -10)
		display(Face.BLESS, T.t("radiance.title"), Album.gilt("wings"))
		_symbol.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		accessibility_name = text
		ShopSkin.place(self, _mark_dot, 0, 0, 0, 0)
		_halo.draw.connect(_draw_halo)
		_mark_dot.draw.connect(_draw_dot)
		Profile.currency_changed.connect(refresh.unbind(2))
		Profile.server_state_applied.connect(refresh)

	func refresh() -> void:
		lit = bool(ready_now.call())
		_mark_dot.queue_redraw()

	func _process(delta: float) -> void:
		_time += delta
		_wait -= delta
		if _wait <= 0.0 and is_visible_in_tree():
			_wait = BEAT
			_halo.queue_redraw()

	func _draw_dot() -> void:
		if lit:
			var at := Vector2(size.x - 15.0, 9.0)
			_mark_dot.draw_circle(at, 10.0, Color("ffebbb"), true, -1.0, true)
			_mark_dot.draw_circle(at, 7.6, DOT, true, -1.0, true)

	func _draw_halo() -> void:
		var at := _symbol.position + _symbol.size * 0.5 - _halo.position
		var beat := 0.5 + 0.5 * sin(_time * 1.7)
		var far := _halo.size.x * 0.40
		for i: int in RAYS:
			var way := TAU * i / RAYS + _time * 0.07 + 0.2 * sin(i * 2.4)
			var half := 0.13 + 0.05 * sin(i * 2.4 + _time * 0.6)
			var reach := far * (0.70 + 0.30 * sin(i * 1.7))
			var heart := Color(WARM, 0.34 + 0.12 * beat)
			for side: float in [-half, half]:
				_halo.draw_polygon(PackedVector2Array([at + Vector2.from_angle(way) * 14.0, at + Vector2.from_angle(way + side * 1.6) * 14.0, at + Vector2.from_angle(way + side) * reach, at + Vector2.from_angle(way) * reach]),
						PackedColorArray([heart, Color(WARM, 0.0), Color(WARM, 0.0), Color(WARM, 0.0)]))
		_halo.draw_texture_rect(GLOW, Rect2(at - Vector2(120, 62), Vector2(240, 124)), false, Color(WARM, 0.55 + 0.2 * beat))
		for i: int in 7:
			var life := fposmod(_time * (0.16 + 0.03 * (i % 3)) + i * 0.37, 1.0)
			var spot := Vector2(_halo.size.x * fposmod(i * 0.619 + 0.08, 1.0) + sin(_time + i) * 5.0, _halo.size.y * (1.05 - life * 1.1))
			var side := 9.0 + 5.0 * (i % 3)
			_halo.draw_texture_rect(STAR, Rect2(spot - Vector2.ONE * side * 0.5, Vector2.ONE * side), false, Color(SPARK, sin(life * PI) * 0.8))


static func mount(page: Control, on: bool) -> void:
	var shelf := _shelf(page)
	var b := shelf.aura as Entry
	if b == null:
		b = Entry.new(_ready_to_raise.bind(page))
		b.pressed.connect(func() -> void: page.emit_signal("aura_requested", _pair(page)["character"], _pair(page)["weapon"], "character" if page is CharacterPage else Aura.STRIKE))
		shelf.aura = b
		shelf.detail.add_child(b)
	var home: Control = shelf.detail if on else shelf.column as Control
	if not home.get_children().has(b):
		b.reparent(home, false)
	b.paper = on
	b.custom_minimum_size.y = 0.0 if on else TALL_COMPACT if page.size.y < 800 else TALL
	if not on:
		var under := shelf.controls.get_index()
		shelf.column.move_child(b, under - 1 if b.get_index() < under else under)
	b.refresh()


static func _shelf(page: Control) -> Shelf:
	return (page as CharacterPage).shelf if page is CharacterPage else (page as WeaponPage).shelf


## 책: 왼쪽 장의 그림이 끝나는 곳부터 이 단추가 쓰는 높이 (책의 아래 끝에서)
static func foot() -> float:
	return BOOK_FOOT + BOOK_HIGH


## 책: 그림(spot, 상세 칸의 좌표)의 가운데 아래
static func seat(shelf: Shelf, spot: Rect2) -> void:
	var wide := clampf(spot.size.x * BOOK_WIDE.x, BOOK_WIDE.y, BOOK_WIDE.z)
	var middle := spot.get_center().x
	ShopSkin.pin(shelf.aura, middle - wide * 0.5, spot.end.y, middle + wide * 0.5, spot.end.y + BOOK_HIGH, Rect2())


## 창이 다루는 짝: 용사와 무기
static func _pair(page: Control) -> Dictionary:
	if page is CharacterPage:
		var cls := (page as CharacterPage).viewing()
		return { "character": cls, "weapon": Profile.worn_weapon(cls) }
	return { "character": WeaponPage.target(), "weapon": (page as WeaponPage).viewing() }


static func _ready_to_raise(page: Control) -> bool:
	return Radiance.slots().any(func(slot: Dictionary) -> bool: return Radiance.ready(slot, _pair(page)))


## 보고 있는 것이 바뀌었다 → 빨간 점을 다시 본다
static func tell(shelf: Shelf) -> void:
	if shelf.aura != null:
		(shelf.aura as Entry).refresh()
