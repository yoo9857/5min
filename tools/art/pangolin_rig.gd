## 철갑천산갑. 지지하는 대각선 두 발과 반대편 두 발을 반 주기씩 엇갈린다.
extends "res://tools/art/forest_cycle.gd"

## 먼저 코를 넣고 꼬리를 감는다. 접지한 뒤에만 다시 발을 편다.
const CURL := [0.,0.22,0.57,0.83,1.,1.,1.,1.,1.,1.,1.,0.81,0.50,0.17]


func _init(raw: Array[Image]) -> void:
	source = raw.duplicate()
	style = {"edge":"302024"}
	surface = raw[0]
	origin = Vector2(92,168)
	swatch = Vector2(9,6)
	pieces.body = piece(0,Vector2(129,135),[49,101,72,54,177,44,224,49,246,129,203,126,185,131,166,146,140,150,121,168,100,152,70,154,48,139])
	pieces.nose = piece(0,Vector2(178,125),[162,108,182,107,202,118,224,122,249,139,250,169,199,163,183,155,172,139,164,130])
	pieces.tail = piece(0,Vector2(74,143),[2,161,40,140,60,116,86,113,82,136,71,163,60,177,18,189])
	pieces.rear_leg = piece(0,Vector2(90,149),[69,154,95,148,114,147,117,163,108,180,92,188,72,177])
	pieces.rear_toe = piece(0,Vector2(91,180),[73,176,101,176,117,185,114,198,80,197])
	pieces.fore_leg = piece(0,Vector2(163,146),[145,144,170,139,188,153,195,176,172,188,156,178])
	pieces.fore_toe = piece(0,Vector2(179,180),[158,172,190,168,211,187,208,201,171,196])
	pieces.front = piece(6,Vector2(132,128),[29,111,56,7,205,8,226,121,202,154,180,151,154,160,117,166,94,152,63,155])
	pieces.face = piece(6,Vector2(132,119),[78,106,91,104,104,117,109,125,132,140,160,119,171,106,190,103,185,130,165,153,148,187,121,188,98,147,84,131])
	pieces.fore = piece(6,Vector2(91,149),[69,148,97,148,114,177,120,215,65,213,62,165])
	pieces.back = piece(12,Vector2(131,127),[37,21,223,15,225,165,208,163,186,152,166,147,149,161,107,163,78,149,52,165,33,150])
	pieces.hind = piece(12,Vector2(87,144),[62,143,85,140,101,156,112,202,64,213])
	pieces.tip = piece(12,Vector2(131,140),[92,153,100,143,129,129,163,145,167,170,149,227,113,221,97,180])
	pieces.ball = piece(19,Vector2(130,125),[0,0,255,0,255,255,0,255])
	for part: Dictionary in [pieces.fore_leg,pieces.fore_toe,pieces.rear_leg,pieces.rear_toe,pieces.fore,pieces.hind]:
		_inset(part)
	for i: int in 3:
		strikes.insert(1,[0.,1.])


## 손목은 지면을 밀며 회전하고 발톱은 지지 구간 동안 수평을 지킨다.
func _legs(t: float,near: bool,back: Vector2,angle: float,walk: float,curl: float) -> void:
	for front: bool in [false,true]:
		var phase := fposmod(t+(0.5 if front==near else 0.),1.)
		var p := step_at(phase)*walk
		var pivot := back+Vector2((35. if front else -39.)*(1.-0.32*curl),11.).rotated(angle)
		var joint_x := (179. if front else 91.)+(6. if near else -9.)+p.x*17.
		var paw: Dictionary = pieces.fore_toe if front else pieces.rear_toe
		var roll := p.y*(0.27-0.26*p.x)
		var ground := 235.-15.*p.y-(0. if near else 9.)-4.*curl
		var wrist := Vector2(lerpf(joint_x,129.,0.39*curl),ground-paw.bottom)
		var limb: Dictionary = pieces.fore_leg if front else pieces.rear_leg
		var bone := Vector2(16,34) if front else Vector2(1,31)
		var length := clampf((wrist-pivot).y/bone.y,0.62,1.48)
		var tilt := (wrist-pivot).angle()-Vector2(bone.x,bone.y*length).angle()
		var light := 1. if near else 0.62
		joint(pivot,wrist,14.4,light)
		_limb(limb,PAD+pivot,tilt,light,false,Vector2(1.,length))
		_limb(paw,PAD+wrist,roll,light,false,Vector2.ONE)


func _side(t: float,walk: float,curl: float) -> void:
	var a := t*TAU
	var tilt := 0.038*cos(a-0.5)*walk+0.19*curl
	var back := Vector2(128.-3.*curl,177.+sin(2.*a-0.7)*2.6*walk+curl*6.)
	var tip := back+Vector2(-55.,8.).rotated(tilt)
	var ear := back+Vector2(49.,-10.).rotated(tilt)
	var tucked := ear+Vector2(-38.,-22.)*curl
	_legs(t,false,back,tilt,walk,curl)
	put(pieces.tail,tip+Vector2(12,-28)*curl,-0.17*sin(a-0.77)*walk-0.91*curl,0.93)
	var far_side := canvas
	canvas = Image.create(384,300,false,Image.FORMAT_RGBA8)
	_legs(t,true,back,tilt,walk,curl)
	_overlap(far_side,0.31)
	var paws := canvas
	canvas = Image.create(384,300,false,Image.FORMAT_RGBA8)
	joint(back+Vector2(0,1),tucked,22.,0.76)
	if curl>0.6:
		put(pieces.nose,tucked,tilt+0.52*curl,1.-0.28*curl)
	put(pieces.body,back,tilt)
	if curl<=0.6:
		put(pieces.nose,tucked,tilt-0.048*cos(2.*a-1.4)*walk+0.62*curl)
	_overlap(paws,0.28)


func _vertical(row: int,t: float,walk: float,curl: float) -> void:
	var a := t*TAU
	var front := row==1
	var twist := 0.055*cos(a-0.28)*walk
	var back := Vector2(128.+4.6*cos(a)*walk,152.+2.5*sin(2.*a-1.1)*walk+curl*8.)
	for k: int in [-1,1]:
		var phase := fposmod(t+(0.5 if k<0 else 0.),1.)
		var step := step_at(phase)*walk
		var offset := step.x*(1. if front else -1.)
		var shoulder := back+Vector2(k*(38.-13.*curl),17.).rotated(twist)
		var foot := Vector2(128.+k*(40.+5.*step.y-22.*curl),235.-9.*walk+9.*offset-17.*step.y-8.*curl)
		var angle := (foot-shoulder).angle()-PI*0.5
		var leg: Dictionary = pieces.fore if front else pieces.hind
		var light := 0.95+0.05*offset
		joint(shoulder,foot-Vector2(0,15),14.,light)
		_limb(leg,PAD+shoulder,angle,light,k>0,Vector2(1.,shoulder.distance_to(foot)/leg.bottom))
	put(pieces.front if front else pieces.back,back,twist)
	if front:
		put(pieces.face,back+Vector2(0,-9.+3.*curl),0.45*twist,1.-curl*0.35)
	else:
		put(pieces.tip,back+Vector2(0,1.-8.*curl),0.29*sin(a-0.46)*walk-0.31*curl,0.97)



## 접히는 등갑의 마지막 비늘 줄이 코와 꼬리를 순서대로 가린다.
func _curl(row: int,curl: float) -> void:
	var shell := source[19+2*row]
	var depth := smoothstep(0.43,1.,curl)
	var origin_pt := Vector2i(PAD)+Vector2i(0,(26 if row==0 else 18)+roundi((1.-depth)*22.))
	for x: int in range(28,231):
		var u := (x-128.)/100.
		var border := (108. if row==0 else 98.)+depth*111.-24.*u*u
		border += 9.*cos(u*9.)+5.*cos(u*17.)
		var n := roundi(border)
		canvas.blend_rect(shell,Rect2i(x,0,1,n),origin_pt+Vector2i(x,0))
		for y: int in range(n-3,n):
			if shell.get_pixel(x,y).a>0.9:
				var pt := origin_pt+Vector2i(x,y)
				canvas.set_pixelv(pt,canvas.get_pixelv(pt).darkened(0.35))


## 상하 이동은 둥근 갑각의 위도에 따라 비늘을 굴린다. 바깥 테두리와 바닥 접점은 고정한다.
func _roll(row: int,frame: int) -> void:
	var angle := (frame-4)*0.79
	if row==0:
		put(pieces.ball,Vector2(128,149),angle)
	else:
		var tex := source[21 if row==1 else 23]
		var center := Vector2(128.,126.)
		if row==2:
			angle = -angle
		for y: int in range(-94,95):
			for x: int in range(-98,99):
				var p := center+Vector2(x,y)
				var base := tex.get_pixelv(Vector2i(p))
				if base.a<0.02:
					continue
				var r := sqrt(maxf(1.,92.*92.-x*x*0.92))
				var phi := asin(clampf(y/r,-1.,1.))
				var track := phi*r*0.92-angle*27.
				var offset := wrapf(track+53.,0.,106.)-53.
				var ink := tex.get_pixel(128+x,126+roundi(offset))
				var blend := (1.-smoothstep(0.52,0.99,absf(y/r)))*(1.-smoothstep(45.,90.,absf(x)))
				if absf(offset)>39.:
					var prev := tex.get_pixel(128+x,126+roundi(offset-106.*signf(offset)))
					ink = ink.lerp(prev,smoothstep(39.,67.,absf(offset)))
				if ink.a>0.8:
					base = base.lerp(ink.darkened(0.1*(1.-cos(phi))),blend)
				canvas.set_pixelv(Vector2i(PAD)+Vector2i(128+x,143+y),base)
	var rect := canvas.get_used_rect()
	var anchored := Image.create(384,300,false,Image.FORMAT_RGBA8)
	anchored.blit_rect(canvas,rect,Vector2i(rect.position.x,int(PIVOT.y)-rect.size.y+1))
	canvas = anchored


func draw_pose(row: int,t: float,frame: int,_load: float,_hit: float) -> void:
	var walk := stride_weight if frame<0 else 0.
	var curl: float = CURL[maxi(frame,0)]
	if curl>=1.:
		_roll(row,frame)
	elif row==0:
		_side(t,walk,curl)
	else:
		_vertical(row,t,walk,curl)
	if curl>0.40 and curl<1.:
		_curl(row,curl)
