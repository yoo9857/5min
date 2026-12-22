## 바람길에 세운 표지, 대피소와 얼음 성소. 장식과 접지 그림자를 전장당 두 표면으로 합친다.
extends RefCounted

const SNOW := Color("cedfee")
const BASALT := Color("344569")
const SLATE := Color("7086a2")
const BRONZE := Color("a35223")
const GILT := Color("eaa249")
const CEDAR := Color("954625")
const BARK := Color("572a28")
const CORD := Color("442638")
const EMBER := Color("ff6413")
const PEARL := Color("67cfea")
const LAPIS := Color("165093")
const SHADOW := Color(0.035,0.064,0.157,0.73)
const AMBER := Color(1.0,0.34,0.034,0.5)
const U := Vector3.UP
const R := Vector3.RIGHT
const F := Vector3.BACK

enum Finish { STONE, GLASS, BRASS, FIRE, LIGHT }

var _map: MapLayout
var _solid := SurfaceTool.new()
var _light := SurfaceTool.new()


func build(parent: Node3D, layout: MapLayout) -> void:
	_map = layout
	var solid := ShaderMaterial.new()
	solid.shader = preload("res://game/battle/pass_sites.gdshader")
	solid.set_shader_parameter("noise_lattice",NoiseLattice.texture())
	var pool := ShaderMaterial.new()
	pool.shader = preload("res://game/battle/pass_pool.gdshader")
	pool.render_priority = -3
	_solid.begin(Mesh.PRIMITIVE_TRIANGLES)
	_solid.set_material(solid)
	_light.begin(Mesh.PRIMITIVE_TRIANGLES)
	_light.set_material(pool)
	for row: Array in layout.terrain.winter.sites:
		var p := _at(Vector3(row[1],0,row[2]))
		var s := float(row[3])
		var angle := float(row[4]) if row.size() > 4 else 0.0
		var axis := Vector3(cos(angle),0,sin(angle))
		match str(row[0]):
			"wall": _wall(p,s,axis)
			"palisade": _fence(p,s,axis)
			"ice": _outcrop(p,s)
			"float": _floe(p,s)
			"cairn", "brazier", "spire": _beacon(p,s,str(row[0]))
			"fire": _hearth(p,s)
			"logs": _woodpile(p,s)
			"festoon": _market(p,s)
			"steps", "dais": _steps(p,s,row[0] == "steps")
			"ruin": _ruin(p,s,axis)
			"crown": _orrery(p,s)
	var node := MeshInstance3D.new()
	node.name = "PassLandmarks"
	_solid.index()
	_light.index()
	node.mesh = _light.commit(_solid.commit())
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


func _at(p: Vector3) -> Vector3:
	p.y = maxf(_map.ground_height_at(Vector2(p.x,p.z)), MapLayout.WATER_LEVEL)
	return p


func _pool(p: Vector3, radius: float, color := SHADOW, aerial := false) -> void:
	var n := 1 if aerial else 6
	_light.set_color(color)
	for i: int in n:
		for j: int in n:
			for delta: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
				var uv := (Vector2(i,j)+delta)/float(n)
				var q := (uv*2.0-Vector2.ONE)*radius
				_light.set_uv(uv)
				if aerial:
					_light.add_vertex(p+R*q.x+(U-F)*q.y*0.707+F*0.12)
				else:
					_light.add_vertex(_at(p+R*q.x+F*q.y)+U*0.018)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, kind: int) -> void:
	_solid.set_color(tint.srgb_to_linear())
	_solid.set_uv2(Vector2(kind,0))
	_solid.set_uv(Vector2.ZERO)
	_solid.add_vertex(a)
	_solid.set_uv(Vector2.RIGHT)
	_solid.add_vertex(b)
	_solid.set_uv(Vector2.ONE)
	_solid.add_vertex(c)
	if c != d:
		_solid.set_uv(Vector2.ONE)
		_solid.add_vertex(c)
		_solid.set_uv(Vector2.DOWN)
		_solid.add_vertex(d)
		_solid.set_uv(Vector2.ZERO)
		_solid.add_vertex(a)


## 축 둘레를 깎아 지붕, 금속 띠, 원목, 얼음 결정을 같은 방식으로 잇는다.
func _join(a: Vector3, b: Vector3, r: float, tip: float, color: Color, skin := Finish.STONE, n := 8, cap := true) -> void:
	var up := a.direction_to(b)
	var x := up.cross(F if absf(up.z)<0.94 else R).normalized()
	var z := x.cross(up)
	var u := x
	for i: int in n:
		var t := TAU*(i+1)/n
		var v := x*cos(t)+z*sin(t)
		var l := a+u*r
		var h := b+u*tip
		var j := b+v*tip
		var sun := (u+v).dot(Vector3(-0.31,0.54,0.29))
		var tint := color.darkened(clampf(0.19-sun*0.24,0.0,0.53))
		if skin == Finish.GLASS:
			tint = color.lerp(LAPIS,clampf(0.50-sun*0.47,0.0,0.92))
		elif skin >= Finish.FIRE:
			tint = color
		_quad(l,a+v*r,j,h,tint,skin)
		if cap and tip>0.0:
			_quad(h,j,b,b,color,skin)
		u = v


func _band(p: Vector3, y: float, r: float, height: float, paint: Color, skin := Finish.STONE, n := 8) -> void:
	_join(p+U*y,p+U*(y+height),r,r,paint,skin,n)


func _block(at: Vector3, axis: Vector3, width: float, depth: float, h: float, tint: Color) -> void:
	var x := axis*width*0.5
	var z := axis.cross(U)*depth*0.5
	var v := U*h
	var pts := [at-x-z,at+x-z,at+x+z,at-x+z]
	for i: int in 4:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i+1)%4]
		_quad(a,b,b+v,a+v,tint.darkened(0.11 if i == 2 else 0.26),Finish.STONE)
	_quad(pts[0]+v,pts[1]+v,pts[2]+v,pts[3]+v,tint,Finish.STONE)


func _floe(p: Vector3, s: float) -> void:
	for i: int in 3:
		var q := p+Vector3(0.56*i,0.0,0.25*sin(i*3.9))*s
		var r := (0.65-0.18*i)*s
		_join(q-U*0.17,q+U*r*0.31,r*0.86,r,Color("4caaca"),Finish.GLASS,5+i)
		_join(q+U*r*0.31,q+U*r*0.43,r,r*0.79,Color("cbecf9"),Finish.STONE,5+i)


func _gem(p: Vector3, tip: Vector3, r: float, color: Color) -> void:
	var mid := p.lerp(tip,0.71)
	_join(p,mid,r*0.75,r,color,Finish.GLASS,5,false)
	_join(mid,tip,r,0.0,color.lightened(0.44),Finish.GLASS,5)


func _outcrop(p: Vector3, s: float) -> void:
	_pool(p,1.88*s)
	for i: int in 7:
		var t := i*2.4+p.x
		var dir := Vector3(cos(t),0,sin(t))
		var a := _at(p+dir*(0.73+0.21*cos(i*7.45) if i>0 else 0.0)*s)
		var h := (2.26+0.28*sin(p.x) if i == 0 else 1.02+0.63*sin(i*2.93+p.z))*s
		var r := (0.44 if i == 0 else 0.23+0.089*cos(t))*s
		var scale := s*(0.78+0.32*sin(i*8.88))
		var base := a+U*0.19*scale+dir*scale*0.078
		_join(a-U*0.23,base,0.63*scale,0.47*scale,SLATE,Finish.STONE,5+i%3)
		_join(base,base+U*0.12*scale,0.49*scale,0.27*scale,SNOW,Finish.STONE,5+i%3)
		_gem(a+U*0.052*s,a+dir*h*(0.19 if i==0 else 0.37)+U*h,r,Color("43bccf") if i%2 == 0 else Color("499be3"))
		if i%2 == 0:
			var q := a+dir*s*0.29
			_gem(q,q+(dir*0.23+U*0.61)*s,r*0.48,PEARL)


func _wall(p: Vector3, s: float, axis: Vector3) -> void:
	if _map.map_id == "pass_10":
		_gate(p,s,axis)
		return
	for i: int in range(-2,3):
		var q := _at(p+axis*i*s)
		_pool(q,1.26*s)
		var count := 2 if i == 1 else 3
		for j: int in count:
			var offset := 0.063*sin(i*18.7+j*2.9)
			var base := q+U*s*(j*0.45-0.26)+axis*s*0.031*sin(float(j))
			var tint := Color("8d8390").lerp(BASALT,0.36+offset*4.4)
			_block(base,axis,0.985*s,(0.91+offset)*s,0.447*s,tint)
		var lip := q+U*s*(count*0.45-0.27)
		_block(lip,axis,1.02*s,0.99*s,0.104*s,SNOW)
		for j: int in 4:
			var d := sin(i*27.1+j*54.3+q.z)
			var start := lip+axis*(j*0.246-0.37)*s+axis.cross(U)*s*(0.418+d*0.027)
			_join(start,start+U*s*(0.11+0.045*d),0.178*s,0.108*s,SNOW,Finish.STONE,6)
			if d>0.0:
				_join(start,start-U*s*(0.15+0.32*d),0.106*s,0.0,Color("bcd9f1"),Finish.GLASS,5)
		if absi(i) == 1:
			var rubble := _at(q+axis.cross(U)*0.69*s)
			_join(rubble-U*0.12,rubble+U*s*0.24,0.46*s,0.27*s,SLATE,Finish.STONE,5)
			_join(rubble+U*s*0.23,rubble+U*s*0.31,0.29*s,0.21*s,SNOW,Finish.STONE,5)
		if absi(i) == 2:
			_band(lip,0.09*s,0.45*s,0.52*s,BASALT)
			_band(lip,0.41*s,0.48*s,0.09*s,GILT,Finish.BRASS)
			_join(lip+U*0.61*s,lip+U*0.78*s,0.53*s,0.43*s,SNOW)
			_gem(lip+U*0.65*s,lip+U*1.48*s,0.23*s,PEARL)


## 최정상 관문은 산등성이에 묻힌 곳에 세워 통행로와 구별한다.
func _gate(p: Vector3, s: float, axis: Vector3) -> void:
	var front := axis.cross(U)
	var spring := p+U*s*1.48
	_pool(p,2.8*s)
	for signum: float in [-1.0,1.0]:
		var a := spring+axis*1.85*signum*s
		var base := _at(a)
		_pool(base,s*1.22)
		_join(base-U*0.31,a,0.55*s,0.45*s,BASALT,Finish.STONE,8)
		_band(base,-0.17,0.68*s,0.44*s,SLATE)
		_band(base,0.27*s,0.61*s,0.083*s,GILT,Finish.BRASS)
		_band(a,-0.28*s,0.56*s,0.33*s,BRONZE,Finish.BRASS)
		_band(a,0.045*s,0.58*s,0.11*s,SNOW)
		var spar := a+(front*0.49+axis*0.31*signum)*s
		var x := axis*0.26*s
		var hem := spar-U*1.22*s
		_join(spar-x*1.29,spar+x*1.29,0.064*s,0.064*s,GILT,Finish.BRASS,6)
		_quad(spar-x,spar+x,hem+x,hem-x,Color("9e2045"),Finish.STONE)
		_quad(hem-x,hem+x,hem-U*0.36*s,hem-U*0.36*s,Color("9e2045"),Finish.STONE)
		var badge := spar+front*0.03-U*0.59*s
		_quad(badge+U*0.33*s,badge+x*0.65,badge-U*0.33*s,badge-x*0.65,GILT,Finish.BRASS)
		_gem(a+axis*signum*0.28*s,a+(axis*signum*0.44+U*1.18)*s,0.18*s,PEARL)
	for i: int in 13:
		var t := PI*i/13.0
		var a := axis*cos(t+0.005)+U*sin(t+0.005)
		var b := axis*cos(t+0.238)+U*sin(t+0.238)
		var c := spring+front*0.42*s
		var top := (2.24+0.041*cos(i*3.13))*s
		var r := 1.46*s
		_quad(c+a*r,c+a*top,c+b*top,c+b*r,SLATE.lerp(BASALT,0.52+0.15*sin(i*1.87)),Finish.STONE)
		_quad(c+a*top,c+b*top,c+b*top-front*0.8*s,c+a*top-front*0.8*s,SNOW,Finish.STONE)
		_quad(c+a*r,c+b*r,c+b*r-front*0.8*s,c+a*r-front*0.8*s,BASALT,Finish.STONE)
		for band: float in [1.51,2.03]:
			var face := c+front*0.02
			_quad(face+a*band*s,face+a*(band+0.058)*s,face+b*(band+0.058)*s,face+b*band*s,GILT,Finish.BRASS)
		var radial := (a+b).normalized()
		var at := c+radial*1.81*s+front*0.048
		var edge := (a-b)*0.65*s
		_quad(at+edge,at+radial*0.19*s,at-edge,at-radial*0.19*s,PEARL,Finish.GLASS)
	var crown := spring+U*1.82*s+front*0.55*s
	_join(crown-U*0.66*s,crown,0.0,0.39*s,GILT,Finish.BRASS,4)
	_join(crown,crown+U*0.79*s,0.39*s,0.0,GILT,Finish.BRASS,4)
	_gem(crown+front*0.28*s-U*0.29*s,crown+front*0.28*s+U*0.41*s,0.19*s,PEARL)
	_pool(crown,0.94*s,Color(0.23,0.68,1.0,0.37),true)


func _fence(p: Vector3, s: float, axis: Vector3) -> void:
	var prev := p
	for i: int in range(-2,3):
		var a := _at(p+axis*i*s)
		_pool(a,0.91*s)
		_join(a-U*0.22,a+U*1.22*s,0.185*s,0.155*s,CEDAR,Finish.STONE,6)
		_band(a,1.18*s,0.182*s,0.097*s,SNOW)
		_band(a,0.86*s,0.193*s,0.21*s,BRONZE,Finish.BRASS)
		if i>-2 and absf(prev.y-a.y)<s:
			for y: float in [0.36,0.97]:
				_join(prev+U*y*s,a+U*y*s,0.103*s,0.103*s,BARK)
			_join(prev+U*1.045*s,a+U*1.045*s,0.069*s,0.069*s,SNOW)
		prev = a


func _woodpile(p: Vector3, s: float) -> void:
	_pool(p,1.55*s)
	for i: int in 3:
		for k: int in 3-i:
			var c := p+Vector3((k-1+i*0.5)*0.43,0.14+i*0.36,0)*s
			var a := c+(F*0.62+R*0.18)*s*(1.0+0.12*cos(i+k))
			var b := c-(F*0.66+R*0.19)*s
			_join(b,a,0.218*s,0.213*s,BARK)
			_join(a,a+F*0.04,0.17*s,0.164*s,Color("ffb960"))
			if k == 0:
				_join(b+U*0.16*s,a+U*0.16*s,0.114*s,0.103*s,SNOW)


func _flame(p: Vector3, s: float) -> void:
	_pool(p,2.52*s,AMBER)
	_pool(p+U*0.34*s,1.1*s,AMBER,true)
	for i: int in 5:
		var t := i*2.40
		var d := Vector3(cos(t),0,sin(t))
		var h := (1.18 if i==0 else 0.68+0.27*cos(t))*s
		var a := p+d*0.19*s
		_join(a,a+U*h*0.33,0.13*s,0.205*s,EMBER,Finish.FIRE,6,false)
		_join(a+U*h*0.33,a+U*h+d*0.12,0.205*s,0.0,Color("ff870c"),Finish.FIRE,6)
	_join(p+F*s*0.26,p+U*s*0.66+F*0.39*s,0.23*s,0.0,Color("fff18b"),Finish.FIRE,6)


func _hearth(p: Vector3, s: float) -> void:
	_pool(p,1.63*s)
	_band(p,-0.06,0.82*s,0.12,BARK)
	for i: int in 10:
		var t := i*TAU/10
		var a := p+Vector3(cos(t),0,sin(t))*0.76*s
		_join(a-U*0.08,a+U*(0.29+0.087*sin(t*3.0))*s,0.27*s,0.19*s,SLATE,Finish.STONE,6)
	for side: float in [-1.0,1.0]:
		_join(p+Vector3(-0.39,0.17,side*0.38)*s,p+Vector3(0.38,0.38,-0.41*side)*s,0.13*s,0.13*s,CEDAR)
	_flame(p+U*0.23*s,s*1.24)


func _lantern(p: Vector3, s: float) -> void:
	_join(p,p+U*0.37*s,0.14*s,0.293*s,EMBER,Finish.LIGHT)
	_join(p+U*0.37*s,p+U*0.64*s,0.293*s,0.18*s,Color("ffb21c"),Finish.LIGHT)
	_band(p,0.63*s,0.35*s,0.076*s,BRONZE,Finish.BRASS)
	_join(p+U*0.70*s,p+U*0.86*s,0.38*s,0.16*s,SNOW)
	_band(p,-0.07*s,0.19*s,0.097*s,CORD)
	_pool(p+U*0.29*s,0.96*s,Color(1,0.46,0.042,0.4),true)


func _beacon(p: Vector3, s: float, kind: String) -> void:
	_pool(p,1.27*s)
	_join(p-U*0.18,p+U*0.33*s,0.72*s,0.55*s,BASALT)
	_band(p,0.32*s,0.59*s,0.11*s,SNOW)
	_join(p+U*0.39*s,p+U*1.11*s,0.38*s,0.25*s,BASALT)
	_band(p,0.42*s,0.43*s,0.104*s,BRONZE,Finish.BRASS)
	_band(p,1.00*s,0.36*s,0.153*s,GILT,Finish.BRASS)
	match kind:
		"cairn":
			_lantern(p+U*1.17*s,s*1.22)
			_pool(p,1.99*s,AMBER)
		"brazier":
			_join(p+U*1.15*s,p+U*1.51*s,0.32*s,0.61*s,BRONZE,Finish.BRASS)
			_band(p,1.51*s,0.64*s,0.096*s,GILT,Finish.BRASS)
			_flame(p+U*1.56*s,s)
		"spire":
			_gem(p+U*1.13*s,p+U*2.94*s,0.32*s,PEARL)
			for side: float in [-1.0,1.0]:
				var elbow := p+(R*0.61*side+U*1.69)*s
				_join(p+U*s,elbow,0.108*s,0.07*s,GILT,Finish.BRASS,5)
				_join(elbow,p+U*2.49*s,0.07*s,0.024*s,GILT,Finish.BRASS,5)
			_pool(p+U*s*1.98,1.11*s,Color(0.07,0.72,1,0.39),true)


func _market(p: Vector3, s: float) -> void:
	for side: float in [-1.0,1.0]:
		var post := _at(p+R*side*3.4*s)
		_pool(post,1.25*s)
		_join(post-U*0.19,post+U*3.33*s,0.175*s,0.14*s,CEDAR)
		_band(post,-0.12,0.36*s,0.58*s,BASALT)
		for h: float in [0.43,2.44,3.17]:
			_band(post,h*s,0.23*s,0.16*s,GILT,Finish.BRASS)
		_join(post+U*3.31*s,post+U*3.55*s,0.32*s,0.18*s,SNOW)
		_pool(post,2.1*s,AMBER)
	var prev := p
	for i: int in range(-8,9):
		var a := p+Vector3(i*0.425,2.27+0.83*i*i/64.0,0.0)*s
		if i>-8:
			_join(prev,a,0.038*s,0.038*s,CORD,Finish.STONE,4)
		if absi(i)<8:
			if i%3 == 0:
				_lantern(a-U*0.86*s,s*(1.10 if i==0 else 0.88))
			else:
				_quad(a-R*0.158*s,a+R*0.158*s,a-U*0.44*s,a-U*0.44*s,Color("b72142") if i%2 == 0 else GILT,Finish.STONE)
		prev = a
	_pool(p,2.77*s,Color(1.0,0.39,0.065,0.32))


## 기존 종루와 문 앞에 반원형 돌계단을 놓는다.
func _steps(p: Vector3, s: float, bell: bool) -> void:
	_pool(p,3.59*s)
	var count := 4 if bell else 3
	for j: int in count:
		var radius := (2.39-0.42*j)*s
		var top := p+U*(0.085+j*0.11)*s
		for i: int in 14:
			var t := (i-7)*PI/15.0
			var a := Vector3(sin(t+0.005),0,cos(t+0.005))
			var b := Vector3(sin(t+0.205),0,cos(t+0.205))
			var outer := top+a*radius
			var end := top+b*radius
			var inner := maxf(0.0,radius-0.45*s) if j<count-1 else 0.0
			_quad(outer-U*0.29,end-U*0.29,end,outer,BASALT,Finish.STONE)
			var tint := SLATE.lerp(BASALT,0.35+0.15*sin(i*5.2))
			_quad(outer,end,top+b*inner,top+a*inner,tint,Finish.STONE)
			if j == 0 or j == count-1:
				var trim := top+U*0.016
				_quad(trim+a*radius,trim+b*radius,trim+b*(radius-0.07),trim+a*(radius-0.07),GILT,Finish.BRASS)
			if i%2 == 0 and j == 1:
				var at := (outer+end)*0.5-(a+b)*0.095+U*0.016
				var side := (a-b)*0.29
				_quad(at+a*0.16,at+side,at-a*0.16,at-side,PEARL,Finish.GLASS)


func _ruin(p: Vector3, s: float, axis: Vector3) -> void:
	_pool(p,s*1.84)
	_block(p-U*0.26,axis,1.61*s,1.42*s,0.52*s,BASALT)
	_block(p+U*0.25*s,axis,1.49*s,1.38*s,0.14*s,SNOW)
	_band(p,0.37*s,0.69*s,0.23*s,SLATE)
	_band(p,0.56*s,0.68*s,0.088*s,GILT,Finish.BRASS)
	var count := 4 if p.x<0.0 else 3
	for j: int in count:
		var q := p+U*(0.65+0.611*j)*s+axis*sin(3.9*j)*s*0.045
		_join(q,q+U*0.60*s,0.56*s,0.54*s,Color("545b83"),Finish.STONE,10)
		for i: int in 5:
			var a := Vector3(sin(i*1.256),0,cos(i*1.256))*s
			_join(q+a*0.51,q+a*0.52+U*0.59*s,0.062*s,0.055*s,LAPIS,Finish.GLASS,4)
	var tip := p+U*(0.65+0.611*count)*s
	_band(tip,-0.038*s,0.62*s,0.13*s,BRONZE,Finish.BRASS)
	_join(tip+U*0.08*s,tip+U*0.32*s,0.56*s,0.78*s,BASALT)
	_block(tip+U*0.31*s,axis,1.39*s,1.29*s,0.11*s,GILT)
	_block(tip+U*0.41*s,axis,1.42*s,1.33*s,0.14*s,SNOW)
	_gem(tip+U*s*0.5,tip+(U*1.26+axis*0.38)*s,0.24*s,PEARL)


func _orrery(p: Vector3, s: float) -> void:
	_pool(p,2.32*s)
	_join(p-U*0.29,p+U*0.33*s,1.24*s,1.03*s,BASALT,Finish.STONE,12)
	_band(p,0.31*s,1.08*s,0.093*s,GILT,Finish.BRASS,12)
	_band(p,0.40*s,0.96*s,0.13*s,SLATE,Finish.STONE,12)
	_band(p,0.52*s,0.79*s,0.067*s,BRONZE,Finish.BRASS,12)
	_band(p,0.58*s,0.69*s,0.04*s,LAPIS,Finish.GLASS,12)
	for i: int in 6:
		var a := TAU*(i+0.5)/6
		var radial := R*sin(a)+F*cos(a)
		_gem(p+radial*0.74*s,p+(radial*1.39+U*(1.24-0.72*cos(a)))*s,0.24*s,PEARL)
	var center := p+(U*2.11-F*0.16)*s
	var tilt := (U-F*0.57).normalized()
	for j: int in 2:
		var prev := center
		for i: int in 33:
			var t := i*TAU/32
			var dir := R*sin(t)+tilt*cos(t)
			var a := center+dir*(1.34-0.25*j)*s
			if i>0:
				_join(prev,a,0.068*s,0.068*s,GILT if j==0 else BRONZE,Finish.BRASS,5,false)
			if i%4 == 0 and i<32 and j==0:
				_join(center+dir*0.98*s,a,0.13*s,0.21*s,GILT,Finish.BRASS,4)
				_join(a,a+dir*0.36*s,0.21*s,0.0,PEARL,Finish.GLASS,4)
			prev = a
	for i: int in 8:
		var t := i*TAU/8
		var radial := R*sin(t)+tilt*cos(t)
		var left := R*cos(t)-tilt*sin(t)
		var inner := center+radial*0.64*s
		_join(inner,center+(radial*1.09+left*0.21)*s,0.027*s,0.035*s,GILT,Finish.BRASS,4)
		_join(inner,center+(radial*1.09-left*0.21)*s,0.027*s,0.035*s,GILT,Finish.BRASS,4)
	_join(center-tilt*0.83*s,center,0.0,0.44*s,Color("2ca2fe"),Finish.GLASS,6,false)
	_join(center,center+tilt*0.83*s,0.44*s,0.0,PEARL,Finish.GLASS,6)
	_pool(center,1.44*s,Color(0.09,0.75,1.0,0.44),true)
