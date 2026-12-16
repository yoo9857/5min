## 전투 버튼의 테두리 원본과 위치. tools/art/bake_build_frames.gd 도 같은 표를 읽는다.
extends RefCounted

const HEIGHT := 166
const WIDTH := 568
const BASIC := 113
const SPECIAL := 190
const SWITCH := 94
const COLORS := {
	"arrow": Color("f0582d"), "cannon": Color("ffac38"), "laser": Color("c95dff"),
	"ice": Color("30baff"), "heal": Color("26da8b"), "guardian": Color("9964ff"),
	"to_special": Color("a053ee"), "to_basic": Color("2bb8c8"), "empty": Color("77809f")
}


static func cell(id: String) -> Rect2:
	match id:
		"to_special":
			return Rect2(0, HEIGHT, SWITCH, HEIGHT)
		"to_basic":
			return Rect2(SWITCH, HEIGHT, SWITCH, HEIGHT)
		"guardian":
			return Rect2(2 * SWITCH, HEIGHT, SPECIAL, HEIGHT)
		"empty":
			return Rect2(2 * SWITCH + SPECIAL, HEIGHT, SPECIAL, HEIGHT)
		_:
			var index := COLORS.keys().find(id)
			return Rect2(maxi(0, index) * BASIC, 0, BASIC, HEIGHT)


static func select_frame(material: ShaderMaterial, id: String) -> void:
	var area := cell(id)
	var atlas_size := Vector2(WIDTH, 2 * HEIGHT)
	var p := area.position / atlas_size
	var s := area.size / atlas_size
	material.set_shader_parameter("slice", Vector4(p.x, p.y, s.x, s.y))
