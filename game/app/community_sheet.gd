## 「공식 커뮤니티」 창: 게임 밖으로 나가는 카드 두 장 (디스코드 · 공식 홈페이지). 로비 위 막대의 지구본 단추가 어느 탭에서나 연다.
## 처음 열 때 만들고 그림도 그때 읽는다 → 로비를 여는 시간과 메모리에 얹지 않는다. 디스코드 카드는 초대 주소가 있을 때만 (Community.invite).
class_name CommunitySheet
extends ColorRect

const Opt := preload("res://game/ui/option_skin.gd")
const PICTURE := "res://art/ui/social/%s.webp"
const PICTURE_HEIGHT := 200.0
const BUTTON_HEIGHT := 78.0
const LIST_HEIGHT := 720.0
const SHADE := Color("060e21")

var discord_button: Button
var site_button: Button


## 카드의 그림: 모서리에 맞춰 자르고, 글이 앉는 아래쪽을 어둡게
class Scene extends Control:
	var _art: Texture2D

	func _init(id: String) -> void:
		_art = load(PICTURE % id) as Texture2D
		custom_minimum_size.y = PICTURE_HEIGHT
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		var whole := _art.get_size()
		var part := Vector2(minf(whole.x, whole.y * size.x / size.y), minf(whole.y, whole.x * size.y / size.x))
		draw_texture_rect_region(_art, Rect2(Vector2.ZERO, size), Rect2((whole - part) * 0.5, part))
		var at := [0.3, 0.58, 1.0]
		var dark := [0.0, 0.78, 0.96]
		for i: int in at.size() - 1:
			var y := Vector2(at[i], at[i + 1]) * size.y
			draw_polygon(PackedVector2Array([Vector2(0, y.x), Vector2(size.x, y.x), Vector2(size.x, y.y), Vector2(0, y.y)]),
					PackedColorArray([Color(SHADE, dark[i]), Color(SHADE, dark[i]), Color(SHADE, dark[i + 1]), Color(SHADE, dark[i + 1])]))
		draw_rect(Rect2(Vector2.ZERO, size), Color(Opt.GOLD, 0.7), false, 2.0)


func _ready() -> void:
	var list := Opt.scroll(Opt.mount(self, "community", T.t("community.title")), LIST_HEIGHT)
	list.add_theme_constant_override("separation", 16)
	discord_button = Community.button(BUTTON_HEIGHT, true)
	if discord_button != null:
		_card(list, "discord", discord_button)
	site_button = Community.site_button(BUTTON_HEIGHT, true)
	_card(list, "site", site_button)


func _card(list: VBoxContainer, id: String, go: Button) -> void:
	var plate := Opt.Plate.new(16)
	list.add_child(plate)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	plate.add_child(box)
	var scene := Scene.new(id)
	box.add_child(scene)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.alignment = BoxContainer.ALIGNMENT_END
	words.add_theme_constant_override("separation", 2)
	ShopSkin.place(scene, words, 18, 10, -18, -12)
	for line: Array in [["title", 32, Opt.GOLD], ["body", 23, Opt.IVORY]]:
		var label := UiTheme.label(T.t("community.%s.%s" % [id, line[0]]), int(line[1]), line[2])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_constant_override("outline_size", 5)
		label.add_theme_color_override("font_outline_color", SHADE)
		words.add_child(label)
	box.add_child(go)
