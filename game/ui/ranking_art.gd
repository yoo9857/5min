## 랭킹 전용 금속 틀, 시상대와 목록. 순위는 응답 순서대로 보관하고 시상대의 위치만 바꾼다.
extends RefCounted

const Trim := preload("res://game/ui/side_trim.gd")
const BattleArt := preload("res://game/app/pages/story_shortcut.gd")
const Plate := preload("res://game/ui/gilt_plate.gd")
## 1 · 2 · 3위의 얼굴을 두르는 월계관 (art/ui/battle/prompts.json 의 rank_crests)
const CRESTS: Array[Texture2D] = [
	preload("res://art/ui/battle/crest_gold.png"),
	preload("res://art/ui/battle/crest_silver.png"),
	preload("res://art/ui/battle/crest_bronze.png"),
]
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
## 월계관을 그리는 크기 · 얼굴의 지름 · 얼굴 가운데의 높이
const CREST_SIZES := [198.,168.,157.]
const FACE_SIZES := [104.,98.,92.]
const FACE_AT := [100.,78.,75.]
## 월계관 그림에서 얼굴 구멍의 가운데 · 순위 숫자판 · 보석의 높이 (그림 높이의 비율)
const CREST_HOLE := [0.525,0.475,0.475]
const CREST_PLATE := [0.852,0.829,0.829]
const CREST_GEM := [0.2,0.112,0.112]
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
		Plate.dress(self,skin)

	func skin() -> String:
		return "key_gold" if chosen else "key_blue"

	func select(on: bool) -> void:
		chosen = on
		toggle_mode = true
		set_pressed_no_signal(on)
		queue_redraw()

	func _draw() -> void:
		var main := emblem!=null
		var raised := has_focus() or is_hovered()
		var tint := JADE if direction!=0 else ICE
		var tone := Color("3c200d") if chosen else (WHITE if raised else tint)
		var mid := size.y*0.5-1.
		var font := get_theme_font("font")
		var want := 48. if main else (26. if direction!=0 else 0.)
		var font_px := px
		var w := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px).x
		while w+want>size.x-(30. if main else 22.) and font_px>15:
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
		if chosen:
			Trim.lettering(self,font,at,text,font_px,true)
		else:
			draw_string_outline(font,at+Vector2(0.,2.),text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px,6,Color("03071cc0"))
			draw_string(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px,tone)
		if has_focus():
			Plate.fade(self,Rect2(16.,size.y-12.,size.x-32.,2.),Color.WHITE)


static func podium(c: Control,place: int,mine: bool) -> void:
	var tone: Color = MEDALS[place-1]
	var edge := JADE if mine else tone
	var mid := c.size.x*0.5
	var span: float = CREST_SIZES[place-1]
	var r := Rect2(Vector2(0.,35.),c.size-Vector2(0.,35.))
	var back: Color = [Color("932938"),Color("18396a"),Color("59302d")][place-1]
	if mine:
		Trim.band(c,r.grow(3.),24.,Color(JADE,0.75),Color(JADE,0.45))
	Plate.paint(c,"stat",r,Plate.STAT_SCALE)
	Trim.band(c,r.grow_individual(-9.,-9.,-9.,-9.),14.,Color(back,0.82),Color(back,0.0))
	var halo := Vector2(mid,FACE_AT[place-1])
	var diam := mid*1.96
	c.draw_texture_rect(RAYS,Rect2(halo-Vector2.ONE*diam*0.5,Vector2.ONE*diam),false,Color(tone,0.55))
	Trim._halo(c,mid,halo.y,mid*2.,span,Color(tone,0.69))
	var y := c.size.y-119.
	Plate.fade(c,Rect2(12.,y,c.size.x-24.,104.),Color(NAVY,0.62))
	Plate.fade(c,Rect2(12.,y,c.size.x-24.,1.6),Color(edge,0.8))
	if mine:
		Trim._halo(c,mid,c.size.y-9.,mid*1.72,17.,JADE)


static func insignia(cell: Control,place: int) -> void:
	var span: float = CREST_SIZES[place-1]
	var top: float = FACE_AT[place-1]-CREST_HOLE[place-1]*span
	var plate := TextureRect.new()
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	plate.texture = CRESTS[place-1]
	var gloss := ShaderMaterial.new()
	gloss.shader = REGALIA
	gloss.set_shader_parameter("phase",float(place-1))
	gloss.set_shader_parameter("gem",CREST_GEM[place-1])
	plate.material = gloss
	ShopSkin.place(cell,plate,-span*0.5,top,span*0.5,top+span,Rect2(0.5,0,0,0))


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
	Plate.paint(c,"stat",Rect2(Vector2.ZERO,c.size),Plate.STAT_SCALE)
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
