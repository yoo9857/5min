## 날갯짓과 슬라임의 도약. 같은 얼굴의 기준점에 비행막과 발밑의 탄성을 맞춘다.
extends "res://tools/art/forest_cycle.gd"

const ARC := [0.,0.,0.,0.,0.15,0.52,0.83,1.,0.91,0.58,0.19,0.]
const HEIGHT := [0.97,0.83,0.73,0.87,1.11,1.22,1.16,1.07,0.99,1.04,1.11,1.02]
const BEAT := [0.29,0.04,0.27,0.60,0.91,0.92,0.69,0.41,0.19,0.07,0.03]
var _bat: bool


func _init(id: String,raw: Array[Image]) -> void:
	_bat = id=="bat"
	source = raw.duplicate()
	style = {"edge":"2b1a29" if _bat else "604515"}
	if not _bat:
		return
	pieces.membrane = piece(6,Vector2(90,143),[8,89,48,26,94,0,85,63,78,90,80,123,100,149,97,165,50,151])
	pieces.pinions = piece(0,Vector2(136,148),[29,3,81,6,118,45,126,69,118,107,129,129,146,155,126,176,107,167,60,152,54,106,18,85])
	pieces.body = [
		piece(0,Vector2(148,151),[116,93,139,46,157,75,176,103,174,73,201,99,211,117,234,165,181,215,91,224,79,172,105,167,129,150,128,125]),
		piece(6,Vector2(131,150),[73,79,107,33,128,82,140,83,162,35,187,78,181,117,174,134,181,148,159,210,105,211,92,169,80,144,89,124]),
		piece(12,Vector2(131,150),[73,79,107,33,128,82,140,83,162,35,187,78,181,117,174,134,181,148,159,210,105,211,92,169,80,144,89,124])]
	pieces.maw = [
		piece(19,Vector2(158,161),[124,121,139,79,168,105,182,131,196,110,207,123,212,144,238,199,196,232,93,212,71,163,112,158,130,165]),
		piece(21,Vector2(126,153),[78,109,89,82,100,72,121,110,139,110,160,74,173,90,177,108,169,130,182,151,158,229,94,229,79,150,88,134])]


func _flight(row: int,t: float,frame: int,draw: float,hit: float) -> void:
	var side := row==0
	var air := frame<0
	var a := TAU*t
	var wave := lerpf(BEAT[0],0.5-0.5*cos(a),stride_weight) if air else float(BEAT[frame])
	var at := Vector2(128.,143.+3.6*sin(a-0.4)*float(air)+5.*hit-4.*draw-19.*wave)
	var slope := -0.05*sin(a)*float(air)+0.05*hit-0.08*draw
	var splay := wave*(1.55 if side else 1.49)
	var tip := -splay+0.13*draw
	var stretch := 1.-0.21*wave+0.04*sin(2.*a)*float(air)
	if side:
		_bone(pieces.membrane,PAD+at+Vector2(19,-13),-tip+0.12,0.75,true,stretch*0.83)
		_bone(pieces.pinions,PAD+at+Vector2(-16,-4),tip,0.96,false,stretch)
	else:
		for k: int in [-1,1]:
			_bone(pieces.membrane,PAD+at+Vector2(36*k,-2),-k*tip,1.,k>0,stretch)
	var biting := row!=2 and frame in [4,5,6,7]
	var torso: Dictionary = pieces.maw[row] if biting else pieces.body[row]
	put(torso,at,slope if side else 0.02*sin(a))


## 체적을 보존하는 단면. 지면에 둔 아랫부분은 도약 전후에 가장 늦게 따라온다.
func _bounce(row: int,t: float,frame: int,draw: float,hit: float) -> void:
	var k := roundi(t*12.)%12
	var stretch := float(HEIGHT[k]) if frame<0 else 1.+0.13*draw-0.22*hit
	var height := float(ARC[k])*29. if frame<0 else 0.
	var roll := -0.14*sin(TAU*t-0.8) if frame<0 else -0.1*draw+0.19*hit
	if frame<0:
		stretch = lerpf(1.,stretch,stride_weight)
		height *= stride_weight
		roll *= stride_weight
	var index := row*6 if frame<=0 or frame>=9 else 18+row*2
	var image := source[index]
	var bounds := image.get_used_rect()
	var width := pow(stretch,-0.62)
	var floor_y := PIVOT.y-height
	var center_x := float(bounds.get_center().x)
	var base_h := 151./bounds.size.y
	var base_w := (198. if row==0 else 192.)/bounds.size.x
	for y: int in range(floori(floor_y-154.*stretch),ceili(floor_y)+1):
		var z := (floor_y-y)/(151.*stretch)
		var sy := roundi(bounds.end.y-1-(floor_y-y)/(base_h*stretch))
		if sy<0 or sy>=image.get_height():
			continue
		var flex := 1.+maxf(0.,1.-stretch)*0.46*(1.-smoothstep(0.02,0.50,z))
		var x0 := PIVOT.x+(roll*z*(2.-z)*112. if row==0 else 0.)
		for x: int in range(26,358):
			var sx := roundi(center_x+(x-x0)/(base_w*width*flex))
			if sx>=0 and sx<image.get_width():
				canvas.set_pixel(x,y,image.get_pixel(sx,sy))


func draw_pose(row: int,t: float,frame: int,draw: float,hit: float) -> void:
	if _bat:
		_flight(row,t,frame,draw,hit)
	else:
		_bounce(row,t,frame,draw,hit)
