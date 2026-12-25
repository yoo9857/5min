## 무기 그림에서 번져 나오는 빛의 모양: 둘레에 여백을 두고 세 굵기로 흐린 작은 그림 (빨강 = 가까이 · 초록 = 중간 · 파랑 = 넓게).
## 한 번 만들면 다시 읽지 않는다. 셰이더가 매번 여러 번 읽어 흐리는 것보다 싸고, 가는 칼에서도 결이 남지 않는다
class_name WeaponHalo
extends RefCounted

const SIDE := 72
const LEAST := 16
## 흐리게 줄였다 늘리는 칸의 크기 (px)
const NEAR := 1.5
const MID := 3.3
const WIDE := 7.2

## 그림 + 여백의 비율 → 흐린 그림 (같은 무기도 용사 · 화면에 따라 크기가 달라 여백의 비율이 다르다)
static var _made: Dictionary[String, Texture2D] = {}


## whole = 무기 그림의 크기, margin = 둘레 여백 (같은 단위)
static func of(tex: Texture2D, whole: Vector2, margin: float) -> Texture2D:
	if tex == null:
		return null
	var area := whole + Vector2.ONE * margin * 2.0
	var per := SIDE / maxf(area.x, area.y)
	var canvas := Vector2i(maxi(LEAST, roundi(area.x * per)), maxi(LEAST, roundi(area.y * per)))
	var inner := Vector2i(maxi(1, roundi(whole.x * per)), maxi(1, roundi(whole.y * per)))
	var key := "%s|%d|%d|%d" % [_name(tex), inner.x, inner.y, canvas.x]
	if _name(tex) != "" and _made.has(key):
		return _made[key]
	var picture := tex.get_image()
	if picture == null:
		return null
	if picture.is_compressed():
		picture.decompress()
	picture.convert(Image.FORMAT_RGBA8)
	picture.resize(inner.x, inner.y, Image.INTERPOLATE_TRILINEAR)
	var base := Image.create_empty(canvas.x, canvas.y, false, Image.FORMAT_RGBA8)
	base.blit_rect(picture, Rect2i(Vector2i.ZERO, inner), (canvas - inner) / 2)
	var soft: Array[Image] = [_blur(base, NEAR), _blur(base, MID), _blur(base, WIDE)]
	var out := Image.create_empty(canvas.x, canvas.y, false, Image.FORMAT_RGB8)
	for y: int in canvas.y:
		for x: int in canvas.x:
			out.set_pixel(x, y, Color(soft[0].get_pixel(x, y).a, minf(1.0, soft[1].get_pixel(x, y).a * 1.35), minf(1.0, soft[2].get_pixel(x, y).a * 1.9)))
	var halo := ImageTexture.create_from_image(out)
	if _name(tex) != "":
		_made[key] = halo
	return halo


## 그림의 이름표. 객체 번호를 쓰면 그림을 다시 읽을 때마다 새 이름이 되어 기억해 둔 것이 끝없이 쌓인다. 이름이 없는 그림은 기억하지 않는다
static func _name(tex: Texture2D) -> String:
	if tex is AtlasTexture:
		var cut := tex as AtlasTexture
		return "" if cut.atlas == null or cut.atlas.resource_path == "" else "%s%s" % [cut.atlas.resource_path, cut.region]
	return tex.resource_path


static func _blur(from: Image, cell: float) -> Image:
	var small := from.duplicate() as Image
	var size := from.get_size()
	for step: float in [cell * 0.5, cell]:
		small.resize(maxi(3, roundi(size.x / step)), maxi(3, roundi(size.y / step)), Image.INTERPOLATE_TRILINEAR)
	small.resize(size.x, size.y, Image.INTERPOLATE_CUBIC)
	return small


## 그림이 바뀌었을 때 (개발용 자동 갱신)
static func clear_cache() -> void:
	_made.clear()
