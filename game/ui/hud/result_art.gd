## 결과 전용 장식. 모서리 금속선과 인장 크기는 유지하고 가운데 면과 세로 장식만 내용에 맞춰 늘린다.
extends Control

const Rails := preload("res://game/ui/hud/result_rails.gd")
const Trim := preload("res://game/ui/side_trim.gd")
const Seal := preload("res://game/app/arrival_seal.gd")
const RUNE := preload("res://art/app/launch/astrolabe.svg")
const GOLD := Color("f5cc7e")
const IVORY := Color("fff1c2")
const BLUE := Color("84daff")
const CORAL := Color("ff9677")
const NIGHT := Color("090f20")
const BRONZE := Color("754329")
const WIDTH := 554
const PAD := 38
const HEAD := 82
var tone := BLUE


func _init(accent: Color) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tone = accent
	var rails := Rails.new(tone,Vector2(PAD,HEAD),34.)
	add_child(rails)
	rails.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _draw() -> void:
	var r := Rect2(-PAD,-HEAD,size.x+PAD*2,size.y+HEAD+34.)
	if r.size.x < 250. or r.size.y < 170.:
		return
	var mid := r.get_center()
	var a := r.position
	var b := r.end
	var high := Color("13223c").lerp(tone,.072)
	for n: int in 4:
		Trim.band(self,r.grow(13.-n*3.),42.-n*3,Color("03061522"),Color("0306154d"))
	Trim.band(self,r.grow(4),33,NIGHT,Color("020613"))
	Trim.band(self,r.grow(2),31,IVORY,BRONZE)
	Trim.band(self,r,30,Color("a46937"),Color("f5c066"))
	Trim.band(self,r.grow(-4),28,NIGHT,Color("1b2a43"))
	Trim.band(self,r.grow(-8),25,Color("6991b6"),Color("92673a"))
	Trim.band(self,r.grow(-10),24,high,Color("080e21"))
	Trim.band(self,Rect2(a+Vector2(13,12),Vector2(r.size.x-26,188)),19,Color(tone,.12),Color(tone,0))
	draw_texture_rect(RUNE,Rect2(Vector2(mid.x-156,a.y+8),Vector2.ONE*312),false,Color(tone,.085))
	Trim._halo(self,mid.x,a.y+84,510,236,Color(tone,.22))
	var top := Vector2(mid.x,a.y+39)
	Trim.band(self,Rect2(top-Vector2(212,34),Vector2(424,68)),33,BRONZE,GOLD)
	Trim.band(self,Rect2(top-Vector2(208,31),Vector2(416,62)),31,Color("233451").lerp(tone,.18),Color("0c142b"))
	Seal.ray(self,top+Vector2(0,-30),Vector2(198,0),IVORY)
	Seal.ray(self,top+Vector2(0,31),Vector2(197,0),IVORY)
	for s: int in [-1,1]:
		var sweep := top+Vector2(s*205.,0)
		Seal.ray(self,sweep,Vector2(46.,0),Color(GOLD,.7))
		Trim.stone(self,top+Vector2(s*179,0),Vector2(6,10),tone)
	var crest := Vector2(mid.x,a.y-25)
	Trim._halo(self,crest.x,crest.y,185,114,Color(tone,.7))
	draw_texture_rect(Seal.BLADE,Rect2(crest-Vector2(66,46),Vector2(132,92)),false)
	Seal.gleam(self,crest,13.,Color(IVORY,.9))
	Seal.ray(self,Vector2(mid.x,b.y-11),Vector2(175.,0),GOLD)


## 별이나 지급 인장에만 짧게 빛을 낸다. 종료 연출 중에는 게임 시간이 멈춰 있다.
static func glint(target: Control, radius: float) -> void:
	var light := Control.new()
	light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	target.add_child(light)
	light.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	light.draw.connect(_glint.bind(light,radius))
	var tw := light.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale()
	tw.tween_method(func(t: float) -> void:
		light.modulate.a = 1.0-t
		light.queue_redraw(), 0., 1., .64)
	tw.tween_callback(light.queue_free)


static func _glint(c: Control, radius: float) -> void:
	var p := c.size*.5
	var k := 1.-c.modulate.a
	var spread := 1.-pow(1.-k,3.)
	Trim._halo(c,p.x,p.y,radius*2.4,radius*1.44,Color(GOLD,.32))
	Seal.ray(c,p,Vector2(radius*(1.1+spread),0),Color(IVORY,.8))
	for i: int in 10:
		var dir := Vector2.from_angle(i*.628+.24)
		var q := p+dir*Vector2(1.,.69)*radius*(.28+spread*(.85+(i%3)*.17))
		Seal.gleam(c,q,3.+(i%3)*2.,IVORY if i%2 else GOLD)


static func chest_trim(chest: Control) -> void:
	var band := Control.new()
	band.show_behind_parent = true
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chest.add_child(band)
	band.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	band.draw.connect(_chest_draw.bind(band))


static func _chest_draw(band: Control) -> void:
	var p := band.size*.5
	Trim._halo(band,p.x,p.y,274,115,Color("ffae366b"))
	for side: int in [-1,1]:
		Seal.ray(band,p+Vector2(131*side,0),Vector2(80,0),Color(GOLD,.57))
		for i: int in 3:
			var pos := p+Vector2(side*(63.+i*17.),0.)
			Trim.stone(band,pos,Vector2(5.-i,9.-2*i),GOLD)
		Seal.gleam(band,p+Vector2(47*side,side*17),6.,IVORY)


static func label(text: String, px: int, ink: Color = IVORY) -> Label:
	var line := HudKit.label(text,px)
	line.add_theme_color_override("font_color",ink)
	line.add_theme_color_override("font_outline_color",Color("000519cc"))
	line.add_theme_constant_override("outline_size",3)
	return line


static func mount(panel: PanelContainer, tone_color: Color, featured := false) -> void:
	var skin := StyleBoxEmpty.new()
	skin.set_content_margin_all(8)
	skin.content_margin_left = 18
	skin.content_margin_right = 18
	panel.add_theme_stylebox_override("panel",skin)
	panel.draw.connect(_mount_draw.bind(panel,tone_color,featured))


static func _mount_draw(panel: PanelContainer, tint: Color, featured: bool) -> void:
	var r := Rect2(Vector2.ZERO,panel.size)
	var mid := r.get_center()
	var cut := 15. if featured else 11.
	var base := Color("101a32")
	Trim.band(panel,r,cut,tint if featured else tint.darkened(.5),tint.darkened(.64))
	Trim.band(panel,r.grow(-1.8),cut-1.,base.lerp(tint,.15 if featured else .04),Color("0a1224"))
	Seal.ray(panel,Vector2(mid.x,1),Vector2(mid.x*.81,0),Color(tint,.86))
	for side: int in [-1,1]:
		var p := mid+Vector2(side*(mid.x-5.),0)
		Trim.stone(panel,p,Vector2(3,7),tint)


static func action(b: Button, primary: bool, tint: Color, compact := false) -> void:
	b.custom_minimum_size.y = 78. if compact else 86.
	for key: String in ["normal","hover","pressed","disabled","focus"]:
		b.add_theme_stylebox_override(key,StyleBoxEmpty.new())
	b.add_theme_constant_override("outline_size",0 if primary else 3)
	var ink := Color("311a11") if primary else Color("edf7ff")
	for key: String in ["font_color","font_pressed_color","font_hover_color","font_focus_color"]:
		b.add_theme_color_override(key,ink)
	b.add_theme_color_override("font_disabled_color",Color(ink,.65))
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.show_behind_parent = true
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(layer)
	layer.draw.connect(_action_draw.bind(layer,b,primary,tint))
	b.draw.connect(layer.queue_redraw)


static func offer(b: Button, jackpot: bool) -> void:
	var ink := GOLD if jackpot else Color("72e7dd")
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.show_behind_parent = true
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(layer)
	layer.draw.connect(_offer_draw.bind(layer,b,ink,jackpot))
	b.draw.connect(layer.queue_redraw)


static func _offer_draw(layer: Control,b: Button,ink: Color,jackpot: bool) -> void:
	var r := Rect2(Vector2.ZERO,b.size)
	var center := r.get_center()
	var top := Color("774419") if jackpot else Color("144355")
	var low := Color("361d18") if jackpot else Color("071f33")
	if b.disabled or b.is_pressed():
		top = top.darkened(.27)
		ink = ink.darkened(.27)
	var x := 46.
	Trim.band(layer,r,17,ink,ink.darkened(.53))
	Trim.band(layer,r.grow(-2.),16,NIGHT,NIGHT)
	Trim.band(layer,r.grow(-4.),14,top,low)
	Seal.ray(layer,Vector2(center.x,3),Vector2(220,0),Color(ink,.87))
	Trim._halo(layer,x,center.y,118,89,Color(ink,.41))
	for a: int in 2:
		var p := Vector2(x if a==0 else b.size.x-x,center.y)
		if a==0:
			layer.draw_circle(p,29.,Color(NIGHT,.61))
			layer.draw_arc(p,28.,0,TAU,48,ink,2,true)
			layer.draw_arc(p,32.,-.88,1.5,24,Color(ink,.8),1.4,true)
			layer.draw_arc(p,32.,2.26,4.64,24,Color(ink,.8),1.4,true)
		else:
			Trim.stone(layer,p,Vector2(9,15),ink)
			Trim.stone(layer,p+Vector2(15,0),Vector2(3,6),GOLD)
			Trim.stone(layer,p-Vector2(15,0),Vector2(3,6),GOLD)
			Seal.gleam(layer,p,12,Color(ink,.9))


static func _action_draw(layer: Control, b: Button, primary: bool, tint: Color) -> void:
	var pressed := b.is_pressed() and not b.disabled
	var c := tint if not primary else GOLD
	var active := 1.0 if b.is_hovered() else 0.
	var top := Color("ffdf84") if primary else Color("1f3853").lerp(tint,.13)
	var bottom := Color("df851e") if primary else Color("101b32")
	var r := Rect2(0,3 if pressed else 0,b.size.x,b.size.y-3.)
	if pressed:
		top = top.darkened(.2)
	if b.disabled:
		top = top.lerp(NIGHT,.55)
		bottom = bottom.lerp(NIGHT,.55)
		c = c.darkened(.34)
	Trim.band(layer,r.grow_individual(0,0,0,3),17,BRONZE if primary else NIGHT,NIGHT)
	Trim.band(layer,r,17,IVORY if primary else c,c.darkened(.5))
	Trim.band(layer,r.grow(-2.5),15,Color("915128") if primary else NIGHT,NIGHT)
	Trim.band(layer,r.grow(-4.5),14,top.lightened(.08*active),bottom)
	var p := r.get_center()
	Seal.ray(layer,p-Vector2(0,p.y-6.),Vector2(.85*p.x,0),IVORY if primary else c)
	for s: int in [-1,1]:
		var anchor := p+Vector2(s*(p.x-15),0)
		Trim.stone(layer,anchor,Vector2(4,7),IVORY if primary else c)
