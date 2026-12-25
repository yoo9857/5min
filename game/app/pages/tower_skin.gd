## 타워 공방의 금속 테와 부품 등급. 정적인 배경과 입력 상태가 바뀌는 버튼은 따로 그린다.
extends RefCounted

const Trim := preload("res://game/ui/side_trim.gd")
const SCENE := preload("res://art/gacha/summon_bg.jpg")
const DIAL := preload("res://art/gacha/circle_outer.png")
const COMET := preload("res://art/gacha/spark_star.png")
const TOWER := preload("res://art/ui/icons/tower.png")
const KEY := preload("res://art/collection/trim/tower_choice.svg")
const ACTIVE := preload("res://art/collection/trim/tower_choice_on.svg")
const SOCKET := preload("res://art/collection/trim/forge_socket.svg")
const LEDGER := preload("res://art/collection/trim/forge_ledger.svg")
const RIMS := {"common":0,"rare":1,"epic":2,"legend":3}
const EQUIPPED_RIM := 4
const JOURNAL_RIM := 5
const HAMMER := preload("res://art/collection/trim/forge_hammer.svg")
const RECOMMEND := preload("res://art/collection/trim/forge_recommend.svg")
const Effects := preload("res://game/app/pages/combo_effects.gd")
const Action := preload("res://game/ui/lobby_button.gd")
const GEMS := {
	"legend": preload("res://art/collection/trim/forge_mark_legend.svg"), "epic": preload("res://art/collection/trim/forge_mark_epic.svg"),
	"rare": preload("res://art/collection/trim/forge_mark_rare.svg"), "common": preload("res://art/collection/trim/forge_mark_common.svg"),
}
const GOLD := Color("ffce68")
const LIGHT := Color("fff1bd")
const INK := Color("100d20")
const MINT := Color("87f9ce")
const METAL := Color("b57233")
const RANK := {"legend":Color("ffcf60"), "epic":Color("e6a5ff"), "rare":Color("83d9ff"), "common":Color("c7d5e7")}


static func face(selected: bool, down: bool) -> StyleBoxTexture:
	var look := StyleBoxTexture.new()
	look.texture = ACTIVE if selected else KEY
	for side: int in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		look.set_texture_margin(side, 16)
		look.set_content_margin(side, 0)
	if down:
		look.modulate_color = Color("9eb3ce")
	return look


static func button() -> Button:
	var b := Button.new()
	press_edges(b)
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 20)
	return b


## 글자와 장착 그림을 가리지 않도록 양쪽 모서리까지 빛을 보낸다. 누르고 있을 때는 끝점만 남긴다.
static func press_edges(b: Button) -> void:
	b.set_meta("no_click_fx",true)
	b.button_down.connect(_start_press.bind(b))
	b.draw.connect(_draw_press.bind(b))


static func _start_press(b: Button) -> void:
	var old := b.get_meta("rim_motion") as Tween if b.has_meta("rim_motion") else null
	if old!=null and old.is_valid():
		old.kill()
	var tw := b.create_tween()
	b.set_meta("rim_motion",tw)
	tw.tween_method(_progress.bind(b),0.,1.,0.24)


static func _progress(t: float, b: Button) -> void:
	b.set_meta("rim_phase",t)
	b.queue_redraw()


static func _draw_press(b: Button) -> void:
	var k := float(b.get_meta("rim_phase",1.))
	var down := b.get_draw_mode()==BaseButton.DRAW_PRESSED
	if (k>=1. and not down) or b.size.x<56.:
		return
	var t := 1.-(1.-k)*(1.-k)
	var strength := maxf(0.54 if down else 0.,1.-smoothstep(0.46,1.,k))
	var glow: Color = b.get_meta("rank_tint",LIGHT)
	var first := Color(glow,0.)
	var hot := Color(glow,strength)
	for side: float in [-1.,1.]:
		var path := Vector2(side*(b.size.x*0.5-17.),0.)
		for rail: int in 2:
			var y := 4. if rail==0 else b.size.y-6.
			if b is Action:
				y += 4. if down and rail==0 else (-3. if not down and rail==1 else 0.)
			var p := Vector2(b.size.x*0.5,y)
			var tip := p+path*t
			var start := p+path*maxf(0.,t-0.66)
			if t>0.01:
				b.draw_polyline_colors(PackedVector2Array([start,tip]),PackedColorArray([first,hot]),2.,true)
			b.draw_texture_rect(COMET,Rect2(tip-Vector2(21,9),Vector2(42,18)),false,hot)


## 작업대의 보기 전환은 한 줄의 탭으로, 보관함 도구는 작은 단추로 구분한다.
static func dropdown(label: String) -> Button:
	return option(label,false,true)


static func option(label: String, tab := false, arrow := false) -> Button:
	var b := Button.new()
	if not tab:
		press_edges(b)
	if arrow:
		b.set_meta("arrow",true)
	b.set_meta("workshop_tab",tab)
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	b.text = label
	b.accessibility_name = label
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size",21 if tab else 19)
	b.resized.connect(fit_button.bind(b,21 if tab else 19,20. if tab else 38.))
	mark(b,false)
	return b


## 보기 전환은 한 틀 안에 두고, 선택한 면만 황동으로 강조한다.
static func nav_rail(nav: HBoxContainer) -> void:
	var r := Rect2(Vector2.ZERO,nav.size)
	Trim.band(nav,r,12.,INK,INK)
	Trim.band(nav,r.grow(-1.),11.,Color("a9c2e4"),Color("495f85"))
	Trim.band(nav,r.grow(-3.),10.,Color("10192b"),INK)
	Trim.band(nav,r.grow(-4.),9.,Color("223452"),Color("0d162b"))
	for key: Button in nav.get_children():
		var area := key.get_rect()
		if not key.visible or area.size.x<24.:
			continue
		if key.get_meta("picked",false):
			var face_rect := area.grow(-3.)
			Trim.band(nav,face_rect,10.,LIGHT,Color("d78c42"))
			Trim.band(nav,face_rect.grow(-2.),8.,Color("654329"),INK)
			Trim.band(nav,face_rect.grow(-3.),7.,Color("325881"),Color("122846"))
			var p := Vector2(area.get_center().x,r.size.y-4.)
			nav.draw_texture_rect(COMET,Rect2(p-Vector2(40,8),Vector2(80,16)),false,GOLD)
		if area.position.x > 4.:
			var joint := Vector2(area.position.x-4.,r.size.y*0.5)
			var end := Vector2(0,joint.y-9.)
			nav.draw_line(joint-end,joint+end,Color("526987"),1.)
			Trim.band(nav,Rect2(joint-Vector2(4,4),Vector2(8,8)),4.,LIGHT,METAL)


static func _tint_option(b: Button, active: bool) -> void:
	var tab: bool = b.get_meta("workshop_tab")
	var ink := LIGHT if active else Color("cfdef0")
	for state: String in ["normal","hover","pressed","disabled"]:
		if tab:
			var color := Color.TRANSPARENT
			if state=="hover" or state=="pressed":
				color = Color("9acaee22") if state=="hover" else Color("010b2066")
			var style := UiTheme.box(color,color,0,0,9)
			style.expand_margin_left = -5.
			style.expand_margin_right = -5.
			style.expand_margin_top = -5.
			style.expand_margin_bottom = -5.
			b.add_theme_stylebox_override(state,style)
		else:
			var metal := face(active,state=="pressed")
			if b.has_meta("arrow"):
				metal.set_content_margin(SIDE_RIGHT,18.)
			if not active and state=="normal":
				metal.modulate_color = Color("a5b9d6")
			b.add_theme_stylebox_override(state,metal)
		var key := "font_color" if state=="normal" else "font_"+state+"_color"
		b.add_theme_color_override(key,ink if state!="hover" else LIGHT)
	b.add_theme_constant_override("outline_size",2)
	b.add_theme_color_override("font_outline_color",INK)


static func mark(b: Button, active: bool, accent := Color("fff2d9")) -> void:
	if b.has_meta("picked") and b.get_meta("picked") == active:
		return
	b.set_meta("picked", active)
	if b.has_meta("workshop_tab"):
		_tint_option(b,active)
		return
	var normal := face(active, false)
	var down := face(active, true)
	if b.has_meta("filter"):
		normal.modulate_color = Color("ebf5ff") if active else Color("7385a4")
		down.modulate_color = Color("8194ab") if active else Color("56617c")
	for state: String in ["normal","hover","disabled","pressed","hover_pressed"]:
		b.add_theme_stylebox_override(state, down if state.ends_with("pressed") else normal)
		b.add_theme_color_override("font_" + state + "_color" if state != "normal" else "font_color", LIGHT if active else accent)
	b.add_theme_constant_override("outline_size", 3)
	b.add_theme_color_override("font_outline_color", INK)


static func mount(c: Control, at: Vector2, diameter: float) -> void:
	var extent := Vector2.ONE*diameter
	c.draw_texture_rect(SOCKET,Rect2(at-extent*0.5,extent),false)


static func bay(b: Button) -> void:
	var active: bool = b.get_meta("picked",false)
	var at := Vector2(42.,b.size.y*0.5-1.)
	var diameter := minf(78.,b.size.y-10.)
	mount(b,at,diameter)
	var light := GOLD if active else Color("7085a9")
	Trim._halo(b,at.x,at.y,diameter,diameter,Color(light,0.7 if active else 0.32))
	if active:
		var mid := Vector2(b.size.x*0.5,b.size.y-5.)
		b.draw_colored_polygon(PackedVector2Array([mid-Vector2(9,7),mid+Vector2(9,-7),mid+Vector2(0,2)]),GOLD)
		b.draw_texture_rect(COMET,Rect2(mid-Vector2(29,14),Vector2(58,24)),false,LIGHT)


static func medallion(c: Control, recipe: String, at: Vector2, diameter: float) -> void:
	if not Effects.SETS.has(recipe):
		return
	var data: Array = Effects.SETS[recipe]
	var index: int = data[0]
	var extent := Vector2.ONE*diameter
	var source := Rect2(Vector2(index%4,floorf(index/4.))*256.,Vector2.ONE*256.)
	c.draw_circle(at,diameter*0.57,INK,true,-1.,true)
	c.draw_arc(at,diameter*0.52,0.,TAU,32,data[2],1.7,true)
	c.draw_texture_rect_region(Effects.CRESTS,Rect2(at-extent*0.5,extent),source)


static func set_strip(badge: Label) -> void:
	var box := face(false,false)
	box.texture_margin_top = 9
	box.texture_margin_bottom = 9
	badge.add_theme_stylebox_override("normal",box)
	badge.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	badge.draw.connect(func() -> void:
		medallion(badge,badge.get_meta("recipe",""),Vector2(20.,badge.size.y*0.5-1.),25.))
	badge.resized.connect(fit_strip.bind(badge))


static func fit_strip(badge: Label) -> void:
	var font := badge.get_theme_font("font")
	var px := 20
	while px>13 and font.get_string_size(badge.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>badge.size.x-78.:
		px -= 1
	badge.add_theme_font_size_override("font_size",px)
	badge.queue_redraw()


static func picture(tex: Texture2D) -> TextureRect:
	var pic := TextureRect.new()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture = tex
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return pic


static func fit_button(b: Button, max_px: int, pad := 20.) -> void:
	if b.has_meta("arrow"):
		pad = maxf(pad,48.)
	if b.size.x <= pad:
		return
	var px := max_px
	var font := b.get_theme_font("font")
	while px > 15 and font.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > b.size.x - pad:
		px -= 1
	if px != b.get_theme_font_size("font_size"):
		b.add_theme_font_size_override("font_size", px)


static func panel(c: Control, r: Rect2, cut: float, tint := Color("283e67")) -> void:
	Trim.band(c, r, cut, INK, INK)
	Trim.band(c, r.grow(-1), cut-1, LIGHT, METAL)
	Trim.band(c, r.grow(-3), cut-2, Color("553220"), INK)
	Trim.band(c, r.grow(-5), cut-4, tint, Color("0c142b"))
	Trim.band(c, r.grow(-7), cut-5, tint.darkened(0.22), Color("0d1328"))


static func stage(c: Control) -> void:
	var w := c.size.x
	var h := c.size.y
	if w < 230. or h < 100.:
		return
	var r := Rect2(Vector2.ZERO,c.size)
	panel(c, r, 23, Color("233e62"))
	var stage_w := roundf(w * 0.42)
	var floor_y := h - 46.
	var src_h := SCENE.get_height() * (h - 20.) / (stage_w * 1.76)
	var source := Rect2(0, SCENE.get_height() * 0.71 - src_h * (floor_y - 10.) / (h - 20.), SCENE.get_width(), src_h)
	c.draw_texture_rect_region(SCENE,Rect2(10,10,stage_w,h-20),source,Color("bdcfea"))
	var foot := Vector2(10 + stage_w*0.5, floor_y)
	var point := Vector2(foot.x,h*0.43)
	Trim._halo(c, point.x, point.y, stage_w, h*0.92, Color("50daff87"))
	c.draw_texture_rect(DIAL,Rect2(13,floor_y-27,stage_w-6,54),false,Color("91fffbce"))
	Trim._halo(c, foot.x, foot.y, stage_w, 68, Color("40ebff94"))
	Trim._halo(c, foot.x, foot.y+1, stage_w*0.63, 32, Color("04081eee"))
	var end := 11 + stage_w
	var fade := Color("172b47")
	c.draw_polygon(PackedVector2Array([Vector2(end-55,10), Vector2(end,10), Vector2(end,h-10), Vector2(end-55,h-10)]),
			PackedColorArray([Color(fade,0),fade,Color("0d1429"),Color(fade,0)]))
	for i: int in 12:
		var x := 29 + fposmod(63.3*i,stage_w-49)
		var y := 26 + fposmod(i*131.5,h-70)
		c.draw_texture_rect(COMET,Rect2(x-6,y-6,12,12),false,Color("ffeea6b2"))
	rim(c)


static func rim(c: Control) -> void:
	var frame := StoryArt.tex("frame_map")
	if frame != null:
		var corner := float(StoryArt.meta("frame_map").get("corner",198))
		Trim._skin(c,frame,Rect2(Vector2.ZERO,c.size),Vector2.ONE * corner,0.22,Color.WHITE)


static func seal(c: Control, pos: Vector2, locked: bool) -> void:
	if locked:
		for width: float in [6., 3.]:
			c.draw_arc(pos+Vector2.UP*2,5.,PI,TAU,12,INK if width>4. else LIGHT,width,true)
		Trim.band(c,Rect2(pos-Vector2(9,2),Vector2(18,14)),3,INK,INK)
		Trim.band(c,Rect2(pos-Vector2(7,0),Vector2(14,10)),2,LIGHT,Color("d49435"))
		c.draw_circle(pos+Vector2.DOWN*4,2,INK)
		c.draw_line(pos+Vector2.DOWN*4,pos+Vector2.DOWN*8,INK,2)
	else:
		Trim.band(c,Rect2(pos-Vector2(15,13),Vector2(30,25)),6,Color("52214a"),INK)
		for k: int in [-1,1]:
			var center := pos+Vector2(4*k,-4*k)
			var ring := PackedVector2Array([center+Vector2(-7,0),center+Vector2(0,-7),center+Vector2(7,0),center+Vector2(0,7),center+Vector2(-7,0)])
			c.draw_polyline(ring,INK,5.,true)
			c.draw_polyline(ring,LIGHT if k>0 else GOLD,2.5,true)
		c.draw_texture_rect(COMET,Rect2(pos-Vector2(7,8),Vector2(14,14)),false,GOLD)


static func stamp(c: Control, txt: String, r: Rect2, px: int, color: Color, paper := false) -> void:
	var font := c.get_theme_default_font()
	while px > 13 and font.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > r.size.x:
		px -= 1
	if px == 13 and font.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > r.size.x:
		while txt.length()>1 and font.get_string_size(txt+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > r.size.x:
			txt = txt.left(-1)
		txt += "…"
	var origin := Vector2(r.position.x,r.get_center().y+(font.get_ascent(px)-font.get_descent(px))*0.5).round()
	if not paper:
		c.draw_string_outline(font,origin,txt,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,px,4,INK)
	c.draw_string(font,origin,txt,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,px,color)


static func role(part: Dictionary) -> String:
	if TowerPage.ATTACK_KEYS.has(part.get("attack","")):
		return T.t(TowerPage.ATTACK_KEYS[part.attack])
	if str(part.get("element","")) != "":
		return Affinity.name_of(str(part.element))
	var mods := TowerCraft.parse_mods(str(part.get("mods","")))
	if mods.is_empty():
		return ""
	match str(mods[0].stat):
		"crit_chance": return T.t("tower.role.crit")
		"extra_targets": return T.t("tower.role.chain")
		"interval": return T.t("tower.role.speed")
		"range": return T.t("tower.stat.range")
		"damage": return T.t("tower.stat.damage")
		"slow_ratio", "slow_sec": return T.t("tower.attack.slow")
		"splash": return T.t("tower.role.blast")
	return ""


static func _line(c: Control, value: String, box: Rect2, px: int, tint: Color) -> float:
	var font := c.get_theme_default_font()
	var width := font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	while px > 13 and width > box.size.x:
		px -= 1
		width = font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var baseline := box.get_center().y+(font.get_ascent(px)-font.get_descent(px))*0.5
	c.draw_string(font,Vector2(box.position.x,baseline).round(),value,HORIZONTAL_ALIGNMENT_LEFT,box.size.x,px,tint)
	return width


## 원화 한 행은 336×94의 두 배. 원형 홈과 양 끝의 세공 비율을 지키고 글자 자리만 늘린다.
static func plate(c: Control, row: int, locked := false) -> float:
	var tint := Color("a3afc7") if locked else Color.WHITE
	var mode: int = c.get_draw_mode() if c is BaseButton else BaseButton.DRAW_NORMAL
	if mode==BaseButton.DRAW_PRESSED:
		tint *= Color("c4cde1")
	elif mode==BaseButton.DRAW_HOVER:
		tint *= Color(1.14,1.14,1.14)
	var y := row*200+6
	var w := c.size.x
	var h := c.size.y
	var ratio := minf(h/94.,w/205.)
	if absf(w-336.*ratio)<5.:
		c.draw_texture_rect_region(LEDGER,Rect2(Vector2.ZERO,c.size),Rect2(4,y,672,188),tint)
		return w/336.
	var left := roundf(122.*ratio)
	var right := roundf(80.*ratio)
	c.draw_texture_rect_region(LEDGER,Rect2(0,0,left,h),Rect2(4,y,244,188),tint)
	c.draw_texture_rect_region(LEDGER,Rect2(left,0,w-left-right,h),Rect2(248,y,268,188),tint)
	c.draw_texture_rect_region(LEDGER,Rect2(w-right,0,right,h),Rect2(516,y,160,188),tint)
	return ratio


static func cell(c: Button, item: Dictionary, art: Texture2D, equipped_text: String, compare: bool) -> void:
	var w := c.size.x
	var h := c.size.y
	if w < 140.:
		return
	var down := c.get_draw_mode() == BaseButton.DRAW_PRESSED
	var worn := bool(item.equipped)
	var locked := bool(item.locked)
	var tier: Color = RANK[item.rarity]
	var ratio := plate(c,EQUIPPED_RIM if worn else int(RIMS.get(item.rarity,0)),locked)
	var center := Vector2(48.*ratio,h*0.5)
	if art != null:
		var side := 63.*ratio
		var factor := side/maxi(art.get_width(),art.get_height())
		var extent := art.get_size()*factor*(0.94 if down else 1.)
		var pic := Rect2((center-extent*0.5).round(),extent)
		c.draw_texture_rect(art,Rect2(pic.position+Vector2(0,3),extent),false,Color("070b18be"))
		c.draw_texture_rect(art,pic,false,Color("95a3b9d5") if locked else Color.WHITE)
	var start := roundf(97.*ratio)+2.
	var reserved := 50. if locked or item.combo or worn else 18.
	var ink := LIGHT if worn else Color("acbcd1") if locked else Color("eff6ff")
	_line(c,item.name,Rect2(start,h*0.5-31.,w-start-reserved,30),22,ink)
	var y := h*0.5+15.
	var muted := Color("8095b2") if locked else Color("bccfe5")
	var rank := TowerPage.rarity_name(item.rarity)
	var used := _line(c,rank,Rect2(start,y-13.,90.,26.),17,muted if locked else tier)
	var detail := str(item.role)
	if worn:
		detail = equipped_text
		muted = GOLD
	elif compare and not locked:
		var delta := snappedf(float(item.delta),0.1)
		detail = T.t("tower.stat.dps")+" "+("±0" if is_zero_approx(delta) else "%+.1f" % delta)
		if not is_zero_approx(delta):
			muted = MINT if delta > 0. else Color("ffa59c")
	if not detail.is_empty():
		var x := start+used+12.
		c.draw_circle(Vector2(x,y),1.8,Color("7186a2"),true,-1.,true)
		_line(c,detail,Rect2(x+11.,y-13.,w-x-reserved-11.,26.),17,muted)
	var mark_at := Vector2(w-30.,h*0.5)
	if locked:
		seal(c,mark_at,true)
	elif item.combo:
		medallion(c,item.recipe,mark_at,32.)
	elif worn:
		c.draw_polyline(PackedVector2Array([mark_at+Vector2(-9,0),mark_at+Vector2(-3,6),mark_at+Vector2(9,-7)]),GOLD,3.,true)


static func stat_plate() -> Dictionary:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	frame.resized.connect(frame.queue_redraw)
	frame.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO,frame.size)
		Trim.band(frame,r,13,Color("06112a"),INK)
		Trim.band(frame,r.grow(-1),12,Color("779bca"),Color("3e5779"))
		Trim.band(frame,r.grow(-3),10,Color("11213d"),Color("080f20"))
		for x: float in [16.,r.end.x-16.]:
			frame.draw_line(Vector2(x-4,2),Vector2(x+4,2),GOLD,2.)
			frame.draw_line(Vector2(x-4,r.end.y-2),Vector2(x+4,r.end.y-2),METAL,2.))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation",3)
	frame.add_child(box)
	var style := frame.get_theme_stylebox("panel")
	style.content_margin_left = 15
	style.content_margin_right = 15
	style.content_margin_top = 10
	style.content_margin_bottom = 11
	return {"frame":frame, "box":box}


static func rule(upright: bool) -> ColorRect:
	var divider := ColorRect.new()
	divider.color = Color("dfc5975c")
	divider.custom_minimum_size = Vector2(1, 0) if upright else Vector2(0, 1)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return divider


static func chip(txt: String, filter := false) -> Button:
	var b := button()
	b.text = txt
	b.accessibility_name = txt
	b.resized.connect(fit_button.bind(b,19,16.))
	if filter:
		b.set_meta("filter",true)
		b.draw.connect(_engraving.bind(b))
	mark(b,false)
	return b


static func _engraving(b: Button) -> void:
	var accent: Color = b.get_meta("rank_tint",GOLD)
	var active: bool = b.get_meta("picked",false)
	var y := b.size.y-6.
	var mid := Vector2(b.size.x*0.5,y)
	if active or b.has_meta("rank_tint"):
		var ends := Color(accent,0.)
		var light := Color(accent,1. if active else 0.53)
		var rail := PackedVector2Array([Vector2(16.,y),mid,Vector2(b.size.x-16.,y)])
		b.draw_polyline_colors(rail,PackedColorArray([ends,light,ends]),2.,true)
	if active:
		b.draw_texture_rect(COMET,Rect2(mid-Vector2(34,10),Vector2(68,20)),false,accent)


static func action(b: Action, active: bool, label: String, symbol: Texture2D = HAMMER) -> void:
	b.symbol_size = 30 if symbol==RECOMMEND else 37
	b.display(Action.Face.ACTIVE if active else Action.Face.DEPLOY,label,null if active else symbol)
	b._symbol.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


static func tier_badge(b: Button, rarity: String) -> void:
	var gem := picture(GEMS[rarity])
	b.set_meta("rank_tint",RANK[rarity])
	var caption := ShopSkin.text(b.text,19,RANK[rarity],HORIZONTAL_ALIGNMENT_CENTER)
	b.text = ""
	b.add_child(gem)
	b.add_child(caption)
	b.set_meta("caption",caption)
	b.resized.connect(func() -> void:
		var font := caption.get_theme_font("font")
		var needed := font.get_string_size(caption.text,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
		var symbol := clampf(b.size.x-needed-16.,26.,43.)
		var available := maxf(1.,b.size.x-symbol-14.)
		var px := 19
		while px > 15 and font.get_string_size(caption.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > available:
			px -= 1
		var width := minf(available,font.get_string_size(caption.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+3.)
		var left := roundf((b.size.x-width-symbol)*0.5)
		gem.size = Vector2(symbol,32)
		gem.position = Vector2(left,b.size.y*0.5-16.)
		caption.position = Vector2(left+symbol,-1.)
		caption.size = Vector2(width,b.size.y)
		caption.add_theme_font_size_override("font_size",px))


static func scrollbar(bar: VScrollBar) -> void:
	bar.custom_minimum_size.x = 7.
	bar.add_theme_stylebox_override("scroll",UiTheme.box(Color("172841"),INK,1,0,3))
	for key: String in ["grabber","grabber_highlight","grabber_pressed"]:
		bar.add_theme_stylebox_override(key,UiTheme.box(GOLD if key!="grabber" else Color("b59764"),INK,1,0,3))


static func tag(txt: String, color: Color) -> Label:
	var label := UiTheme.label(txt,TowerPage.TAG_FONT,color)
	label.add_theme_stylebox_override("normal", UiTheme.box(color.lerp(Color("071124"),0.84),color.darkened(0.44),1,3,5))
	label.add_theme_constant_override("outline_size",2)
	return label


## 속성 이름표: 메달 + 이름, 속성의 색. pressed 를 주면 눌리는 이름표 (속성표 열기)
static func element_tag(id: String, pressed := Callable()) -> Label:
	var badge := ElementMedal.pin(tag(Affinity.name_of(id),Affinity.color(id)),id,TowerPage.TAG_FONT+4.0)
	if pressed.is_valid():
		badge.mouse_filter = Control.MOUSE_FILTER_STOP
		badge.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
				Sfx.play("click")
				pressed.call())
	return badge


static func wipe(container: Control) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


## 위쪽에는 현재 장착된 타워, 비교 판에는 교체로 바뀌는 특성만 표시한다.
static func traits(container: Container, after: Dictionary, before: Dictionary, compact := false) -> void:
	var equipped := before.is_empty()
	if equipped:
		before = after
	for stat: String in ["extra_targets", "splash", "crit_chance", "slow_ratio", "slow_sec", "ramp"]:
		var a := float(before[stat])
		var b := float(after[stat])
		if stat == "slow_sec":
			if compact:
				continue
			if float(before["slow_ratio"]) <= 0.0:
				a = 0.0
			if float(after["slow_ratio"]) <= 0.0:
				b = 0.0
		if (equipped and b <= 0.0) or (not equipped and is_equal_approx(a, b)):
			continue
		var caption := ""
		match stat:
			"extra_targets":
				caption = T.t("tower.trait.chain", [int(b)])
			"splash":
				caption = T.t("tower.trait.splash", [String.num(b, 2)])
			"slow_sec":
				caption = T.t("tower.trait.duration", [String.num(b, 2)])
			"slow_ratio":
				caption = T.t("tower.trait.slow", [String.num(b * 100.0, 1) + "%"])
			"crit_chance":
				caption = T.t("tower.trait.crit", [String.num(b * 100.0, 1) + "%"])
			"ramp":
				caption = T.t("tower.trait.ramp", [String.num(b * 100.0, 1) + "%"])
		if not equipped:
			caption = ("↑ " if b > a else "↓ ") + caption
		container.add_child(tag(caption, TowerPage.TAG_BONUS if b >= a else Color("f3a58c")))
