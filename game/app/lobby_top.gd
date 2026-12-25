## 로비 위 막대의 오른쪽 네 칸: 골드 · 보석 · 지구본(공식 커뮤니티) · 톱니바퀴(설정). 숫자를 채우는 것은 로비가 한다.
extends RefCounted

const LobbyButton := preload("res://game/ui/lobby_button.gd")
const CHIP_ICON := 40.0
const CHIP_PAD_X := 4.0
const CHIP_WIDTH := 169.0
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


## 돌려주는 줄 = 그림 · 숫자 · (+) 자리
static func chip(lobby: Lobby, bar: HBoxContainer, kind: String) -> HBoxContainer:
	var b := LobbyButton.new()
	b.display(LobbyButton.Face.COIN if kind == "coin" else LobbyButton.Face.GEM)
	b.pressed.connect(lobby.open_currency_shop.bind(kind))
	b.custom_minimum_size = Vector2(CHIP_WIDTH, 60)
	bar.add_child(b)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShopSkin.place(b, row, CHIP_PAD_X, 0, -CHIP_PAD_X, -2)
	var icon := IconView.create(kind, CHIP_ICON, Color.WHITE, false)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var amount := UiTheme.label("0", 22, ShopSkin.IVORY)
	amount.add_theme_constant_override("outline_size", 3)
	amount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	amount.clip_text = true
	row.add_child(amount)
	var plus := Control.new()
	plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plus.custom_minimum_size.x = 41
	row.add_child(plus)
	lobby._wallet_buttons[kind] = b
	return row
