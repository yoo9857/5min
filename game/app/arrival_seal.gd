## 출전 화면의 수호검과 양쪽으로 번지는 빛.
extends RefCounted

const BLADE := preload("res://art/app/launch/skyblade.svg")
const Trim := preload("res://game/ui/side_trim.gd")


static func ray(c: CanvasItem, p: Vector2, reach: Vector2, tint: Color) -> void:
	var base := p - reach
	var end := p + reach
	var n := reach.normalized().orthogonal() * maxf(0.9,reach.length() * 0.014)
	var tail := Color(tint,0)
	c.draw_polygon(PackedVector2Array([base,p+n,end,p-n]),PackedColorArray([tail,tint,tail,tint]))


static func gleam(c: CanvasItem, p: Vector2, scale: float, tint: Color) -> void:
	Trim._halo(c,p.x,p.y,scale*3.8,scale*3.8,tint)
	ray(c,p,Vector2(0,scale*0.87),Color(Color.WHITE,tint.a))
	ray(c,p,Vector2(scale,0),tint)
	c.draw_texture_rect(Trim.STAR,Rect2(p-Vector2.ONE*scale*0.55,Vector2.ONE*scale*1.1),false,Color(Color.WHITE,tint.a))


static func gauge(c: Control, at: Vector2, ratio: float, age: float, tint: Color) -> void:
	var left := at-Vector2(249,0)
	var limit := left+Vector2(ratio*498.,0)
	var frame := Rect2(left-Vector2(9,7),Vector2(516,14))
	var shade := Color("101326")
	var pearl := Color("fff0bc")
	var brass := Color("bb8052")
	var glow := Color(tint,0.52)
	Trim._halo(c,at.x,at.y,612,85,Color(tint,.15))
	Trim.band(c,frame.grow(3),10,Color("281d34"),Color("050616"))
	Trim.band(c,frame.grow(1),9,pearl,brass)
	Trim.band(c,frame,7,Color("573640"),Color("8e5c3b"))
	Trim.band(c,frame.grow(-1.6),6,Color("070a1c"),Color("293453"))
	if ratio>.002:
		var size := Vector2(498.*ratio,7.5)
		var begin := left-Vector2(0,3.75)
		Trim.band(c,Rect2(begin,size),4,tint.lightened(.33),tint.darkened(.32))
		c.draw_line(left,limit,tint.lightened(.85),2.,true)
		var run := fposmod(age*.93,1.)
		var streak := left.lerp(limit,run)
		Trim._halo(c,streak.x,at.y,164,20,Color(tint,sin(PI*run)*.88))
	for i: int in range(1,25):
		var marker := left+Vector2(i*19.92,0)
		var major := i%5==0
		var heat := smoothstep(-.02,.015,ratio-float(i)/25.)
		for sign_x: int in [-1,1]:
			var along := Vector2(0,sign_x)
			var point := marker+along*7.5
			var end := point+along*(5.0 if major else 2.1)
			c.draw_line(point,end,Color(pearl,.78 if major else .46),1.4,true)
		if major:
			Trim.stone(c,marker,Vector2(6,8),pearl)
			Trim.stone(c,marker,Vector2(4.4,6.4),shade.lerp(tint,heat))
			if heat>0:
				Trim._halo(c,marker.x,marker.y,24,24,Color(tint,.52*heat))
	for sign_x: int in [-1,1]:
		var axis := Vector2(sign_x,0)
		var shoulder := at+axis*249.
		var stone := tint if sign_x<0 or ratio>=.995 else Color("415574")
		for j: int in 3:
			var p := shoulder+axis*(10.+j*9.)
			var y := Vector2(0,9.-j*2.2)
			var points := PackedVector2Array([p-y,p+axis*17.,p+y,p+axis*5.])
			c.draw_polygon(points,PackedColorArray([pearl,brass,pearl,Color("8e522c")]))
			c.draw_line(p-y,p+axis*17.,Color(pearl,.81),1.1,true)
		var tip := shoulder+axis*51.
		Trim.stone(c,tip,Vector2(5.,3.),pearl)
		Trim.stone(c,shoulder,Vector2(16,16),Color("311e25"))
		Trim.stone(c,shoulder,Vector2(14,14),pearl)
		Trim.stone(c,shoulder,Vector2(11,11),shade)
		Trim.stone(c,shoulder,Vector2(9,9),stone)
		Trim._halo(c,shoulder.x,at.y,36,37,Color(stone,.42))
		ray(c,shoulder,Vector2(0,22.),Color(stone,.84))
	Trim._halo(c,limit.x,limit.y,72.,53.,glow)
	gleam(c,limit,18.+3.*sin(age*7.3),Color(tint,.91))
	ray(c,limit,Vector2(47,0),pearl)

