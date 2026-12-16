## 금속과 보석의 고정 조명을 2배 해상도에 미리 그린다. 창 렌더러가 필요하다.
## godot --path . --script res://tools/art/bake_build_frames.gd
extends SceneTree

const SHEET := preload("res://game/ui/hud/build_frames.gd")
const TRIM := preload("res://tools/art/build_metal.gdshader")
const DEST := "res://art/ui/build_trim.png"


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("A rendering window is required")
		quit(1)
		return
	var target := SubViewport.new()
	target.disable_3d = true
	target.transparent_bg = true
	target.size = Vector2i(SHEET.WIDTH, 2 * SHEET.HEIGHT) * 2
	target.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(target)
	for key: String in SHEET.COLORS:
		var area := SHEET.cell(key)
		var item := ColorRect.new()
		item.position = area.position * 2
		item.size = area.size * 2
		var mat := ShaderMaterial.new()
		mat.shader = TRIM
		mat.set_shader_parameter("extent", area.size)
		mat.set_shader_parameter("tint", SHEET.COLORS[key])
		mat.set_shader_parameter("empty", key == "empty")
		mat.set_shader_parameter("banner", key.begins_with("to_"))
		mat.set_shader_parameter("special", key == "guardian")
		item.material = mat
		target.add_child(item)
	for i: int in 3:
		await RenderingServer.frame_post_draw
	var texture := target.get_texture().get_image()
	var error := texture.save_png(DEST)
	print("HUD trim ", texture.get_size(), " ", error_string(error))
	quit(0 if error == OK else 1)
