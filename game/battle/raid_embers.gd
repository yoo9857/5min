## 전투 시각으로 각 파편의 위치와 접선을 구한다. 카메라 이동, 일시정지, 저속 재생에도 같은 궤도를 그린다.
extends RefCounted

var _tips := PackedVector2Array()
var _heads := PackedVector2Array()
var _color := PackedColorArray()
var _halo := PackedColorArray()


func clear() -> bool:
	if _tips.is_empty():
		return false
	_tips.clear()
	_heads.clear()
	_color.clear()
	_halo.clear()
	return true


## 가벼운 불티는 공기 저항으로 감속하고, 무거운 조각은 긴 꼬리를 그리며 떨어진다.
func spray(origin: Vector2, age: float, amount: int, seed: float, unit: float, drift := Vector2.ZERO) -> void:
	if age <= 0.0 or age >= 1.0:
		return
	for i: int in amount:
		var id := i+seed
		var mass := fposmod(id*0.754877+0.19,1.0)
		var delay := 0.23*fposmod(id*0.43864,1.0)
		var k := (age-delay)/(0.39+0.37*fposmod(id*0.3153+0.46,1.0))
		if k <= 0.0 or k >= 1.0:
			continue
		var direction := Vector2.from_angle(id*2.39996+mass*0.84)
		var speed := direction * (80.0+140.0*mass)
		speed.y = 0.56*speed.y-48.0-95.0*fposmod(id*0.176,1.0)
		speed += drift
		var drag := 3.8-1.8*mass
		var curve := exp(-drag*k)
		var fall := 41.0+132.0*mass
		var p := origin + (speed*(1.0-curve) + Vector2.DOWN*fall*k*k)*unit
		var v := speed*drag*curve + Vector2.DOWN*2.0*fall*k
		var light := smoothstep(0.0,0.08,k)*(1.0-smoothstep(0.36,1.0,k))
		spark(p, v, unit, k, light, mass)


func spark(p: Vector2, v: Vector2, unit: float, k: float, light: float, mass: float) -> void:
	var tangent := v.normalized()*unit
	var length_px := 2.3+minf(v.length()*0.047,22.0)*(0.54+0.62*mass)
	_tips.append(p)
	_tips.append(p-tangent*length_px)
	_heads.append(p)
	_heads.append(p-tangent*length_px*(0.32+0.35*mass))
	var temp := clampf(0.72*k+0.18*(1.0-mass),0.0,1.0)
	_color.append(Color(Color("fffbea").lerp(Color("ff941c"),temp),light))
	_halo.append(Color(1.0,0.22+0.18*mass,0.024,light*(0.40+0.37*mass)))


func paint(canvas: Node2D, scale_px: float) -> void:
	if _tips.is_empty():
		return
	canvas.draw_multiline_colors(_tips,_halo,3.1*scale_px,true)
	canvas.draw_multiline_colors(_heads,_color,1.85*scale_px,true)
