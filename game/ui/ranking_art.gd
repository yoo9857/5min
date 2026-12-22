## 랭킹 전용 금속 틀, 시상대와 목록. 순위는 응답 순서대로 보관하고 시상대의 위치만 바꾼다.
extends RefCounted

const Trim := preload("res://game/ui/side_trim.gd")
const BattleArt := preload("res://game/app/pages/story_shortcut.gd")
const Hall := preload("res://game/ui/hall_frame.gd")
const DETAILS := preload("res://art/collection/trim/rank_fittings.svg")
const WREATH := preload("res://art/collection/trim/rank_laurel.svg")
const STAR := preload("res://art/story/star_on.png")
const RAYS := preload("res://art/gacha/rays_thin.png")
const FLAG := preload("res://art/story/flag_boss.png")
const GOLD := Color("ffda83")
const WHITE := Color("fff5da")
const ICE := Color("c5dcff")
const JADE := Color("6dffdf")
const NAVY := Color("080f21")
const STEEL := Color("516c91")
const MEDALS := [Color("ffcf66"),Color("d1e9ff"),Color("ffa879")]
const STEP := 76.
const HEIGHT := 296.
const REGALIA := preload("res://game/ui/ranking_medal.gdshader")
const MEDAL_SIZES := [196.,168.,161.]
const FACES := ["swordsman","mage","knight","berserker","lancer","paladin","assassin",
	"priest","warlock","frost_witch","druid","pyromancer","bellkeeper","archivist"]
const GAP := 5.


class Table extends Container:
	var podium := false
	var pitch := STEP+GAP

	func fit_height(room: float) -> void:
		if not podium or room<HEIGHT+71.:
			return
		var free := room-HEIGHT
		var count := maxi(1,floori(free/(STEP+GAP)))
		if free/count>95.:
			count += 1
		var next := clampf(floorf(free/count),71.,95.)
		if pitch!=next:
			pitch = next
			update_minimum_size()
			queue_sort()

	func _get_minimum_size() -> Vector2:
		var rest := get_child_count() - (3 if podium else 0)
		var height := HEIGHT+GAP if podium else 0.
		return Vector2(0.,maxf(0.,height+rest*pitch-GAP))

	func _notification(what: int) -> void:
		if what == NOTIFICATION_CHILD_ORDER_CHANGED:
			update_minimum_size()
		if what != NOTIFICATION_SORT_CHILDREN:
			return
		var width := floorf((size.x-14.)/3.)
		var y := 0.
		for i: int in get_child_count():
			var cell := get_child(i) as Control
			if podium and i<3:
				var x := [width+7.,0.,size.x-width]
				var lift := 0. if i==0 else 28.
				fit_child_in_rect(cell,Rect2(x[i],lift,size.x-2.*width-14. if i==0 else width,HEIGHT-lift))
				y = HEIGHT+GAP
			else:
				fit_child_in_rect(cell,Rect2(0.,y,size.x,pitch-GAP))
				y += pitch


class Selector extends Button:
	var chosen := false
	var emblem: Texture2D
	var direction := 0
	var to_top := false
	var boss := false
	var px := 22

	func _init(title: String,height: float,mode := "") -> void:
		custom_minimum_size.y = height
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		flat = true
		accessibility_name = title
		text = title
		clip_text = true
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if not mode.is_empty():
			boss = mode=="boss"
			emblem = STAR if mode=="story" else BattleArt.ART[mode]
			px = 25
		for state: String in ["normal","focus","disabled","pressed","hover","hover_pressed"]:
			add_theme_stylebox_override(state,StyleBoxEmpty.new())
			add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",Color.TRANSPARENT)
		add_theme_constant_override("outline_size",0)
		add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
		add_theme_font_size_override("font_size",px)

	func select(on: bool) -> void:
		chosen = on
		toggle_mode = true
		set_pressed_no_signal(on)
		queue_redraw()

	func _draw() -> void:
		var main := emblem!=null
		var r := Rect2(Vector2.ZERO,size)
		var down := is_pressed() and not toggle_mode
		var raised := has_focus() or is_hovered()
		var tint := GOLD if chosen else (JADE if direction!=0 else ICE)
		var rim := tint if chosen or raised or direction!=0 else STEEL
		var h := 13. if main else 9.
		Trim.band(self,r,h,rim,rim.darkened(0.4))
		Trim.band(self,r.grow(-2.),h-1.,NAVY,NAVY)
		if chosen:
			Trim.band(self,r.grow(-3.),h-2.,Color("fff2ac"),Color("e29a3e"))
			Trim.band(self,r.grow(-6.),h-4.,Color("ffefae"),Color("ffbb56"))
			draw_line(Vector2(h+1.,4.),Vector2(size.x-h-1.,4.),WHITE,1.5,true)
		else:
			var top := Color("364a74") if raised else Color("26395b")
			var bottom := Color("0d182e")
			if direction!=0:
				top = Color("1a686a")
				bottom = Color("103748")
			Trim.band(self,r.grow(-3.),h-2.,bottom if down else top,top if down else bottom)
		if main:
			for x: float in [-1.,1.]:
				for y: float in [-1.,1.]:
					var corner := Vector2(0. if x>0. else size.x,0. if y>0. else size.y)
					draw_set_transform(corner,0.,Vector2(x,y))
					draw_texture_rect_region(DETAILS,Rect2(0.,0.,52.,33.),Rect2(164.,0.,156.,98.),Color("ffca77") if chosen else Color("a6c3eb"))
			draw_set_transform(Vector2.ZERO)
		var tone := Color("3c200d") if chosen else (WHITE if raised else tint)
		var mid := size.y*0.5+(2. if down else 0.)
		var font := get_theme_font("font")
		var want := 48. if main else (26. if direction!=0 else 0.)
		var font_px := px
		var w := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px).x
		while w+want>size.x-16. and font_px>15:
			font_px -= 1
			w = font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px).x
		var start := floorf((size.x-w-want)*0.5)
		if main:
			if boss:
				draw_texture_rect_region(FLAG,Rect2(start-4.,mid-25.,45.,50.),Rect2(71.,24.,114.,127.))
			else:
				draw_texture_rect(emblem,Rect2(start-2.,mid-21.,42.,42.),false)
		elif direction!=0:
			var pt := Vector2(start+8.,mid)
			var d := Vector2(0,direction*4.)
			draw_polyline(PackedVector2Array([pt-d+Vector2.LEFT*7.,pt+d,pt-d+Vector2.RIGHT*7.]),tone,3.,true)
		var at := Vector2(start+want,roundf(mid+(font.get_ascent(font_px)-font.get_descent(font_px))*0.5))
		draw_string(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px,tone)
		if has_focus():
			draw_line(Vector2(16.,size.y-6.),Vector2(size.x-16.,size.y-6.),Color.WHITE,2.)


static func podium(c: Control,place: int,mine: bool) -> void:
	var tone: Color = MEDALS[place-1]
	var edge := JADE if mine else tone
	var mid := c.size.x*0.5
	var span: float = MEDAL_SIZES[place-1]
	var r := Rect2(Vector2(0.,35.),c.size-Vector2(0.,35.))
	var back: Color = [Color("932938"),Color("18396a"),Color("59302d")][place-1]
	Trim.band(c,r,22.,edge,edge.darkened(0.55))
	Trim.band(c,r.grow(-2.),21.,NAVY,NAVY)
	Trim.band(c,r.grow(-5.),20.,back,Color("0d1732"))
	var halo := Vector2(mid,span*0.48)
	var diam := mid*1.96
	c.draw_texture_rect(RAYS,Rect2(halo-Vector2.ONE*diam*0.5,Vector2.ONE*diam),false,Color(tone,0.55))
	Trim._halo(c,mid,halo.y,mid*2.,span,Color(tone,0.69))
	var y := c.size.y-112.
	Trim.band(c,Rect2(5.,y-10.,c.size.x-10.,111.),13.,Color("16434a") if mine else Color("080e20"),Color("122139"))
	for side: float in [-1.,1.]:
		c.draw_set_transform(Vector2(mid-side*mid,34.),0.,Vector2(side,1.))
		c.draw_texture_rect_region(DETAILS,Rect2(0.,0.,71.,45.),Rect2(164.,0.,156.,98.),edge)
		c.draw_set_transform(Vector2.ZERO)
		var end := Vector2(mid+side*(mid-12.),y-7.)
		c.draw_line(Vector2(mid,y-7.),end,Color(edge,0.82),1.4,true)
		Trim.stone(c,end,Vector2(5.,7.),edge)
	c.draw_texture_rect_region(WREATH,Rect2(0.,y,c.size.x,112.),Rect2((place-1)*600.,600.,600.,336.))
	if mine:
		Trim._halo(c,mid,c.size.y-9.,mid*1.72,17.,JADE)


static func insignia(cell: Control,place: int) -> void:
	var span: float = MEDAL_SIZES[place-1]
	var plate := TextureRect.new()
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	plate.texture = WREATH
	var gloss := ShaderMaterial.new()
	gloss.shader = REGALIA
	gloss.set_shader_parameter("rank_index",float(place-1))
	plate.material = gloss
	ShopSkin.place(cell,plate,-span*0.5,0.,span*0.5,span,Rect2(0.5,0,0,0))


static func line(c: Control,place: int,mine: bool) -> void:
	var r := Rect2(Vector2.ZERO,c.size)
	var a := Color("213454") if place%2==0 else Color("1a2b49")
	Trim.band(c,r,10.,JADE if mine else Color("405478"),Color("369896") if mine else Color("203552"))
	Trim.band(c,r.grow(-2. if mine else -1.),9.,Color("165358") if mine else a,Color("112f3e") if mine else a.darkened(0.34))
	if mine:
		Trim.stone(c,Vector2(5.,c.size.y*0.5),Vector2(5.,14.),JADE)
	var mid := c.size.y*0.5
	for side: float in [-1.,1.]:
		c.draw_line(Vector2(84.,mid+side*6.),Vector2(84.,mid+side*(mid-10.)),Color("7890b566"),1.)
	Trim.stone(c,Vector2(84.,mid),Vector2(3.5,6.),JADE if mine else STEEL)


static func inset(c: Control,tint: Color) -> void:
	var r := Rect2(Vector2.ZERO,c.size)
	Trim.band(c,r,15.,tint,tint.darkened(0.55))
	Trim.band(c,r.grow(-2.),14.,NAVY,NAVY)
	Trim.band(c,r.grow(-5.),12.,Color("1c3651"),Color("101a32"))
	for x: float in [-1.,1.]:
		for y: float in [-1.,1.]:
			var corner := Vector2(0. if x>0. else c.size.x,0. if y>0. else c.size.y)
			c.draw_set_transform(corner,0.,Vector2(x,y))
			c.draw_texture_rect_region(DETAILS,Rect2(0.,0.,77.,43.),Rect2(320.,0.,240.,154.),Color.WHITE)
	c.draw_set_transform(Vector2.ZERO)
	Trim._halo(c,c.size.x*0.23,c.size.y*0.5,c.size.x*0.52,c.size.y,Color(tint,0.13))


static func face_texture(id: String) -> Texture2D:
	var index := FACES.find(id)
	if index<0:
		return null
	var grid := load("res://art/collection/trim/rank_faces.png") as Texture2D
	if grid==null:
		return null
	var tex := AtlasTexture.new()
	tex.atlas = grid
	var cell := grid.get_size()/4.
	var origin := Vector2(index%4,floorf(index/4.))*cell
	tex.region = Rect2(origin,cell).grow(-2.)
	return tex


static func portrait(c: Control,art: Texture2D,mine: bool,place: int) -> void:
	var tex := art
	var center := c.size*0.5
	var offset := Vector2.ZERO
	var scale_uv := Vector2.ONE
	if tex is AtlasTexture:
		var crop := tex as AtlasTexture
		tex = crop.atlas
		offset = crop.region.position/tex.get_size()
		scale_uv = crop.region.size/tex.get_size()
	if tex!=null:
		var points := PackedVector2Array()
		var uv := PackedVector2Array()
		for i: int in 48:
			var pos := Vector2.RIGHT.rotated(i*TAU/48.)*0.5+Vector2(0.5,0.5)
			points.append(pos*c.size)
			uv.append(offset+scale_uv*pos)
		c.draw_polygon(points,PackedColorArray([Color.WHITE]),uv,tex)
	if place==0:
		c.draw_arc(center,center.y,0.,TAU,48,JADE if mine else Color("c9ac76"),2.,true)


static func chronometer(c: Control) -> void:
	var p := c.size*0.5+Vector2.DOWN*2.
	var tint := Color("aac4ed")
	c.draw_arc(p,10.,0.,TAU,32,tint,2.,true)
	c.draw_line(p,p+Vector2(0.,-6.),WHITE,2.,true)
	c.draw_line(p,p+Vector2(4.,2.),WHITE,2.,true)
	c.draw_circle(p,1.7,WHITE,true,-1.,true)
	c.draw_line(p+Vector2(-3.,-13.),p+Vector2(3.,-13.),tint,2.5,true)
