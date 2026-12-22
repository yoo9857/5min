## 숲 습지 두 마리의 오프라인 리그. 모든 좌표는 원화의 256px 정사각형 기준이다.
## 게임에서는 다른 마물과 같은 아틀라스 한 장만 읽는다.
extends RefCounted

const UMBER := Color("42211c")
const INDIGO := Color("21203d")
const VANILLA := Color("ffe992")
const HONEY := Color("efaa40")
const INK := Color("2c1920")
## 각도별 등껍질의 안쪽 입구와 아랫단. 더듬이·발·머리는 별개의 관절을 쓴다.
const SHELL := [
	[18,[19,192,53,192,70,199,93,202,115,198,132,191,150,173,164,161,178,157,187,160,193,170,192,183,218,188]],
	[20,[25,204,84,195,93,177,96,168,104,159,116,151,128,148,141,151,153,159,162,169,166,184,174,194,218,198]],
	[12,[15,206,78,200,94,206,122,210,148,207,169,198,222,203]]
]
## 갓을 수축하는 네 실루엣. 기둥의 밑면과 얼굴의 두 눈을 기준으로 포즈를 정렬한다.
## 원화 칸, 중심, 턱선, 동공 두 자리, 촉수와 주름의 경계
const BELLS := [
	[
		[0,157,140,[210,112,225,113],[64,119,110,134,123,144,139,153,159,154,172,159,210,169]],
		[5,151,142,[203,114,216,114],[66,119,109,133,124,143,144,154,160,155,177,165,214,167]],
		[1,163,142,[211,116,224,116],[75,126,117,140,135,150,152,154,172,165,211,165]],
		[2,160,143,[208,119,222,119],[79,130,120,141,138,151,157,154,180,164,213,163]]
	],
	[
		[6,130,133,[122,107,157,107],[55,142,92,142,110,147,136,145,156,146,181,141,210,141]],
		[11,126,134,[119,111,148,111],[51,141,99,144,126,146,155,143,206,139]],
		[7,130,136,[122,113,153,113],[63,137,93,143,119,148,137,147,161,145,188,139,203,136]],
		[8,129,137,[118,116,147,116],[70,140,94,144,121,148,149,149,169,145,188,143]]
	],
	[
		[12,132,133,[],[55,138,95,144,118,148,141,148,164,145,182,139,211,140]],
		[17,132,133,[],[60,138,91,144,122,148,140,148,164,143,184,138,205,138]],
		[13,134,133,[],[63,138,95,143,118,147,141,146,161,145,188,140,207,138]],
		[14,134,136,[],[68,143,101,145,119,149,143,148,167,145,193,142]]
	]
]
var _snail: bool
var _art: Array[Image] = []
var _canvas: Image


func _init(id: String,src: Array[Image]) -> void:
	_snail = id=="thorn_snail"
	for row: int in 3:
		if _snail:
			_art.append(_plate(src[SHELL[row][0]],SHELL[row][1],row==2))
		else:
			for key: Array in BELLS[row]:
				var cap := _plate(src[key[0]],key[4],false)
				## 수축한 옆면은 기존 촉수가 주름 경계보다 높다.
				if row==0 and key[0] in [1,2]:
					cap.fill_rect(Rect2i(0,0,82,256),Color.TRANSPARENT)
				_art.append(cap)


## 2D 원화의 재질을 흙빛 외곽선과 두 단계의 밝은 면으로 통일한다.
func _plate(src: Image,edge: Array,rear: bool) -> Image:
	var out := Image.create(256,256,false,Image.FORMAT_RGBA8)
	var masked := src.duplicate() as Image
	for x: int in 256:
		var k := 0
		while k+4<edge.size() and x>int(edge[k+2]):
			k += 2
		var t := clampf(inverse_lerp(float(edge[k]),float(edge[k+2]),x),0.,1.)
		var bottom := roundi(lerpf(float(edge[k+1]),float(edge[k+3]),t))
		masked.fill_rect(Rect2i(x,bottom,1,256-bottom),Color.TRANSPARENT)
		if rear:
			var top := roundi(67.-smoothstep(0.,13.,15.-absf(x-130.))*32.)
			masked.fill_rect(Rect2i(x,0,1,top),Color.TRANSPARENT)
	var edge_ink := UMBER if _snail else INDIGO
	for y: int in range(4,219):
		for x: int in range(4,252):
			var p := Vector2i(x,y)
			var c := masked.get_pixelv(p)
			if c.a<0.02:
				continue
			var rim := 1.
			var mean := c*3.
			for d: Vector2i in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
				var n := masked.get_pixelv(p+d*2)
				mean += n if n.a>0.9 else c
				rim = minf(rim,masked.get_pixelv(p+d*4).a)
			var tone := mean/7.
			var light := tone.get_luminance()
			var color := tone
			if _snail:
				if tone.r>tone.g*1.45:
					color = Color("57251c").lerp(Color("bf4924"),smoothstep(0.18,0.47,light))
					color = color.lerp(Color("ffae53"),smoothstep(0.46,0.77,light))
				elif tone.g>tone.b*1.95 and tone.r<tone.g*1.32:
					color = Color("3b331a").lerp(Color("a7be29"),smoothstep(0.22,0.66,light))
				else:
					color = Color("7d4729").lerp(Color("fff4ca"),smoothstep(0.37,0.91,light))
			else:
				var sea := Color("203650").lerp(Color("1b8190"),smoothstep(0.21,0.49,light))
				sea = sea.lerp(Color("71e8ca"),smoothstep(0.45,0.86,light))
				var frill := Color("272345").lerp(Color("8687b4"),smoothstep(0.22,0.61,light))
				sea = sea.lerp(frill,smoothstep(0.005,0.083,tone.b-tone.g))
				var gold := Color("8e4b18").lerp(Color("ffdc72"),smoothstep(0.42,0.85,light))
				gold = gold.lerp(Color("fffbdc"),smoothstep(0.85,0.95,light))
				var warm := smoothstep(-0.08,0.13,tone.r-tone.b)*smoothstep(0.35,0.6,light)
				color = sea.lerp(gold,warm)
			color = color.lerp(c,0.32).lerp(edge_ink,0.94*(1.-rim))
			color.a = c.a
			out.set_pixelv(p,color)
	return out


func _oval(at: Vector2,rx: float,ry: float,col: Color) -> void:
	for y: int in range(maxi(0,floori(at.y-ry)),mini(256,ceili(at.y+ry)+1)):
		var dy := (y-at.y)/ry
		if absf(dy)>1.:
			continue
		var w := rx*sqrt(1.-dy*dy)
		var x := maxi(0,ceili(at.x-w))
		var end := mini(255,floori(at.x+w))
		if end>=x:
			_canvas.fill_rect(Rect2i(x,y,end-x+1,1),col)


## 휘어지는 조직은 뿌리와 끝의 굵기가 다르다. 광원은 항상 왼쪽 위에 둔다.
func _stroke(a: Vector2,b: Vector2,c: Vector2,d: Vector2,r: float,end: float,ink: Color) -> void:
	var n := ceili((a.distance_to(b)+b.distance_to(c)+c.distance_to(d))*0.72)+2
	for j: int in n+1:
		var t := float(j)/n
		var w := lerpf(r,end,t)
		_oval(a.bezier_interpolate(b,c,d,t),w,w,ink)


func _eye(at: Vector2,r: float,h: float,anger: float) -> void:
	_oval(at,r+1.1,h+1.1,Color("9f5723"))
	_oval(at,r,h,INK)
	_oval(at+Vector2(0,h*0.55),r*0.72,h*0.35,Color("5c331e"))
	_oval(at+Vector2(-r*0.22,-h*0.42),r*0.36,h*0.25,Color("fffde1"))

	if anger!=0.:
		var a := at+Vector2(-anger*r*1.25,-h*1.18)
		var b := at+Vector2(anger*r*0.97,-h*0.47)
		_stroke(a,a.lerp(b,0.4),b,b,1.9,2.85,UMBER)

## 달팽이 발의 수축파는 꼬리에서 머리로 전파된다. 껍데기는 통째로만 이동한다.
func _foot(row: int,phase: float,head: Vector2,load_amt: float,reach: float) -> void:
	var side := row==0
	var spread := sin(phase-0.45)
	var half := (77.+7.*spread+8.*reach) if side else (58.+6.*spread+4.*reach)
	var mid := 120.+5.*sin(phase-1.)+9.*reach if side else 128.
	var radius := Vector2(34.,32.) if side else Vector2(42.,35.)
	radius += Vector2(-4.,-6.)*load_amt+Vector2(-1.,-4.)*reach
	var neck := Vector2(mid+27. if side else mid,202.)
	var axis := head-neck
	for x: int in range(21,254):
		var u := (x-mid)/half
		var w := sin(u*8.-phase)
		var band := sqrt(maxf(0.,1.-u*u*u*u))
		var low := 208.+band*(21.+4.2*w+1.1*cos(u*13.-phase))
		var peak := 208.-band*36.
		var bottom := (low+peak)*0.5
		var height := (low-peak)*0.5
		for y: int in range(112,240):
			var p := Vector2(x,y)
			var off := p-head
			var t := clampf((p-neck).dot(axis)/maxf(0.1,axis.length_squared()),0.,1.)
			var f := maxf(absf(u)-1.,0.)*half+maxf(0.,absf(y-bottom)-height)
			if absf(u)<1.:
				f = (absf(y-bottom)-height)*maxf(0.25,band)
			var d := f
			var face := 99.
			if row!=2:
				face = ((off/radius).length()-1.)*radius.y
				var bridge := p.distance_to(neck+axis*t)-lerpf(21.,radius.y-2.,t)
				var body := minf(face,bridge)
				d = minf(f,body)-pow(maxf(0.,14.-absf(f-body)),2.)/56.
			if d>0.:
				continue
			var lit := clampf(0.70-off.y/90.-off.x/215.,0.,1.)
			var cheeks := smoothstep(-4.,7.,-face)
			var coat := Color("bf6826").lerp(Color("f6b941"),smoothstep(0.,0.51,lit))
			coat = coat.lerp(VANILLA,smoothstep(0.36,0.89,lit))
			var shadow := Color("b26b2a").lerp(Color("f7c960"),smoothstep(1.,16.,low-y))
			shadow = shadow.lerp(Color("ffe996"),0.92*smoothstep(0.,4.,low-y-3.)*(1.-smoothstep(10.,17.,low-y)))
			shadow = shadow.lerp(Color("ad692b"),0.45*smoothstep(14.,31.,low-y))
			var join := maxf(cheeks,0.78*smoothstep(-3.,21.,f-face))
			coat = shadow.lerp(coat,join)
			var sheen := (1.-smoothstep(1.5,4.,absf(low-y-9.)))*smoothstep(-0.22,0.85,sin(u*9.-phase+0.6))
			coat = coat.lerp(Color("fff7cb"),sheen*0.83)
			if row==1:
				var jaw := smoothstep(17.,29.,off.y)*(1.-smoothstep(0.,9.,absf(face-1.)))
				coat = coat.lerp(Color("995122"),jaw*0.74)
			coat = coat.lerp(Color("aa511e"),0.64*(1.-smoothstep(3.,9.,-d)))
			## 붓결은 머리 좌표계에 고정해 매번 무늬가 바뀌지 않게 한다.
			var uv := off.round()
			var pigment := 0.021*sin(uv.x*0.43+sin(uv.y*0.42))+0.018*cos(uv.x*0.24-uv.y*0.52)
			coat += Color(pigment,pigment,pigment*0.7,0.)
			_canvas.set_pixel(x,y,UMBER.lerp(coat,smoothstep(3.,4.4,-d)))


func _horn(root: Vector2,tip: Vector2,sign_x: float,side: bool) -> void:
	var bend := minf(1.,root.distance_to(tip)/29.)
	var b := root+Vector2(sign_x*3.,-22.)*bend
	var c := tip+Vector2(-sign_x*15.,-12.)*bend
	var hl := Vector2(-1.6,-2.)
	var r := 7.6 if side else 8.3
	_stroke(root,b,c,tip,r+1.,r+2.5,UMBER)
	_oval(tip,r+5.,r+3.9,UMBER)
	_stroke(root,b,c,tip,r-2.8,r-1.,HONEY)
	_oval(tip,r+1.45,r+0.3,HONEY)
	_stroke(root+hl,b+hl,c+hl,tip+hl,2.1,4.6,Color("ffe888"))
	_oval(tip+hl,4.6,3.1,Color("fffbcf"))


func _crawl(row: int,a: float,load_amt: float,reach: float,lag: float) -> void:
	var side := row==0
	var dx := 6.*sin(a)-13.*load_amt+8.*reach
	var dy := 3.*cos(a)+6.*load_amt-5.*reach
	## 더듬이를 접고 목을 낮춘 뒤 무거운 껍데기가 발을 따라잡아 앞서 나간다.
	var tuck := minf(1.,load_amt+1.35*reach+1.28*minf(load_amt,reach))
	var slide := -6.+dx*0.4+25.*reach
	var shell := Vector2i(roundi(slide) if side else 0,roundi((6. if row!=1 else 13.)+dy*0.7))
	shell.y += roundi(reach*(-6. if row==2 else 7.))
	var head := Vector2(189.+dx-8.*load_amt-6.*reach,173.+dy+6.*load_amt+22.*reach)
	if not side:
		head = Vector2(128.+2.5*sin(a),181.+dy+6.*load_amt+15.*reach)
	_foot(row,a,head,load_amt,reach)
	var skin := _canvas
	_canvas = Image.create(256,256,false,Image.FORMAT_RGBA8)
	if row==2:
		head = Vector2(128.,90.+dy)
		for k: int in [-1,1]:
			var tip := head+Vector2(k*(39.+7.*sin(a-0.85)), -43.+9.*sin(a+0.42*k)+tuck*49.)
			_horn(head+Vector2(k*13.,0),tip,k,true)
	_canvas.blend_rect(_art[row],Rect2i(0,0,256,256),shell)
	## 옆면은 목과 발을 잇고, 뒷모습의 더듬이는 껍질 뒤에 둔다.
	if row!=1:
		var plate := _canvas
		_canvas = skin
		if side:
			for x: int in range(132,235):
				for y: int in range(118,216):
					var seam := 197.-0.95*(x-132.)+dy+reach*46.
					if y>seam and skin.get_pixel(x,y).a>0.5:
						plate.set_pixel(x,y,Color.TRANSPARENT)
		_canvas.blend_rect(plate,Rect2i(0,0,256,256),Vector2i.ZERO)
	else:
		_canvas.blend_rect(skin,Rect2i(0,0,256,256),Vector2i.ZERO)
	if row==2:
		return
	for k: int in [-1,1]:
		var root := head+Vector2(k*(10. if side else 15.),-23.+tuck*3.)
		var angle := sin(a-0.74+0.44*k)
		var tip := root+Vector2(k*(16. if side else 24.)+k*7.*angle, -37.+8.*cos(a-1.1+0.48*k))
		tip += Vector2(3.+12.*angle-11.*lag-5.*load_amt if side else 2.*cos(a-1.),12.*load_amt+4.*lag)
		tip = tip.lerp(root+Vector2(k*7.,-5.),0.58*tuck+0.42*reach)
		if tuck<0.96 or not side:
			_horn(root,tip,k,side)
			_oval(root+Vector2(0,4),6.2,6.1,Color("ffec9d"))
		var eye := head+Vector2(13.+12.*k if side else k*18.,-1.+load_amt*3.)
		_eye(eye,5.2 if side and k>0 else 7.65,9.8-2.*tuck,-k)
		if not side or k<0:
			_oval(eye+Vector2(-5 if side else k*7,11),5.1,2.6,Color("dd752e"))
	if side:
		_oval(head+Vector2(-13,3),3.2,2.35,Color("ffec98"))
		_oval(head+Vector2(-19,9),2.1,1.65,Color("ffefaa"))
	var lip := head+Vector2(15. if side else 0.,16.)
	var span := 7. if side else 10.
	_stroke(lip+Vector2(-span,2),lip+Vector2(-3,-5),lip+Vector2(3,-5),lip+Vector2(span,2),1.7,2.1,UMBER)
	_oval(head+Vector2(-8,-16),4.,2.35,Color("fffbd8"))

## 등불이 달린 네 촉수의 뿌리, 중간 관절과 끝은 서로 다른 위상을 따른다.
func _arm(root: Vector2,b: Vector2,c: Vector2,end: Vector2,near: bool) -> void:
	var offset := Vector2(-1.6,-2.1)
	_stroke(root,b,c,end,12.7,7.8,INDIGO)
	_stroke(root,b,c,end,9.3,4.9,Color("0d5266") if near else Color("243f63"))
	_stroke(root+offset,b+offset,c+offset,end+offset,6.8,2.9,Color("359c96") if near else Color("397484"))
	_stroke(root+offset,b+offset*1.8,c+offset*1.8,end+offset,2.25,1.45,Color("6dcec1") if near else Color("54a7a5"))


func _lantern(at: Vector2,energy: float) -> void:
	var r := 11.1+1.25*energy
	_oval(at,r+1.,r+1.,Color("392030"))
	_oval(at,r-1.6,r-1.6,Color("d45c17"))
	_oval(at+Vector2(0,-1),r-2.9,r-3.2,Color("ffad0e"))
	_oval(at+Vector2(-0.7,-2.1),r-4.5,r-4.85,Color("ffe94b").lerp(Color("fff697"),energy))
	_oval(at+Vector2(-2.7,-4.3),3.75,3.,Color("fffede"))


func _swim(row: int,a: float,load_amt: float,reach: float,lag: float) -> void:
	var side := row==0
	var squeeze := clampf(0.5-0.5*cos(a)+load_amt-reach,0.,1.)
	var level := roundi(3.*squeeze)
	var key: Array = BELLS[row][level]
	var x := 146. if side else 128.
	x += -7.*reach-9.*load_amt if side else 0.
	var y := (145. if side else 137.)+4.*squeeze+10.*load_amt+7.*reach
	var pin := Vector2(x,y)
	var offset := Vector2i((pin-Vector2(key[1],key[2])).round())
	var tips := PackedVector2Array()
	for i: int in 4:
		var sign_x := -1. if i<2 else 1.
		var outer := i==0 or i==3
		var pulse := a-(1.25 if outer else 1.81)+0.11*i
		var wave := 0.5-0.5*cos(pulse)
		var root: Vector2
		var b: Vector2
		var c: Vector2
		var end: Vector2
		if side:
			root = pin+Vector2(-34.+17.*i,0.)
			end = Vector2([40.,26.,54.,89.][i],132.+28.*i)+Vector2(8.*sin(pulse),10.*cos(pulse-0.43*i))
			end += Vector2(14.*(1.-wave),-11.*wave)
			end = end.lerp(Vector2(44.+28.*i,191.+14.*sin(PI*i/3.)),load_amt)
			end = end.lerp([Vector2(38,171),Vector2(87,215),Vector2(218,196),Vector2(240,147)][i],reach)
			b = root+Vector2(-26.+9.*sin(a+i*0.26)+i*6.,24.+8.*cos(a-0.35)+6.*i)
			c = end+Vector2(31.+6.*sin(pulse),-26.+wave*37.+6.*lag)
			if i>=2:
				b.x += 36.*reach
				c.x -= 70.*reach
		else:
			var separation := 32. if outer else 10.
			root = pin+Vector2(sign_x*separation,-1.)
			var width := (82.-34.*wave) if outer else (38.-16.*wave)
			width = lerpf(width,49. if outer else 16.,load_amt)+reach*(23. if outer else 10.)
			var height := (54.+17.*wave) if outer else (78.+8.*wave)
			if row==2:
				height -= 26.*reach
			end = pin+Vector2(sign_x*width,height-26.*load_amt+3.*sin(pulse+0.25))
			b = root+Vector2(sign_x*(5.-18.*squeeze+14.*sin(a-0.31*i)),39.)
			c = end+Vector2(sign_x*(15.*cos(pulse)+11.-4.*wave),-27.+16.*sin(pulse)+9.*lag)
		_arm(root,b,c,end,i==1 or i==2)
		tips.append(end)
	_canvas.blend_rect(_art[row*4+level],Rect2i(0,0,256,256),offset)
	if row!=2:
		var eyes: Array = key[3]
		for i: int in 2:
			var p := Vector2(eyes[2*i],eyes[2*i+1])+Vector2(offset)
			_eye(p,4.85 if side and i==1 else 6.6,10.85+0.7*reach,0.)
	for i: int in 4:
		_lantern(tips[i],maxf(reach,0.48+0.48*sin(a-0.5*i)))


func pose(row: int,phase: float,load_amt := 0.,reach := 0.,lag := 0.) -> Image:
	_canvas = Image.create(256,256,false,Image.FORMAT_RGBA8)
	if _snail:
		_crawl(row,TAU*phase,load_amt,reach,lag)
	else:
		_swim(row,TAU*phase,load_amt,reach,lag)
	_canvas.fix_alpha_edges()
	return _canvas


## 6개 키와 사이 자세 6개. 방향 전환 시에도 같은 위상에서 출발한다.
func bake(row: int,dir: String,parts: Array[Image],anims: Dictionary) -> void:
	var stride := []
	var idle := row*6
	for i: int in 12:
		var k := idle+i/2 if i%2==0 else parts.size()
		var pic := pose(row,float(i)/12.)
		if k==parts.size():
			parts.append(pic)
		else:
			parts[k] = pic
		stride.append(k)
	var wind := 18+2*row
	var strike := wind+1
	parts[wind] = pose(row,0.12,1.)
	parts[strike] = pose(row,0.,0.,1.,1.)
	var extra := parts.size()
	parts.append(pose(row,0.06,0.52))
	parts.append(pose(row,0.08,0.64,0.14,0.5))
	parts.append(pose(row,0.04,0.25,0.58,0.97))
	parts.append(pose(row,0.03,0.,0.79,0.55))
	parts.append(pose(row,0.02,0.,0.46,-0.15))
	parts.append(pose(row,0.01,0.,0.14,-0.48))
	anims["idle_"+dir] = {"frames":[idle],"fps":8,"loop":true}
	anims["walk_"+dir] = {"frames":range(idle,idle+6),"fps":12,"loop":true}
	anims["stride_"+dir] = {"frames":stride,"fps":12,"loop":true}
	anims["load_"+dir] = {"frames":[idle,extra,wind,extra+1,extra+2],"fps":12,"loop":false}
	anims["attack_"+dir] = {"frames":[strike,extra+3,extra+4,extra+5,idle],"fps":12,"loop":false,"hit":0}
