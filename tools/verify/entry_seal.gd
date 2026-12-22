## godot --path . --resolution 540x960 res://tools/verify/entry_seal.tscn
extends Control

const Vault := preload("res://game/app/arrival_vault.gd")


func _ready() -> void:
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_window().size = Vector2i(540, 960)
	size = Vector2(540, 960)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var vault := Vault.new()
	add_child(vault)
	vault.sky(size,0)
	for i: int in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	if frame == null or frame.get_size() != Vector2i(540, 960):
		get_tree().quit(1)
		return
	frame.convert(Image.FORMAT_RGB8)
	var result := frame.save_png("res://art/app/launch/dawn.png")
	print("DAWN ", frame.get_size(), " ", result)
	get_tree().quit(result)
