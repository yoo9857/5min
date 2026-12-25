## 탑에서 나온 두 줄기 빛이 실제 몸체와 무기를 좌우 소켓에 놓고, 중앙 시계와 조합명이 맞물린다.
## 조합 유지 시간은 fx_combo를 따른다. 안내가 가리는 위치만 터치해서 닫을 수 있다.
class_name ComboFx
extends Control

const FRAME := preload("res://art/collection/trim/forge_combo.svg")
const BEAM := preload("res://art/gacha/rays_wide.png")
const DIAL := preload("res://art/gacha/circle_mid.png")
const SOFT := preload("res://art/gacha/spark_dot.png")
const STAR := preload("res://art/gacha/spark_star.png")
const Tone := preload("res://game/ui/tower_socket_fx.gd")
const Effects := preload("res://game/app/pages/combo_effects.gd")
const CRADLE := preload("res://art/collection/trim/combo_cradle.svg")
const ILLUSTRATION := preload("res://art/collection/trim/combo_illuminations.png")
## 원화 시트에서 각 그림의 광학 중심과 맞춤 반지름(px). Effects.SETS의 문장 순서와 같다.
const MOTIFS := [
	Vector3(154,155,166),Vector3(473,154,143),Vector3(788,157,172),Vector3(1100,154,163),
	Vector3(157,465,155),Vector3(472,465,144),Vector3(788,464,143),Vector3(1098,465,164),
	Vector3(158,776,174),Vector3(472,777,151),Vector3(784,776,149),Vector3(1098,777,170),
	Vector3(158,1089,145)
]
const SIGIL := preload("res://game/app/pages/combo_sigil.gdshader")
const REFLECTION := preload("res://game/app/pages/combo_reflection.gdshader")
const FLOW := preload("res://game/app/pages/combo_flow.gdshader")
const GOLD := Color("ffcd69")
const HOT := Color("fff7d3")
const INK := Color("150e27")
const SLAM_FROM := 2.6
const SLAM_OVER := 1.12
## 띠의 가운데가 아래 끝에서 떨어지는 거리 (가로 화면의 작업대처럼 탑 아래 자리가 모자랄 때)
const FOOT := 128.
const NAME_WIDTH := 254.
const HALF := Vector2(348.,105.)

var _t := -1.0
var _title := ""
var _name := ""
var _origin := Vector2.ZERO
var _sparks: Array[Dictionary] = []
var _tails := PackedVector2Array()
var _colors := PackedColorArray()
var _sizes := PackedFloat32Array()
var _cfg: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _accent := GOLD
var _ingredients: Array[Texture2D] = []
var _middle := Vector2.ZERO
var _font: Font
var _line: Dictionary
var _heading: Dictionary
var _slam := 0.
var _unit := 1.
var _effect := Effects.new(self)
var _dim := ColorRect.new()
var _flow := ColorRect.new()
var _mist := ShaderMaterial.new()
var _sigil := ColorRect.new()
var _runes := ShaderMaterial.new()
var _trim := TextureRect.new()
var _gloss := ShaderMaterial.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for panel: ColorRect in [_dim,_flow]:
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.show_behind_parent = true
		add_child(panel)
		panel.hide()
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mist.shader = FLOW
	_flow.material = _mist
	_runes.shader = SIGIL
	_runes.set_shader_parameter("atlas",Effects.CRESTS)
	_runes.set_shader_parameter("plate",FRAME)
	_runes.set_shader_parameter("illustration",ILLUSTRATION)
	_sigil.material = _runes
	_sigil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sigil.hide()
	add_child(_sigil)
	_gloss.shader = REFLECTION
	_trim.texture = FRAME
	_trim.material = _gloss
	_trim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trim.hide()
	add_child(_trim)
	resized.connect(stop)
	_cfg = GameDB.bal("fx_combo", {})
	set_process(false)
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			stop())


func _n(key: String) -> float:
	return float(_cfg.get(key, 0.0))


func _has_point(point: Vector2) -> bool:
	return is_playing() and absf(point.y-_middle.y) <= 108.*_unit


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		accept_event()
		stop()


func play(title: String, combo: String, origin: Vector2, parts: Dictionary = {}, recipe := "") -> void:
	stop()
	_title = title
	_name = combo
	_origin = origin
	_font = get_theme_default_font()
	_unit = minf(1.,minf(size.x/720.,_n("band_height")/176.))
	_middle = Vector2(size.x*0.5,minf(maxf(size.y*_n("band_at"),origin.y*2.+99.*_unit),size.y-FOOT*_unit))
	_slam = _n("wipe_sec") + _n("slam_sec")*0.7
	_heading = _measure(_title,int(_n("title_font")),217.,24.)
	_line = _measure(_name,int(_n("name_font")),NAME_WIDTH,54.)
	_effect.begin(recipe,Tone.tone(GameDB.tower_parts.get(parts.get("body",""),{})))
	_accent = _effect.accent
	_dim.color = Color(INK,0.)
	_dim.show()
	_flow.size = Vector2(720.,640.)*maxf(_unit,size.x/720.)
	_flow.position = _middle-_flow.size*0.5
	_mist.set_shader_parameter("lattice",NoiseLattice.texture())
	_mist.set_shader_parameter("style",_effect._crest+1)
	_mist.set_shader_parameter("aura",_accent)
	_mist.set_shader_parameter("light",_effect.edge)
	_mist.set_shader_parameter("strength",0.)
	_flow.show()
	_gloss.set_shader_parameter("lattice",NoiseLattice.texture())
	_gloss.set_shader_parameter("style",_effect._crest+1)
	_gloss.set_shader_parameter("aura",_accent)
	_gloss.set_shader_parameter("edge",_effect.edge)
	_gloss.set_shader_parameter("timing",Vector3.ZERO)
	_trim.visible = _effect._crest>=0
	_runes.set_shader_parameter("glyph",_effect._crest)
	_runes.set_shader_parameter("aura",_accent)
	_runes.set_shader_parameter("edge",_effect.edge)
	_runes.set_shader_parameter("phase",Vector3.ZERO)
	_sigil.visible = _effect._crest>=0 and _effect._crest<MOTIFS.size()
	if _sigil.visible:
		_runes.set_shader_parameter("motif",MOTIFS[_effect._crest])
	_ingredients.clear()
	if parts.has("body") and parts.has("weapon"):
		_ingredients.assign([TowerArt.texture(parts.body),TowerArt.texture(parts.weapon,1)])
	_t = 0.0
	_sparks.clear()
	_sizes.resize(int(_n("sparks")))
	_rng.randomize()
	for i: int in int(_n("sparks")):
		var right := 1. if i%2==0 else -1.
		var velocity := Vector2(right*_rng.randf_range(0.11,0.59),_rng.randf_range(-0.4,0.46))*_n("spark_speed")
		velocity.y -= _n("spark_lift")
		_sparks.append({"velocity":velocity, "side":right, "delay":_rng.randf_range(0.,0.17),
				"offset":Vector2(right*_rng.randf_range(46.,239.),-61. if i%4<2 else 59.),
				"life":_rng.randf_range(0.35,0.83),"extent":_rng.randf_range(0.5,1.3)*_n("spark_size")})
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(true)
	queue_redraw()


func _measure(txt: String, px: int, width: float, height: float) -> Dictionary:
	var length_px := _font.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var ratio := minf(width/maxf(1.,length_px),height/_font.get_height(px))
	px = maxi(12,mini(px,floori(px*ratio)))
	length_px = _font.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	while px>12 and length_px>width:
		px -= 1
		length_px = _font.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	return {"px":px,"width":length_px,"baseline":(_font.get_ascent(px)-_font.get_descent(px))*0.5}


func is_playing() -> bool:
	return _t >= 0.0


func stop() -> void:
	if not is_playing():
		return
	_t = -1.0
	_dim.hide()
	_flow.hide()
	_trim.hide()
	_sigil.hide()
	_effect.clear()
	_sparks.clear()
	_ingredients.clear()
	_tails.clear()
	_colors.clear()
	_sizes.clear()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)
	queue_redraw()


func length() -> float:
	return _n("wipe_sec") + _n("slam_sec") + _n("hold_sec") + _n("fade_sec")


func name_scale() -> float:
	var k := clampf((_t - _n("wipe_sec")) / maxf(0.001, _n("slam_sec")), 0.0, 1.0)
	if k < 0.7:
		return lerpf(SLAM_FROM, SLAM_OVER, k / 0.7)
	return lerpf(SLAM_OVER, 1.0, (k - 0.7) / 0.3)


func _process(delta: float) -> void:
	if not is_playing():
		return
	var before := _t
	_t += delta
	if _t >= length():
		stop()
		return
	_effect.cues(before-_slam,_t-_slam)
	queue_redraw()


func _glint(tex: Texture2D, at: Vector2, extent: Vector2, tone: Color, strength: float) -> void:
	if strength>0.002:
		draw_texture_rect(tex,Rect2(at-extent*0.5,extent),false,Color(tone,strength))


func _spin(tex: Texture2D, at: Vector2, diameter: float, angle: float, color: Color, strength: float) -> void:
	if strength<=0.002:
		return
	draw_set_transform(at,angle)
	_glint(tex,Vector2.ZERO,Vector2.ONE*diameter,color,strength)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	if not is_playing():
		return
	var age := _t-_slam
	var fade := smoothstep(0.,_n("fade_sec"),length()-_t)
	var impact := (1. - smoothstep(0.,_n("flash_sec"),absf(age)))*Calm.light()
	var echo := _effect.pulse(age)
	var appear := smoothstep(0.065,_slam*0.86,_t)
	var shake := _n("shake_px")*Calm.shake()
	var amplitude := (1.-smoothstep(0.,_n("shake_sec"),age))*shake
	var center := _middle + Vector2(0.,12.*(1.-fade)+14.*(1.-appear))
	if age>0.:
		center.y += sin(63.*age)*amplitude*0.53
		center += _effect.recoil(age)*shake*_unit
	var scale_now := _unit*(0.84 + 0.16*appear + 0.019*impact + 0.014*echo)
	var grow := smoothstep(0.,_n("burst_sec"),_t)
	var flare := (1.-grow)*fade
	_dim.color = Color(INK,0.48*appear*fade)
	_trim.position = center-HALF*scale_now
	_trim.size = 2.*HALF*scale_now
	_sigil.size = Vector2.ONE*(236.*scale_now)
	_sigil.position = center+Effects.HUB*scale_now-_sigil.size*0.5
	var timing := Vector3(age,maxf(impact,echo),appear*fade)
	_runes.set_shader_parameter("phase",timing)
	_gloss.set_shader_parameter("timing",timing)
	_mist.set_shader_parameter("age",age)
	_mist.set_shader_parameter("pulse",impact+echo*0.92)
	_mist.set_shader_parameter("strength",appear*fade)
	_spin(BEAM,_origin,260.+140.*grow,_t*_n("ray_spin"),_accent,0.67*flare)
	_spin(DIAL,_origin,163.+130.*grow,-_t*1.42,HOT,0.71*flare)
	_glint(SOFT,_origin,Vector2(223,245),_accent,0.44*flare)
	if appear>0.:
		_effect.draw(center,scale_now,age,appear*fade,maxf(impact,echo))
		if age>0.:
			_shower(center,age,fade)
		draw_set_transform(center,0.,Vector2.ONE*scale_now)
		if _sigil.visible:
			var metal := Color.WHITE.lerp(_effect.edge,0.63)
			_glint(CRADLE,Vector2(0.,-110.),Vector2(376.,126.),metal,appear*fade)
			var shine := (0.24+0.68*maxf(impact,echo))*appear*fade
			for side: float in [-1.,1.]:
				_glint(STAR,Vector2(side*112.,-119.),Vector2(46.,26.),_effect.edge,shine)
		_glint(FRAME,Vector2.ZERO,2.*HALF,Color.WHITE,appear*fade)
		_inlay(appear*fade,maxf(impact,echo))
		draw_set_transform(Vector2.ZERO)
	for i: int in 2:
		var side := -1. if i==0 else 1.
		var at := center+Vector2.RIGHT*side*254.*scale_now
		_socket(at,side,i,scale_now,fade,maxf(impact,echo))
	if appear>0.:
		_inscription(center,scale_now,appear*fade,maxf(impact,echo),age)
		_effect.foreground()


func _inlay(alpha: float, pulse: float) -> void:
	for side: float in [-1.,1.]:
		var end := side*(float(_heading.width)*0.5+17.)
		if absf(end)<110.:
			var start := Vector2(side*142.,-22.5)
			var line := PackedVector2Array([start+Vector2.UP*1.5,Vector2(end,-24.),Vector2(end+side*14.,-21.),start+Vector2.DOWN*1.5])
			draw_polygon(line,PackedColorArray([Color(GOLD,alpha),Color(HOT,alpha),Color(GOLD,alpha),Color("916036",alpha)]))
		for v: float in [-1.,1.]:
			var joint := Vector2(side*32.,v*69.)
			var tip := Vector2(side*188.,v*69.)
			var path := PackedVector2Array([joint,Vector2(side*66.,v*64.),Vector2(side*122.,v*64.),tip])
			var edge := Color(_effect.edge,alpha*0.82)
			var low := Color(_accent,alpha*0.58)
			draw_polyline_colors(path,PackedColorArray([low,edge,edge,low]),2.,true)
			var travel := smoothstep(0.,0.55,_t-_slam)
			if travel>0. and travel<1.:
				var x := travel*3.
				var guide := path[floori(x)].lerp(path[ceili(x)],fmod(x,1.))
				_glint(STAR,guide,Vector2(53.,21.),HOT,alpha*sin(travel*PI))
		var point := Vector2(side*254.,0.)
		draw_arc(point,47.,0.,TAU,56,Color(_effect.edge,alpha*0.77),1.7,true)
		_gem(point+Vector2(side*63.,0.),Vector2(11.,11.),alpha)
		_gem(point-Vector2(side*66.,0.),Vector2(9.,9.),alpha)
		_glint(STAR,point+Vector2(side*63.,0.),Vector2(48.,32.),_effect.edge,(0.33+pulse*0.52)*alpha)
	for y: float in [-74.,74.]:
		_gem(Vector2(0.,y),Vector2(17.,10.),alpha)
		_glint(SOFT,Vector2(0.,y),Vector2(98.,33.),_accent,alpha*0.46)


func _gem(at: Vector2, extent: Vector2, alpha: float) -> void:
	var x := Vector2.RIGHT*extent.x
	var y := Vector2.DOWN*extent.y
	var points := PackedVector2Array([at-x,at-y,at+x,at+y])
	var dark := _accent.lerp(INK,0.48)
	draw_polygon(points,PackedColorArray([Color(_accent,alpha),Color(_effect.edge,alpha),Color(_accent,alpha),Color(dark,alpha)]))
	draw_colored_polygon(PackedVector2Array([at-y,at+x,at-x*0.23]),Color(_effect.edge,alpha*0.87))
	draw_colored_polygon(PackedVector2Array([at-y,at-x,at-x*0.23]),Color(Color.WHITE,alpha*0.65))
	draw_colored_polygon(PackedVector2Array([at-x*0.23,at+x,at+y]),Color(dark,alpha*0.54))


func _path(to: Vector2, side: float, k: float) -> Vector2:
	var control := Vector2(lerpf(_origin.x,to.x,0.56)+side*95.,_origin.y+17.)
	return _origin.lerp(control,k).lerp(control.lerp(to,k),k)


func _socket(at: Vector2, side: float, index: int, zoom: float, fade: float, impact: float) -> void:
	var k := smoothstep(0.,_slam*0.96,_t)
	var point := _path(at,side,k)
	var ink := _accent if index==0 else _effect.edge
	if _t<_slam+0.13:
		for j: int in 14:
			var tail := j/14.
			var place := _path(at,side,maxf(0.,k-0.23*tail))
			var strength := (1.-tail)*(1.-smoothstep(_slam-0.06,_slam+0.12,_t))
			_glint(SOFT,place,Vector2.ONE*(32.-12.*tail),ink,strength)
		_glint(STAR,point,Vector2.ONE*(64.+impact*53.),HOT,1.-smoothstep(0.,0.13,_t-_slam))
	_glint(SOFT,point,Vector2.ONE*119.*zoom,ink,fade*0.85)
	if k>=0.98:
		_spin(DIAL,at,88.*zoom,side*_t*1.73,ink,fade*0.82)
		var cursor := at+Vector2.RIGHT.rotated(_t*3.24*side+1.56)*51.5*zoom
		_glint(STAR,cursor,Vector2.ONE*28.,HOT,0.92*fade)
		var front := clampf((_t-_slam)/0.35,0.,1.)
		if front>0. and front<1.:
			draw_arc(at,(51.+front*51.)*zoom,0,TAU,52,Color(ink,pow(1.-front,2.)*0.88),3.-1.8*front,true)
		var charge := smoothstep(_slam,_slam+0.22,_t)
		if charge>0. and charge<1.:
			var tip := at + Vector2(-side*(46.+196.*charge),-48.*sin(PI*charge)-65.*charge)*zoom
			_glint(STAR,tip,Vector2(78.,35.)*zoom,ink,sin(PI*charge)*fade)
	if index<_ingredients.size() and _ingredients[index]!=null:
		var art := _ingredients[index]
		var extent := art.get_size()*zoom*(25.+49.*k+5.*impact)/maxi(art.get_width(),art.get_height())
		_glint(art,point+Vector2.DOWN*3.,extent,INK,k*fade)
		_glint(art,point,extent,Color.WHITE,fade*smoothstep(0.15,0.86,k))
	_spin(STAR,at+Vector2(-side*28.,-32.)*zoom,29.+13.*sin(7.*_t+side),_t*1.3,HOT,k*fade)


func _inscription(center: Vector2, zoom: float, alpha: float, impact: float, age: float) -> void:
	var halo := (1.-smoothstep(0.,0.22,absf(age)))
	var sweep := smoothstep(0.,0.89,age)
	var top := center+Vector2.UP*74.*zoom
	var title_at := center+Vector2.UP*26.*zoom
	_glint(SOFT,center,Vector2(456.,107.)*zoom,_accent,0.22*alpha)
	_glint(SOFT,top,Vector2(568.,61.)*zoom,GOLD,impact*alpha)
	_spin(STAR,top,(21.+halo*46.)*zoom,_t,HOT,alpha)
	if sweep>0. and sweep<1.:
		for side: float in [-1.,1.]:
			var guide := top+Vector2(side*230.*sweep,7.*sweep)*zoom
			_glint(STAR,guide,Vector2(75.,36.),HOT,alpha*sin(sweep*PI))
	_text(_heading,_title,title_at,zoom,Color("ffe9af"),alpha)
	var s := minf(1.+0.21*(name_scale()-1.),(NAME_WIDTH+5.)/maxf(1.,_line.width))
	var amount := smoothstep(_n("wipe_sec"),_slam-0.036,_t)*alpha
	var center_name := center+Vector2.DOWN*14.*zoom
	_text(_line,_name,center_name,zoom*s,_effect.edge.lerp(Color.WHITE,halo*0.88+0.09),amount)
	_glint(STAR,center+Vector2.DOWN*71.*zoom,Vector2(81.,46.)*zoom,_accent,alpha*(0.4+impact*0.5))


func _text(info: Dictionary, words: String, at: Vector2, zoom: float, color: Color, alpha: float) -> void:
	var origin := Vector2(-info.width*0.5,info.baseline)
	draw_set_transform(at,0.,Vector2.ONE*zoom)
	draw_string_outline(_font,origin,words,HORIZONTAL_ALIGNMENT_LEFT,-1,info.px,7,Color(INK,alpha))
	draw_string(_font,origin,words,HORIZONTAL_ALIGNMENT_LEFT,-1,info.px,Color(color,alpha))
	draw_set_transform(Vector2.ZERO)


func _shower(center: Vector2, age: float, fade: float) -> void:
	if age>1.:
		return
	var gravity := Vector2.DOWN*_n("spark_gravity")
	_tails.clear()
	_colors.clear()
	for item: Dictionary in _sparks:
		var a := age-float(item.delay)
		if a<0. or a>=item.life:
			continue
		var velocity: Vector2 = item.velocity
		var at := center+Vector2(item.offset)*_unit
		at += (velocity*a+gravity*a*a*0.5)*_unit
		var k := fade*(1.-a/float(item.life))
		var tint := _accent if velocity.x<0. else _effect.edge
		_tails.append(at-(velocity+gravity*a)*k*0.038)
		_tails.append(at)
		_sizes[_colors.size()] = float(item.extent)*k
		_colors.append(Color(tint,k))
	if _colors.is_empty():
		return
	draw_multiline_colors(_tails,_colors,1.28,true)
	for i: int in _colors.size():
		_glint(SOFT,_tails[i*2+1],Vector2.ONE*25.*_colors[i].a,_colors[i],0.94*_colors[i].a)
	for i: int in _colors.size():
		_glint(STAR,_tails[i*2+1],Vector2.ONE*_sizes[i],HOT,_colors[i].a)
