## 실제 전장과 표식 위치는 tools/verify/boss_guide_field.gd에서 함께 촬영한다.
extends Control

signal phase_changed(index: int)

const FIELD := "res://art/raid/guide_field.png"
const GLYPH := preload("res://art/gacha/circle_outer.png")
const FLARE := preload("res://art/gacha/spark_star.png")
const GLOW := preload("res://art/gacha/spark_dot.png")
const FOOT := preload("res://art/story/foot_done.png")
const BLUE := Color("8ff5ff")
const GOLD := Color("ffdb6d")
const INK := Color("081828")
const STEP := 2.20
const TONES := [BLUE,Color("ffae88"),GOLD]

var pads: Array[Button] = []
var layout: MapLayout
var _field: Texture2D
var _uv: Array[Vector2] = []
var _clock := 0.0
var _only := -1
var _cue: Label
var _hold := 0.0
var _pictures: Array[AtlasTexture] = []
var avatar: Texture2D
var _phase := -1
var _tips: Array[String] = []


func _ready() -> void:
	set_process(false)
	clip_contents = true
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var title := UiTheme.label(T.t("boss.name"), 26, Color("ffebb2"))
	_headline(title,false)
	_cue = UiTheme.label("",23,Color.WHITE)
	_headline(_cue,true)
	for i: int in 2:
		var b := Button.new()
		b.size = Vector2(100, 86)
		b.flat = true
		b.focus_mode = FOCUS_NONE
		b.set_meta("no_click_fx", true)
		b.accessibility_name = T.t("boss.ready.moon" if i == 0 else "boss.ready.sun")
		b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for state: String in ["hover", "pressed", "hover_pressed", "normal"]:
			b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		b.pressed.connect(replay.bind(i))
		b.hide()
		add_child(b)
		pads.append(b)
	resized.connect(_place)


func _headline(label: Label, bottom: bool) -> void:
	add_child(label)
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_constant_override("outline_size", 5)
	label.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE if bottom else PRESET_TOP_WIDE)
	label.offset_left = 8
	label.offset_right = -8
	label.offset_top = -48 if bottom else 3
	label.offset_bottom = -1 if bottom else 48
	label.clip_text = true


func prepare(intro := true) -> void:
	if layout == null:
		var config: Dictionary = GameDB.bal("boss",{})
		if config.get("pads",[]).size()==2 and config.get("boss_at",[]).size()==2:
			layout = GameDB.layout_for_raid()
		if layout == null:
			_cue.text = T.t("boss.error.map")
			return
		_field = load(FIELD)
		_pictures = [RaidDragonView.picture(false),RaidDragonView.picture(true)]
		var anchors: Dictionary = JsonIO.read("res://art/raid/guide_field.json").data
		_uv.assign(MapLayout.points(anchors.anchors))
		_hold = float(config.hold_sec)
		_tips = [T.t("boss.ready.guide",["%.1f" % _hold]),T.t("boss.ready.dodge"),T.t("boss.ready.strike")]
		_place()
	if intro:
		replay()
	else:
		_only = -1
		_clock = 0.0
		set_process(false)
		_change(0)
		queue_redraw()


func _place() -> void:
	if _uv.is_empty():
		return
	for i: int in 2:
		pads[i].position = _at(i+1)-pads[i].size*0.5
		pads[i].show()
	_fit_tip()
	queue_redraw()


func _fit_tip() -> void:
	if size.x<=0 or _cue==null:
		return
	var font := _cue.get_theme_font("font")
	var px := 23
	while px>16 and font.get_string_size(_cue.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>size.x-28:
		px -= 1
	_cue.add_theme_font_size_override("font_size",px)


## 가로세로 비율을 지켜 작은 기기에서는 위아래만 잘라낸다.
func _field_rect() -> Rect2:
	var room := Vector2(size.x,size.y-32)
	var art := _field.get_size()
	var extent := art*maxf(room.x/art.x,room.y/art.y)
	return Rect2((room-extent)*Vector2(0.5,0.405),extent)


func _at(index: int) -> Vector2:
	var rect := _field_rect()
	return rect.position+_uv[index]*rect.size


func _change(index: int) -> void:
	_phase = index
	_cue.text = _tips[index]
	_cue.add_theme_color_override("font_color",TONES[index])
	_fit_tip()
	phase_changed.emit(index)


func replay(index := -1) -> void:
	_only = index
	play_from(0)


func play_from(index: int) -> void:
	if layout == null:
		return
	_clock = STEP*index
	_change(index)
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		set_process(false)
		return
	_clock = minf(_clock+delta,3*STEP)
	var index := mini(2,int(_clock/STEP))
	if index!=_phase:
		_change(index)
	if _clock>=3*STEP:
		set_process(false)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	if layout==null or size.y<100 or _field==null:
		return
	draw_texture_rect(_field,_field_rect(),false)
	draw_rect(Rect2(0,size.y-32,size.x,32),INK)
	_shade(0,74,Color("0b091ed9"),Color("140c2000"))
	_shade(size.y-80,size.y-32,Color("060e1a00"),INK)
	var time := clampf(_clock/STEP-_phase,0.0,1.0)
	var struck := _phase==2 and time>0.26 and time<0.56
	var feet := _at(0)
	var height := minf(324.0,(feet.y-29.0)*1.94)
	var body := Rect2(feet-RaidDragonView.feet()*height,Vector2.ONE*height)
	var heart := body.position+body.size*RaidDragonView.heart(struck)
	_ground_shadow(feet,height*0.54)
	_sprite(GLOW,body.get_center(),height*1.08,Color("ff652b91"))
	draw_texture_rect(_pictures[1 if struck else 0],body,false)
	var side := maxi(0,_only)
	var from := _at(side+1)
	var radius := clampf(_field_rect().size.x*0.065,34,44)
	var danger := minf(87.0,maxf(radius+15.0,size.y-from.y-52.0))
	var exit := from+Vector2(-0.48 if side==0 else 0.48,-0.88)*(danger+33)
	if _phase==1:
		draw_set_transform(from,0,Vector2(1.0,clampf((size.y-from.y-52)/danger,0.72,1.0)))
		draw_circle(Vector2.ZERO,danger,Color("e42f2048"),true,-1,true)
		draw_arc(Vector2.ZERO,danger,0,TAU,72,Color("ff6249"),3,true)
		draw_arc(Vector2.ZERO,danger-6,-PI/2,TAU*time-PI/2,72,Color("ffecac"),3,true)
		draw_set_transform(Vector2.ZERO)
	for i: int in 2:
		_plate(_at(1+i),i,radius,i==side and _phase==0,time)
	var tone := BLUE if side==0 else GOLD
	if _phase==0:
		var arrival := maxf(0.25,0.84-_hold/STEP)
		var start := _at(3)
		if start.y>size.y-64:
			start = Vector2(size.x*0.5,size.y-76)
		var here := start.lerp(from,smoothstep(0.0,arrival,time))
		draw_dashed_line(start,from,Color("fff2bd"),2.5,7.0,true,false)
		var charge := clampf((time-arrival)*STEP/maxf(0.01,_hold),0.0,1.0)
		if charge>0:
			draw_arc(from,radius+6,-PI/2,charge*TAU-PI/2,64,Color.WHITE,5,true)
		_marker(here)
	elif _phase==1:
		var here := from.lerp(exit,smoothstep(0.06,0.59,time))
		draw_dashed_line(from,exit,Color.WHITE,3,9,true,false)
		_marker(here)
		var mouth := heart-Vector2(0,height*0.055)
		var head := mouth.lerp(from,smoothstep(0.38,0.88,time))
		_ray(mouth,head,Color("ff6626"))
		if time>0.9:
			_sprite(GLOW,from,2.4*danger,Color("ff8629"))
	else:
		_marker(exit)
		var head := from.lerp(heart,smoothstep(0,0.29,time))
		if time<0.33:
			_ray(from,head,tone)
		var focus := 22+12*(1.0-smoothstep(0.26,0.6,time))
		for j: int in 4:
			var angle := j*PI*0.5+time
			draw_arc(heart,focus,angle,angle+1.02,16,GOLD,3,true)
	_sprite(GLOW,heart,56 if _phase==2 else 32,BLUE)
	_sprite(FLARE,heart,29 if _phase==2 else 15,Color.WHITE)
	draw_rect(Rect2(0,size.y-3,size.x*(_clock/(STEP*3)),3),TONES[_phase])


func _marker(at: Vector2) -> void:
	_sprite(GLOW,at,62,INK)
	if not avatar is AtlasTexture:
		_sprite(FOOT,at,36,Color.WHITE)
		return
	var portrait := avatar as AtlasTexture
	var edge := PackedVector2Array()
	var uv := PackedVector2Array()
	for i: int in 32:
		var v := Vector2.from_angle(TAU*i/32.0)
		edge.append(at+v*19)
		uv.append((portrait.region.get_center()+v*portrait.region.size*0.5)/portrait.atlas.get_size())
	draw_circle(at,24,INK,true,-1,true)
	draw_circle(at,22,GOLD,true,-1,true)
	draw_polygon(edge,PackedColorArray([Color.WHITE]),uv,portrait.atlas)


func _ray(a: Vector2,b: Vector2,tone: Color) -> void:
	var tail := b.lerp(a,0.74)
	if tail.distance_to(b)>1.0:
		var side := (b-tail).normalized().orthogonal()
		var strand := PackedVector2Array()
		for i: int in 15:
			var t := i/14.0
			var center := tail.lerp(b,t)+side*sin(t*11-_clock*21)*sin(t*PI)*3.5
			strand.append(center)
			_sprite(GLOW,center,14+32*t,Color(tone,0.22+0.64*t))
			_sprite(GLOW,center,5+14*t,Color("fff0c6"))
		draw_polyline(strand,Color("fff8d9"),2.0,true)
	_sprite(GLOW,b,92,tone)
	_sprite(FLARE,b,34,Color.WHITE)


func _shade(top: float, bottom: float, a: Color, b: Color) -> void:
	draw_polygon(PackedVector2Array([Vector2(0, top), Vector2(size.x, top), Vector2(size.x, bottom), Vector2(0, bottom)]), PackedColorArray([a, a, b, b]))


func _sprite(texture: Texture2D, center: Vector2, span: float, tint: Color) -> void:
	draw_texture_rect(texture, Rect2(center - Vector2.ONE * span * 0.5, Vector2.ONE * span), false, tint)


func _ground_shadow(at: Vector2, span: float) -> void:
	var extent := Vector2(span * 1.6, span * 0.38)
	draw_texture_rect(GLOW, Rect2(at - extent * 0.5, extent), false, Color("030519f0"))


func _plate(at: Vector2, index: int, radius: float, active: bool, time: float) -> void:
	var tone := BLUE if index == 0 else GOLD
	var dark := Color("113865") if index == 0 else Color("63300e")
	_sprite(GLOW, at, radius * (4.7 if active else 3.0), tone)
	draw_circle(at, radius + 2, INK, true, -1, true)
	draw_circle(at, radius, dark, true, -1, true)
	_sprite(GLYPH, at, radius * 2.2, tone)
	draw_arc(at, radius - 1, 0, TAU, 64, tone, 2.5, true)
	if active:
		draw_arc(at, radius + 5.0 + 6 * sin(time * PI), 0, TAU, 64, Color.WHITE, 3, true)
	if index == 0:
		draw_circle(at, radius * 0.49, tone, true, -1, true)
		draw_circle(at + Vector2(0.18, -0.14) * radius, radius * 0.41, dark, true, -1, true)
	else:
		draw_circle(at, radius * 0.31, tone, true, -1, true)
		for i: int in 8:
			var ray := Vector2.from_angle(float(i) * TAU / 8.0) * radius
			draw_line(at + ray * 0.4, at + ray * 0.59, tone, 3, true)
