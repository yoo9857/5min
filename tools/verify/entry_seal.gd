## 시작 그림 두 장을 별자리의 첫 장면(age 0)으로 다시 굽는다. 폭 · 높이가 넉넉해 9:21 폰부터 21:9 화면까지 남는 띠가 없다 (game/app/start_picture.gd)
## godot --path . --resolution 540x960 res://tools/verify/entry_seal.tscn
extends Node

const Vault := preload("res://game/app/arrival_vault.gd")
const Picture := preload("res://game/app/start_picture.gd")
const SIZES := { Picture.TALL: Vector2i(540, 1260), Picture.WIDE: Vector2i(1680, 720) }


func _ready() -> void:
	var failed := 0
	for path: String in SIZES:
		var view := SubViewport.new()
		view.size = SIZES[path]
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(view)
		var vault := Vault.new()
		view.add_child(vault)
		vault.sky(Vector2(view.size), 0)
		for i: int in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var frame := view.get_texture().get_image()
		frame.convert(Image.FORMAT_RGB8)
		var result := frame.save_png(path)
		print("DAWN ", path, " ", frame.get_size(), " ", result)
		failed += int(result != OK or not Picture.path_for(Vector2(view.size)) == path)
		view.queue_free()
	get_tree().quit(failed)
