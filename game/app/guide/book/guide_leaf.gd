## 가이드북 한 장의 밑바탕. 펼칠 때마다(open) 지금 내 상태로 새로 짓는다: 용사 · 무기의 강화 단계, 가진 재료, 오늘 받은 것이 늘 맞는다.
## 숫자는 모두 게임이 쓰는 표에서 읽는다 → 밸런스를 바꿔도 안내가 틀리지 않는다
extends VBoxContainer

## 그 일을 하는 화면으로 (guide_book.gd 의 WAYS) · 다른 장으로
signal left(where: String)
signal turned(chapter: String)

const Kit := preload("res://game/app/guide/book/guide_kit.gd")

var wide := false
var room := Vector2.ZERO


func open(area: Vector2, broad: bool) -> void:
	room = area
	wide = broad
	custom_minimum_size.x = room.x
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 10 if wide else 14)
	rebuild()


func rebuild() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_build()


## 이 장이 쓰는 그림 파일 가운데 여러 장인 것. 책을 펴면 뒤에서 미리 읽어 두어 장을 넘길 때 멈칫하지 않는다 (guide_book.gd _stock)
static func pictures() -> Array[String]:
	return []


func _build() -> void:
	pass
