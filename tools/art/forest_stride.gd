## 보행과 공격 모두 골반에서 같은 다리를 쓴다. 옷단을 따라 팔과 무기까지 상체 한 장에 남긴다.
## 골렘의 분리형 팔은 공격에만 쓰고, 이동에서는 흉갑과 주먹을 함께 그린다.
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
		"heel":[14,157,185,[140,161,175,161,180,181,172,221,141,219,139,197]],
		"sole":[12,164,186,[143,173,154,165,169,161,182,165,193,187,185,238,136,237,140,198]],
		"reach":32.0,"radius":20.5,"hip":165.0,"step":21.0,"rise":16.0,"edge":"241613"
	},
	"golem_boss":{
		"coats":[
			[0,130,138,[14,196,59,195,83,194,99,184,106,165,103,150,110,139,133,146,151,145,167,145,178,154,197,168,211,174,239,178]],
			[6,128,141,[19,171,48,189,69,183,90,177,105,165,108,161,128,164,145,149,158,141,169,143,181,159,197,165,240,170]],
			[12,132,137,[8,175,44,194,72,191,96,159,92,128,91,114,96,114,104,136,115,145,127,144,138,132,150,128,167,127,180,144,218,163,243,148]]],
		"stone":[
			[0,130,138,[0,0,255,0,253,108,195,111,187,126,169,146,149,149,118,144,106,131,97,116,79,112,50,104,27,98],
				[77,108, 12,123,44,102,66,108,87,111,98,124,100,144,106,163,103,184,86,194,43,193,15,167],
				[193,115, 176,107,196,107,226,114,241,132,235,168,201,177,172,160,171,143]],
			[6,128,141,[0,0,255,0,248,97,206,97,186,104,171,132,150,142,129,160,107,159,96,144,88,112,62,106,26,102,0,106],
				[63,107, 24,119,43,103,62,106,87,109,104,128,112,148,101,170,75,181,48,186,22,160],
				[193,102, 171,106,198,94,232,95,236,164,192,167,182,156,172,143]],
			[12,132,137,[0,0,255,0,253,97,211,96,188,94,167,125,151,129,128,145,98,144,83,116,58,102,25,108,0,108],
				[63,107, 18,131,35,106,59,103,82,111,92,125,91,163,71,194,33,184,18,155],
				[196,99, 174,101,194,90,230,94,240,152,206,163,181,150,173,139]]],
		"boot":[2,130,202,[99,184,102,174,114,167,129,161,143,163,156,174,160,185,156,197,172,210,173,230,100,230,102,211]],
		"plant":[8,153,181,[128,163,138,146,161,140,176,151,179,172,177,195,184,230,123,231,127,204]],
		"toe":[6,161,179,[132,170,143,157,160,150,177,151,187,175,204,221,195,237,130,237,131,193]],
		"heel":[14,153,179,[132,152,152,139,166,140,181,153,188,192,188,227,121,226,125,187]],
		"sole":[12,151,177,[123,157,139,142,153,138,170,142,182,156,195,230,128,230,118,195]],
		"reach":38.0,"radius":26.0,"hip":139.0,"step":27.0,"rise":23.0,"edge":"251b18"
	}
}

var contacts: Array = []
var far_visible: Array[int] = []
var _fabric: Image
var _sample: Vector2


func _init(id: String,src: Array[Image]) -> void:
	style = PARTS[id]
	surface = src[8]
	if id=="golem_boss":
		origin = Vector2(123,146)
		swatch = Vector2(16,11)
		pieces.haunch = _cut(src[12],[96,138,106,130,121,129,129,134,126,148,117,162,105,161,95,151],Vector2(112,144))
		pieces.joint = _cut(src[8],[131,168,137,154,145,145,159,141,172,150,176,162,170,169,149,171,136,176],Vector2(154,158))
		pieces.pelvis = _cut(src[12],[107,116,121,103,137,95,153,92,171,98,176,111,167,123,151,127,126,131,114,129],Vector2(141,111))
		pieces.slab_foot = _cut(src[2],[104,209,109,202,128,199,151,197,164,204,174,217,170,229,99,231,102,219],Vector2(129,205))
		pieces.cap = _cut(src[2],[98,184,105,173,117,166,133,160,145,163,157,175,159,185,153,198,132,201,111,204,101,198],Vector2(128,181))
		for cut: Dictionary in [pieces.cap,pieces.slab_foot,pieces.haunch,pieces.pelvis]:
			_inset(cut)
		pieces.stone = []
		for plate: Array in style.stone:
			var torso := _cut(src[plate[0]],plate[3],Vector2(plate[1],plate[2]))
			var arms := []
			for i: int in [4,5]:
				var arm: Array = plate[i]
				var hinge := Vector2(arm[0],arm[1])
				arms.append({"at":hinge-Vector2(plate[1],plate[2]),"limb":_cut(src[plate[0]],arm.slice(2),hinge)})
			pieces.stone.append({"torso":torso,"arms":arms})
	else:
		origin = Vector2(145,178) if id=="orc_elite" else Vector2(140,187)
		swatch = Vector2(10,6) if id=="orc_elite" else Vector2(8,5)
	pieces.coats = []
	for row: Array in style.coats:
		var edge: Array = [0,0,0,row[3][1]]+row[3]+[255,row[3][-1],255,0]
		var coat := _cut(src[row[0]],edge,Vector2(row[1],row[2]))
		coat.tex.fix_alpha_edges()
		pieces.coats.append(coat)
	if id=="orc_elite":
		pieces.tread = _cut(src[12],[144,208,154,198,169,195,178,200,182,213,184,233,140,234],Vector2(162,233))
	elif id=="golem_boss":
		pieces.tread = _cut(src[12],[119,202,124,194,143,189,163,191,176,198,187,222,129,225],Vector2(152,225))
	if pieces.has("tread"):
		_inset(pieces.tread)
	_fabric = surface
	_sample = origin
	for k: String in ["boot","plant","toe","heel","sole"]:
		var part: Array = style[k]
		pieces[k] = _cut(src[part[0]],part[3],Vector2(part[1],part[2]))
		if pieces.has("stone"):
			_remove_reflection(pieces[k].tex)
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
	var stone := pieces.has("stone")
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
			if stone:
				var edge := smoothstep(21.,55.,absf(d.x))
				bend = smoothstep(-52.,16.,height)
				shift = (Vector2(12.,-3.*sway) if side else Vector2(1.5,6.))*edge*(2.*near-1.)
			var uv := (d-fraction).rotated(-tilt)+pivot-shift*bend*sway
			var c := _sample_color(img,uv)
			if c.a<0.015:
				continue
			var at := cell+Vector2i(d)
			canvas.set_pixelv(at,canvas.get_pixelv(at).blend(c))


## 무릎에 닿은 팔의 룬 빛이 반대쪽 무릎까지 복제되지 않게 한다.
func _remove_reflection(rock: Image) -> void:
	for y: int in rock.get_height():
		for x: int in rock.get_width():
			var c := rock.get_pixel(x,y)
			if c.a>0.01 and c.b>c.r and c.g>0.33:
				rock.set_pixel(x,y,Color(0.63,0.48,0.31,c.a).darkened(0.5-0.4*c.g))


## 발바닥은 지지하는 동안 수평이다. 무릎은 먼저 앞으로 나오고 돌발은 그 뒤를 따라온다.
func _stone_step(root: Vector2,sole: Vector2,arc: float,tilt: float,near: bool,light: float) -> void:
	var scale := Vector2.ONE if near else Vector2(0.9,0.92)
	var foot: Dictionary = pieces.slab_foot
	var ankle := sole-Vector2(0,_sole_offset(foot,tilt,false)*scale.y)
	# 반대쪽 무릎이 먼저 지나가고 뒤꿈치가 따라온다. 정지할 때도 같은 정강이와 발을 쓴다.
	var knee := root.lerp(ankle,0.66)+Vector2(4.+arc*(16. if near else 43.),(-2. if near else 7.)*arc)
	var bend := (knee-root).angle()-PI*0.5
	var knuckle := (ankle-knee).angle()-PI*0.5
	_link(root,knee,20.,light*0.71)
	_link(knee,ankle,20.,light*0.65)
	_limb(pieces.haunch,root.lerp(knee,0.43),bend,light*0.91,false,Vector2(1.22,1.12))
	_limb(pieces.haunch,knee.lerp(ankle,0.63),knuckle,light*0.77,false,scale*Vector2(1.15,1.))
	_limb(foot,ankle,tilt,light,false,scale)
	_limb(pieces.cap,knee,0.32*knuckle+0.07*tilt,light,false,scale)


## 한 주기의 전반은 지지발이 이동 거리만큼 뒤로 밀린다. 후반은 뒤꿈치를 들고 무릎을 접어 앞으로 내딛는다.
func _leg(hip: Vector2,row: int,phase: float,sign_x: float,anchor: bool,amount: float,offset := Vector2.ZERO,stance := 0.) -> void:
	var u := maxf(0.,2.*phase-1.)
	var arc := sin(PI*u)*amount
	var drive := (0.5-minf(1.,phase*2.)+smoothstep(0.,1.,u))*amount
	var rise: float = style.rise*arc
	var stone := pieces.has("stone")
	var thigh: float = style.radius
	var root := hip+Vector2(sign_x*style.step,0.)
	var shadow := 1. if anchor else lerpf(0.72,0.61,amount)
	var sole: Vector2
	var part: Dictionary
	var tilt := 0.
	var flip := false
	var roll := 0.
	if row==0:
		root = hip+Vector2(sign_x*(10. if stone else 7.),-3.)
		sole = Vector2(126.+sign_x*lerpf(float(style.step),11. if stone else 8.,amount)+drive*2.*style.reach,235.-rise-(0. if anchor else lerpf(6.,14. if stone else 10.,amount)))
		if stone and amount>0.:
			# 뒤꿈치가 무릎을 뒤따른다. 반대편 발은 지면에 고정된 동안 옆으로 밀지 않는다.
			var follow := smoothstep(0.18,0.72,u)
			sole.x -= (5. if anchor else lerpf(22.,2.,follow))*arc
			sole.y += (-9. if anchor else 11.)*arc
			if not anchor:
				shadow += 0.10*arc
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
		scale.x = (0.87 if stone else 1.)+0.035*roll
		scale.y = 1.-0.13*roll
	var heel := sole-Vector2(0.,roll*(11. if stone else 9.))
	var ankle := heel-Vector2(0,_sole_offset(part,tilt,flip)*scale.y)
	var old_surface := surface
	var old_origin := origin
	var old_swatch := swatch
	surface = _fabric
	origin = _sample
	swatch = Vector2(8,5) if not pieces.has("stone") else Vector2(13,8)
	var knee := root.lerp(ankle,0.55)
	if row==0:
		knee += Vector2(4.+8.*arc,-arc*3.)
	else:
		knee.x += sign_x*2.
	if stone and row==0:
		_stone_step(root,sole,arc,tilt,anchor,shadow)
	elif stone:
		_link(root,ankle,thigh*0.85,shadow*0.74)
		_limb(pieces.haunch,root.lerp(ankle,0.42),(ankle-root).angle()-1.5,shadow,flip,Vector2(1.,1.15))
	elif row==0:
		_link(knee,ankle,thigh*0.82,shadow)
		_link(root,knee,thigh,shadow)
	else:
		_link(root,ankle,thigh*0.85,shadow)
	if not (stone and row==0):
		_limb(part,ankle,tilt,shadow,flip,scale)
		if roll>0.02:
			var tread := Vector2(0.77 if stone else 0.78,0.69*roll)
			_limb(pieces.tread,sole-Vector2(0,1),tilt,shadow*0.95,flip,tread)
	surface = old_surface
	swatch = old_swatch
	origin = old_origin
	contacts.append([row,phase,sign_x,sole.x,sole.y,arc])


## 골렘의 뒷발이 완전히 사라지는 프레임을 잡기 위해 골반 아래쪽의 노출 면적을 기록한다.
func _visible_pixels(rear: Image,front: Image,body: Image) -> int:
	var pixels := 0
	for y: int in range(182,236):
		for x: int in range(32,224):
			if rear.get_pixel(x,y).a>0.5 and front.get_pixel(x,y).a<0.5 and body.get_pixel(x,y).a<0.5:
				pixels += 1
	return pixels


func pose(row: int,phase: float,amount := 1.) -> Image:
	canvas = Image.create(256,256,false,Image.FORMAT_RGBA8)
	var swing := cos(TAU*phase)*amount
	var dip := cos(TAU*2.*phase-0.46)*amount
	var shift := (1. if row==1 else -1.)*swing
	var hip := Vector2(128.+(1.4 if row==0 else 3.)*shift,style.hip+(3.9 if pieces.has("stone") else 2.5)*dip)
	_link(hip-Vector2(8,8),hip+Vector2(9,-5),style.radius*0.9,0.68)
	var rear: Image
	var front: Image
	var near_phase := fposmod(phase+0.5,1.)
	if row==0:
		_leg(hip,row,phase,1.,false,amount)
		var behind := canvas
		canvas = Image.create(256,256,false,Image.FORMAT_RGBA8)
		_leg(hip,row,near_phase,-1.,true,amount)
		if pieces.has("stone") and amount==1.:
			rear = behind.duplicate()
			front = canvas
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
	if pieces.has("pelvis"):
		if row==2:
			_limb(pieces.pelvis,hip+Vector2(0,6),0.035*shift,0.66,false,Vector2(1.26,0.91))
		else:
			_limb(pieces.pelvis,hip+Vector2(1,5),0.048*shift,0.82,false,Vector2(0.94,0.86))
	var legs := canvas
	canvas = Image.create(256,256,false,Image.FORMAT_RGBA8)
	_coat(row,hip,0.027*shift,cos(TAU*phase-0.22)*amount)
	if rear!=null:
		far_visible.append(_visible_pixels(rear,front,canvas))
	_overlap(legs,0.32)
	canvas.fix_alpha_edges()
	return canvas
