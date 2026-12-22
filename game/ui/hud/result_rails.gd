## 한 장의 좌우 금속 테를 거울처럼 펼친다. 어깨와 모래시계는 같은 비율로, 둘 사이 각인만 세로 길이를 바꾼다.
extends Control

const ART := preload("res://art/ui/result_aegis.svg")
const FINISH := preload("res://game/ui/hud/result_rails.gdshader")
const ORIGIN := Vector2(40,32)
const CAP := 104.
const TIP := 146.
const CENTER := 448.
const SPINE := Rect2(-40,CAP,78,CENTER-TIP-CAP)
const WING := Rect2(-40,-32,224,CAP+32)
const PLUME := Rect2(-40,CENTER-TIP,78,TIP)
const CLASP := Rect2(43,355,138,46)
const SEAL := Rect2(76,185,72,126)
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
	var scale_y := minf(1.,h/385.)
	for side: int in [-1,1]:
		var x := -_pad.x if side<0 else size.x+_pad.x
		var mid := Vector2(x,h-_pad.y)
		for end: int in [-1,1]:
			draw_set_transform(mid+Vector2(0,end*h),0,Vector2(-side,-end*scale_y))
			var reach := h/scale_y
			_patch(WING,WING)
			_patch(Rect2(-40,CAP,78,reach-CAP-TIP),SPINE)
			_patch(Rect2(-40,reach-TIP,78,TIP),PLUME)
		var s := lerpf(.79,.92,scale_y)
		draw_set_transform(mid+Vector2(side*2,0),0,Vector2(-side*s,s))
		_patch(Rect2(-31,-63,72,126),SEAL)
	draw_set_transform(Vector2.ZERO)
	_patch(Rect2(size.x*.5-86.,size.y+_foot-33.,172.,57.),CLASP)


func _patch(place: Rect2, part: Rect2) -> void:
	draw_texture_rect_region(ART,place,Rect2((part.position+ORIGIN)*3.,part.size*3.))
