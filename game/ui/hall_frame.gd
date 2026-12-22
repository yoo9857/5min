## 랭킹 · 설정 · 일시정지의 공통 금속 테두리. 장식 비율을 보존하고 양쪽 기둥만 늘린다.
extends RefCounted

const Trim := preload("res://game/ui/side_trim.gd")
const HALL := preload("res://art/collection/trim/rank_hall.svg")
const DETAILS := preload("res://art/collection/trim/rank_fittings.svg")
const CONSTELLATION := preload("res://art/gacha/circle_outer.png")
const GOLD := Color("ffda83")


class JewelClose extends Control:
	var host: Button

	func _init(b: Button) -> void:
		host = b
		b.self_modulate.a = 0.
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		b.add_child(self)
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for signal_id: Signal in [b.button_down,b.button_up,b.mouse_entered,b.mouse_exited]:
			signal_id.connect(queue_redraw)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO,size).grow(-3. if host.button_pressed else 0.)
		draw_texture_rect_region(DETAILS,r,Rect2(0.,0.,160.,160.),Color.WHITE if not host.button_pressed else Color("d8cad0"))


static func frame(c: Control) -> void:
	var r := Rect2(Vector2.ZERO,c.size)
	var mid := c.size.x*0.5
	Trim._shadow(c,r.grow(-6.),18,19,0.85)
	Trim.band(c,r.grow(-4.),26.,Color("0e1933"),Color("050e20"))
	Trim.band(c,r.grow(-18.),21.,Color("132342"),Color("090e1e"))
	Trim.band(c,Rect2(16.,14.,c.size.x-32.,85.),19.,Color("314873"),Color("0c152c"))
	c.draw_texture_rect_region(CONSTELLATION,Rect2(mid-187.,17.,374.,78.),Rect2(Vector2(0.,0.39)*CONSTELLATION.get_size(),Vector2(1.,0.22)*CONSTELLATION.get_size()),Color("b5d5ff29"))
	Trim._halo(c,mid,58.,390.,81.,Color("3881d150"))
	var half := clampf(c.get_meta("title_half",90.),81.,164.)
	for side: float in [-1.,1.]:
		if c.get_meta("showing_receipt", false):
			break
		var tip := Vector2(mid+side*half,56.)
		var a := Vector2(mid+side*193.,56.)
		c.draw_line(a,tip,Color("eac577"),1.4,true)
		Trim.stone(c,tip,Vector2(7.,8.),GOLD)
		Trim.stone(c,a,Vector2(5.,6.),Color("6bdeff"))
		Trim.stone(c,tip+Vector2(side*15.,0.),Vector2(3.,4.),GOLD)
	var w := r.size.x
	var h := r.size.y
	c.draw_texture_rect_region(HALL,Rect2(0.,0.,w,146.),Rect2(0.,0.,1376.,292.))
	c.draw_texture_rect_region(HALL,Rect2(0.,146.,w,h-228.),Rect2(0.,312.,1376.,30.))
	c.draw_texture_rect_region(HALL,Rect2(0.,h-82.,w,82.),Rect2(0.,348.,1376.,164.))
	Trim._halo(c,mid,98.,180.,12.,Color("ffcd6e80"))
