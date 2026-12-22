## 장미히드라의 세 줄기와 뿌리. 가운데 꽃이 내지를 때 옆의 두 송이는 뒤늦게 휘청인다.
extends "res://tools/art/forest_cycle.gd"

const CROWNS := [
	[Vector2(77,119),Vector2(144,82),Vector2(187,128)],
	[Vector2(59,119),Vector2(125,84),Vector2(192,119)],
	[Vector2(62,119),Vector2(131,85),Vector2(191,119)]
]
const NECK := [
	[Vector2(100,162),Vector2(106,158),Vector2(143,169)],
	[Vector2(100,163),Vector2(124,159),Vector2(150,162)],
	[Vector2(101,162),Vector2(130,155),Vector2(150,162)]
]
const OUTLINE := Color("382122")
const GREEN := Color("86a93f")


func _init(raw: Array[Image]) -> void:
	source = raw
	style = {"edge":"401923"}
	surface = raw[6]
	origin = Vector2(125,106)
	swatch = Vector2(10,9)
	pieces.blooms = [
		[piece(0,CROWNS[0][0],[14,113,37,66,79,54,96,59,109,69,117,77,115,100,120,121,100,129,73,134,35,130]),
		piece(0,CROWNS[0][1],[91,31,121,10,184,12,200,65,174,77,161,96,136,94,112,85,111,65,99,58]),
		piece(0,CROWNS[0][2],[154,109,173,94,184,80,200,69,247,87,228,150,176,144,156,129])],
		[piece(6,CROWNS[1][0],[8,114,35,63,64,53,80,68,98,87,98,96,95,115,73,132,34,137]),
		piece(6,CROWNS[1][1],[71,39,98,12,141,6,181,20,164,65,148,90,121,95,93,79]),
		piece(6,CROWNS[1][2],[149,103,168,81,179,63,208,53,241,100,211,133,175,134,160,124])],
		[piece(12,CROWNS[2][0],[8,111,27,61,72,55,82,69,101,91,99,111,74,133,34,132]),
		piece(12,CROWNS[2][1],[73,42,101,12,145,9,187,34,170,69,139,93,119,94,91,80]),
		piece(12,CROWNS[2][2],[150,111,168,86,176,69,210,55,253,111,208,133,177,135,160,120])]
	]
	pieces.maws = [
		piece(19,Vector2(165,82),[107,56,111,26,147,9,218,8,225,56,205,68,203,97,173,96,147,85,125,75]),
		piece(21,Vector2(130,85),[73,43,104,8,157,8,186,32,178,69,164,92,125,102,90,81])
	]
	## 한 그림 안에서 잎과 뿌리가 교차한다. 겹치는 뿌리를 잘라내면 꼬인 곳에서 단면이 노출된다.
	pieces.stock = [
		piece(0,Vector2(109,172),[0,146,48,135,65,136,76,130,109,144,133,118,148,125,158,147,181,142,197,150,247,152,252,255,0,255]),
		piece(6,Vector2(124,176),[0,142,59,135,89,131,109,119,124,130,146,118,166,140,185,135,195,148,219,141,255,139,255,255,0,255]),
		piece(12,Vector2(128,177),[0,138,69,134,95,130,122,127,145,135,170,131,202,134,255,142,255,255,0,255])
	]
	for part: Dictionary in pieces.stock:
		part.tex.fix_alpha_edges()
	pieces.thorn = piece(6,Vector2(91,178),[84,177,90,160,96,166,100,177,92,181])

## 곡선의 각 단면을 따라 초록색 줄기의 원통 명암과 작은 가시를 놓는다.
func _vine(root: Vector2,b: Vector2,c: Vector2,end: Vector2,radius: float,light: float) -> void:
	var steps := ceili((b.distance_to(root)+b.distance_to(c)+c.distance_to(end))*1.6)
	for j: int in steps+1:
		var t := float(j)/steps
		var pt := root.bezier_interpolate(b,c,end,t)
		var tangent := (root.bezier_interpolate(b,c,end,minf(t+0.02,1.))-root.bezier_interpolate(b,c,end,maxf(0.,t-0.02))).normalized()
		var normal := Vector2(-tangent.y,tangent.x)
		var r := radius*(1.-0.26*t+0.065*sin(9.*t))
		for i: int in range(-ceili(r*1.6),ceili(r*1.6)+1):
			var u := i/(1.6*r)
			var v := sin(t*9.-u*2.45+0.16*sin(25.*t))
			var tex := surface.get_pixel(123+roundi(9.*u),103+roundi(11.*v))
			var shade := smoothstep(0.,0.79,1.-absf(u+0.25))
			var sample := Color("293617").lerp(GREEN,shade*0.77).lerp(Color(tex,1.),0.51)
			var vein := smoothstep(0.4,0.96,cos(18.*t+u*3.8+1.6*cos(6.*u)))
			sample = sample.darkened(vein*0.14)
			var ridge := smoothstep(0.57,1.,cos(u*8.1+v*1.7))*0.18
			sample = sample.lerp(Color("e0d466"),ridge*(0.41+0.59*shade))
			sample = sample.lerp(OUTLINE,smoothstep(0.77,0.99,absf(u))).darkened(1.-light)
			canvas.set_pixelv(Vector2i((PAD+pt+normal*r*u).round()),sample)
	if root.distance_to(end)>64.:
		var anchor := root.bezier_interpolate(b,c,end,0.50)
		var dir := (root.bezier_interpolate(b,c,end,0.63)-anchor).normalized()
		var side := Vector2(-dir.y,dir.x)*(-1. if end.x<root.x else 1.)
		put(pieces.thorn,anchor+side*radius*0.53,side.angle()+PI*0.5,light)


## 3개의 뿌리 끝이 번갈아 딛는 동안 잎까지 연결된 표면을 한 번만 그린다.
## 끝 사이의 영향력은 부드럽게 교차한다. 중앙의 뿌리는 서로 벌어지지 않는다.
func _stock(row: int,body: Vector2,a: float,walk: float,load_amt: float,hit: float) -> void:
	var stock: Dictionary = pieces.stock[row]
	var img: Image = stock.tex
	var pivot: Vector2 = stock.pivot
	var ground: float = GROUND-body.y-stock.bottom
	var tilt := 0.044*sin(a-0.13)*walk-0.036*load_amt+0.041*hit
	var contacts: Array[Vector2] = []
	for i: int in 3:
		var phase := fposmod(a/TAU+[0.,0.31,0.5][i],1.)
		var p := step_at(phase)
		var d := Vector2(10.*p.x,-6.5*p.y)
		if row!=0:
			d = Vector2(3.5*cos(TAU*phase),4.*(p.x*(1. if row==1 else -1.)-1.)-4.*p.y)
		contacts.append(d*walk)
	var base := PAD+body-pivot
	var y_min := floori(base.y)-12
	var y_max := int(PIVOT.y)
	var roots := Image.create(384,300,false,Image.FORMAT_RGBA8)
	for x: int in range(-29,img.get_width()+29):
		var u := x-pivot.x
		var move := contacts[0].lerp(contacts[1],smoothstep(-78.,0.,u))
		move = move.lerp(contacts[2],smoothstep(0.,78.,u))
		move.x += (113. if row==0 else 128.)-body.x+u*0.032*hit
		move.y += ground
		for y: int in range(y_min,y_max+7):
			var v := y-PAD.y-body.y
			var w := smoothstep(-5.,stock.bottom-3.,v)
			var delta := (Vector2(-v,u)*tilt).lerp(move,w)
			var uv := Vector2(x,y)-Vector2(0,base.y)-delta
			roots.set_pixel(roundi(base.x)+x,y,_sample_color(img,uv))
	var region := roots.get_used_rect()
	canvas.blend_rect(roots,region,Vector2i(region.position.x,y_max-region.size.y+1))


func _base(row: int,a: float,walk: float,load_amt: float,hit: float) -> Vector2:
	var x := 113. if row==0 else 128.
	var push := 2.8*cos(a-0.28)*walk
	var body := Vector2(x+push,173.+1.8*cos(2.*a-0.6)*walk+5.*load_amt-2.*hit)
	if row==0:
		body.x += -5.*load_amt+6.*hit
	return body


func _bloom(row: int,i: int,body: Vector2,a: float,walk: float,load_amt: float,hit: float,frame: int) -> Dictionary:
	var main := i==1
	var side := row==0
	var sign_x := float(i-1)
	var phase: float = a+[-0.73,0.13,0.81][i]
	var delta := body-Vector2(109. if side else (124. if row==1 else 128.),172. if side else (176. if row==1 else 177.))
	var base: Vector2 = Vector2(NECK[row][i])+delta
	var end: Vector2 = Vector2(CROWNS[row][i])+delta
	end += Vector2(6.6*sin(phase),5.6*cos(phase-0.64))*walk
	var tilt := 0.08*cos(phase-0.56)*walk
	var recoil := maxf(0.,sin((frame-5)*0.76)) if frame>=5 else 0.
	if main:
		if side:
			end += Vector2(-26.,-5.)*load_amt+Vector2(77.,8.)*hit
			tilt += -0.22*load_amt+0.16*hit-0.16*recoil
		else:
			end.y += -11.*load_amt+(58. if row==1 else -22.)*hit
			end.x += 4.*sin(a-0.4)*walk
			tilt += 0.07*load_amt-0.08*recoil
	else:
		if side:
			end += Vector2(-14.,sign_x*6.)*load_amt+Vector2(-12.+6.*recoil,8.+sign_x*12.)*hit
			tilt += sign_x*(0.19*load_amt-0.14*hit)
		else:
			end += Vector2(8.*sign_x,-8.)*load_amt+Vector2(11.*sign_x,9.-12.*recoil)*hit
			tilt += sign_x*(0.18*load_amt-0.16*recoil)
	var bend := (-16. if main else 12.*sign_x)+5.*sin(phase-0.8)*walk
	var b := base.lerp(end,0.34)+Vector2(bend,-11.-12.*hit)
	var c := base.lerp(end,0.72)+Vector2(-bend*0.58,-10.-10.*load_amt)
	if side and main:
		b.x -= 9.*hit
		b.y -= 21.*hit
		c.y += 10.*hit
	_vine(base,b,c,end,19. if main else 16.,1. if main else 0.9)
	var flower: Dictionary = pieces.blooms[row][i]
	if main and row!=2 and frame in [3,4,5,6]:
		flower = pieces.maws[row]
	var depth := 1.+hit*(0.12 if row==1 else -0.10) if main and not side else 1.
	return {"art":flower,"at":PAD+end,"tilt":tilt,"light":1. if main else 0.965,"depth":depth}


func _petals(head: Dictionary) -> void:
	_bone(head.art,head.at,head.tilt,head.light,false,head.depth)


func draw_pose(row: int,t: float,frame: int,load_amt: float,hit: float) -> void:
	var a := t*TAU
	var walk := stride_weight if frame<0 else 0.
	var body := _base(row,a,walk,load_amt,hit)
	var center := _bloom(row,1,body,a,walk,load_amt,hit,frame)
	if row!=1:
		_petals(center)
	for i: int in [2,0]:
		_petals(_bloom(row,i,body,a,walk,load_amt,hit,frame))
	_stock(row,body,a,walk,load_amt,hit)
	if row==1:
		_petals(center)
