## 보행과 공격 모두 골반에서 같은 다리를 쓴다. 옷단을 따라 팔과 무기까지 상체 한 장에 남긴다.
## 골렘은 큰 원화를 쓰는 golem_rig.py 가 따로 조립한다.
extends "res://tools/art/forest_joints.gd"

const PARTS := {
	"goblin":{
		"coats":[
			[0,117,173,[22,188,76,178,83,175,94,180,108,187,119,193,124,190,135,194,149,194,157,188,162,193,184,164,245,171]],
			[6,126,171,[28,191,88,196,93,181,103,175,111,174,124,178,134,185,139,191,153,187,159,178,154,216,193,221,218,138]],
			[12,126,168,[31,217,93,210,92,176,102,167,104,171,120,172,133,177,149,181,160,177,173,176,216,200]]],
		"boot":[1,141,203,[129,198,140,195,153,195,156,202,157,209,168,209,180,218,179,233,123,233,124,209]],
		"plant":[8,138,197,[124,184,136,181,154,178,153,203,161,217,157,234,119,234,120,208]],
		"toe":[6,112,197,[94,183,110,175,126,183,131,208,134,236,93,236]],
		"heel":[14,143,190,[126,176,148,170,159,175,158,205,165,228,120,228,124,195]],
		"sole":[15,139,192,[127,178,153,168,161,182,154,211,152,233,120,233,125,191]],
		"reach":38.0,"radius":16.0,"hip":169.0,"step":17.0,"rise":16.0,"edge":"31211b"
	},
	"orc_elite":{
		"coats":[
			[0,125,171,[25,164,60,173,85,198,104,197,119,187,136,189,140,176,151,182,167,172,179,180,213,172,248,160]],
			[6,132,167,[27,184,65,191,95,188,100,176,121,181,130,174,147,164,159,164,170,170,175,186,214,188,246,167]],
			[14,138,154,[14,177,78,176,89,172,100,160,115,161,131,158,150,159,162,159,181,159,186,157,216,163,241,144]]],
		"boot":[1,141,205,[121,202,140,196,154,195,166,194,166,211,186,220,182,240,117,240]],
		"plant":[8,144,192,[125,184,131,172,146,164,158,168,168,180,169,196,162,211,170,237,116,240,119,206]],
		"toe":[6,151,191,[129,176,151,164,166,167,175,183,177,200,185,226,156,240,119,240,125,208]],
		"heel":[14,157,185,[141,176,147,179,157,181,168,178,174,173,178,180,174,218,144,218,141,201,140,188]],
		"sole":[12,164,186,[143,173,154,165,169,161,182,165,193,187,185,238,136,237,140,198]],
		"reach":32.0,"radius":20.5,"hip":165.0,"step":21.0,"rise":16.0,"edge":"241613"
	}
}

var contacts: Array = []
var _fabric: Image
var _sample: Vector2


func _init(id: String,src: Array[Image]) -> void:
	style = PARTS[id]
	surface = src[8]
	origin = Vector2(145,178) if id=="orc_elite" else Vector2(140,187)
	swatch = Vector2(10,6) if id=="orc_elite" else Vector2(8,5)
	pieces.coats = []
	for row: Array in style.coats:
		var edge: Array = [0,0,0,row[3][1]]+row[3]+[255,row[3][-1],255,0]
		var coat := _cut(src[row[0]],edge,Vector2(row[1],row[2]))
		coat.tex.fix_alpha_edges()
		pieces.coats.append(coat)
	if id=="orc_elite":
		pieces.trousers = _cut(src[14],[139,161,153,160,175,160,175,170,171,177,161,182,151,182,143,179,139,171],Vector2(157,171))
		_inset(pieces.trousers)
		pieces.tread = _cut(src[12],[144,208,154,198,169,195,178,200,182,213,184,233,140,234],Vector2(162,233))
	if pieces.has("tread"):
		_inset(pieces.tread)
	_fabric = surface
	_sample = origin
	for k: String in ["boot","plant","toe","heel","sole"]:
		var part: Array = style[k]
		pieces[k] = _cut(src[part[0]],part[3],Vector2(part[1],part[2]))
		_inset(pieces[k])


## 기울어진 신발의 가장 낮은 점을 기준으로 발을 딛는다.
func _sole_offset(part: Dictionary,tilt: float,flip: bool) -> float:
	var img: Image = part.tex
	var bottom := 0.
	for y: int in range(maxi(0,img.get_height()-25),img.get_height()):
		for x: int in img.get_width():
			if img.get_pixel(x,y).a>0.6:
				var point: Vector2 = (Vector2(x,y)-part.pivot)*Vector2(-1. if flip else 1.,1.)
				bottom = maxf(bottom,point.rotated(tilt).y)
	return bottom


## 소매와 무기는 상체의 한 실루엣을 유지한다. 어깨에서 손목으로 갈수록 흔들림이 커진다.
func _coat(row: int,hip: Vector2,tilt: float,swing: float) -> void:
	var coat: Dictionary = pieces.coats[row]
	var img: Image = coat.tex
	var pivot: Vector2 = coat.pivot
	var cell := Vector2i(hip.round())
	var fraction := hip-Vector2(cell)
	var side := row==0
	var sway := (1. if row!=2 else -1.)*swing
	for y: int in range(-9,img.get_height()+9):
		var height := y-pivot.y
		for x: int in range(-12,img.get_width()+12):
			var d := Vector2(x-pivot.x,height)
			var near := 1.-smoothstep(-15.,35.,d.x)
			var bend := smoothstep(-69.,-2.,height)*(1.-smoothstep(19.,53.,height))
			var hand := smoothstep(6.,51.,absf(d.x)) if not side else (1.-smoothstep(6.,48.,absf(d.x+22.)))
			var shift := Vector2(10.5*hand-3.*(1.-near),-2.8*hand*sway) if side else Vector2(1.6,(2.*near-1.)*6.5*hand)
			var uv := (d-fraction).rotated(-tilt)+pivot-shift*bend*sway
			var c := _sample_color(img,uv)
			if c.a<0.015:
				continue
			var at := cell+Vector2i(d)
			canvas.set_pixelv(at,canvas.get_pixelv(at).blend(c))


## 한 주기의 전반은 지지발이 이동 거리만큼 뒤로 밀린다. 후반은 뒤꿈치를 들고 무릎을 접어 앞으로 내딛는다.
func _leg(hip: Vector2,row: int,phase: float,sign_x: float,anchor: bool,amount: float,offset := Vector2.ZERO,stance := 0.) -> void:
	var u := maxf(0.,2.*phase-1.)
	var arc := sin(PI*u)*amount
	var drive := (0.5-minf(1.,phase*2.)+smoothstep(0.,1.,u))*amount
	var rise: float = style.rise*arc
	var thigh: float = style.radius
	var root := hip+Vector2(sign_x*style.step,0.)
	var shadow := 1. if anchor else lerpf(0.72,0.61,amount)
	var sole: Vector2
	var part: Dictionary
	var tilt := 0.
	var flip := false
	var roll := 0.
	if row==0:
		root = hip+Vector2(sign_x*7.,-3.)
		sole = Vector2(126.+sign_x*lerpf(float(style.step),8.,amount)+drive*2.*style.reach,235.-rise-(0. if anchor else lerpf(6.,10.,amount)))
		tilt = (0.47*cos(PI*u)+0.10)*arc
		part = pieces.boot
	else:
		var depth := drive*(1. if row==1 else -1.)
		shadow = 0.89+0.22*depth
		sole = Vector2(128.+sign_x*(style.step+3.+2.*arc),235.-11.*amount+depth*22.-rise*0.69)
		var lifted := amount>0.5 and ((row==1 and phase>0.75) or (row==2 and phase>0.5 and phase<0.85))
		if row==2 and pieces.has("tread"):
			lifted = false
			roll = arc*(1.-smoothstep(0.45,0.94,u))
			sole.x += sign_x*(3.+2.*roll)
			sole.y += 0.18*rise
		var tag := ("toe" if lifted else "plant") if row==1 else ("sole" if lifted else "heel")
		part = pieces[tag]
		flip = (sign_x<0.) != (style[tag][1]<128)
		tilt = sign_x*0.065*arc
	sole += offset+Vector2(sign_x*stance,0)
	var scale := Vector2.ONE if anchor else Vector2.ONE*(1.-0.075*amount)
	if row==2 and pieces.has("tread"):
		scale.x = 1.+0.035*roll
		scale.y = 1.-0.13*roll
	var heel := sole-Vector2(0.,roll*9.)
	var ankle := heel-Vector2(0,_sole_offset(part,tilt,flip)*scale.y)
	var old_surface := surface
	var old_origin := origin
	var old_swatch := swatch
	surface = _fabric
	origin = _sample
	swatch = Vector2(8,5)
	var knee := root.lerp(ankle,0.55)
	if row==0:
		knee += Vector2(4.+8.*arc,-arc*3.)
	else:
		knee.x += sign_x*2.
	if row==0:
		_link(knee,ankle,thigh*0.82,shadow)
		_link(root,knee,thigh,shadow)
	else:
		_link(root,ankle,thigh*0.85,shadow)
	_limb(part,ankle,tilt,shadow,flip,scale)
	if pieces.has("trousers") and row!=1:
		# 바짓단은 장화와 함께 움직이고 윗단은 허리 아래에 고정한다.
		var top := root-Vector2(0,6.)
		var cuff := ankle+Vector2(0,-3. if row==2 else 1.).rotated(tilt)
		var axis := cuff-top
		var angle := axis.angle()-PI*0.5
		_limb(pieces.trousers,top.lerp(cuff,0.5),angle,shadow,flip,Vector2(1.12,axis.length()/21.))
	if roll>0.02:
		var tread := Vector2(0.78,0.69*roll)
		_limb(pieces.tread,sole-Vector2(0,1),tilt,shadow*0.95,flip,tread)
	surface = old_surface
	swatch = old_swatch
	origin = old_origin
	contacts.append([row,phase,sign_x,sole.x,sole.y,arc])


func _hip_joint(hip: Vector2) -> void:
	if pieces.has("trousers"):
		_limb(pieces.trousers,hip-Vector2(0,7),0.,0.73,false,Vector2(1.68,1.4))
	else:
		_link(hip-Vector2(8,8),hip+Vector2(9,-5),style.radius*0.9,0.68)


## 공격과 보행이 같은 허리 윤곽을 공유한다. 상체가 비틀려도 골반은 지지발 쪽에 남는다.
func _waist(row: int,hip: Vector2,tilt: float) -> void:
	if pieces.has("trousers") and row!=0:
		_limb(pieces.trousers,hip+Vector2(0,1),tilt,0.65,false,Vector2(1.72,1.1))


func pose(row: int,phase: float,amount := 1.) -> Image:
	canvas = Image.create(256,256,false,Image.FORMAT_RGBA8)
	var swing := cos(TAU*phase)*amount
	var dip := cos(TAU*2.*phase-0.46)*amount
	var shift := (1. if row==1 else -1.)*swing
	var hip := Vector2(128.+(1.4 if row==0 else 3.)*shift,style.hip+2.5*dip)
	_hip_joint(hip)
	var near_phase := fposmod(phase+0.5,1.)
	if row==0:
		_leg(hip,row,phase,1.,false,amount)
		var behind := canvas
		canvas = Image.create(256,256,false,Image.FORMAT_RGBA8)
		_leg(hip,row,near_phase,-1.,true,amount)
		_overlap(behind,0.34)
	else:
		var right := 1. if row==1 else -1.
		_leg(hip,row,phase,right,true,amount)
		if row==2 and pieces.has("tread") and phase>=0.5:
			var leading := canvas
			canvas = Image.create(256,256,false,Image.FORMAT_RGBA8)
			_leg(hip,row,near_phase,-right,true,amount)
			var trailing := canvas
			canvas = leading
			_overlap(trailing,0.18)
		else:
			_leg(hip,row,near_phase,-right,true,amount)
	_waist(row,hip,0.035*shift)
	var legs := canvas
	canvas = Image.create(256,256,false,Image.FORMAT_RGBA8)
	_coat(row,hip,0.027*shift,cos(TAU*phase-0.22)*amount)
	_overlap(legs,0.32)
	canvas.fix_alpha_edges()
	return canvas
