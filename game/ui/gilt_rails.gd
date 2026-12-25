## 결과 창 테두리의 금빛 잎사귀 장식 (art/ui/battle/result_*.png · tools/art/gen_supply.py). 왼쪽 위 모서리 하나를 네 귀퉁이로 뒤집어 쓰고,
## 옆 테 가운데와 아래 가운데에 하나씩 얹는다. 끝이 가늘어지며 테의 금선에 녹아들어 창 크기가 달라져도 늘이지 않는다.
## 푸른 보석은 결과 색(승리 · 패배 · 무한)으로 물든다 (gilt_rails.gdshader).
extends Control

const FINISH := preload("res://game/ui/gilt_rails.gdshader")
const CORNER := preload("res://art/ui/battle/result_corner.png")
const SIDE := preload("res://art/ui/battle/result_side.png")
const FOOT := preload("res://art/ui/battle/result_foot.png")
## 원화 → 화면 배율. 창이 LOW 보다 낮으면(반 높이) 그만큼 작게
const SCALE := 0.44
const LOW := 250.0
## 모서리 원화에서 보석의 한가운데 · 보석이 테의 모서리에서 안으로 들어오는 길이 · 아래 장식이 올라오는 길이
const GEM := Vector2(71.0, 58.0)
const INSET := 9.0
const FOOT_UP := 4.0
## 옆 장식은 줄기와 보석이 테의 선 위에 온다. 테와 내용 사이가 이보다 좁으면(로비 창) 내용에 닿지 않게 그만큼 작게
const SIDE_ROOM := 34.0
var _pad: Vector2
var _foot: float


func _init(accent: Color, pad: Vector2, foot: float) -> void:
	_pad = pad
	_foot = foot
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var finish := ShaderMaterial.new()
	finish.shader = FINISH
	finish.set_shader_parameter("accent",accent)
	material = finish


func _draw() -> void:
	var h := (size.y+_pad.y+_foot)*.5
	if h<=0. or size.x<100.:
		return
	var k := SCALE*minf(1.,h/LOW)
	for side: int in [-1,1]:
		var mid := Vector2(-_pad.x if side<0 else size.x+_pad.x,h-_pad.y)
		for end: int in [-1,1]:
			draw_set_transform(mid+Vector2(-side*INSET,end*(h-INSET)),0,Vector2(-side,-end)*k)
			draw_texture(CORNER,-GEM)
		draw_set_transform(mid,0,Vector2(-side,1)*k*minf(1.,_pad.x/SIDE_ROOM))
		draw_texture(SIDE,-SIDE.get_size()*.5)
	draw_set_transform(Vector2(size.x*.5,size.y+_foot-FOOT_UP),0,Vector2.ONE*k)
	draw_texture(FOOT,-FOOT.get_size()*.5)
	draw_set_transform(Vector2.ZERO)
