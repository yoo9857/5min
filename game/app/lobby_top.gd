## 로비 위 막대의 오른쪽: 골드 · 보석 · 보물 상자(재화 서랍, lobby_pouch)를 담은 금테 판 하나, 그 옆에 지구본(공식 커뮤니티) · 톱니바퀴(설정).
## 숫자를 채우는 것은 로비가 한다.
extends RefCounted

const LobbyButton := preload("res://game/ui/lobby_button.gd")
const Plate := preload("res://game/ui/gilt_plate.gd")
const CHIP_ICON := 40.0
## 금테 판의 폭 (골드 · 보석 · 상자 칸의 합), 판의 위아래 자리, 상자 칸의 폭. 아직 상자가 없으면 두 칸이 판을 나눠 쓴다
const PLATE_WIDTH := 348.0
const PLATE := Vector2(0, 56)
const CHEST_WIDTH := 72.0
const NIGHT := Color("0a1330")
## 판의 왼쪽 끝 잎사귀를 비켜 가는 여백
const LEAF := { "coin": 12.0, "gem": 6.0 }
## 지구본 · 톱니바퀴 단추와 위 막대 칸 사이 (세로 화면 720 에 다섯 칸)
const TOOL_WIDTH := 64.0
const GAP := 5


static func tool(bar: HBoxContainer, face: LobbyButton.Face, key: String, action: Callable) -> void:
	var b := LobbyButton.new()
	b.custom_minimum_size = Vector2(TOOL_WIDTH, 60)
	b.display(face)
	b.accessibility_name = T.t(key)
	b.tooltip_text = b.accessibility_name
	b.pressed.connect(action)
	bar.add_child(b)


## 한 칸의 폭: 상자가 있을 때 · 없을 때
static func share(chest: bool) -> float:
	return (PLATE_WIDTH - CHEST_WIDTH - GAP * 2.0) * 0.5 if chest else (PLATE_WIDTH - GAP) * 0.5


## 돌려주는 줄 = 그림 · 숫자
static func chip(lobby: Lobby, bar: HBoxContainer, kind: String) -> HBoxContainer:
	var b := LobbyButton.new()
	b.display(LobbyButton.Face.COIN if kind == "coin" else LobbyButton.Face.GEM)
	b.pressed.connect(lobby.open_currency_shop.bind(kind))
	b.custom_minimum_size = Vector2(share(false), 60)
	bar.add_child(b)
	lobby._wallet_buttons[kind] = b
	if kind == "coin":
		var bed := Control.new()
		bed.show_behind_parent = true
		bed.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bed.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		bed.draw.connect(frame.bind(bed, Rect2(0, PLATE.x, PLATE_WIDTH, PLATE.y), 0.0))
		b.add_child(bed)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShopSkin.place(b, row, LEAF[kind], PLATE.x, -3, PLATE.x + PLATE.y, Rect2(0, 0, 1, 0))
	var icon := IconView.create(kind, CHIP_ICON, Color.WHITE, false)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var plus := Control.new()
	plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plus.draw.connect(func() -> void: LobbyButton.plus(plus, Vector2(35, 34), false, 0.60))
	icon.add_child(plus)
	row.add_child(_amount(22, ShopSkin.IVORY, HORIZONTAL_ALIGNMENT_CENTER))
	return row


## 서랍의 한 줄: 그림 · 이름 · 수량 · (+) 자리. 돌려주는 것 = 수량 글자
static func ledger(b: LobbyButton, art: Texture2D, title: String) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShopSkin.place(b, row, 8, 0, -48, 0)
	var picture := TextureRect.new()
	picture.texture = art
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.custom_minimum_size = Vector2.ONE * CHIP_ICON
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(picture)
	var caption := _amount(21, Color("cfdcf6"), HORIZONTAL_ALIGNMENT_LEFT)
	caption.text = title
	var fitted := [0.0]
	caption.resized.connect(func() -> void:
		if absf(fitted[0] - caption.size.x) > 0.5:
			fitted[0] = caption.size.x
			BattlePage.fit_font(caption, [21, 19, 17, 15, 13], Vector2(caption.size.x, 0.0)))
	row.add_child(caption)
	var amount := _amount(23, Color("ffe6a4"), HORIZONTAL_ALIGNMENT_RIGHT)
	amount.size_flags_horizontal = Control.SIZE_SHRINK_END
	amount.clip_text = false
	row.add_child(amount)
	return amount


static func _amount(px: int, tone: Color, side: HorizontalAlignment) -> Label:
	var out := UiTheme.label("0", px, tone)
	out.add_theme_constant_override("outline_size", 3)
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.horizontal_alignment = side
	out.clip_text = true
	return out


## 다른 창과 같은 손그림 금테와 남색 바탕. scale = gilt_plate 의 배율
static func frame(c: Control, r: Rect2, scale: float) -> void:
	c.draw_style_box(UiTheme.box(NIGHT, NIGHT, 0, 0, 14), r.grow(-4.0))
	Plate.paint(c, "stat", r, scale)
