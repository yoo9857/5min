## 전투 화면의 판 (tools/art/bake_hud.py 가 머리 장식 원화에서 자른다): 짙은 남색 에나멜 + 얇은 금테. 테마의 상자로도 쓰고 (글자 · 단추의 바탕) 그냥 그리기도 한다 (paint).
##   navy = 알려 주는 것 · wine = 급한 것, 고른 것 · key = 누르는 단추 · frame = 가운데가 뚫린 테 (미니맵)
class_name HudPlate
extends StyleBox

const SKINS: Dictionary[String, Texture2D] = { "navy": preload("res://art/ui/battle/plate_navy.png"), "wine": preload("res://art/ui/battle/plate_wine.png"),
		"key": preload("res://art/ui/battle/plate_key.png"), "frame": preload("res://art/ui/battle/plate_frame.png") }
const STUD := preload("res://art/ui/battle/crest_stud.png")
## 그림은 한 칸의 GRAIN 배 · 둘레의 그림자 폭 · 늘이지 않는 모서리 (칸)
const GRAIN := 3.3
const SHADOW := 24.0 / GRAIN
const CORNER := 50.0 / GRAIN
## 옆으로 되풀이하는 판은 양끝을 더 넓게 지킨다 (bake_hud.py 의 CORNER)
const ENDS := 84.0 / GRAIN

var skin := ""
var tint := Color.WHITE
var corner := 1.0


func _init(plate := "navy", pad := Vector2.ZERO, k := 1.0, tone := Color.WHITE) -> void:
	skin = plate
	tint = tone
	corner = k
	content_margin_left = pad.x
	content_margin_right = pad.x
	content_margin_top = pad.y
	content_margin_bottom = pad.y


func _draw(item: RID, r: Rect2) -> void:
	lay(item, skin, r, corner, tint)


static func paint(canvas: CanvasItem, plate: String, r: Rect2, k := 1.0, tone := Color.WHITE) -> void:
	lay(canvas.get_canvas_item(), plate, r, k, tone)


## k = 테와 모서리의 크기 (작은 쪽지는 작게)
static func lay(item: RID, plate: String, r: Rect2, k := 1.0, tone := Color.WHITE) -> void:
	var long := plate in ["navy", "wine"]
	k = minf(k, minf(r.size.x / ((ENDS if long else CORNER) * 2.0 + 1.0), r.size.y / (CORNER * 2.0 + 1.0)))
	if k <= 0.0:
		return
	var tex := SKINS[plate]
	var s := k / GRAIN
	var margin := Vector2(SHADOW + (ENDS if long else CORNER), SHADOW + CORNER) * GRAIN
	RenderingServer.canvas_item_add_set_transform(item, Transform2D(Vector2(s, 0.0), Vector2(0.0, s), r.position - Vector2.ONE * SHADOW * k))
	RenderingServer.canvas_item_add_nine_patch(item, Rect2(Vector2.ZERO, r.size / s + Vector2.ONE * SHADOW * GRAIN * 2.0), Rect2(Vector2.ZERO, tex.get_size()), tex.get_rid(), margin, margin,
			RenderingServer.NINE_PATCH_TILE if long else RenderingServer.NINE_PATCH_STRETCH, RenderingServer.NINE_PATCH_STRETCH, plate != "frame", tone)
	RenderingServer.canvas_item_add_set_transform(item, Transform2D.IDENTITY)


## 판의 양끝에 박은 금 마름모 못
static func stud(canvas: CanvasItem, at: Vector2, px: float) -> void:
	canvas.draw_texture_rect(STUD, Rect2(at - Vector2.ONE * px * 0.5, Vector2.ONE * px), false)
