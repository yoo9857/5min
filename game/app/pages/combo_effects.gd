## 조합별로 명판 위 문장과 타격 궤적을 그린다. 좌표 원점은 명판 가운데, 위쪽 문장이 발사점이다.
extends RefCounted

const Brush := preload("res://game/app/pages/combo_brush.gd")
const CRESTS := preload("res://art/collection/trim/combo_crests.svg")
const DOT := preload("res://art/gacha/spark_dot.png")
const STAR := preload("res://art/gacha/spark_star.png")
const CIRCLE := preload("res://art/gacha/circle_outer.png")
const RAYS := preload("res://art/gacha/rays_thin.png")
const INK := Color("090f29")
const WHITE := Color("fffef4")
const HUB := Vector2(0,-174)
const FLANKS := [-1.,1.]
const BOLT_TIMES: Array[float] = [0.,0.18,0.41]
const BREAK := 0.57

## 문장 시트 칸, 후광, 명문, 첫 타격음, 이어지는 타격 시각과 소리. 키는 번역에 영향받지 않는 part_sets.id.
const SETS := {
	"dragon_breath":[0,Color("ff4a0e"),Color("ffd45a"),"raid_breath",0.29,"cannon_fire"],
	"frost_beam":[1,Color("168aff"),Color("92ffff"),"laser_beam",BREAK,"skill_frost_nova"],
	"thunder_volley":[2,Color("8042ff"),Color("bfeaff"),"atk_wand",BOLT_TIMES[2],"skill_lightning"],
	"tailwind":[3,Color("1bbab0"),Color("b5ffe4"),"skill_whirl",0.38,"arrow_whoosh"],
	"lionheart":[4,Color("ee361b"),Color("ffbf54"),"skill_earth_slam",0.32,"crit"],
	"tidal_echo":[5,Color("116fe8"),Color("66fff9"),"skill_chill_touch",0.44,"ice_pulse"],
	"eclipse":[6,Color("9036ff"),Color("f5beff"),"skill_void_burst",0.48,"atk_staff"],
	"heartwood":[7,Color("0bc581"),Color("deff87"),"skill_second_wind",0.54,"heal_chime"],
	"daybreak":[8,Color("ff8a0c"),Color("fff4a2"),"skill_holy_light",0.36,"heal_chime"],
	"stolen_hour":[9,Color("159acd"),Color("ffde84"),"raid_tick",0.51,"raid_bell_high"],
	"afterglow":[10,Color("ff6c20"),Color("fff693"),"skill_prayer",0.62,"heal_chime"],
	"briar_crown":[11,Color("e02764"),Color("ffa1ce"),"skill_thorns",0.45,"atk_sword"],
	"northern_star":[12,Color("5445ff"),Color("e5dbff"),"skill_star_rain",0.52,"ice_pulse"]
}

var id := ""
var accent: Color
var edge: Color
var _c: Control
var _crest := -1
var _echo := 0.
var _sounds: Array[String] = []
var _at := Vector2.ZERO
var _scale := 1.
var _age := 0.
var _fade := 0.
var _hit := 0.
var _paint := Brush.new()
var _flares := PackedVector4Array()


func _init(canvas: Control) -> void:
	_c = canvas


func begin(recipe: String, fallback: Color) -> void:
	id = recipe
	var data: Array = SETS.get(id,[-1,fallback,Color("ffcd69"),"supply",0.,""])
	_crest = data[0]
	accent = data[1]
	edge = data[2]
	_echo = data[4]


func clear() -> void:
	for cue: String in _sounds:
		Sfx.stop(cue)
	_sounds.clear()
	_flares.clear()
	_paint.reset(0.)
	id = ""


## 한 프레임에 여러 박자를 지나도 소리를 쌓지 않는다. 세 번째 번개에만 강한 진동을 준다.
func cues(previous: float, now: float) -> void:
	var sound := ""
	var strong := false
	if _echo>0. and previous<_echo and now>=_echo:
		sound = SETS[id][5]
		strong = id=="thunder_volley"
	elif id=="thunder_volley" and previous<BOLT_TIMES[1] and now>=BOLT_TIMES[1]:
		sound = "arrow_whoosh"
	elif previous<0. and now>=0.:
		sound = SETS[id][3] if SETS.has(id) else "supply"
		strong = id!="thunder_volley"
	if strong:
		Profile.vibrate_hit()
	if not sound.is_empty() and Sfx.play(sound):
		_sounds.append(sound)


func pulse(age: float) -> float:
	if _echo<=0. or age<0.:
		return 0.
	var t := absf(age-_echo)
	if id=="thunder_volley":
		t = minf(t,absf(age-BOLT_TIMES[1]))
	return 1.-smoothstep(0.,0.135,t)


func recoil(age: float) -> Vector2:
	if _echo<=0. or age<0.:
		return Vector2.ZERO
	if id=="thunder_volley" and age<_echo:
		var t := age if age<BOLT_TIMES[1] else age-BOLT_TIMES[1]
		return Vector2(-0.85 if age<BOLT_TIMES[1] else 0.85,0.28)*sin(t*71.)*exp(-t*19.)
	var dt := age-_echo
	if dt<=0.:
		return Vector2.ZERO
	var weight := 1. if id in ["dragon_breath","thunder_volley","lionheart","frost_beam"] else 0.42
	return Vector2(sin(89.*dt)*0.54,-sin(58.*dt))*exp(-dt*13.)*weight


func draw(center: Vector2, scale_now: float, age: float, alpha: float, impact: float) -> void:
	if _crest<0 or alpha<0.002:
		return
	_at = center
	_scale = scale_now
	_age = age
	_fade = alpha
	_hit = impact
	_paint.reset(alpha)
	_space()
	_glow(HUB,Vector2(553,304),accent,0.69)
	_spin(RAYS,HUB,360.+85.*impact,age*0.48,edge,0.29+0.28*impact)
	if age>0.:
		_wave(HUB,age,0.49,64.,239.,edge,2.8)
		_wave(Vector2.ZERO,age,0.43,105.,352.,accent,4.)
	match id:
		"dragon_breath": _dragon()
		"frost_beam": _frost()
		"thunder_volley": _thunder()
		"tailwind": _wind()
		"lionheart": _lion()
		"tidal_echo": _tide()
		"eclipse": _moon()
		"heartwood","briar_crown": _branches(id=="briar_crown")
		"daybreak": _dawn()
		"stolen_hour": _clock()
		"afterglow": _lantern()
		"northern_star": _stars()
	_paint.submit(_c)
	_flush_stars()
	_c.draw_set_transform(Vector2.ZERO)


func _space() -> void:
	_c.draw_set_transform(_at,0.,Vector2.ONE*_scale)


func _glow(at: Vector2, extent: Vector2, col: Color, alpha: float, tex: Texture2D = DOT) -> void:
	if alpha>0.003:
		_c.draw_texture_rect(tex,Rect2(at-extent*0.5,extent),false,Color(col,alpha*_fade))


func _spin(tex: Texture2D, at: Vector2, diameter: float, angle: float, col: Color, a: float) -> void:
	_c.draw_set_transform(_at+at*_scale,angle,Vector2.ONE*_scale)
	_glow(Vector2.ZERO,Vector2.ONE*diameter,col,a,tex)
	_space()


func _star(at: Vector2, radius: float, a: float) -> void:
	if a>0.003 and radius>0.:
		_flares.append(Vector4(at.x,at.y,radius,a))


## 같은 텍스처의 후광을 먼저 묶고 그 위에 별 중심을 얹어 빛마다 텍스처를 교체하지 않는다.
func _flush_stars() -> void:
	for p: Vector4 in _flares:
		_glow(Vector2(p.x,p.y),Vector2.ONE*p.z*1.8,accent,0.83*p.w)
	for p: Vector4 in _flares:
		_glow(Vector2(p.x,p.y),Vector2.ONE*p.z,WHITE,p.w,STAR)
	_flares.clear()


func _wave(at: Vector2, t: float, life: float, start: float, end: float, tone: Color, width: float) -> void:
	if t<0. or t>=life:
		return
	var k := 1.-t/life
	_c.draw_arc(at,lerpf(end,start,k*k),0.,TAU,80,Color(tone,_fade*k*k*0.8),width*k+0.5,true)


## 양쪽으로 번지는 화염의 밀도와 심지는 GPU가 그린다. 큰 불티는 상승 기류를 탄다.
func _dragon() -> void:
	var trails := PackedVector2Array()
	var colors := PackedColorArray()
	for i: int in 62:
		var left := -1. if i%2==0 else 1.
		var seed := fmod(i*0.618034,1.)
		var a := _age+0.05-fmod(0.173*i,0.89)
		if a<=0. or a>0.79:
			continue
		var u := a/0.79
		var start := Vector2(left*(33.+seed*149.),-112. if i%5<3 else 113.)
		var drift := Vector2(left*(222.+seed*188.),(-115. if start.y<0. else 245.)+76.*sin(23.*i))
		var at := start+drift*a-Vector2.DOWN*181.*a*a
		var f := (1.-u)*_fade*(1.-smoothstep(240.,335.,absf(at.y)))
		var tail := (drift-Vector2.DOWN*362.*a).normalized()
		trails.append(at-tail*(10.+seed*26.)*f)
		trails.append(at)
		colors.append(Color(edge,f))
		_star(at,(16.+seed*16.)*f,f)
		_paint.sprite(Brush.FLAME,at-tail*9.,Vector2(36.+33.*seed,13.+13.*seed)*f,tail.angle(),f)
	if not colors.is_empty():
		_c.draw_multiline_colors(trails,colors,1.8,true)
	for s: float in FLANKS:
		_wave(Vector2(s*238.,-57.),_age-_echo,0.41,13.,145.,edge,4.)
		var tip := smoothstep(-0.02,0.24,_age)
		_glow(Vector2(s*328.*tip,-137.+38.*sin(tip*PI)),Vector2(157,84),edge,sin(tip*PI),STAR)


func _ray(a: Vector2, b: Vector2, width: float, tint: Color, alpha: float) -> void:
	if alpha<0.005:
		return
	var power := alpha*_fade
	_c.draw_line(a,b,Color(accent,power*0.17),width*6.,true)
	_c.draw_line(a,b,Color(tint,power*0.74),width*2.,true)
	_c.draw_line(a,b,Color(WHITE,power),width,true)


func _frost() -> void:
	var burst := maxf(0.,_age-BREAK)
	var charge := smoothstep(-0.21,0.33,_age)*(1.-smoothstep(0.43,0.64,_age))
	var flash := 1.-smoothstep(0.018,0.165,absf(_age-BREAK))
	_paint.sprite(Brush.HALO,HUB,Vector2(296.,248.)*(1.-0.25*charge),0.,charge,edge)
	for i: int in 21:
		var seed := i*2.4
		var t := (_age+0.24-0.016*i)/0.51
		if t<=0. or t>=1.:
			continue
		var turn := seed+t*1.48
		var pos := HUB+Vector2.from_angle(turn)*(65.+(1.-t)*(83.+37.*sin(seed)))
		_paint.sprite(Brush.SNOW,pos,Vector2.ONE*(8.+9.*sin(i*3.33)),turn,sin(t*PI)*0.83)
	for s: float in FLANKS:
		for row: int in 2:
			var sign_y := -1. if row==0 else 1.
			for j: int in 7:
				var seed := (j+row*7)*4.38+s*2.6
				var u := (j+0.17*cos(seed))/6.
				var delay := 0.198*u+0.025*cos(seed*7.)+0.024*row
				var rise := smoothstep(-0.048,0.211+0.049*sin(seed),_age-delay)
				rise *= 1.+0.046*sin((_age-delay)*13.3)*smoothstep(0.,0.21,_age-delay)
				if rise<=0.:
					continue
				var angle := (0.11+u*0.82+0.17*cos(seed*3.)+0.1*(1.-rise))*s
				var dir := Vector2(sin(angle),sign_y*cos(angle))
				var at := Vector2(s*(27.+u*203.),sign_y*(59.+9.*cos(seed)))
				var length_px := (117.+41.*sin(seed)+29.*(1.-u))*rise
				var width := length_px*(0.64+0.19*cos(seed*1.5))
				var chip := at+dir*length_px*0.45
				var crack := maxf(0.,burst-u*0.059-0.013*(1.+sin(seed)))
				var shatter := smoothstep(0.,0.145,crack)
				var f := 1.-shatter
				var depth := 0.5+0.5*sin(9.1*seed)
				_paint.sprite(Brush.HALO,chip,Vector2(length_px*2.,width*2.4),dir.angle(),f*0.51,accent)
				_paint.sprite(Brush.RIME if j%2==0 else Brush.ICE,chip+dir*shatter*26.,Vector2(length_px,width*sign_y*s),dir.angle()+shatter*0.14,f,Color(0.66+depth*0.34,0.76+0.24*depth,1.))
				var strike := 1.-smoothstep(0.,0.153,absf(_age-BREAK-u*0.06))
				var glint := chip+dir*length_px*(0.4-0.67*strike)
				_paint.sprite(Brush.HALO,glint,Vector2(length_px*1.4,width*1.25),dir.angle(),strike*f,edge)
				_star(glint,14.+35.*strike,rise*f)
				if crack>0.:
					_fragments(chip,dir,seed,crack)
	_paint.sprite(Brush.HALO,HUB,Vector2(517.,223.),0.,flash*0.87,edge)
	_wave(HUB,_age-BREAK,0.4,54.,275.,WHITE,3.1)
	for i: int in 26:
		var t := (_age+0.11-fmod(i*0.382,0.78))/1.04
		if t<=0. or t>=1.:
			continue
		var pos := Vector2(cos(i*7.8+t*0.41)*309.,(105.+i%7*21.)*(-1. if i%2 else 1.)-52.*t+91.*t*t)
		var r := 8.+21.*fmod(i*0.34,1.)
		_paint.sprite(Brush.SNOW,pos,Vector2.ONE*r,t*1.7+i,sin(t*PI)*0.81)


func _fragments(chip: Vector2, dir: Vector2, seed: float, dt: float) -> void:
	for i: int in 3:
		var key := seed+i*23.4
		var t := dt/(0.52+0.142*cos(key)+0.085*i)
		if t>=1.:
			continue
		var major := i==0 and cos(key*3.5)>-0.29
		var v := dir.rotated((1.14 if major else 0.92)*sin(key*2.))*(131.+60.*cos(key))
		if major:
			v *= 0.77
		var pos := chip+v*(1.-exp(-dt*4.2))+Vector2.DOWN*(405.*dt*dt)
		var a := smoothstep(0.,0.072,dt)*(1.-smoothstep(0.43,1.,t))*(1.-smoothstep(246.,369.,absf(pos.y)))
		var spin := dt*(3.9+sin(key)*8.5)
		var size := ((68. if major else 42.-9.*i)+10.*cos(key*4.))*(1.-t*0.38)
		var yaw := cos(key+dt*(9. if major else 12.))
		var light := 0.54+0.46*absf(yaw)
		var axis := v*exp(-dt*4.2)*4.2+Vector2.DOWN*810.*dt
		_paint.sprite(Brush.HALO,pos-axis*0.037,Vector2(axis.length()*0.19+12.,size),axis.angle(),a*0.67,edge)
		var tile := Brush.ICE if i==1 else Brush.RIME if major and key>0. else Brush.CHIP
		var extent := Vector2(size,size*(0.22+absf(yaw)*0.68))
		var angle := dir.angle()+spin
		if major:
			_paint.sprite(Brush.HALO,pos,extent*1.73,angle,a*0.93,Color("183d88"))
			_paint.sprite(tile,pos-axis*0.035,extent,angle-0.09,a*0.24)
			_paint.sprite(tile,pos-axis*0.017,extent,angle-0.04,a*0.46)
		_paint.sprite(tile,pos,extent,angle,a,Color(light,light,1.))
		if major:
			var spec := Vector2.from_angle(angle)*size*0.23
			_paint.sprite(Brush.GLINT,pos+spec,Vector2.ONE*size*1.2,angle*0.16,a*pow(absf(yaw),6.))
		if yaw>0.89:
			_star(pos,size*1.9,(yaw-0.89)*8.*a)


## 3단계로 굴곡이 다른 고정 경로를 따라 전하가 흐른다. 가지는 줄기의 현재 점에서 시작한다.
func _discharge(start: Vector2, end: Vector2, key: float, bends: float, n: int) -> PackedVector2Array:
	var span := end-start
	var normal := span.orthogonal().normalized()*bends
	var points := PackedVector2Array()
	var phase := key*2.74+_age*16.
	for j: int in n+1:
		var t := float(j)/n
		var curve := sin(key+t*7.7+sin(t*5.))*0.83+cos(t*14.9-key)*0.37
		curve += 0.19*sin(t*37.+key+0.51*sin(phase))+0.104*sin(t*67.+key)
		curve += 0.052*sin(t*132.+phase*0.54)+sin(t*7.4+phase)*0.079
		points.append(start+span*t+normal*(curve*sin(PI*t)))
	points[0] = start
	points[n] = end
	return points


func _bolt(start: Vector2, end: Vector2, key: float, weight: float, a: float) -> void:
	if a<0.02 or start.distance_squared_to(end)<9.:
		return
	var span := end-start
	var length_px := span.length()
	var n := clampi(ceili(length_px/4.1),22,84)
	var arc := _discharge(start,end,key,length_px*0.152,n)
	var flicker := 0.84+0.16*sin(_age*79.+key)
	var power := a*flicker
	for i: int in (5 if length_px>145. else 2):
		var seed := key*61.+i*4.14
		var root := arc[roundi((0.13+0.15*i+sin(seed)*0.04)*n)]
		var dir := span.rotated((0.61+0.48*cos(seed*1.7))*(-1. if i%2 else 1.))
		var branch := _discharge(root,root+dir*(0.3+0.105*sin(seed)),seed,length_px*0.052,21)
		var glow := power*(0.82+0.17*sin(seed+67.*_age))
		_paint.strike(branch,weight*2.81,glow)
		if i%2==0:
			var bud := _discharge(branch[9],branch[9]+dir.rotated(0.74)*0.118,seed+5.,length_px*0.022,10)
			_paint.strike(bud,weight*1.66,glow*0.86)
		_paint.sprite(Brush.HALO,root,Vector2.ONE*(62.+26.*sin(seed)),0.,power,accent)
	_paint.strike(arc,weight*7.18,power*0.44+a*0.56)
	_paint.sprite(Brush.HALO,end,Vector2.ONE*(101.+weight*9.),0.,power,edge)


func _thunder() -> void:
	for index: int in 3:
		var dt := _age-BOLT_TIMES[index]
		if dt< -0.088 or dt>0.57:
			continue
		var side := -1. if index==0 else 1.
		var final := index==2
		var from := Vector2(side*223.,-294.) if not final else Vector2(71.,-317.)
		var socket := Vector2(side*254.,0.) if not final else HUB
		var k := smoothstep(-0.084,0.,dt)
		var a := (1.-smoothstep(0.,0.42 if final else 0.24,dt))*k
		if a<0.009 and (dt<0. or dt>0.45):
			continue
		var endpoint := from.lerp(socket,k)
		_bolt(from,endpoint,index*7.1,11.7 if final else 5.2,a)
		_star(from,78. if final else 103.,a)
		_star(endpoint,138.,a)
		if dt>=0.:
			_wave(socket,dt,0.36,28.,154.,edge,3.)
			if final and dt<0.45:
				_return_stroke(dt)
			for s: float in FLANKS:
				if not final and s!=side:
					continue
				var pin := Vector2(s*268.,-82.)
				_bolt(HUB,pin,3.7*s+index,8.4 if final else 5.3,a)
				_bolt(Vector2(s*274.,58.),Vector2(s*33.,159.+29.*s),8.31*s+index,6.5 if final else 4.9,a)
				_star(pin,186.,a)
				_star(Vector2(s*33.,159.+29.*s),72.,a)
	for j: int in 6:
		var life := (_age-0.57-j*0.085)/0.21
		if life<=0. or life>=1.:
			continue
		var s := 1. if j%2==0 else -1.
		var pos := Vector2(s*(220.-23.*j),-64. if j%3!=0 else 61.)
		var dest := pos+Vector2(s*82.,signf(pos.y)*73.)
		_bolt(pos,dest,1.36*j,1.5,sin(life*PI)*0.84)
		_star(dest,42.,sin(life*PI))


func _return_stroke(dt: float) -> void:
	var front := smoothstep(0.,0.12,dt)
	var flash := 1.-smoothstep(0.013,0.29,dt)
	_paint.sprite(Brush.HALO,HUB,Vector2(657.,266.),0.,flash*0.81,edge)
	_paint.sprite(Brush.GLINT,HUB,Vector2(409.,337.),0.21*front,flash*0.63)
	_paint.sprite(Brush.HALO,HUB,Vector2(701.,78.),-0.064,flash,WHITE)
	var bottom := Vector2(-11.,159.)
	for s: float in FLANKS:
		var source := Vector2(51.*s,-195.)
		var goal := Vector2(292.*s,-239.+s*38.)
		var tip := source.lerp(goal,front)
		_bolt(source,tip,68.3*s,7.1,flash)
		_star(tip,114.,flash)
		var back := Vector2(s*135.,143.+16.*s)
		var lead := smoothstep(0.035,0.12,dt)
		_bolt(back,back.lerp(bottom,lead),87.2*s,4.6,flash)
	var ring := dt-0.07
	if ring<0.:
		return
	var flare := smoothstep(0.,0.03,ring)*(1.-smoothstep(0.03,0.25,ring))
	_wave(bottom,ring,0.29,17.,169.,edge,2.6)
	_paint.sprite(Brush.GLINT,bottom,Vector2(183.,154.),ring*1.51,flare*0.8)
	for j: int in 21:
		var dir := Vector2.from_angle(j*2.4)
		var distance := (1.-exp(-ring*9.))*(81.+49.*sin(j*8.37))
		var at := bottom+dir*distance*Vector2(1.59,0.81)
		_paint.sprite(Brush.HALO,at,Vector2(54.,9.),dir.angle(),flare,edge)
		_star(at,30.,flare)


## 가느다란 마력 띠는 끝을 가늘게 닫고 진행 방향에만 빛을 남긴다.
func _ribbon(points: PackedVector2Array, width: float, a: float) -> void:
	_paint.strip(points,width*2.6,accent,accent,a*0.49,true)
	_paint.strip(points,width*0.92,accent,edge,a,true)
	_paint.strip(points,width*0.75,edge,WHITE,a*0.92)


func _wind() -> void:
	for i: int in 5:
		var t := _age-i*0.125+0.14
		if t<0. or t>0.99:
			continue
		var trail := PackedVector2Array()
		for j: int in 49:
			var u := j/48.
			var a := (t*1.52+u*0.68)*TAU
			var v := Vector2(cos(a)*(215.+u*102.),sin(a)*98.-51.-77.*t)
			trail.append(v.rotated(-0.22))
		var f := sin(PI*t/0.99)
		_ribbon(trail,6.+10.*f,f)
		for n: int in 3:
			var j := 44-13*n
			var fly := trail[j].direction_to(trail[j+1])
			var at := trail[j]+fly.orthogonal()*(18.+13.*sin(t*6.4+n))
			_paint.sprite(Brush.PLUME,at,Vector2(65.,46.*cos(t*6.+n)),fly.angle(),f*0.91,Color("75ffed"))
		_star(trail[-1],43.,f)


func _lion() -> void:
	for s: float in FLANKS:
		for i: int in 3:
			var t := _age-i*0.064
			var u := smoothstep(-0.03,0.167,t)
			var f := 1.-smoothstep(0.22,0.83,t)
			if f*u<0.001:
				continue
			var trail := PackedVector2Array()
			for j: int in 38:
				var k := j/37.*u
				trail.append(Vector2(s*(114.+i*56.+96.*k-68.*sin(PI*k)),-259.+i*9.+k*(431.-i*29.)))
			_paint.strip(trail,36.,Color("f5330d"),accent,f,true)
			_paint.strip(trail,16.,Color("ff660f"),edge,f,true)
			_paint.strip(trail,23.,WHITE,edge,f)
			_star(trail[-1],107.,u*f)
		_wave(Vector2(s*169.,0.),_age-_echo,0.57,33.,225.,edge,3.)


func _tide() -> void:
	for s: float in FLANKS:
		for i: int in 3:
			var t := _age-i*0.22+0.093
			if t<0. or t>0.96:
				continue
			var trail := PackedVector2Array()
			var k := smoothstep(0.,0.56,t)
			for j: int in 57:
				var u := j/56.
				var turn := -1.54+u*k*7.6
				var r := (1.16-u*0.84)*114.
				var at := Vector2(143.+87.*k+cos(turn)*r,-118.+sin(turn)*r)
				at.x *= s
				trail.append(at.lerp(Vector2(s*33.,47.),(1.-u)*(1.-u)))
			var f := sin(PI*t/0.96)
			_ribbon(trail,34.-6.*i,f)
			for n: int in 3:
				var j := 49-n*9
				var heading := trail[j].direction_to(trail[j+1])
				var size := 123.-i*24.-n*13.
				_paint.sprite(Brush.FOAM,trail[j],Vector2(size,size*s),heading.angle(),f*0.89)
				var offset := heading.orthogonal()*s*(21.+29.*sin(t*PI+n))
				_paint.sprite(Brush.DROP,trail[j]+offset,Vector2.ONE*(12.+n*4.),t,f)
			_star(trail[-1],46.,f)
			_wave(Vector2(s*143.,76.),t,0.92,26.,133.,edge,3.)
			for j: int in 6:
				var at := Vector2(s*(90.+j*44.),111.+48.*sin(j*2.7+t*6.))
				_paint.sprite(Brush.DROP,at,Vector2.ONE*(9.+j*2.)*f,t,f)


func _moon() -> void:
	for i: int in 3:
		var t := _age+0.091-i*0.22
		if t<0. or t>0.91:
			continue
		var k := 1.-pow(1.-t/0.91,3.)
		var r := 83.+(1.-k)*212.+i*47.
		var start := k*4.92+i*PI
		var f := sin(PI*t/0.91)*_fade
		var trail := PackedVector2Array()
		for j: int in 42:
			trail.append(HUB+Vector2.from_angle(start+3.89*j/41.)*r)
		_paint.strip(trail,42.,INK,accent,f,true)
		_ribbon(trail,25.,f)
		for j: int in 11:
			var theta := start+0.375*j
			var pos := HUB+Vector2.from_angle(theta)*(r+cos(theta*4.)*21.)
			_paint.sprite(Brush.GLINT,pos,Vector2.ONE*(18.+13.*sin(j*9.1)),theta,f)
		_star(trail[-1],84.,f)
	_wave(HUB,_age-_echo,0.57,65.,266.,edge,2.)


func _vine(side: float, up: float, u: float) -> Vector2:
	var sway := sin(6.4*u-_age*4.77+up*0.61+side*0.87)*17.*u
	var x := 49.+(218.+side*up*12.)*u+8.*sin(u*7.+up*0.6+side)
	x += side*3.5*sin(u*12.+_age*2.)
	var y := 55.+u*84.+74.*sin(u*PI)+sway+(29.+6.*side)*sin(u*8.9+up*0.52+side*0.4)
	return Vector2(side*x,up*y)


func _branches(thorns: bool) -> void:
	for s: float in FLANKS:
		for row: int in 2:
			var up := -1. if row==0 else 1.
			var wave := 0.069*s*up
			var growth := smoothstep(-0.13+row*0.15+wave,0.5+row*0.19+wave,_age)
			var release := smoothstep(0.91+wave,1.68+wave,_age)
			if growth<=0.001:
				continue
			var trail := PackedVector2Array()
			var tendril := PackedVector2Array()
			for j: int in 60:
				var u := j/59.*growth
				var node := _vine(s,up,u)
				trail.append(node)
				tendril.append(node+Vector2(s*5.,up*13.)*sin(u*13.4-_age*2.))
			_ribbon(trail,9.-4.*release,0.95-0.71*release)
			_ribbon(tendril,3.6,0.78*(1.-release))
			_star(trail[-1],45.,growth*(1.-release))
			for j: int in 8:
				var key := j*3.72+up+s*1.9
				var u := 0.141+j*0.101+0.018*sin(key)
				if u>growth:
					continue
				var node := _vine(s,up,u)
				var rise := smoothstep(u,u+0.14,growth)
				var peel := 0. if thorns else smoothstep(0.93,1.64,_age+0.19*sin(key))
				var sign_y := up if j%2==0 else -up
				var angle := Vector2(s*1.24,sign_y*(0.24+rise*0.78)).angle()
				angle += sin(key)*0.39+sin(_age*5.+key)*0.18
				var blade := j%3==1
				var size := (53.+11.*cos(key*5.))*rise
				var wide := (0.54+0.29*rise+0.16*sin(_age*6.+j*1.7))*sign_y*s
				var tone := Color("ffe7cb") if thorns else Color("eeffb0") if j%4==0 else Color.WHITE
				if thorns:
					size *= 0.52
					angle += s*sign_y*0.71
				var tile := Brush.THORN if thorns else Brush.BLADE if blade else Brush.LEAF
				var center := node+Vector2.from_angle(angle)*size*0.389
				center += Vector2(31.*s+37.*sin(key),-61.-32.*cos(key))*peel
				angle += sin(key)*peel*2.35
				wide *= cos(peel*3.1)
				_paint.sprite(tile,center,Vector2(size,size*wide),angle,rise*(1.-peel),tone)
				if not thorns and j%3==0 and peel<0.01:
					_star(center,27.,rise*(0.56+0.43*sin(key+_age*8.)))
			if thorns:
				_bloom(_vine(s,up,0.79),s,up,0.4 if row==0 else 0.61,1. if row==0 else 0.68)
				_bloom(_vine(s,up,0.48),-s,up,0.58 if row==0 else 0.79,0.44)
			else:
				_buds(trail[-1],s,up,growth)
	_drift(thorns)
	for j: int in 61:
		var seed := j*2.39996
		var t := (_age+0.1-fmod(j*0.392,0.83))/1.07
		if t<=0. or t>=1.:
			continue
		var side := -1. if j%2 else 1.
		var up := -1. if j%4<2 else 1.
		var u := 0.45+sin(seed)*0.4
		var at := _vine(side,up,u)+Vector2(cos(seed+t*4.)*32.,-82.*t+sin(j*2.73)*39.)
		var power := sin(t*PI)*(0.62+0.38*cos(seed+16.*t))
		var radius := (25.+11.*sin(seed))*power
		_paint.sprite(Brush.HALO,at,Vector2.ONE*radius*1.85,0.,power,edge)
		_paint.sprite(Brush.GLINT,at,Vector2.ONE*radius,seed+t,power*0.96)


func _buds(at: Vector2, s: float, up: float, growth: float) -> void:
	var size := 66.*smoothstep(0.75,1.,growth)*(1.-smoothstep(1.06,1.76,_age+0.088*s*up))
	for j: int in 3:
		var angle := Vector2(s,up*0.31).angle()+s*up*((j-1)*0.84+sin(_age*5.+j)*0.14)
		var length_px := size*(1. if j==1 else 0.72)
		var offset := Vector2.from_angle(angle)*length_px*0.42
		_paint.sprite(Brush.LEAF,at+offset,Vector2(length_px,length_px*s*up),angle,growth)
		_star(at+offset*1.96,35.,growth*0.76)


func _bloom(at: Vector2, s: float, up: float, delay: float, size: float) -> void:
	var t := _age-delay
	var open := smoothstep(-0.045,0.27,t)
	if open<=0.:
		return
	_paint.sprite(Brush.HALO,at,Vector2.ONE*203.*size,0.,open,accent)
	for layer: int in 3:
		var count := 7-2*layer
		var r := size*(55.-layer*14.)*smoothstep(-0.04,0.245,t+0.03*layer)
		for j: int in count:
			var angle := j*TAU/count+layer*1.49+s*(open*0.48+sin(t*3.1)*0.13)
			var p := at+Vector2.from_angle(angle)*r*(0.27+0.22*open)
			var tint := Color(1.,0.76+0.12*layer,0.84+layer*0.08)
			_paint.sprite(Brush.PETAL,p,Vector2(r,r*up),angle+s*0.48,open,tint)
	_star(at,42.*open*size,open)


func _drift(thorns: bool) -> void:
	for i: int in 33:
		var key := i*2.39996
		var t := (_age-0.21-fmod(i*0.382,0.73))/(0.99+0.22*sin(key))
		if t<=0. or t>=1.:
			continue
		var s := 1. if i%2==0 else -1.
		var up := -1. if i%4<2 else 1.
		var pos := _vine(s,up,0.12+0.61*fmod(i*0.317,1.))
		pos.x += s*(118.*t+35.*(sin(6.*t+key)-sin(key)))
		pos.y += up*(105.+61.*cos(key))*sin(2.51*t)+72.*t*t
		var roll := key+t*(5.2+2.1*sin(key))
		var r := 27.+13.*cos(key)
		var f := sin(PI*t)*(1.-smoothstep(239.,347.,absf(pos.y)))
		var tile := Brush.PETAL if thorns else Brush.BLADE if i%3==0 else Brush.LEAF
		_paint.sprite(tile,pos,Vector2(r,r*cos(roll*1.37)),roll,f)
		_star(pos,17.,f*0.66)


func _dawn() -> void:
	for s: float in FLANKS:
		for layer: int in 3:
			for i: int in 7-layer:
				var t := _age-0.032*i-0.072*layer
				var k := smoothstep(-0.15,0.26,t)
				var origin := Vector2(s*(56.+25.*layer),-89.+9.*layer)
				var angle := -0.55+0.135*i+0.13*layer+0.35*(1.-k)+0.08*sin(t*5.2)
				var dir := Vector2(cos(angle)*s,sin(angle))
				var size := k*(301.-i*14.-layer*59.)
				var pos := origin+dir*size*0.41
				var tint := Color(1.,1.-layer*0.094,1.-layer*0.18)
				_paint.sprite(Brush.PLUME,pos,Vector2(size,s*size*0.46),dir.angle(),k,tint)
				_star(origin+dir*size*0.87,33.,k*0.79)
	_wave(HUB,_age-_echo,0.89,54.,335.,edge,2.)


func _clock() -> void:
	var t := clampf(_age+0.1,0.,1.47)
	var turn := 2.05*(1.-exp(-t*6.))-1.42*smoothstep(_echo,_echo+0.57,t)
	var r := 149.+84.*(1.-smoothstep(0.,_echo,t))
	_c.draw_arc(HUB,r,0.,TAU,100,Color(edge,0.71*_fade),2.6,true)
	_spin(CIRCLE,HUB,r*2.34,-turn*0.34,edge,0.54)
	for j: int in 48:
		var d := Vector2.from_angle(j*TAU/48.+turn)
		var major := j%4==0
		_c.draw_line(HUB+d*(r-4.),HUB+d*(r-(26. if major else 12.)),Color(edge,_fade),3.9 if major else 1.6,true)
		if major:
			_star(HUB+d*r,24.,0.9)
	for i: int in 2:
		var end := HUB+Vector2.from_angle(turn*(3.-i*4.5))*(r+46.-57.*i)
		var trail := PackedVector2Array()
		for j: int in 22:
			var u := j/21.
			trail.append(HUB+(end-HUB).rotated((u-1.)*0.96*(1. if i==0 else -1.))*u)
		_ribbon(trail,8.,0.75)
		_ray(HUB,end,2.,edge,0.93)
		_star(end,64.,1.)
	_wave(HUB,_age-_echo,0.5,70.,228.,edge,3.)


func _lantern() -> void:
	for i: int in 34:
		var t := _age+0.18-fmod(0.162*i,0.82)
		if t<0. or t>1.25:
			continue
		var theta := i*3.32+t*1.93
		var pos := Vector2(274.*cos(theta),130.-302.*t+131.*sin(i*1.2))
		var life := sin(t*PI/1.25)
		var f := life*(0.64+0.36*sin(i+t*12.))
		_paint.sprite(Brush.HALO,pos,Vector2(125.,173.)*life,0.,f,accent)
		_paint.sprite(Brush.GLINT,pos,Vector2(72.,104.)*f,0.,f,edge)
		_paint.sprite(Brush.FLAME,pos,Vector2(56.,31.)*life,-1.45+sin(theta)*0.4,f)
	_wave(HUB,_age-_echo,0.65,63.,200.,edge,2.)


func _stars() -> void:
	for s: float in FLANKS:
		var last := HUB
		for i: int in 7:
			var t := _age+0.08-i*0.079
			if t<0.:
				break
			var at := Vector2(s*(75.+34.*i),sin(i*1.97)*41.-161.+26.*s)
			var aim := last.lerp(at,smoothstep(0.,0.09,t))
			_ray(last,aim,1.5,edge,0.76)
			_star(aim,24.+77.*(1.-smoothstep(0.,0.26,t)),1.)
			last = at
			var u := smoothstep(0.,0.71,t)
			var head := Vector2((339.-(223.+31.*sin(i))*u)*s,-249.+i*32.+253.*u)
			_paint.sprite(Brush.GLINT,head,Vector2.ONE*(57.+35.*cos(i)),t,sin(u*PI))
			var tail := PackedVector2Array()
			for j: int in 18:
				var d := j/17.
				tail.append(head+Vector2(s*d*(67.+71.*d),-d*(185.-37.*d)))
			_ribbon(tail,9.5,sin(u*PI))
			_star(head,67.,sin(u*PI))
	_wave(HUB,_age-_echo,0.52,65.,206.,edge,3.)

## 가까운 조각은 소켓 가장자리를 통과한다. 명문과 부품 중심은 비워 둔다.
func foreground() -> void:
	if _age<0.13 or _crest<0:
		return
	_space()
	for j: int in 10:
		var s := 1. if j%2==0 else -1.
		var up := -1. if j%4<2 else 1.
		var seed := j*2.39996
		var delay := 0.17+fmod(0.197*j,0.61)
		var v := (_age-delay)/0.84
		var tile := -1
		var size := 45.+13.*sin(seed)
		var angle := seed+v*4.
		var pitch := cos(angle*1.32)
		var at := Vector2(s*(305.-v*165.+cos(seed)*24.),up*(24.+v*189.+32.*sin(seed+v*5.)))
		if id=="heartwood" or id=="briar_crown":
			tile = Brush.LEAF if id=="heartwood" else Brush.PETAL
		elif id=="tailwind" or id=="daybreak":
			tile = Brush.PLUME
			size += 22.
			at.x = s*(312.-v*241.)
			angle = s*(1.42+v*2.)
		elif id=="frost_beam":
			v = (_age-BREAK-delay*0.28)/0.47
			at = Vector2(s*(164.+145.*v+sin(seed)*24.),up*(62.+124.*v)+72.*v*v)
			angle = seed+v*6.2
			tile = Brush.CHIP if j%3==0 else Brush.SNOW
			size *= 0.81
		elif id=="tidal_echo":
			tile = Brush.DROP
			size *= 0.5
			pitch = 1.
		else:
			break
		if v<=0. or v>=1.:
			continue
		var guard := smoothstep(46.,85.,absf(at.y))*smoothstep(56.,85.,Vector2(absf(at.x)-254.,at.y).length())
		var alpha := sin(v*PI)*guard
		var extent := Vector2(size,size*pitch)
		_paint.sprite(Brush.HALO,at,Vector2.ONE*size*1.82,0.,alpha*0.55,accent)
		_paint.sprite(tile,at+Vector2(2.*s,-up*4.),extent,angle-0.04,alpha*0.23)
		_paint.sprite(tile,at,extent,angle,alpha)
	_paint.submit(_c)
	_c.draw_set_transform(Vector2.ZERO)
