## 측면 전용. 여섯 키 사이를 관절 각도로 보간해 아틀라스에 미리 굽는다.
extends RefCounted

const CYCLE := [0,21,22,23,1,24,25,26,2,27,28,29,3,30,31,32,4,33,34,35,5,36,37,38]
const FLOOR := 282
var torso: Image
var arm: Image
var leg: Image
var canvas: Image


func _init() -> void:
	var sheet := Image.load_from_file("res://art/sprites/raw/frost/rig.png")
	var w := sheet.get_width()/2
	torso = part(sheet,Rect2i(0,0,w,w),180)
	arm = part(sheet,Rect2i(w,0,w,w),151)
	leg = part(sheet,Rect2i(0,w,w,w),120)


func part(sheet: Image,rect: Rect2i,h: int) -> Image:
	var img := sheet.get_region(rect)
	var bytes := img.get_data()
	for i: int in range(3,bytes.size(),4):
		bytes[i] = roundi(255.0*smoothstep(80,180,bytes[i]))
	img = Image.create_from_data(rect.size.x,rect.size.y,false,Image.FORMAT_RGBA8,bytes)
	img = img.get_region(img.get_used_rect())
	img.fix_alpha_edges()
	img.resize(roundi(float(h)*img.get_width()/img.get_height()),h,Image.INTERPOLATE_LANCZOS)
	return img


func place(img: Image,pivot: Vector2,anchor: Vector2,angle: float,light := 1.0) -> void:
	var matrix := Transform2D(angle,anchor).translated_local(-pivot)
	var bounds := (matrix*Rect2(Vector2.ZERO,img.get_size())).grow(1.0)
	var inv := matrix.affine_inverse()
	for y: int in range(floori(bounds.position.y),ceili(bounds.end.y)):
		var uv := inv*Vector2(floorf(bounds.position.x),y)
		for x: int in range(floori(bounds.position.x),ceili(bounds.end.x)):
			var at := Vector2i(uv.round())
			uv += inv.x
			if at.x<0 or at.y<0 or at.x>=img.get_width() or at.y>=img.get_height():
				continue
			var c := img.get_pixelv(at)
			if c.a<0.05:
				continue
			assert(x>0 and x<331 and y>=0 and y<FLOOR)
			canvas.set_pixel(x,y,canvas.get_pixel(x,y).blend(c.darkened(1.0-light)))


func foot(phase: float,near: bool,amount: float,hip: Vector2) -> void:
	# 지지하는 동안 바닥과 같은 속도로 뒤로 보내고, 뗀 발만 무릎을 들어 회수한다.
	var u := clampf((phase-0.5)*2.0,0.0,1.0)
	var swing := sin(PI*u)*amount
	var travel := (0.5-minf(phase*2.0,1.0)+smoothstep(0.0,1.0,u))*amount
	var stance := lerpf(19.0,9.0,amount)
	var x := 158.0+(-stance if near else stance)+26.4*travel-13.0*sin(TAU*u)*swing
	var y := FLOOR-(2.0 if near else 13.0)-16.0*swing
	# 지지발은 수평으로 고정하고 회수하는 다리의 윗부분을 벨트 안쪽으로 향하게 한다.
	var socket := hip+Vector2(-14.0 if near else 10.0,-2.0)
	var angle := atan2(socket.x-x,y-socket.y)*swing
	place(leg,Vector2(33,119),Vector2(x,y),angle,1.0 if near else 0.62)


func pose(phase: float,amount := 1.0,wind := 0.0,punch := 0.0) -> Image:
	canvas = Image.create(332,FLOOR,false,Image.FORMAT_RGBA8)
	var weight := pow(sin(TAU*phase),2)*amount
	var sway := cos(TAU*phase-0.32)*amount
	var hip := Vector2(163+6*punch-4*wind+2*sway,187-3*weight+5*wind+2*punch)
	var lean := 0.034+0.025*sway+0.09*punch-0.06*wind
	foot(fposmod(phase+0.5,1.0),false,amount,hip)
	place(arm,Vector2(59,31),hip+Vector2(35-12*punch,-78),-0.46-0.19*sway-0.85*punch,0.76)
	foot(phase,true,amount,hip)
	place(torso,Vector2(69,168),hip,lean)
	place(arm,Vector2(59,31),hip+Vector2(-29,-77+3*sway),0.14+0.32*sway+0.29*wind-0.59*punch)
	canvas.fix_alpha_edges()
	return canvas


func bake(frames: Array[Image]) -> void:
	frames.resize(47)
	for i: int in CYCLE.size():
		frames[CYCLE[i]] = pose(i/24.0)
	frames[39] = pose(0,0)
	for i: int in 3:
		frames[40+i] = pose(0,0,[0.45,1.0,0.32][i],[0.0,0.0,0.48][i])
	frames[18] = pose(0,0,0,1)
	for i: int in 4:
		frames[43+i] = pose(0,0,0,[0.88,0.58,0.29,0.10][i])
