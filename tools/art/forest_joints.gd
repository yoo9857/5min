## 아틀라스 제작용 관절과 부품. 잘린 경계 밖은 투명하게 두고 회전축은 원화 좌표로 지정한다.
extends RefCounted

var style: Dictionary
var pieces := {}
var canvas: Image
var surface: Image
var origin: Vector2
var swatch: Vector2


func _cut(source: Image,points: Array,pivot: Vector2) -> Dictionary:
	var p := PackedVector2Array()
	for i: int in range(0,points.size(),2):
		p.append(Vector2(points[i],points[i+1]))
	var copy := source.duplicate() as Image
	for y: int in source.get_height():
		for x: int in source.get_width():
			if not Geometry2D.is_point_in_polygon(Vector2(x,y),p):
				copy.set_pixel(x,y,Color.TRANSPARENT)
	var rect := copy.get_used_rect()
	return {"tex":copy.get_region(rect),"pivot":pivot-Vector2(rect.position),"bottom":float(rect.end.y-1)-pivot.y}


func _bone(piece: Dictionary,at: Vector2,angle: float,light: float,mirror := false,length_scale := 1.) -> void:
	var frame: Image = piece.tex
	var axis := Transform2D(angle,Vector2(-1. if mirror else 1.,length_scale),0.,at).translated_local(-piece.pivot)
	var rect := (axis*Rect2(Vector2.ZERO,frame.get_size())).grow(1.)
	var inv := axis.affine_inverse()
	for y: int in range(maxi(0,floori(rect.position.y)),mini(canvas.get_height(),ceili(rect.end.y))):
		var x0 := maxi(0,floori(rect.position.x))
		var uv := inv*Vector2(x0,y)
		for x: int in range(x0,mini(canvas.get_width(),ceili(rect.end.x))):
			var src := Vector2i(uv.round())
			uv += inv.x
			if src.x<0 or src.y<0 or src.x>=frame.get_width() or src.y>=frame.get_height():
				continue
			var c := frame.get_pixelv(src)
			if c.a>0.02:
				canvas.set_pixel(x,y,canvas.get_pixel(x,y).blend(c.darkened(1.-light)))


## 허벅지와 정강이의 겹치는 부분을 벨트 뒤로 잇는다. 바깥쪽은 원화의 구두와 무릎 보호대가 덮는다.
func _link(a: Vector2,b: Vector2,r: float,value: float) -> void:
	var bounds := Rect2(a,Vector2.ZERO).expand(b).grow(r)
	var edge := Color(style.edge).darkened(1.-value)
	var mid := a.lerp(b,0.5)
	var dir := b-a
	var axis := dir.normalized()
	var tangent := Vector2(axis.y,-axis.x)
	for y: int in range(floori(bounds.position.y),ceili(bounds.end.y)):
		for x: int in range(floori(bounds.position.x),ceili(bounds.end.x)):
			var point := Vector2(x,y)
			var v := point-Geometry2D.get_closest_point_to_segment(point,a,b)
			if v.length_squared()<=r*r:
				var offset := point-mid
				var uv := Vector2(tangent.dot(offset)/r,axis.dot(offset)/(r+dir.length()*0.5))
				var pixel := surface.get_pixelv(Vector2i(origin+swatch*uv))
				var shade := value*(0.83-uv.y*0.14-uv.x*0.07)
				var rim := smoothstep(r-2.35,r-0.38,v.length())
				var tone := Color(pixel if pixel.a>0.5 else Color("785023"),1.).darkened(1.-shade)
				canvas.set_pixel(x,y,tone.lerp(edge,rim))


## 오프라인 관절 애니메이션의 소수 좌표에서 원화 색과 알파를 함께 샘플링한다.
func _sample_color(img: Image,uv: Vector2) -> Color:
	var pt := Vector2i(uv.floor())
	if pt.x<0 or pt.y<0 or pt.x>=img.get_width()-1 or pt.y>=img.get_height()-1:
		return Color.TRANSPARENT
	var t := uv-Vector2(pt)
	var c0 := img.get_pixelv(pt).lerp(img.get_pixelv(pt+Vector2i.RIGHT),t.x)
	var c1 := img.get_pixelv(pt+Vector2i.DOWN).lerp(img.get_pixelv(pt+Vector2i.ONE),t.x)
	return c0.lerp(c1,t.y)


## 가까운 팔다리는 뒤에 있는 형태에만 짧은 그림자를 드리운다. 배경 투명도에는 관여하지 않는다.
func _overlap(under: Image,weight: float) -> void:
	var layer := canvas
	canvas = under
	var area := layer.get_used_rect()
	if not area.has_area():
		return
	var bounds := area.grow(5).intersection(Rect2i(Vector2i.ZERO,layer.get_size()))
	for y: int in range(bounds.position.y,bounds.end.y):
		for x: int in range(bounds.position.x,bounds.end.x):
			var bg := under.get_pixel(x,y)
			if bg.a<0.04 or layer.get_pixel(x,y).a>0.98:
				continue
			var v := maxi(0,y-3)
			var shadow := 0.52*layer.get_pixel(x,v).a
			shadow += 0.25*layer.get_pixel(maxi(0,x-3),v).a
			shadow += 0.23*layer.get_pixel(mini(x+2,layer.get_width()-1),maxi(y-5,0)).a
			under.set_pixel(x,y,bg.darkened(weight*shadow))
	under.blend_rect(layer,area,area.position)


## 이동 중 관절이 비스듬해져도 계단이 보이지 않게 원화의 가장자리를 보간한다.
func _limb(part: Dictionary,at: Vector2,angle: float,light: float,flip: bool,scale: Vector2) -> void:
	var img: Image = part.tex
	var matrix := Transform2D(angle,scale*Vector2(-1. if flip else 1.,1.),0.,at).translated_local(-part.pivot)
	var rect := Rect2i((matrix*Rect2(Vector2.ZERO,img.get_size())).grow(2.)).intersection(Rect2i(Vector2i.ZERO,canvas.get_size()))
	var inv := matrix.affine_inverse()
	for y: int in range(rect.position.y,rect.end.y):
		var uv := inv*Vector2(rect.position.x,y)
		for x: int in range(rect.position.x,rect.end.x):
			var c := _sample_color(img,uv)
			uv += inv.x
			if c.a>0.01:
				canvas.set_pixel(x,y,canvas.get_pixel(x,y).blend(c.darkened(1.-light)))


func _inset(part: Dictionary) -> void:
	var img: Image = part.tex
	var out := Image.create(img.get_width()+4,img.get_height()+4,false,Image.FORMAT_RGBA8)
	out.blit_rect(img,Rect2i(Vector2i.ZERO,img.get_size()),Vector2i(2,2))
	out.fix_alpha_edges()
	part.tex = out
	part.pivot += Vector2(2,2)
