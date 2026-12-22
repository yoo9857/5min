## 도끼사마귀. 발목과 무릎, 양쪽 낫, 머리와 잎날개를 서로 독립적으로 구동한다.
extends "res://tools/art/forest_cycle.gd"


func _init(raw: Array[Image]) -> void:
	source = raw
	style = {"edge":"382211"}
	surface = raw[0]
	origin = Vector2(78,201)
	swatch = Vector2(2.,1.)
	pieces.head = piece(0,Vector2(147,112),[87,84,96,6,230,6,232,124,185,129,141,116,124,105,98,92])
	pieces.leaf = piece(0,Vector2(125,121),[21,163,65,119,107,104,127,115,114,130,96,141,95,153,71,178,29,199])
	pieces.chest = piece(0,Vector2(118,162),[111,141,115,125,143,108,171,121,150,150,131,169,119,150])
	pieces.claw = piece(0,Vector2(106,151),[99,145,119,148,138,166,132,217,112,216,115,198,96,165])
	pieces.far = piece(0,Vector2(183,151),[172,141,202,137,222,177,212,214,197,215,194,193,174,171])
	pieces.thigh = piece(0,Vector2(101,174),[106,169,97,192,82,207,63,211,65,198,86,189,98,172])
	pieces.shin = piece(0,Vector2(70,202),[65,197,80,203,67,219,57,236,46,240,46,229])
	pieces.foot = piece(0,Vector2(55,231),[47,227,64,226,84,234,83,244,43,245])
	pieces.face = piece(6,Vector2(127,109),[52,7,201,7,189,72,163,105,145,114,128,124,110,114,89,102,61,71])
	pieces.belly = piece(6,Vector2(127,154),[99,113,155,113,167,163,147,152,128,178,101,153,88,174])
	pieces.rear = piece(12,Vector2(128,95),[55,4,198,4,197,78,157,96,128,103,99,98,56,83])
	pieces.wings = piece(12,Vector2(128,163),[115,92,144,94,160,104,171,132,165,191,146,178,128,190,109,177,89,190,83,135,99,108])
	pieces.fang = piece(6,Vector2(73,119),[33,110,78,104,83,121,68,156,69,195,34,192])
	pieces.boot = piece(6,Vector2(112,226),[94,151,110,148,125,171,122,213,128,240,83,243,98,211])
	pieces.heel = piece(12,Vector2(112,226),[103,182,116,172,125,192,125,244,80,245,94,228])
	pieces.foot_joint = piece(6,Vector2(110,172),[95,159,109,149,119,156,123,177,110,193,99,180])
	for part: Dictionary in [pieces.thigh,pieces.shin,pieces.foot,pieces.claw,pieces.far,pieces.fang,pieces.foot_joint,pieces.boot,pieces.heel]:
		_inset(part)


## 원화의 양 끝점을 고관절·무릎·발목에 맞춰 달릴 때도 마디가 서로 어긋나지 않는다.
func _segment(part: Dictionary,at: Vector2,end: Vector2,axis: Vector2,light: float) -> void:
	var span := end-at
	var size := span.length()/axis.length()
	_limb(part,PAD+at,span.angle()-axis.angle(),light,false,Vector2(size,size))


func _leg_side(root: Vector2,phase: float,near: bool,travel: float,stance: float) -> void:
	var step := step_at(phase)
	var light := 1. if near else 0.59
	var hip := root+Vector2(-3. if near else 4.,9.)
	var roll := 0.40*step.y*cos(PI*maxf(0.,phase*2.-1.))*travel
	var sole := 235.-step.y*18.*travel-(0. if near else 8.)
	var ankle := Vector2(121.+step.x*42.*travel+(-stance if near else stance),sole-_sole(pieces.foot,roll,1.,false))
	var delta := ankle-hip
	var normal := Vector2(-delta.y,delta.x).normalized()
	var distance := delta.length()
	var along := (distance*distance+41.*41.-35.*35.)/(2.*distance)
	var bend := sqrt(maxf(0.,41.*41.-along*along))
	var knee := hip+delta.normalized()*along-normal*bend
	joint(knee,ankle,5.6,light)
	joint(hip,knee,6.5,light)
	_segment(pieces.shin,knee,ankle,Vector2(-15,29),light)
	_segment(pieces.thigh,hip,knee,Vector2(-31,28),light)
	_limb(pieces.foot,PAD+ankle,roll,light,false,Vector2.ONE)


func _arms(a: Vector2,b: Vector2,end: Vector2,light: float) -> void:
	joint(a,b,8.5,light)
	joint(b,end,7.45,light)
	_limb(pieces.foot_joint,PAD+a,(a-b).angle()+PI*0.5,light,false,Vector2.ONE)


func _profile(a: float,root: Vector2,load_amt: float,hit: float,travel: float) -> void:
	var tilt := sin(a-0.33)*0.049*travel-0.16*load_amt+0.32*hit
	var sign_x := cos(a-0.28)*travel
	var neck := root+Vector2(29,-50).rotated(tilt)+Vector2(-7,-15)*hit
	var shoulder := root+Vector2(17,-37).rotated(tilt)
	var wrist := root+Vector2(65.-7.*sign_x, -11.+5.*sign_x)+Vector2(-14,21)*load_amt+Vector2(38,-29)*hit
	var elbow := shoulder.lerp(wrist,0.48)+Vector2(1.,18.-15.*hit)
	_arms(shoulder,elbow,wrist,0.85)
	_limb(pieces.far,PAD+wrist,-0.05-0.12*cos(a-0.63)*travel+load_amt*0.77-hit*1.31,0.88,false,Vector2.ONE)
	put(pieces.leaf,shoulder+Vector2(-10,-4),tilt+0.095*sin(a-0.77)*travel+0.17*load_amt,0.96)
	joint(root-Vector2(0,1),shoulder,12.,0.98)
	joint(shoulder,neck,9.,0.97)
	put(pieces.chest,root,tilt)
	put(pieces.head,neck,tilt*0.3+0.045*sign_x+0.07*load_amt-0.055*hit)
	var hand := root+Vector2(-12.+9.*sign_x,-11.-3.*sign_x)+Vector2(-23,-48)*load_amt+Vector2(107,6)*hit
	var joint_pt := shoulder.lerp(hand,0.45)+Vector2(-15.-10.*load_amt+16.*hit,5.)
	_arms(shoulder,joint_pt,hand,1.)
	_limb(pieces.claw,PAD+hand,0.15*cos(a-0.63)*travel+0.86*load_amt-1.35*hit,1.,false,Vector2.ONE)


## 뒷발이 벌어져도 회전한 발톱의 가장 낮은 점을 바닥에 맞춘다.
func _sole(leg: Dictionary,tilt: float,stretch: float,flipped: bool) -> float:
	var image: Image = leg.tex
	var bottom := 0.
	for y: int in range(maxi(0,image.get_height()-22),image.get_height()):
		for x: int in image.get_width():
			if image.get_pixel(x,y).a>0.5:
				var v := (Vector2(x,y)-Vector2(leg.pivot))*Vector2(-1. if flipped else 1.,stretch)
				bottom = maxf(bottom,v.rotated(tilt).y)
	return bottom


func _vertical(row: int,root: Vector2,a: float,travel: float,load_amt: float,hit: float,stance: float) -> void:
	var front := row==1
	var twist := 0.043*cos(a-0.31)*travel
	for k: int in [-1,1]:
		var sign_y := float(k if front else -k)
		var phase := fposmod(a/TAU+(0.5 if k<0 else 0.),1.)
		var p := step_at(phase)
		var depth := 5.5*p.x*travel*(1. if front else -1.)
		var ankle := Vector2(128.+k*(18.+stance*0.56+3.*p.y*travel),225.-5.5*travel+depth-17.*p.y*travel)
		var hip := root+Vector2(k*11.,2.)
		var tilt := -k*atan2(absf(ankle.x-hip.x),ankle.y-hip.y)
		var leg: Dictionary = pieces.boot if front else pieces.heel
		var stretch := hip.distance_to(ankle)/(75. if front else 62.)
		var light := 0.9+0.016*depth
		ankle.y += 10.-_sole(leg,tilt,clampf(stretch,0.66,1.09),k>0)
		joint(hip,ankle,6.9,light)
		_limb(leg,PAD+ankle,tilt,light,k>0,Vector2(1.,clampf(stretch,0.66,1.09)))
		var shoulder := root+Vector2(k*22.,-31.)
		var wrist := root+Vector2(k*(54.+8.*load_amt+20.*hit),-36.+sign_y*6.*cos(a+0.2)*travel-26.*load_amt+(5. if front else -14.)*hit)
		var elbow := shoulder.lerp(wrist,0.48)+Vector2(0,20.-15.*hit)
		_arms(shoulder,elbow,wrist,0.88)
		var rot := -k*(0.18*sign_y*sin(a)*travel-0.26*load_amt+(0.97 if front else 1.28)*hit)
		_limb(pieces.fang,PAD+wrist,rot,1.,k>0,Vector2.ONE)
	var y := 8.*hit*(1. if front else -1.)
	put(pieces.belly if front else pieces.wings,root,twist)
	put(pieces.face if front else pieces.rear,root+Vector2(0,(-45. if front else -67.)+y),twist*0.56)


func draw_pose(row: int,t: float,frame: int,load_amt: float,hit: float) -> void:
	var travel := stride_weight if frame<0 else 0.
	var a := TAU*t
	var lift := sin(2.*a-0.78)*2.8*travel
	var stance := (26.+10.*load_amt+14.*hit)*(1.-travel)
	var root := Vector2(121.-11.*load_amt+9.*hit,161.+lift+10.*load_amt+6.*hit)
	if row==0:
		_leg_side(root,t,false,travel,stance+9.*hit)
		var far_leg := canvas
		canvas = Image.create(384,300,false,Image.FORMAT_RGBA8)
		_leg_side(root,fposmod(t+0.5,1.),true,travel,stance+16.*hit)
		_overlap(far_leg,0.31)
		_profile(a,root,load_amt,hit,travel)
	else:
		_vertical(row,Vector2(128.+2.7*cos(a)*travel,root.y),a,travel,load_amt,hit,stance)
