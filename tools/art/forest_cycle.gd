## 원화에서 절개한 각 부품을 공유한다. 12걸음 및 공격 자세는 게임 실행 전에 완성한다.
extends "res://tools/art/forest_joints.gd"

const PAD := Vector2(64,32)
const GROUND := 235.
const PIVOT := PAD+Vector2(128,GROUND)
const LOAD := [[0.42,0.0],[1.,0.],[0.72,0.19],[0.24,0.66]]
const HIT := [[0.,1.],[0.,0.94],[0.,0.73],[0.,0.42],[0.,0.14],[0.10,0.]]
var stride_weight := 1.
var strikes := HIT.duplicate()
var source: Array[Image]


## 선명도를 떨어뜨리지 않고, 걷기와 회수에 같은 원화 부품을 쓴다.
func piece(frame: int,at: Vector2,points: Array) -> Dictionary:
	return _cut(source[frame],points,at)


func put(part: Dictionary,at: Vector2,angle := 0.,light := 1.,flip := false) -> void:
	_bone(part,PAD+at,angle,light,flip)


func joint(a: Vector2,b: Vector2,r: float,light: float) -> void:
	_link(PAD+a,PAD+b,r,light)


## 수평 지지 구간의 이동량은 일정하다. 발을 들고 있을 때만 가속과 감속을 허용한다.
func step_at(phase: float) -> Vector2:
	var u := maxf(0.,2.*phase-1.)
	return Vector2(1.-minf(2.,4.*phase)+2.*smoothstep(0.,1.,u),sin(PI*u))


## 원화에 있던 가느다란 틈이 조립선으로 보이지 않도록 외곽선만 마지막에 한 번 연결한다.
func _finish() -> Image:
	var rim := Color(style.edge)
	var img := canvas.duplicate() as Image
	var rect := canvas.get_used_rect()
	for y: int in range(rect.position.y,rect.end.y):
		for x: int in range(rect.position.x,rect.end.x):
			var c := img.get_pixel(x,y)
			if c.a<0.01:
				continue
			var a := minf(img.get_pixel(x-1,y).a,img.get_pixel(x+1,y).a)
			a = minf(a,minf(img.get_pixel(x,y-1).a,img.get_pixel(x,y+1).a))
			if a<0.95:
				canvas.set_pixel(x,y,c.lerp(Color(rim,c.a),0.81*(1.-a)))
	canvas.fix_alpha_edges()
	return canvas


## frame -1은 이동, 0은 정지, 1~4는 준비, 5는 타격 순간, 6~10은 반동과 회수다.
func draw_pose(_row: int,_t: float,_frame: int,_load: float,_hit: float) -> void:
	assert(false)


func render(row: int,t: float,frame: int,weight := 1.) -> Image:
	stride_weight = weight
	canvas = Image.create(384,300,false,Image.FORMAT_RGBA8)
	var params: Array = [0.,0.]
	if frame>0:
		params = LOAD[frame-1] if frame<5 else strikes[frame-5]
	draw_pose(row,t,frame,params[0],params[1])
	return _finish()


## 방향을 바꿔도 같은 지지발이 유지되도록 프레임 번호와 보행 위상을 일치시킨다.
func bake(row: int,dir: String,parts: Array[Image],anims: Dictionary) -> void:
	var stride := []
	var start := row*6
	for i: int in 12:
		var k := start+i/2 if i%2==0 else parts.size()
		var pic := render(row,float(i)/12.,-1)
		if i%2==0:
			parts[k] = pic
		else:
			parts.append(pic)
		stride.append(k)
	var clips := []
	for frame: int in 5+strikes.size():
		var k := parts.size()
		if frame==2 or frame==5:
			k = 18+2*row+int(frame==5)
		var pic := render(row,0.,frame)
		if k==parts.size():
			parts.append(pic)
		else:
			parts[k] = pic
		clips.append(k)
	anims["idle_"+dir] = {"frames":[clips[0]],"fps":8,"loop":true}
	anims["walk_"+dir] = {"frames":range(start,start+6),"fps":12,"loop":true}
	anims["stride_"+dir] = {"frames":stride,"fps":18,"loop":true}
	anims["load_"+dir] = {"frames":clips.slice(0,5),"fps":17,"loop":false}
	anims["attack_"+dir] = {"frames":clips.slice(5)+[clips[0]],"fps":16,"loop":false,"hit":0}
