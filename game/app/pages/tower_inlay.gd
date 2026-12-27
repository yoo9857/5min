## 부품 하나가 결합되는 순간에만 그 부품 카드의 테두리를 따라간다. 칸이 재사용되면 원래 부품과 함께 사라진다.
extends Control

const STAR := preload("res://art/gacha/spark_star.png")
const SOFT := preload("res://art/gacha/spark_dot.png")
const GOLD := Color("ffb244")
const HIGHLIGHT := Color("fffbe0")
const DURATION := 0.68
const ROUTE := [Vector2(0,0.018),Vector2(0.46,0.018),Vector2(0.495,0.145),Vector2(0.495,0.855),Vector2(0.46,0.982),Vector2(0.,0.982)]
const TIMES := [0.,0.38,0.42,0.58,0.62,1.]
var _elapsed := 0.
var _tint := GOLD
var part_id := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var glow := CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = glow
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			stop())
	stop()


func trace(at: Rect2, id: String, accent: Color) -> void:
	position = at.position
	size = at.size
	part_id = id
	_tint = accent
	_elapsed = 0.
	show()
	set_process(true)
	queue_redraw()


func stop() -> void:
	part_id = ""
	set_process(false)
	hide()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed>=DURATION:
		stop()
	else:
		queue_redraw()


func _point(t: float, side: float) -> Vector2:
	for i: int in range(1,TIMES.size()):
		if t <= TIMES[i]:
			var part := inverse_lerp(TIMES[i-1],TIMES[i],t)
			var q: Vector2 = ROUTE[i-1].lerp(ROUTE[i],part)
			return Vector2(0.5+q.x*side,q.y)*size
	return size*Vector2(0.5,0.982)


func _draw() -> void:
	var k := _elapsed/DURATION
	var cursor := smoothstep(0.,0.75,k)
	var fade := 1.-smoothstep(0.7,0.98,k)
	var hue := _tint.lerp(GOLD,cursor)
	for side: float in [-1.,1.]:
		var tip := _point(cursor,side)
		var prev := tip
		for i: int in 10:
			var t := cursor - (i+1)*0.018
			if t<0.:
				break
			var point := _point(t,side)
			draw_line(prev,point,Color(hue,fade*(1.-i*0.1)),3.-0.2*i,true)
			prev = point
		draw_texture_rect(SOFT,Rect2(tip-Vector2.ONE*24.,Vector2.ONE*48.),false,Color(hue,fade))
		draw_texture_rect(STAR,Rect2(tip-Vector2.ONE*18.,Vector2.ONE*36.),false,Color(HIGHLIGHT,fade))
	var shine := smoothstep(0.58,0.77,k)*(1.-smoothstep(0.78,1.,k))
	draw_texture_rect(SOFT,Rect2(size*Vector2(0.02,0.89),size*Vector2(0.96,0.18)),false,Color(GOLD,shine))
