## 용사 · 무기 탭의 [오로라] 단추: 보고 있는 것의 오로라 창(AuraSheet)을 연다. 날개 단추와 같은 모양 (책 = 금 단추, 세로 = 그림 위 남색 칸)
extends RefCounted

const Shelf := preload("res://game/app/pages/collection_layout.gd")
const WIDTH := 62.0
const TALL := 74.0
const GAP := 8.0
const DOT := 8.0


static func mount(page: Control, host: Control, on: bool) -> void:
	var shelf := _shelf(page)
	var b := shelf.aura
	if b == null:
		b = Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		b.tooltip_text = T.t("aura.title")
		b.accessibility_name = b.tooltip_text
		b.draw.connect(func() -> void:
			if b.icon == null:
				Shelf.Album.token(b, "aura")
			if _ready_to_raise(page):
				var at := Vector2(b.size.x - DOT, DOT)
				b.draw_circle(at, DOT, Color("ffebbb"), true, -1.0, true)
				b.draw_circle(at, DOT - 2.0, Color("ed3759"), true, -1.0, true))
		Profile.currency_changed.connect(b.queue_redraw.unbind(2))
		Profile.server_state_applied.connect(b.queue_redraw)
		b.pressed.connect(_open.bind(page))
		shelf.aura = b
		host.add_child(b)
		shelf.purse = DragonPurse.new()
		shelf.purse.pressed.connect(_raid.bind(page))
		host.add_child(shelf.purse)
	elif not host.is_ancestor_of(b):
		b.reparent(host, false)
		shelf.purse.reparent(host, false)
	if b.has_meta("book") and bool(b.get_meta("book")) == on:
		return
	b.set_meta("book", on)
	shelf.purse.look = DragonPurse.Look.BOOK if on else DragonPurse.Look.TALL
	b.icon = null if on else Shelf.Album.AURA
	for state: String in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, _face(on, state == "normal"))
	b.queue_redraw()


static func _shelf(page: Control) -> Shelf:
	return (page as CharacterPage).shelf if page is CharacterPage else (page as WeaponPage).shelf


static func _face(on: bool, resting: bool) -> StyleBox:
	if on:
		return StyleBoxEmpty.new()
	return UiTheme.box(Color("182342e8") if resting else Color("2b3d68"), Color("dcbc82"), 1, 0, 16)


## at = 책에서는 오른쪽 끝에서 떨어진 만큼, 세로에서는 위에서 내려온 만큼. 발톱 · 비늘 판은 책에서는 단추 왼쪽, 세로에서는 단추 아래
static func seat(shelf: Shelf, on: bool, at: float) -> void:
	var b := shelf.aura
	if b == null:
		return
	var wide := shelf.purse.custom_minimum_size.x
	if on:
		ShopSkin.pin(b, -at - WIDTH, 2, -at, 42, Rect2(1, 0, 0, 0))
		ShopSkin.pin(shelf.purse, -at - WIDTH - GAP - wide, 3, -at - WIDTH - GAP, 41, Rect2(1, 0, 0, 0))
	else:
		ShopSkin.pin(b, 22, at, 22 + TALL, at + TALL, Rect2())
		ShopSkin.pin(shelf.purse, 22, at + TALL + GAP, 22 + TALL, at + TALL + GAP + 70, Rect2())


## 책의 이름 줄에서 단추와 판이 차지하는 폭
static func room(shelf: Shelf) -> float:
	return WIDTH + 8.0 + (shelf.purse.custom_minimum_size.x + GAP if shelf.purse != null and shelf.purse.visible else 0.0)


static func _raid(page: Control) -> void:
	page.emit_signal("raid_requested")


static func _open(page: Control) -> void:
	page.emit_signal("aura_requested", _pair(page)["character"], _pair(page)["weapon"])


## 단추가 여는 창의 두 줄: 용사와 무기
static func _pair(page: Control) -> Dictionary:
	if page is CharacterPage:
		var cls := (page as CharacterPage).viewing()
		return { "character": cls, "weapon": Profile.worn_weapon(cls) }
	return { "character": WeaponPage.target(), "weapon": (page as WeaponPage).viewing() }


## 창을 열면 지금 바로 올릴 수 있는 것이 있나 (빨간 점)
static func _ready_to_raise(page: Control) -> bool:
	var pair := _pair(page)
	return Aura.POOLS.any(func(pool: String) -> bool: return Aura.check(pool, str(pair[pool])) == Aura.OK)


## 보고 있는 것이 바뀌었다 → 빨간 점을 다시 본다
static func tell(shelf: Shelf) -> void:
	if shelf.aura != null:
		shelf.aura.queue_redraw()
