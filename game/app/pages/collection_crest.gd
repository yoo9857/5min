## 등급 표식: 종이에 찍은 봉인. 등급마다 색과 문양이 다르다 (그림 = tools/art/gen_album.py, 순서 = Album.TONES)
extends Control

const Album := preload("res://game/app/pages/collection_album.gd")
var rarity := "rare"


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func display(id: String) -> void:
	if rarity != id:
		rarity = id
		queue_redraw()


func _draw() -> void:
	Album.seal(self, Rect2(Vector2.ZERO, size), rarity)
