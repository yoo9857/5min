## 프로필과 로비에 쓰는 평생 혜택 표식. 단품과 패키지가 지급한 권리는 같은 방식으로 읽는다.
extends MarginContainer

const Trim := preload("res://game/ui/side_trim.gd")
const BADGE := preload("res://art/shop/vip_badge.svg")
const STANDARD := preload("res://art/collection/trim/lobby_ring.svg")
const GOLD := Color("ffdb85")
const CREAM := Color("fff3cd")
const INK := Color("1b0c24")
const MEDAL_WIDTH := 146.
var speed: ToggleSwitch
var _speed_row := HBoxContainer.new()
var _rule := ColorRect.new()


class Nameplate extends Control:
	const LEFT := 120.
	const RIGHT := 85.
	const DESIGN_HEIGHT := 90.
	var texture: Texture2D:
		set(value):
			if texture != value:
				texture = value
				queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		resized.connect(queue_redraw)

	func _draw() -> void:
		if texture == null or size.y <= 0. or size.x <= 0.:
			return
		if texture == STANDARD:
			draw_texture_rect(texture, Rect2(Vector2.ZERO, Vector2.ONE * size.y), false)
			return
		var factor := size.y / texture.get_height()
		var density := texture.get_height() / DESIGN_HEIGHT
		var width := size.x / factor
		var edge := minf(density, width / (LEFT + RIGHT))
		draw_set_transform(Vector2.ZERO, 0., Vector2.ONE * factor)
		RenderingServer.canvas_item_add_nine_patch(get_canvas_item(), Rect2(0, 0, width, texture.get_height()),
				Rect2(Vector2.ZERO, texture.get_size()), texture.get_rid(),
				Vector2(LEFT * edge, 0), Vector2(RIGHT * edge, 0))
		draw_set_transform(Vector2.ZERO)


class Glint extends Control:
	var portrait: bool
	var _tween: Tween
	var _phase := 1.0

	func _init(is_portrait: bool) -> void:
		portrait = is_portrait
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visibility_changed.connect(_appeared)

	func _appeared() -> void:
		if _tween != null:
			_tween.kill()
		_advance(1.)
		if is_visible_in_tree():
			_tween = create_tween()
			_tween.tween_method(_advance, 0., 1., 1.38 if portrait else 0.88)

	func _advance(t: float) -> void:
		_phase = t
		queue_redraw()

	func _draw() -> void:
		if _phase >= 1. or size.y < 1.:
			return
		var t := minf(_phase * 1.28, 1.) if portrait else _phase
		var center := Vector2(45, 42) if portrait else size * 0.5
		var radius := size.y * (0.37 if portrait else 0.46)
		var source := Vector2(center.x, 9.0 if portrait else center.y - 4)
		_flash(source, sin(PI * clampf(t / 0.52, 0., 1.)), 37.)
		for side: float in [-1., 1.]:
			var f := clampf((t - 0.11) / 0.54, 0., 1.)
			var arc := Vector2(sin(f * 2.18) * side, -cos(f * 2.18))
			var at := center + (arc if portrait else Vector2(f * 1.18 * side, -f * 0.5)) * radius
			_flash(at, sin(PI * f), 23.)
			for i: int in 3:
				var u := clampf((t - 0.23 - 0.092 * i) / 0.59, 0., 1.)
				var offset := Vector2(side * (0.62 + u * 0.49 + 0.16 * (i % 2)), 0.43 - u * 0.95 - i * 0.22)
				_flash(center + offset * radius, sin(PI * u), 8. + i * 2.)
		if portrait:
			var glide := clampf((t - 0.48) / 0.52, 0., 1.)
			_flash(Vector2(15 + 60 * glide, 68. - 4. * glide), sin(PI * glide), 23.)
			var sweep := smoothstep(0.31, 0.87, _phase)
			var x := lerpf(81., size.x - 28., sweep)
			var energy := sin(PI * sweep)
			_flash(Vector2(x, 17.5), energy, 21.)
			_flash(Vector2(x, 71.), energy * 0.73, 16.)
			_flash(Vector2(size.x - 10., 44.), sin(PI * smoothstep(0.72, 1., _phase)), 32.)
		else:
			_flash(center + Vector2(23, -29), sin(PI * clampf((t - 0.49) / 0.51, 0., 1.)), 30.)

	func _flash(point: Vector2, energy: float, width: float) -> void:
		if energy < 0.01:
			return
		var d := width * (0.45 + 0.55 * energy)
		var glow := Vector2(1.74, 1.32) * d
		var star := Vector2.ONE * d
		draw_texture_rect(ShopArt.LIGHT, Rect2(point - glow * 0.5, glow), false, Color(1., 0.68, 0.19, energy * 0.76))
		draw_texture_rect(ShopArt.FLARE, Rect2(point - star * 0.5, star), false, Color(1., 0.99, 0.83, energy))


static func member() -> bool:
	return Profile.has_perk("no_ads")


static func badge() -> Nameplate:
	var tag := Nameplate.new()
	tag.texture = BADGE
	tag.accessibility_name = T.t("settings.vip_title")
	return tag


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_theme_constant_override("margin_left",18)
	add_theme_constant_override("margin_right",29)
	add_theme_constant_override("margin_top",17)
	add_theme_constant_override("margin_bottom",14)
	custom_minimum_size.y = 160.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",21)
	add_child(row)
	var crest := VBoxContainer.new()
	crest.custom_minimum_size.x = MEDAL_WIDTH
	crest.alignment = BoxContainer.ALIGNMENT_CENTER
	crest.add_theme_constant_override("separation",1)
	row.add_child(crest)
	var medal := TextureRect.new()
	medal.texture = ShopArt.MEDAL
	medal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	medal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	medal.custom_minimum_size.y = 96
	medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crest.add_child(medal)
	ShopSkin.place(medal, Glint.new(false), 0, 0, 0, 0)
	var title := _text("settings.vip_title",23,GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ShopSkin.fit(title,23,18)
	crest.add_child(title)
	var details := VBoxContainer.new()
	details.alignment = BoxContainer.ALIGNMENT_CENTER
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation",6)
	row.add_child(details)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation",8)
	details.add_child(header)
	var ads := _text("shop.perk.no_ads",25,CREAM)
	ShopSkin.fit(ads,25,19)
	header.add_child(ads)
	var active := _text("settings.vip_active",20,Color("a2ffdf"))
	active.size_flags_horizontal = Control.SIZE_SHRINK_END
	active.clip_text = false
	active.add_theme_stylebox_override("normal",UiTheme.box(Color("113948"),Color("50958b"),1,6,8))
	header.add_child(active)
	if bool(GameDB.bal("ad_reward.vip_free",true)):
		var hint := _text("settings.vip_reward",19,Color("cbdcf6"))
		hint.clip_text = false
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		details.add_child(hint)
	_rule.color = Color("c9985266")
	_rule.custom_minimum_size.y = 2.
	details.add_child(_rule)
	_speed_row.add_theme_constant_override("separation",8)
	_speed_row.custom_minimum_size.y = 58
	details.add_child(_speed_row)
	var nameplate := _text("shop.perk.speed_x2",25,CREAM)
	ShopSkin.fit(nameplate,25,18)
	_speed_row.add_child(nameplate)
	speed = ToggleSwitch.create(bool(Profile.setting("battle_speed_x2")))
	speed.accessibility_name = nameplate.text
	_speed_row.add_child(speed)


func refresh(enabled: bool, fast: bool) -> void:
	visible = member()
	_rule.visible = enabled
	_speed_row.visible = enabled
	speed.on = fast


static func _text(key: String, px: int, color: Color) -> Label:
	var label := ShopSkin.text(T.t(key),px,color)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _draw() -> void:
	var r := Rect2(Vector2.ZERO,size)
	if size.x < 210.:
		return
	Trim.band(self,r,19,Color("703519"),Color("592419"))
	Trim.band(self,r.grow(-2.),18,Color("fff1b3"),Color("e9a442"))
	Trim.band(self,r.grow(-5.),16,INK,Color("301428"))
	Trim.band(self,r.grow(-7.),14,Color("354a70"),Color("1e274b"))
	Trim.band(self,r.grow(-9.),13,Color("233656"),Color("0b1229"))
	var mid := size.y*.5
	var x := 18.+MEDAL_WIDTH*.5
	var plate := Rect2(6,6,x*2.-20,size.y-12.)
	Trim.band(self,plate,16,Color("ad6733"),Color("d59956"))
	Trim.band(self,plate.grow(-2.),15,Color("4e0e32"),Color("2b0a23"))
	Trim.band(self,plate.grow(-5.),13,Color("9f2842"),Color("530f30"))
	Trim.band(self,plate.grow(-7.),12,Color("701735"),Color("280e24"))
	var seal := Vector2(x,mid-17)
	draw_texture_rect(ShopArt.RAYS,Rect2(seal-Vector2(76,61),Vector2(152,122)),false,Color("ffa14a45"))
	Trim._halo(self,x,seal.y,175,136,Color("ff9d4280"))
	for side: float in [-1.,1.]:
		var start := 0.0 if side > 0. else PI
		draw_arc(seal,56,start-0.80,start+0.80,32,Color("ffbf6382"),1.4,true)
		for i: int in 5:
			var direction := Vector2.from_angle(start-0.6+0.3*i)
			Trim.stone(self,seal+direction*61,Vector2(2.2,3.4) if i==2 else Vector2(1.3,1.8),GOLD)
		var top := Vector2(x+side*59,mid-10)
		draw_texture_rect(ShopArt.FLARE,Rect2(top-Vector2(9,9),Vector2(18,18)),false,Color("ffdd94"))
	for sign_y: int in [-1,1]:
		var anchor := Vector2(x*2.-14.,mid)
		var corner := anchor+Vector2(0,sign_y*(mid-21))
		var end := corner+Vector2(-14,14*sign_y)
		var rail := PackedVector2Array([anchor,corner,end,end-Vector2(22,0)])
		draw_polyline(rail,INK,4.0,true)
		draw_polyline(rail,Color("efb35d"),2.6,true)
		draw_line(end,end-Vector2(22,0),CREAM,1.0,true)
		Trim.stone(self,end-Vector2(22,0),Vector2(5,3),GOLD)
		Trim.stone(self,anchor+Vector2(0,sign_y*14.),Vector2(3,5),GOLD)
		var jewel := Vector2(size.x-14,mid+sign_y*(mid-14))
		draw_line(jewel,jewel-Vector2(0,sign_y*24),Color("b68040"),1.3,true)
		draw_line(jewel,jewel-Vector2(30,0),Color("b68040"),1.3,true)
		Trim.stone(self,jewel,Vector2(5,7),GOLD)
	Trim.stone(self,Vector2(x*2.-14.,mid),Vector2(8,12),GOLD)
	Trim.stone(self,Vector2(x*2.-14.,mid),Vector2(5,8),Color("fc4842"))
