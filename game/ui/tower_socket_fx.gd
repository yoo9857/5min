## 교체되는 부품의 접점에만 마력을 모은다. 조립대가 프레임마다 보내는 충돌 전후 시간으로 전체 궤적을 결정한다.
extends Control

const LIGHT := preload("res://art/gacha/spark_dot.png")
const STAR := preload("res://art/gacha/spark_star.png")
const DIAL := preload("res://art/gacha/circle_mid.png")
const RAYS := preload("res://art/gacha/rays_thin.png")
const HEAT := Color("ffb349")
const EMBERS := 24
const ELEMENTS := {
	"frost":Color("60e3ff"),"tide":Color("36d6ff"),"fire":Color("ff7123"),
	"grove":Color("73f1a4"),"shade":Color("dc70ff"),"sun":Color("ffdc63"),"storm":Color("959aff")
}

var _impact := Vector2.ZERO
var _age := 0.
var _approach := Vector2.ZERO
var _accent := HEAT
var _radius := 0.
var _unit := 1.
var _travel := 0.
var _closure := 0.
var _rune := false
var _socket := Vector2.ZERO
var _suspension := 0.
var _velocities := PackedVector2Array()


static func tone(part: Dictionary) -> Color:
	var fallback := Color("d58cff") if part.get("rarity","")=="epic" else Color("75dfff")
	return ELEMENTS.get(str(part.get("element","")),fallback)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var glow := CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = glow
	for i: int in EMBERS:
		var k := fmod(0.618034*i,1.)
		var direction := Vector2.RIGHT.rotated(-0.26-1.04*k)
		direction.x *= 1 if i%2==0 else -1
		_velocities.append(direction * (151.+fmod(i*102.7,228.)))


func start(slot: String, at: Vector2, accent: Color, span: float, tile: Vector2) -> void:
	_impact = at
	_rune = slot == "rune"
	_suspension = 0.
	_unit = clampf(span/257.,0.68,1.15)
	_accent = accent
	_radius = clampf(tile.x*0.46,26.*_unit,69.*_unit)
	show()
	seek(-0.44,Vector2.ZERO,0.,0.)


func seek(age: float, delta_pos: Vector2, travel: float, closure: float) -> void:
	_age = age
	_approach = delta_pos
	_travel = travel
	_closure = maxf(closure,0.)
	queue_redraw()


func support(socket: Vector2, strength: float) -> void:
	_socket = socket
	_suspension = strength


func _bridge() -> void:
	var energy := _suspension
	var spread := 42.*_unit*(0.75+energy*0.25)
	var gap := _impact.y-_socket.y
	var focus := _socket.lerp(_impact,0.5)
	var pulse := 1.-smoothstep(-0.23,-0.027,_age)
	_light(LIGHT,focus,Vector2(124.*_unit,gap*1.3),_accent,0.58*energy*pulse)
	draw_set_transform_matrix(_ring_transform(spread*2.4,0.35,_socket))
	_light(DIAL,Vector2.ZERO,Vector2.ONE,Color("ffeaab"),energy*0.91)
	draw_set_transform(Vector2.ZERO)
	_light(LIGHT,_socket,Vector2(138.,33.)*_unit,_accent,0.78*energy)
	for i: int in 6:
		var angle := i*TAU/6.+_age*3.4
		var a := _socket+spread*Vector2(cos(angle),0.29*sin(angle))
		var b := _impact+_radius*Vector2(cos(angle-0.27),0.28*sin(angle-0.27))
		var power := energy*(0.4+0.6*pulse)*(0.73+0.27*sin(angle))
		draw_line(a,b,Color(_accent,0.33*power),2.1*_unit,true)
		_light(STAR,a,Vector2.ONE*16.*_unit,Color("fff6ca"),energy)
		var t := fposmod(2.95*_age+i*0.37,1.)
		var particle := b.lerp(a,t)
		_light(STAR,particle,Vector2.ONE*15.*_unit,_accent,power*sin(t*PI))
		_light(LIGHT,particle,Vector2.ONE*24.*_unit,_accent,power*0.67)


func _light(tex: Texture2D, at: Vector2, extent: Vector2, shade: Color, amount: float) -> void:
	if amount>0.001:
		draw_texture_rect(tex,Rect2(at-extent*0.5,extent),false,Color(shade,amount))


func _draw() -> void:
	if _suspension>0.002:
		_bridge()
	var t := maxf(0.,_age)
	var power := smoothstep(-0.42,-0.08,_age)*(1.-smoothstep(0.,0.32,t))
	var short_side := 1. if _rune else 0.33
	var d := _radius*(3. - 0.8*power + 1.7*t)
	draw_set_transform_matrix(_ring_transform(d,short_side,_impact))
	_light(DIAL,Vector2.ZERO,Vector2.ONE,_accent,power*0.88)
	draw_set_transform(Vector2.ZERO)
	_light(LIGHT,_impact,Vector2(2.6,1.25)*_radius,_accent,power*0.73)
	if _age < 0.:
		if _travel>0.:
			var incoming := _impact+_approach
			var tail := sin(PI*_travel)
			_light(LIGHT,incoming,Vector2(93,73)*_unit,_accent,tail*0.82)
			_light(STAR,incoming,Vector2.ONE*42*_unit,Color.WHITE,tail*0.87)
		for i: int in 10:
			var a := TAU*i/10. + _age*4.
			var p := _impact + Vector2(cos(a),sin(a)*short_side)*_radius*(1.8-power*0.89)
			_light(STAR,p,Vector2.ONE*(7.+power*9.)*_unit,_accent,power)
		return
	var flash := exp(-t*16.)+0.38*_closure
	_light(LIGHT,_impact,Vector2(255,44)*_unit,Color("fff2cb"),flash*0.82)
	_light(STAR,_impact,Vector2(210,152)*_unit,_accent,flash)
	_light(RAYS,_impact,Vector2.ONE*(154.+t*490.)*_unit,HEAT,flash*0.84)
	var k := clampf(t/0.26,0.,1.)
	if k<1.:
		draw_set_transform(_impact,0.,Vector2(1.,short_side))
		draw_arc(Vector2.ZERO,(_radius*0.45+77.*_unit*(1.-pow(1.-k,3.))),0,TAU,52,Color(_accent,0.86*(1.-k)),3.5-2.*k,true)
		draw_set_transform(Vector2.ZERO)
	for i: int in EMBERS:
		var a := t-0.012*(i%4)
		var life := 0.19+0.025*(i%7)
		if a<0. or a>=life:
			continue
		var v := _velocities[i]*_unit
		var pt := _impact + v*a + Vector2.DOWN*442.*a*a
		var fade := 1.-a/life
		var dye := _accent if i%3==0 else HEAT
		var streak := (v+Vector2.DOWN*884.*a)*0.039*fade
		draw_line(pt-streak,pt,Color(dye,fade),1.7*fade+0.5,true)
		_light(LIGHT,pt,Vector2.ONE*16.*fade,dye,fade)
		_light(STAR,pt,Vector2.ONE*10.*fade,Color.WHITE,fade)


func _ring_transform(diameter: float, squash: float, at: Vector2) -> Transform2D:
	var basis := Transform2D(0.,Vector2(diameter,diameter*squash),0.,at)
	return basis.rotated_local(_age*2.6)
