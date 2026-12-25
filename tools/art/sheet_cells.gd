## 여백을 잘라 붙인 시트(pack_sheets.py)에서 칸 하나를 원래 크기로 되돌려 읽는다. 검수 그림을 만드는 도구용이고 게임은 SpriteVisual 이 읽는다.
extends RefCounted


static func cell(page: Image, atlas: Dictionary, slot: int) -> Image:
	var size := Vector2i(int(atlas["cell"][0]), int(atlas["cell"][1]))
	var columns := int(atlas["columns"])
	if not atlas.has("rects"):
		return page.get_region(Rect2i(Vector2i(slot % columns, floori(float(slot) / columns)) * size, size))
	var r: Array = atlas["rects"][slot]
	var out := Image.create_empty(size.x, size.y, false, page.get_format())
	out.blit_rect(page, Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])), Vector2i(int(r[4]), int(r[5])))
	return out
