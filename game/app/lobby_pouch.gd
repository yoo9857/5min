## 재화 서랍: 상단 금테 판(lobby_top)의 오른쪽 칸에 든 보물 상자. 누르면 상자가 열리며 같은 폭의 판이 그 아래로 이어져 펼쳐진다.
## 한 줄 = 그림 · 이름 · 수량, 누르면 그것을 얻는 곳으로 간다. 재화 목록은 Materials: 몇 개가 되어도 상자는 그대로다 (재화 그림을 늘어놓지 않는다)
extends Control

signal source_requested(from: String)

const LobbyButton := preload("res://game/ui/lobby_button.gd")
const Top := preload("res://game/app/lobby_top.gd")
const SHUT_CHEST := preload("res://art/story/chest_closed.png")
const OPEN_CHEST := preload("res://art/story/chest_open.png")
const CHEST_SIDE := 47.0
## 펼친 판: 한 줄의 높이, 줄 둘레의 여백 (양옆 · 위 · 아래), 위 판의 뒤로 숨는 길이, 금테 원화의 배율
const STEP := 54.0
const RIM := Vector3(13.0, 6.0, 15.0)
const TUCK := 26.0
const FRAME := 0.27
const OPEN_SEC := 0.30
const SHUT_SEC := 0.18
const BOUNCE_SEC := 0.42
const SHINE_SEC := 1.1
const FRONT := 40

var handle := Button.new()
var chips: Dictionary[String, LobbyButton] = {}
var opened := false
var _amounts: Dictionary[String, Label] = {}
var _items: Dictionary[String, Dictionary] = {}
## 방금 얻은 재화의 그림: 손잡이에 잠깐 떠오른다
var _fresh: Texture2D
## 상자가 열리거나 닫힌 뒤 튀어 오르는 몫
var _bounce := 1.0
var _had: Dictionary[String, int] = {}
var _outside := Button.new()
var _fold := Control.new()
var _drawer := Control.new()
var _coin: Control
var _gem: Control
var _spread := 0.0
var _shine := 0.0
var _move: Tween


## row = 상단 막대, coin · gem = 그 안의 두 칸. 상자는 보석 칸의 오른쪽에 선다
func _init(row: Container, coin: Control, gem: Control) -> void:
	_coin = coin
	_gem = gem
	row.sort_children.connect(_seat, CONNECT_DEFERRED)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for b: Button in [_outside, handle]:
		b.focus_mode = Control.FOCUS_NONE
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_outside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_outside.pressed.connect(shut)
	ClickFx.sounds(_outside, "")
	_outside.hide()
	add_child(_outside)
	_drawer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drawer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_drawer.draw.connect(_draw_drawer)
	_fold.clip_contents = true
	_fold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fold)
	_fold.add_child(_drawer)
	for item: Dictionary in Materials.all():
		var key := str(item["id"])
		var chip := LobbyButton.new()
		chip.halo = Materials.tone(item)
		chip.more = str(item.get("from", "")) != ""
		chip.display(LobbyButton.Face.MATERIAL)
		chip.pressed.connect(func() -> void:
			shut()
			source_requested.emit(str(item.get("from", ""))))
		_drawer.add_child(chip)
		_amounts[key] = Top.ledger(chip, load(str(item["art"])) as Texture2D, Materials.title(item))
		chips[key] = chip
		_items[key] = item
	handle.custom_minimum_size = Vector2(Top.CHEST_WIDTH, 60)
	handle.accessibility_name = T.t("top.pouch")
	handle.tooltip_text = handle.accessibility_name
	handle.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	handle.set_meta(ClickFx.KEEP_SCALE, true)
	handle.draw.connect(_draw_handle)
	handle.pressed.connect(func() -> void:
		if not shut():
			open())
	ClickFx.sounds(handle, "paper_open")
	row.add_child(handle)
	row.move_child(handle, gem.get_index() + 1)


func _ready() -> void:
	set_process(false)
	Profile.currency_changed.connect(refresh.unbind(2))
	Profile.server_state_applied.connect(refresh)
	_gem.item_rect_changed.connect(_seat)
	resized.connect(_seat)
	refresh()
	_seat.call_deferred()


## 보이는 칩들 (플레이어가 아는 재화)
func shown() -> Array[LobbyButton]:
	return chips.values().filter(func(chip: LobbyButton) -> bool: return chip.visible)


func _tall() -> float:
	return STEP * shown().size() + RIM.y + RIM.z


## 판은 위 판의 아래 테 뒤에서 통째로 내려온다: 폭이 같아 한 판이 길어지는 것처럼 보인다
func _seat() -> void:
	var at := get_global_transform().affine_inverse() * _coin.global_position + Vector2(0, Top.PLATE.x + Top.PLATE.y - 3.0)
	var tall := _tall()
	var down := tall * _spread
	_fold.position = at
	_fold.size = Vector2(Top.PLATE_WIDTH, down)
	_drawer.position = Vector2(0.0, down - tall - TUCK)
	_drawer.size = Vector2(Top.PLATE_WIDTH, tall + TUCK)
	var row := shown()
	for i: int in row.size():
		row[i].size = Vector2(Top.PLATE_WIDTH - RIM.x * 2.0, STEP)
		row[i].position = Vector2(RIM.x, TUCK + RIM.y + STEP * i)
	_drawer.queue_redraw()
	handle.queue_redraw()


func refresh() -> void:
	for key: String in chips:
		var amount := Profile.currency(key)
		if _had.has(key) and amount > _had[key] and is_visible_in_tree():
			chips[key].flash()
			_fresh = load(str(_items[key]["art"])) as Texture2D
			_shine = 1.0
			set_process(true)
		_had[key] = amount
		_amounts[key].text = Lobby._short_number(amount)
		chips[key].accessibility_name = "%s %d" % [Materials.title(_items[key]), amount]
		chips[key].tooltip_text = chips[key].accessibility_name
		chips[key].visible = Materials.known(_items[key])
	handle.visible = not shown().is_empty()
	for cell: Control in [_coin, _gem]:
		cell.custom_minimum_size.x = Top.share(handle.visible)
	if not handle.visible:
		shut()
	_seat()


func open() -> void:
	opened = true
	z_index = FRONT
	_outside.show()
	_hop()
	_slide(1.0, OPEN_SEC, Tween.TRANS_CUBIC)
	for chip: LobbyButton in shown():
		_move.parallel().tween_callback(chip.flash).set_delay(OPEN_SEC * 0.55)


## 열려 있었으면 접고 true (뒤로 가기)
func shut() -> bool:
	if not opened:
		return false
	opened = false
	_outside.hide()
	_hop()
	_slide(0.0, SHUT_SEC, Tween.TRANS_CUBIC)
	return true


## 상자가 살짝 튀어 오른다
func _hop() -> void:
	_bounce = 0.0
	set_process(true)


func _slide(to: float, sec: float, curve: Tween.TransitionType) -> void:
	if _move != null:
		_move.kill()
	_move = create_tween()
	_move.tween_method(_pull, _spread, to, sec).set_trans(curve).set_ease(Tween.EASE_OUT)


func _pull(share: float) -> void:
	_spread = share
	if share <= 0.0 and not opened:
		z_index = 0
	_seat()


func _process(delta: float) -> void:
	_shine = maxf(0.0, _shine - delta / SHINE_SEC)
	_bounce = minf(1.0, _bounce + delta / BOUNCE_SEC)
	handle.queue_redraw()
	if _shine <= 0.0 and _bounce >= 1.0:
		set_process(false)


## 위 판과 같은 금테. 위 판 바로 아래는 그늘이 진다
func _draw_drawer() -> void:
	LobbyButton.gilt(_drawer, Rect2(Vector2.ZERO, _drawer.size), "stat", FRAME)
	for i: int in range(1, shown().size()):
		var y := TUCK + RIM.y + STEP * i
		LobbyButton.thread(_drawer, Vector2(RIM.x + 6, y), Vector2(_drawer.size.x - RIM.x - 6, y))
	var dark := Color("03050dd0")
	var from := -_drawer.position.y
	var wide := _drawer.size.x
	_drawer.draw_polygon(PackedVector2Array([Vector2(2, from), Vector2(wide - 2, from), Vector2(wide - 2, from + 13), Vector2(2, from + 13)]),
			PackedColorArray([dark, dark, Color(dark, 0.0), Color(dark, 0.0)]))


## 상자 칸: 칸막이 · 상자 · 펼침 표시. 재화를 얻으면 그 그림이 상자에서 떠올랐다 들어간다
func _draw_handle() -> void:
	var at := Vector2(25, Top.PLATE.x + Top.PLATE.y * 0.5)
	var press := 0.93 if handle.get_draw_mode() == BaseButton.DRAW_PRESSED else 1.0
	var lit := 0.75 if handle.is_hovered() or opened else 0.50
	var hop := sin(_bounce * PI) * (1.0 - _bounce)
	_drawn(LobbyButton.GLOW, at, Vector2(92, 80), Color("ffb648", minf(1.0, lit + 0.5 * sin(_shine * PI))))
	LobbyButton.thread(handle, Vector2(-2, 11), Vector2(-2, Top.PLATE.y - 11))
	var open_now := _spread > 0.45
	_drawn(OPEN_CHEST if open_now else SHUT_CHEST, at + Vector2(0, (-3.0 if open_now else 0.0) - 6.0 * hop), Vector2(1.0 - 0.10 * hop, 1.0 + 0.16 * hop) * CHEST_SIDE * (1.06 if open_now else 1.0) * press, Color.WHITE)
	var tip := Vector2(54, at.y)
	var bend := lerpf(3.5, -3.5, _spread)
	var arrow := PackedVector2Array([tip + Vector2(-5.5, -bend), tip + Vector2(0, bend), tip + Vector2(5.5, -bend)])
	handle.draw_polyline(arrow, LobbyButton.EDGE, 6.0, true)
	handle.draw_polyline(arrow, Color("ffd277"), 3.0, true)
	if _fresh != null and _shine > 0.0:
		var rise := sin(_shine * PI)
		_drawn(_fresh, at + Vector2(0, -12.0 * rise), Vector2.ONE * (26.0 + 16.0 * rise), Color(1, 1, 1, rise))


func _drawn(tex: Texture2D, at: Vector2, extent: Vector2, tint: Color) -> void:
	handle.draw_texture_rect(tex, Rect2(at - extent * 0.5, extent), false, tint)
