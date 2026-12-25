## 기존 원화의 장갑·무기와 어깨를 이어 보행, 예비 동작, 충격, 회수에 같은 손을 사용한다.
extends "res://tools/art/forest_stride.gd"

const PAD := Vector2(64,32)
const BASE := Vector2(128,235)
const LIFT := [[0.10,0.],[0.26,0.],[0.48,0.],[0.76,0.],[1.,0.],[0.88,0.07],[0.65,0.20],[0.38,0.45],[0.15,0.73]]
const QUICK := [[0.20,0.],[0.55,0.],[1.,0.],[0.65,0.20],[0.15,0.73]]
const STRIKE := [
		[0.,1.],[0.,0.94],[0.,0.71],[0.,0.42],[0.,0.15],[0.09,0.]]
## 준비 9장, 판정, 반동과 복귀 5장. 아래팔과 무기 각도를 따로 잡아 회수할 때는 낮은 호를 그린다.
const CLUB := [
	[0.85,-0.43],[0.77,-0.49],[0.54,-0.61],[0.17,-0.89],[-0.26,-1.27],[-0.61,-1.60],
	[-0.76,-1.78],[-0.62,-1.69],[-0.30,-1.28],[0.10,-0.63],[0.51,0.12],
	[0.69,0.36],[0.83,0.28],[0.93,0.03],[0.95,-0.23],[0.89,-0.40]]
const OVERHEAD := [
	[0.,0.25],[0.12,0.32],[0.33,0.48],[0.63,0.77],[1.02,1.16],[1.41,1.51],
	[1.69,1.72],[1.93,1.79],[2.18,1.90],[2.36,2.03],[2.27,2.17],
	[1.91,2.45],[1.37,2.34],[0.86,1.82],[0.43,1.05],[0.13,0.43]]
var _id: String
const RECOVERY := [10.,10.6,11.3,12.,12.6,13.2,13.8,14.4,15.]


func _sample_pose(track: Array,frame: float) -> Array:
	var i := floori(frame)
	var left: Array = track[i]
	if frame==i:
		return left
	var channels := []
	for channel: int in left.size():
		channels.append(lerpf(left[channel],track[i+1][channel],frame-i))
	return channels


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
	else:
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
	if pieces.has("back"):
		_inset(pieces.back)
		_inset(pieces.sleeve)
		if pieces.has("mace"):
			for part: Dictionary in [pieces.mace,pieces.cuff,pieces.glove,pieces.pauldron]:
				_inset(part)


func _coat(row: int,hip: Vector2,tilt: float,swing: float) -> void:
	if row==2 and pieces.has("back"):
		_rear(hip,tilt,swing,0.,0.)
	else:
		super(row,hip,tilt,swing)


## 뒤에서 본 어깨는 항상 팔뚝 앞에 있다. 손등과 팔꿈치를 한 덩어리로 돌리고 깊이만 줄인다.
func _rear(hip: Vector2,tilt: float,swing: float,draw: float,reach: float,frame := 0.) -> void:
	var turn := tilt+0.11*draw-0.12*reach
	var back := hip+Vector2(-4.*draw+6.*reach,-4.*draw-12.*reach)
	var shoulder := back+Vector2(-57,-51).rotated(turn)
	var arc := _sample_pose(OVERHEAD,frame)
	var arm := turn+0.11*swing+float(arc[0])
	var scale := Vector2(1.-0.08*reach,1.-0.12*draw-0.29*reach-0.07*absf(swing))
	var socket := shoulder+Vector2(3.,-8.)*draw+Vector2(-12.,-18.)*reach
	var grip := socket+(Vector2(-6,55)*scale).rotated(arm)
	var angle: float = arc[1]
	var head := grip+Vector2(-42.*cos(angle),-43.*sin(angle))
	_handle(grip,head)
	_limb(pieces.mace,head,-angle+0.25,0.97,false,Vector2.ONE*(1.-0.12*reach))
	_limb(pieces.sleeve,socket,arm,1.-0.16*reach,false,scale)
	var bend := turn+0.11*swing+0.74*draw+0.45*reach
	var upper := shoulder+Vector2(-1.,-5.*draw-4.*reach)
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


func _orc(row: int,hip: Vector2,tilt: float,draw: float,reach: float,frame: float) -> void:
	var side := row==0
	var shoulder := hip+Vector2(23. if side else 47.,-56).rotated(tilt)
	var key := _sample_pose(CLUB,frame)
	var angle: float = key[1]
	var travel: float = key[0]
	var radius := 53.+8.*draw+23.*reach
	var wrist := shoulder+Vector2.from_angle(travel)*radius
	if not side:
		var sweep := (0.85-travel)*0.59
		wrist = shoulder+Vector2(10.-12.*sweep-39.*reach,47.-84.*sweep+4.*reach)
		angle = 0.79*angle+1.15*reach
		_base(row,hip,tilt)
	# 철퇴가 돌아올 때 손목을 다시 벨트 높이로 접어 보행 원화의 손잡이에 맞춘다.
	var rest := 1.-smoothstep(0.,0.52,draw+reach)
	wrist += (Vector2(-8,-5) if side else Vector2(-3,-10))*rest
	angle -= 0.12*rest
	var axis := (wrist-shoulder).normalized()
	var bend := sqrt(maxf(0.,39.*39.-0.25*shoulder.distance_squared_to(wrist)))
	var elbow := shoulder.lerp(wrist,0.5)
	if side:
		elbow += Vector2(-axis.y,axis.x)*bend
	else:
		elbow += Vector2(15.+7.*draw,12.+5.*draw-9.*reach)
	_link(shoulder,elbow,16.,0.91)
	_link(elbow,wrist,16.,0.94)
	if row==1:
		_bone(pieces.pauldron,hip+Vector2(47,-65).rotated(tilt),tilt,1.)
	var cuff := (wrist-elbow).angle()-1.14
	_limb(pieces.cuff,wrist.lerp(elbow,0.46),cuff,1.,false,Vector2.ONE)
	var direction := Vector2.from_angle(angle)
	var center := wrist+direction*42.
	_handle(wrist-direction*13.,center)
	_limb(pieces.glove,wrist,angle*0.45,1.,false,Vector2.ONE)
	_limb(pieces.mace,center,angle,1.,false,Vector2.ONE)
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


func _pose(row: int,draw: float,reach: float,frame: float) -> Image:
	canvas = Image.create(384,300,false,Image.FORMAT_RGBA8)
	var side := row==0
	var hip := PAD+Vector2(128.+(-10.*draw+14.*reach if side else 0.),style.hip+6.*draw+10.*reach)
	var tilt := (-0.105*draw+0.17*reach) if side else (0.06*draw-0.036*reach)
	var strength := minf(1.,draw+reach*1.5)
	var stance := (12. if side else 6.)*strength
	if pieces.has("back"):
		_hip_joint(hip)
	for k: int in [1,-1]:
		_leg(hip,row,0.,float(k),k<0 or not side,0.,PAD,stance)
	var legs: Image
	if pieces.has("back"):
		_waist(row,hip,tilt*0.6)
		legs = canvas
		canvas = Image.create(384,300,false,Image.FORMAT_RGBA8)
	if row==2 and pieces.has("back"):
		_rear(hip,tilt,0.,draw,reach,frame)
	elif _id=="orc_elite":
		_orc(row,hip,tilt,draw,reach,frame)
	else:
		_goblin(row,hip,tilt,draw,reach)
	if legs!=null:
		_overlap(legs,0.32)
	canvas.fix_alpha_edges()
	return canvas


func bake_attack(row: int,dir: String,parts: Array[Image],anims: Dictionary,idle: int) -> void:
	var ids := [idle]
	var lift := QUICK if _id=="goblin" else LIFT
	var poses := lift+STRIKE
	var impact := lift.size()
	var keys: Array = range(1,poses.size()+1)
	if _id=="orc_elite":
		keys = range(1,impact+1)+RECOVERY
	for n: int in keys.size():
		var frame: float = keys[n]
		var channels := _sample_pose(poses,frame-1.)
		var shot := _pose(row,channels[0],channels[1],frame)
		var index := parts.size()
		if n==impact or channels[0]==1.:
			index = 18+row*2+int(n==impact)
		if index==parts.size():
			parts.append(shot)
		else:
			parts[index] = shot
		ids.append(index)
	anims["load_"+dir] = {"frames":ids.slice(0,impact+1),"fps":17,"loop":false}
	anims["attack_"+dir] = {"frames":ids.slice(impact+1)+[idle],"fps":17,"loop":false,"hit":0}
