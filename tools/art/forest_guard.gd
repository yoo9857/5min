## 기존 원화의 장갑·무기와 어깨를 이어 보행, 예비 동작, 충격, 회수에 같은 손을 사용한다.
extends "res://tools/art/forest_stride.gd"

const PAD := Vector2(64,32)
const BASE := Vector2(128,235)
const LIFT := [[0.10,0.],[0.26,0.],[0.48,0.],[0.76,0.],[1.,0.],[0.88,0.07],[0.65,0.20],[0.38,0.45],[0.15,0.73]]
const QUICK := [[0.20,0.],[0.55,0.],[1.,0.],[0.65,0.20],[0.15,0.73]]
const STRIKE := [
		[0.,1.],[0.,0.94],[0.,0.71],[0.,0.42],[0.,0.15],[0.09,0.]]
var _id: String


func _init(id: String,raw: Array[Image]) -> void:
	super(id,raw)
	_id = id
	if id=="goblin":
		pieces.plates = [
			_cut(raw[0],[30,11,243,8,232,66,189,74,186,120,168,128,155,136,151,146,147,156,156,173,154,186,140,194,128,194,116,190,85,179,50,181,13,172],Vector2(117,171)),
			_cut(raw[6],[15,9,210,9,209,68,182,110,173,131,163,143,154,161,160,179,146,187,135,188,123,179,107,175,96,179,82,190,65,189,24,174],Vector2(126,171)),
			_cut(raw[12],[37,10,237,9,220,195,167,185,148,181,111,171,91,175,100,156,98,134,83,123,82,111,65,85],Vector2(126,168))]
		pieces.spear = _cut(raw[19],[166,139,198,134,212,124,254,143,214,162,202,156,168,155],Vector2(172,146))
		pieces.glove = _cut(raw[19],[147,133,165,132,179,139,177,154,164,159,149,154],Vector2(161,145))
		pieces.tip = _cut(raw[21],[110,145,124,134,139,141,140,157,125,184,111,159],Vector2(125,144))
		pieces.sleeve = _cut(raw[19],[127,134,151,131,153,157,130,158,116,153],Vector2(137,145))
	elif id=="orc_elite":
		pieces.plates = [
			_cut(raw[0],[20,11,233,12,218,103,171,119,169,134,162,149,162,165,151,181,140,176,136,188,121,186,108,194,89,195,62,180,44,170],Vector2(125,171)),
			_cut(raw[8],[20,4,214,2,214,112,195,115,181,111,166,121,162,142,164,164,150,162,136,166,124,180,104,176,90,184,53,188,31,166],Vector2(126,167)),
			_cut(raw[14],[57,5,236,3,230,173,190,156,163,160,121,158,97,162,97,148,103,126,91,116,73,105,59,109,49,97],Vector2(138,154))]
		pieces.back = _cut(raw[14],[54,5,242,4,242,143,190,160,158,162,118,161,91,161,98,140,99,117,95,106,58,110],Vector2(138,154))
		pieces.sleeve = _cut(raw[14],[57,100,77,87,102,101,98,126,94,144,86,164,75,171,64,167,56,148,55,127],Vector2(81,103))
		pieces.elbow = _cut(raw[14],[62,107,67,98,83,99,98,105,99,116,96,128,91,136,82,144,68,144,60,139,58,130,60,116],Vector2(80,104))
		_inset(pieces.elbow)
		pieces.mace = _cut(raw[0],[185,134,194,126,194,113,204,117,211,116,220,109,224,120,229,124,241,129,233,140,232,146,232,157,220,156,209,166,203,159,196,157,199,151,194,144,190,142],Vector2(212,140))
		pieces.glove = _cut(raw[0],[72,173,87,156,111,157,123,169,116,189,93,196,78,187],Vector2(96,174))
		pieces.cuff = _cut(raw[0],[57,154,70,142,96,135,111,149,110,156,82,166,74,179,63,176],Vector2(86,154))
		pieces.pauldron = _cut(raw[8],[158,83,164,54,200,58,209,94,195,111,179,117,164,109],Vector2(173,102))
		surface = raw[0]
		origin = Vector2(85,127)
		swatch = Vector2(16,10)
	else:
		pieces.shoulder = _cut(raw[0],[46,90,48,74,62,58,79,46,108,40,135,57,145,79,143,95,130,109,116,115,102,113,88,114,68,109,51,101],Vector2(77,108))
		pieces.gauntlet = _cut(raw[0],[23,136,28,124,45,105,54,103,69,111,87,111,98,123,96,142,105,155,102,174,88,189,61,194,44,189,28,161],Vector2(67,155))
		pieces.back = _cut(raw[12],[11,6,250,6,250,159,202,158,178,148,165,142,151,137,132,141,119,146,98,141,82,117,80,103,64,101,49,105,43,111,24,91],Vector2(132,137))
		pieces.sleeve = _cut(raw[12],[42,111,53,103,68,106,80,120,86,146,80,173,67,186,45,188,22,159,24,132],Vector2(59,110))
		_inset(pieces.shoulder)
		_inset(pieces.gauntlet)
		pieces.knuckle = _cut(raw[21],[34,150,61,138,97,144,116,167,125,188,114,216,79,218,42,205,34,182],Vector2(72,169))
		pieces.boulder = _cut(raw[2],[58,63,82,38,102,36,133,53,142,86,121,108,78,114,49,94],Vector2(92,78))
		pieces.brace = _cut(raw[21],[26,125,50,108,85,109,104,130,105,145,78,142,42,156,26,165],Vector2(65,132))
	if pieces.has("back"):
		_inset(pieces.back)
		_inset(pieces.sleeve)
		if pieces.has("mace"):
			_inset(pieces.mace)


func _coat(row: int,hip: Vector2,tilt: float,swing: float) -> void:
	if row==2 and pieces.has("back"):
		_rear(hip,tilt,swing,0.,0.)
	else:
		super(row,hip,tilt,swing)


## 뒤에서 본 어깨는 항상 팔뚝 앞에 있다. 손등과 팔꿈치를 한 덩어리로 돌리고 깊이만 줄인다.
func _rear(hip: Vector2,tilt: float,swing: float,draw: float,reach: float) -> void:
	var orc := _id=="orc_elite"
	var axis := Vector2(-57,-51) if orc else Vector2(-73,-27)
	var turn := tilt+0.092*draw-0.064*reach
	var back := hip+Vector2(-3.*draw+4.*reach,-4.*draw-13.*reach)
	var socket := back+axis.rotated(turn)
	var arm := turn+0.11*swing+(1.32 if orc else 0.81)*draw-0.30*reach
	var depth := 1.-0.19*draw-0.24*reach-0.07*absf(swing)
	var scale := Vector2(1.-0.08*reach,depth)
	socket += Vector2(5.,-13.)*draw+Vector2(18.,-35.)*reach
	if not orc:
		socket += Vector2(12.,-6.)*reach
		scale.y = 1.-0.10*draw-0.09*reach-0.04*absf(swing)
	var elbow := socket+Vector2(-3,30.*scale.y).rotated(arm)
	if orc:
		var grip := socket+(Vector2(-6,55)*scale).rotated(arm)
		var angle := 0.25+1.77*draw+1.57*reach
		var head := grip+Vector2(-34.*cos(angle),-49.*sin(angle)-8.*reach)
		_handle(grip,head)
		_limb(pieces.mace,head,angle-0.25,0.95,false,Vector2.ONE*(1.-0.14*reach))
	else:
		var shoulder := back+axis.rotated(turn)
		_limb(pieces.joint,shoulder+Vector2(2,-4),turn,0.69,false,Vector2(1.42,1.55))
		_limb(pieces.haunch,shoulder.lerp(elbow,0.56),arm,0.77,false,Vector2(1.35,1.24))
	_limb(pieces.sleeve,socket,arm,1.-0.16*reach,false,scale)
	if orc:
		var bend := turn+0.11*swing+0.77*draw-0.18*reach
		var upper := back+axis.rotated(turn)+Vector2(-1.,-5.*draw-4.*reach)
		_limb(pieces.elbow,upper,bend,1.-0.06*reach,false,Vector2(1.,1.-0.18*reach))
	_limb(pieces.back,back,turn,1.,false,Vector2.ONE)


func _base(row: int,at: Vector2,rotation: float) -> void:
	var plate: Dictionary = pieces.plates[row]
	_bone(plate,at,rotation,1.)


func _goblin(row: int,hip: Vector2,tilt: float,draw: float,reach: float) -> void:
	_base(row,hip,tilt)
	var side := row==0
	var sign_x := -1. if row==2 else 1.
	var shoulder := hip+Vector2(4. if side else 35*sign_x,-26).rotated(tilt)
	var wrist := shoulder+Vector2(49,-1) if side else shoulder+Vector2(14*sign_x,7)
	if side:
		wrist += Vector2(-27,19)*draw+Vector2(15,-6)*reach
	else:
		wrist += Vector2(-11*sign_x,14)*draw+Vector2((-29. if row==1 else 5.)*sign_x,9 if row==1 else -17)*reach
	var elbow := shoulder.lerp(wrist,0.48)+Vector2(-8*sign_x,15.-12.*reach)
	_link(shoulder,elbow,10.,0.92)
	_link(elbow,wrist,9.,0.99)
	var angle := (-1.05 if side else -1.22)+0.50*draw+(1.05 if side else 1.54)*reach+tilt
	if not side and row==2:
		angle -= reach*0.87
	_bone(pieces.sleeve,elbow.lerp(wrist,0.45),(wrist-elbow).angle(),0.98)
	var axis := Vector2(cos(angle)*sign_x,sin(angle))
	var shaft := wrist-axis*(45.-19.*reach)
	if side or reach<0.61:
		_handle(shaft,wrist)
	_bone(pieces.glove,wrist,0.25*angle,1.,row==2)
	if row==1 and reach>0.62:
		_bone(pieces.tip,wrist+Vector2(2,1),-0.52*(1.-reach),1.)
	elif row==2 and reach>0.62:
		_bone(pieces.spear,wrist+axis*2.,-angle,1.,true,0.83)
		_base(row,hip,tilt)
	else:
		_bone(pieces.spear,wrist+axis*6.,angle*sign_x,1.,row==2)


func _orc(row: int,hip: Vector2,tilt: float,draw: float,reach: float) -> void:
	var side := row==0
	var shoulder := hip+Vector2(23. if side else 47.,-56).rotated(tilt)
	var wind := -1.40*draw
	var swing := 1.01*reach
	var angle := -0.30+wind+swing*0.61
	var wrist := shoulder+Vector2(45,49)
	if side:
		wrist = shoulder+Vector2(43.+9.*sin(PI*draw)+22.*reach,46.-88.*draw-2.*reach).limit_length(78.)
	else:
		var cross := draw*0.13+reach*0.51
		wrist = shoulder+Vector2(9.-65.*cross,48.-91.*draw+6.*reach)
		angle = -0.39-0.85*draw+1.69*reach
	var elbow := shoulder.lerp(wrist,0.49)+Vector2(15. if not side else -12.,12.-10.*reach)
	if row==1:
		elbow += Vector2(10.*draw,5.*draw)
		_base(row,hip,tilt)
	_link(shoulder,elbow,16.,0.91)
	_link(elbow,wrist,16.,0.94)
	if row==1:
		_bone(pieces.pauldron,hip+Vector2(47,-65).rotated(tilt),tilt,1.)
	_bone(pieces.cuff,wrist.lerp(elbow,0.44),(wrist-elbow).angle()-1.14,1.)
	var direction := Vector2.from_angle(angle)
	var center := wrist+direction*42.
	_handle(wrist-direction*13.,center)
	_bone(pieces.glove,wrist,angle*0.33,1.)
	_bone(pieces.mace,center,angle,1.)
	if row!=1:
		_base(row,hip,tilt)


func _handle(start: Vector2,end: Vector2) -> void:
	var bounds := Rect2(start,Vector2.ZERO).expand(end).grow(7.)
	for y: int in range(floori(bounds.position.y),ceili(bounds.end.y)):
		for x: int in range(floori(bounds.position.x),ceili(bounds.end.x)):
			var p := Vector2(x,y)
			var dist := p.distance_to(Geometry2D.get_closest_point_to_segment(p,start,end))
			if dist<6.:
				canvas.set_pixel(x,y,Color("a66332").lerp(Color("341713"),smoothstep(1.,5.,dist)))


func _punch(row: int,hip: Vector2,tilt: float,draw: float,reach: float) -> void:
	var slab: Dictionary = pieces.stone[row]
	var near: Dictionary = slab.arms[0]
	var far: Dictionary = slab.arms[1]
	var pivot := hip+Vector2(near.at).rotated(tilt)
	var other := hip+Vector2(far.at).rotated(tilt)
	_bone(far.limb,other,-0.16*draw+0.14*reach,0.92)
	var side := row==0
	var wrist := pivot+Vector2(-10,42)
	if side:
		wrist.y += 5.-81.*draw
		wrist.x += 6.*draw+16.*sin(PI*draw)
		wrist += Vector2(96,-10)*reach+Vector2(22,-9)*minf(1.,draw*reach*6.)
		wrist = pivot+(wrist-pivot).limit_length(89.)
	else:
		wrist += Vector2(-9,-70)*draw+Vector2(7.,18.)*reach
	var elbow := pivot.lerp(wrist,0.43)+Vector2(-17.*draw,6.+16.*reach)
	_bone(slab.torso,hip,tilt,1.)
	_link(pivot,elbow,22.,0.92)
	_link(elbow,wrist,23.,0.96)
	if side:
		var angle := -2.27*draw-1.22*reach
		var upper := elbow-pivot
		_limb(pieces.haunch,pivot.lerp(elbow,0.45),upper.angle()-PI*0.5,0.81,false,Vector2(1.14,1.))
		_limb(pieces.shoulder,pivot,tilt,1.,false,Vector2.ONE)
		_limb(pieces.joint,elbow,angle*0.36,0.92,false,Vector2.ONE*0.92)
		_limb(pieces.gauntlet,wrist,angle,1.,false,Vector2.ONE*(1.+0.045*reach))
		return
	var angle := -2.78*draw
	_bone(pieces.boulder,pivot+Vector2(4,-12),tilt+angle*0.07,1.)
	_bone(pieces.joint,elbow,angle*0.36,0.93)
	_bone(pieces.brace,wrist.lerp(elbow,0.67),angle,1.)
	_bone(pieces.knuckle,wrist,angle,1.,false,0.89+reach*0.12)


func _pose(row: int,draw: float,reach: float) -> Image:
	canvas = Image.create(384,300,false,Image.FORMAT_RGBA8)
	var side := row==0
	var hip := PAD+Vector2(128.+(-10.*draw+14.*reach if side else 0.),style.hip+6.*draw+10.*reach)
	var tilt := (-0.105*draw+0.17*reach) if side else (0.06*draw-0.036*reach)
	var strength := minf(1.,draw+reach*1.5)
	var stance := (12. if side else 6.)*strength
	for k: int in [1,-1]:
		_leg(hip,row,0.,float(k),k<0 or not side,0.,PAD,stance)
	if pieces.has("pelvis"):
		if row==2:
			_limb(pieces.pelvis,hip+Vector2(0,6),tilt,0.66,false,Vector2(1.26,0.91))
		else:
			_bone(pieces.pelvis,hip+Vector2(1,6),tilt,0.76,false,0.91)
	if row==2 and pieces.has("back"):
		_rear(hip,tilt,0.,draw,reach)
	elif _id=="orc_elite":
		_orc(row,hip,tilt,draw,reach)
	elif _id=="goblin":
		_goblin(row,hip,tilt,draw,reach)
	else:
		_punch(row,hip,tilt,draw,reach)
	canvas.fix_alpha_edges()
	return canvas


func bake_attack(row: int,dir: String,parts: Array[Image],anims: Dictionary,idle: int) -> void:
	var ids := [idle]
	var lift := QUICK if _id=="goblin" else LIFT
	var poses := lift+STRIKE
	var impact := lift.size()
	for n: int in poses.size():
		var shot := _pose(row,poses[n][0],poses[n][1])
		var index := parts.size()
		if n==impact or poses[n][0]==1.:
			index = 18+row*2+int(n==impact)
		if index==parts.size():
			parts.append(shot)
		else:
			parts[index] = shot
		ids.append(index)
	anims["load_"+dir] = {"frames":ids.slice(0,impact+1),"fps":17,"loop":false}
	anims["attack_"+dir] = {"frames":ids.slice(impact+1)+[idle],"fps":17,"loop":false,"hit":0}
