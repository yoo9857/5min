## 전장 HUD의 철제 틀과 용의 날개를 조합한 골짜기 입구.
extends RefCounted

const Trim := preload("res://game/ui/side_trim.gd")
const FRAME := preload("res://art/ui/kit_battle/dialog.png")
const DARK := Color("140f1a")
const EMBER := Color("ff5516")
const LIGHT := Color("ffe5a0")


class Spark extends Control:
	var progress := 1.0:
		set(value):
			progress = value
			queue_redraw()

	func _draw() -> void:
		if progress >= 1.0:
			return
		var bounds := get_parent_control().size
		var alpha := sin(progress * PI)
		var y := lerpf(49, bounds.y-49, progress) - position.y
		for x: float in [12.0-position.x, bounds.x-12.0-position.x]:
			Trim._halo(self,x,y-28,32,201,Color(EMBER,0.86*alpha))
			Trim._halo(self,x,y,48,69,Color(LIGHT,alpha))
			draw_texture_rect(Trim.STAR,Rect2(x-24,y-24,48,48),false,Color(LIGHT,alpha))
			for i: int in 8:
				var dx := sin(i*5.3+progress*3.2)*15.0
				var origin := Vector2(x+dx,y-i*13.0)
				draw_line(origin,origin+Vector2(1,5),Color(LIGHT,alpha*(1.0-i/8.0)),2,true)


static func paint(c: Control, dragon: Texture2D) -> void:
	var w := c.size.x
	var h := c.size.y
	if w < 440 or h < 150:
		return
	var mid := w * 0.5
	var r := Rect2(Vector2.ZERO, c.size)
	Trim._shadow(c, r.grow(-5), 28, 16, 0.82)
	Trim._skin(c, FRAME, r, Vector2(49,49), 1.02, Color("ffcfa4"))
	Trim.band(c, r.grow(-19), 20, Color("240f1abb"), Color("09091acc"))
	Trim._surface(c, Rect2(20,19,w-40,88), 17, Trim.LEATHER, Color("c55437"), Color("421934"))
	Trim._halo(c, mid, 71, w-55, 108, Color("ff521caa"))
	Trim._halo(c, mid, h-68, w-51, 134, Color("fe4a166d"))
	for sign_x: int in [-1,1]:
		var x := mid + sign_x*(mid-12)
		var badge := mid + sign_x*(mid-74)
		Trim._halo(c, badge, 59, 105, 88, Color("ff9f368c"))
		Trim._disc(c, Vector2(badge,58), 36, Color("1a0b16"), Color("9b543a"))
		var src := Rect2(13 if sign_x<0 else 308,134,191,184)
		var wing := Rect2(mid + sign_x*155-56,20,112,81)
		c.draw_texture_rect_region(dragon, wing, src, Color("ffd591"))
		for y: float in [45.0,h-45.0]:
			var dy := 1 if y < 60 else -1
			_fin(c,Vector2(x,y),dy)
		Trim._halo(c,x,h*0.5,24,h*0.66,Color("ff3a134a"))
		Trim.stone(c,Vector2(x,h*0.5),Vector2(9,21),Trim.GOLD)
		Trim.stone(c,Vector2(x,h*0.5),Vector2(6,15),EMBER)
	Trim.band(c,Rect2(mid-130,24,260,71),30,DARK,Color("663629"))
	Trim.band(c,Rect2(mid-127,26,254,66),28,LIGHT,Color("b96621"))
	Trim.band(c,Rect2(mid-124,28,248,62),26,Color("661b1a"),Color("210f1b"))
	Trim._halo(c,mid,63,241,49,Color("e6411c71"))
	Trim.band(c,Rect2(21,104,w-42,6),3,Color("fbd184"),Color("743221"))
	Trim._halo(c,mid,106,437,18,Color("ff852eed"))
	Trim.stone(c,Vector2(mid,106),Vector2(24,13),Trim.GOLD)
	Trim.stone(c,Vector2(mid,106),Vector2(16,10),EMBER)
	Trim._halo(c,mid,106,48,27,Color("ffd2659f"))


static func _fin(c: Control, at: Vector2, dy: int) -> void:
	var tip := at + Vector2(0,dy*83)
	var root := at - Vector2(0,dy*33)
	for width: int in [11,9,6]:
		var v := Vector2(width,0)
		var tone := DARK if width == 11 else Trim.GOLD if width == 9 else Color("702515")
		c.draw_polygon(PackedVector2Array([root,at+v,tip,at-v]), PackedColorArray([tone,tone.darkened(0.38),tone,tone.lightened(0.32)]))
	Trim._halo(c,at.x,at.y,45,86,Color("ff4b1275"))
	Trim.stone(c,at,Vector2(9,21),EMBER)
	c.draw_texture_rect(Trim.STAR,Rect2(at-Vector2(13,13),Vector2(26,26)),false,LIGHT)
