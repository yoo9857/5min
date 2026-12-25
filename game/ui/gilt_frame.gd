## 게임 안 모든 창의 금장식 틀: 전투의 결과 · 일시정지 · 전투 정보와 로비 창(side_skin.gd). 내용 칸과 같은 자리에 놓으면 그 둘레로 pad · foot 만큼 밖에 그린다.
## 모서리 잎사귀와 제목 명판의 크기는 유지하고 가운데 면만 내용에 맞춰 늘린다.
extends Control

const Plate := preload("res://game/ui/gilt_plate.gd")
const Rails := preload("res://game/ui/gilt_rails.gd")
const Trim := preload("res://game/ui/side_trim.gd")
const Seal := preload("res://game/app/arrival_seal.gd")
const RUNE := preload("res://art/app/launch/astrolabe.svg")
const GOLD := Color("f5cc7e")
const IVORY := Color("fff1c2")
const CORAL := Color("ff9677")
const NIGHT := Color("090f20")
const BRONZE := Color("754329")
const WIDTH := 554
const PAD := 38
const HEAD := 82
const FOOT := 34.0
## 제목 띠: 잎사귀 테에 결과 색 바탕
const TITLE := Vector2(436, 76)
## 제목 자리에 잠시 뜨는 수령 내역의 명판
const NOTE := Vector2(464, 88)
var tone := GOLD
var _crest := true
var _pad: Vector2
var _foot: float
var _title := Control.new()
var _noting := false


## crest = 위쪽 날개 문장 (결과 창에만) · pad = 내용에서 테까지 (좌우, 위) · title_at = 내용 위 끝에서 명판 가운데까지
func _init(accent: Color, crest := true, pad := Vector2(PAD, HEAD), foot := FOOT, title_at := 39.0 - HEAD) -> void:
	_crest = crest
	_pad = pad
	_foot = foot
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tone = accent
	var rails := Rails.new(tone,pad,foot)
	add_child(rails)
	rails.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)
	_title.anchor_left = .5
	_title.anchor_right = .5
	_title.offset_top = title_at-TITLE.y*.5
	_title.draw.connect(_title_draw.bind(_title))


## 제목 대신 수령 내역을 보이는 동안은 넓은 판으로
func note(on: bool) -> void:
	_noting = on
	_title.queue_redraw()


func _title_draw(title: Control) -> void:
	if _noting:
		Plate.paint(title,"stat",Rect2(Vector2(-NOTE.x*.5,(TITLE.y-NOTE.y)*.5),NOTE),Plate.STAT_SCALE)
		return
	var r := Rect2(Vector2(-TITLE.x*.5,0),TITLE)
	Trim.band(title,r.grow_individual(-12,-9,-12,-9),28,Color("0e1b36").lerp(tone,.13),Color("14284a").lerp(tone,.34))
	Trim._halo(title,0,TITLE.y*.86,TITLE.x*.8,TITLE.y*.8,Color(tone,.32))
	Plate.paint(title,"name",r)


func _draw() -> void:
	var r := Rect2(-_pad.x,-_pad.y,size.x+_pad.x*2,size.y+_pad.y+_foot)
	if r.size.x < 250. or r.size.y < 170.:
		return
	var mid := r.get_center()
	var a := r.position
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
	if not _crest:
		return
	var crest := Vector2(mid.x,a.y-25)
	Trim._halo(self,crest.x,crest.y,185,114,Color(tone,.7))
	draw_texture_rect(Seal.BLADE,Rect2(crest-Vector2(66,46),Vector2(132,92)),false)
	Seal.gleam(self,crest,13.,Color(IVORY,.9))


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


static func label(text: String, px: int, ink: Color = IVORY) -> Label:
	var line := HudKit.label(text,px)
	line.add_theme_color_override("font_color",ink)
	line.add_theme_color_override("font_outline_color",Color("000519cc"))
	line.add_theme_constant_override("outline_size",3)
	return line
