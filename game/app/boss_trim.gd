## 레이드 창이 열릴 때 금테의 양옆을 타고 오르는 불티 (틀은 로비 창과 같은 gilt_frame.gd, 보석만 불빛).
extends RefCounted

const Trim := preload("res://game/ui/side_trim.gd")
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
