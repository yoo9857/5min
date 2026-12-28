## 한 화면에 전장 한 곳만 보관한다. 기본 그림은 준비되는 즉시 그리고, 큰 원화는 전환 중에만 사용한다.
extends "res://core/loading_view.gd"

const Trim := preload("res://game/ui/side_trim.gd")
const Background := preload("res://core/background.gd")
## 카드 원화 · 전장 쪽 스크립트는 이름이나 preload 로 부르지 않고 쓸 때 읽는다: 이 화면은 실행 직후 첫 장면이라, 이름으로 부르면
## 로비 · 전투의 그림 · 셰이더 수백 개가 별자리 하늘보다 먼저 읽혀 실행 직후 멈춘 그림만 보인다 (docs/PERFORMANCE.md). 장면은 Router 가 뒤에서 읽는다
const PAINT := "res://game/app/pages/summon_skin.gd"
const CARDS := "res://game/app/pages/collection_art.gd"
const Seal := preload("res://game/app/arrival_seal.gd")
const Breeze := preload("res://game/app/arrival_breeze.gd")
const BACKDROP_TINT := Color(0.36, 0.38, 0.55)
const Artwork := preload("res://game/app/arrival_cache.gd")
const Vault := preload("res://game/app/arrival_vault.gd")
const REVEAL := 1.08
## 첫 그림(heroes.webp)의 크기: 뒤에서 읽는 동안에도 자리를 안다
const PARTY := Vector2(900, 1599)
## 장면을 뒤에서 읽는 동안 진행 표시가 한 칸에 멈춰 보이지 않게, 실제 진행이 없어도 천천히 차오르는 몫 (이 초마다 남은 거리의 63%, 상한 CREEP_TOP)
const CREEP_SEC := 6.0
const CREEP_TOP := 0.6
## 조립: 앞 화면이 가볍게 지나갔으면(셰이더 준비가 없으면) 짧은 단계는 이 시간 안에서 한 화면에 이어서 한다.
## 단계마다 화면 한 장씩 기다리면 할 일이 없어도 스무 장 넘게(약 0.4초) 흘러간다
const MOUNT_USEC := 10000
const CALM_USEC := 35000
## 조립하기 전에 그림이 다 읽히기를 기다리는 가장 긴 시간 (그 뒤로는 그 자리에서 읽으며 간다)
const WAIT_ART_SEC := 3.0
const OPEN := 1.91
const FOCAL := {
	"priest":Vector3(65,460,64), "warlock":Vector3(193,387,64),
	"mage":Vector3(219,520,78), "frost_witch":Vector3(351,118,63),
	"archivist":Vector3(27,395,69), "pyromancer":Vector3(139,412,123)
}
const INK := Color("070f24")
const SKY := Color("77edff")
const GOLD := Color("ffcf70")
const CREAM := Color("fff4cb")
const ROOT := "res://art/app/launch/"
const FIELD := "res://art/raid/guide_field.png"
## 가로 화면: 이보다 옆으로 길면 가로 전용 구도. 타이틀은 왼쪽이 빈 지도인 가로 키아트, 출전은 갈 곳의 지도 위에 큰 용사 원화
const WIDE := 1.25
const PANORAMA := ROOT + "heroes_wide.webp"
const PARCHMENT := Color("f3d3b2")
const COCOA := Color("5b3019")
const SCENERY := "res://art/story/ch_%s.jpg"
const Panorama := preload("res://game/app/arrival_wide.gd")

var home := true
var first := false
var mode := ""
var caption := ""
var heading := ""
var subtitle := ""
var message := ""
var _age := 0.0
var _lit := 0.0
var _assembled := 0.0
var _waited := 0.0
var _mounted_at := 0
var _accent := SKY
var _night := INK
var _art: Texture2D
var _title: Texture2D
var _lettering := ""
var _dragon: AtlasTexture
var _font: Font
var _safe := {}
var _focus := Vector2(0.5,0.25)
var _poster := ""
var _pending: Array[String] = []
## 로비가 뜬 뒤 뒤에서 읽어 둔 전투 장면. 로비는 전투 코드를 부르지 않으므로 여기서 미리 읽지 않으면 첫 전투가 그만큼 늦게 열린다
var _field_scene: PackedScene
var _field_asked := false
var _snow := false
var _paper := ColorRect.new()
## 가로 화면: 가운데 세로 그림 양옆을 같은 그림을 아주 작게 줄였다 키운 흐린 판으로 채운다 (빈 남색 띠 대신)
var _backdrop := TextureRect.new()
var _blurred: Dictionary = {}
var _cache := Artwork.new()
var _wind := Breeze.new()
var _field := TextureRect.new()
var _spell := Vault.new()
var _veil := Control.new()
var _orbit := Vault.new()
var _sky := Vault.new()
var _figures := preload("res://game/app/arrival_figures.gd").new()
var _lights := preload("res://game/app/arrival_light.gd").new()
var _focal := Vector3.ZERO
var _element := SKY
var _rect := Rect2()
var _unit := 1.0
var _span := Vector2.ZERO
var _foot := 0.0
var _shade_dirty := true
var _wide := false
var _panorama := Panorama.new()
## 뒤에서 읽는 배경 지도, 큰 그림이 들어온 때 (서서히 나타나게)
var _scenery := ""
var _fresh := -1.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = true
	_field.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_field.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_field.self_modulate = Color("b2706e")
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.self_modulate = BACKDROP_TINT
	_backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for child: CanvasItem in [_paper, _backdrop, _field, _wind, _spell, _veil, _orbit, _figures, _sky]:
		child.show_behind_parent = child != _sky
		add_child(child)
		if child is Control:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_lights)
	_paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.draw.connect(_shade)
	resized.connect(_insets)
	_insets()
	set_process(false)


func _insets() -> void:
	_safe = SafeArea.margins(get_viewport())
	_shade_dirty = true
	if _font != null:
		_layout()


func begin(origin: String, destination: String, params: Dictionary) -> float:
	_release()
	_age = 0.0
	_lit = 0.0
	_assembled = 0.0
	_waited = 0.0
	_accent = SKY
	_night = INK
	_snow = false
	first = origin == "" or origin == Routes.BOOT
	home = destination != Routes.BATTLE
	suspend_target = not home or destination == Routes.LOBBY
	mount_lead = (0.35 if first else 0.16) if home else 0.88
	var lang := Profile.language()
	_font = UiTheme.font_for(lang)
	if _font == null:
		_font = get_theme_default_font()
	_wide = size.x >= size.y * WIDE
	if home:
		message = T.t("launch.home") if first else (T.t("launch.return") if origin == Routes.BATTLE else T.t("launch.lobby"))
		_home_art()
		_cache.lobby(Profile.selected_class())
		if first:
			_cache.spare()
		var logo := "res://art/app/logo_ko.png" if lang == "ko" else ROOT + "title_" + lang + ".webp"
		_lettering = logo if ResourceLoader.exists(logo) else ROOT + "title_en.webp"
		if Background.read(_lettering,"Texture2D") != OK:
			_title = load(_lettering)
			_lettering = ""
	else:
		_mission(params)
	_shade_dirty = true
	var family := (0 if first else 1) if home else (4 if _dragon != null else (2 if _snow else 3))
	_lights.aim(family,_accent if _focal.z == 0 else _element)
	_wind.tick(0.0)
	_layout()
	set_process(true)
	queue_redraw()
	return 2.55 if first else (0.0 if home else 1.05)


## 첫 그림은 커서 뒤에서 읽는다 (그동안 별자리 하늘이나 바탕색)
func _home_art() -> void:
	_wind.clear()
	_drop(_poster)
	_poster = ""
	_art = null
	var spread := _wide and ResourceLoader.exists(PANORAMA)
	var path := PANORAMA if spread else ROOT + "heroes.webp"
	_wind.rig("panorama" if spread else "party")
	if Background.read(path,"Texture2D") == OK:
		_poster = path
	else:
		_art = load(path)
	_lights.span_wide(spread)


func prepare(scene: Node) -> Callable:
	var entry: Object = scene.get("entry")
	if entry == null:
		return Callable()
	if scene.scene_file_path == Routes.LOBBY:
		entry.set("staged", true)
		return Callable()
	if scene.scene_file_path != Routes.BATTLE or OS.has_feature("web"):
		return Callable()
	var step: Callable = entry.call("prepare", scene)
	return step


func mount_step(scene: Node) -> bool:
	var entry: Object = scene.get("entry")
	if entry == null:
		return true
	var began := Time.get_ticks_usec()
	_cache.hurry()
	if not _cache.idle() and _waited < WAIT_ART_SEC:
		_waited += get_process_delta_time()
		return false
	var calm := began - _mounted_at < CALM_USEC
	var complete := bool(entry.call("advance", scene))
	while calm and not complete and not bool(entry.get("waiting")) and Time.get_ticks_usec() - began < MOUNT_USEC:
		complete = bool(entry.call("advance", scene))
	_mounted_at = Time.get_ticks_usec()
	if scene.scene_file_path == Routes.BATTLE and scene.get("raid") != null:
		message = T.t("boss.error.wait" if bool(entry.call("awaiting_receipt")) else "launch.go")
	_assembled = float(entry.call("completion"))
	return complete


func _mission(params: Dictionary) -> void:
	mode = str(params.get("mode", "story"))
	var hero := str(params.get("class_id",""))
	if not GameDB.classes.has(hero):
		hero = Profile.selected_class()
	message = T.t("launch.go")
	if mode == "boss":
		_accent = Color("ff8648")
		_night = Color("1b0d1c")
		_art = load(FIELD)
		_field.texture = _art
		_field.show()
		_dragon = RaidDragonView.picture(false)
		_cache.when_ready(_cache.raid.bind(hero))
		caption = T.t("side.boss")
		heading = T.t("boss.map")
		subtitle = T.t("boss.name")
		return
	var stage := str(params.get("stage_id", ""))
	if not GameDB.stages.has(stage):
		stage = Profile.current_stage()
	var chapter := str((GameDB.stages.get(stage,{}) as Dictionary).get("chapter","forest"))
	_snow = chapter == "pass"
	if mode == EndlessPlan.MODE:
		caption = T.t("side.endless")
		heading = T.t("endless.name")
		_accent = Color("cba0ff")
		_night = Color("120d2e")
		_snow = false
	else:
		caption = GameDB.stage_code(stage) + "    ·    " + T.data("chapter",chapter,"name","")
		heading = T.data("stage",stage,"name","")
		_accent = Color("94eeff") if _snow else Color("76ffe1")
		_night = Color("08162d") if _snow else Color("071b25")
	subtitle = T.t("class." + hero + ".name") + "   " + T.t("class." + hero + ".hero")
	var paint := load(PAINT) as Script
	_focus = paint.call("eyes", hero)
	_art = paint.call("portrait", hero)
	_wind.rig(hero)
	_cache.when_ready(_cache.night.bind(hero) if mode == EndlessPlan.MODE else _cache.terrain.bind(stage,hero))
	_focal = FOCAL.get(hero,Vector3.ZERO)
	_element = Color("ffaf60") if hero == "pyromancer" else _accent
	_wind.illuminate(_focal,_element,.83 if _focal.z>0. else 0.)
	_poster = str((load(CARDS) as Script).get_script_constant_map().get("ROOT", "")) + hero + ".png"
	if not ResourceLoader.exists(_poster) or Background.read(_poster,"Texture2D") != OK:
		_poster = ""
	_scenery = SCENERY % chapter
	if not _wide or not ResourceLoader.exists(_scenery) or Background.read(_scenery,"Texture2D") != OK:
		_scenery = ""


func _poll() -> void:
	var due := home and first and _age > REVEAL - 0.1
	if not _lettering.is_empty() and (due or ResourceLoader.load_threaded_get_status(_lettering) != ResourceLoader.THREAD_LOAD_IN_PROGRESS):
		_title = ResourceLoader.load_threaded_get(_lettering) as Texture2D
		_lettering = ""
	if not _scenery.is_empty() and ResourceLoader.load_threaded_get_status(_scenery) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		_panorama.scene = ResourceLoader.load_threaded_get(_scenery) as Texture2D
		_scenery = ""
	if _poster.is_empty():
		return
	var state := ResourceLoader.load_threaded_get_status(_poster)
	if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS and not due:
		return
	if state != ResourceLoader.THREAD_LOAD_FAILED:
		var art := ResourceLoader.load_threaded_get(_poster) as Texture2D
		if art != null:
			_art = art
			_fresh = _age
			_shade_dirty = true
	_poster = ""


func _drop(path: String) -> void:
	if not path.is_empty():
		_pending.append(path)


func _release() -> void:
	_cache.release(_pending)
	_blurred.clear()
	_drop(_poster)
	_drop(_scenery)
	_drop(_lettering)
	_poster = ""
	_lettering = ""
	_scenery = ""
	_fresh = -1.0
	_panorama.scene = null
	_backdrop.texture = null
	_backdrop.hide()
	_collect()
	_wind.clear()
	_lights.hide()
	_figures.clear()
	_field.hide()
	_field.texture = null
	_sky.hide()
	_orbit.hide()
	_spell.hide()
	_veil.hide()
	_focal = Vector3.ZERO
	_art = null
	_title = null
	_dragon = null
	_font = null
	caption = ""
	heading = ""
	subtitle = ""
	mode = ""


func _collect() -> void:
	for i: int in range(_pending.size()-1,-1,-1):
		var path := _pending[i]
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ResourceLoader.load_threaded_get(path)
			_pending.remove_at(i)


func finish() -> void:
	hide()
	_release()
	if home and not _field_asked:
		_field_asked = Background.read(Routes.BATTLE,"PackedScene") == OK
	set_process(not _idle())
	queue_redraw()


func _idle() -> bool:
	return _pending.is_empty() and (_field_scene != null or not _field_asked)


func _collect_field() -> void:
	if _field_asked and _field_scene == null and ResourceLoader.load_threaded_get_status(Routes.BATTLE) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		_field_scene = Background.take(Routes.BATTLE) as PackedScene
		_field_asked = _field_scene != null


func _process(delta: float) -> void:
	if not _pending.is_empty():
		_collect()
	_collect_field()
	if not visible:
		set_process(not _idle())
		return
	_poll()
	if not mounted and (not first or _age >= REVEAL):
		_cache.pump()
		if _age > .16:
			_cache.warm()
	var dt := minf(delta / maxf(Engine.time_scale, 0.01), 0.06)
	_age += dt
	var target := 1.0 if mounted else 0.08 + load_ratio * (0.78 if home else 0.49) + _assembled * (0.11 if home else 0.40)
	if not mounted:
		target = maxf(target, 0.08 + CREEP_TOP * (1.0 - exp(-_age / CREEP_SEC)))
	var speed := 7.5 if mounted else (0.41 if first else 0.80)
	_lit = move_toward(_lit, target, dt * speed)
	_wind.tick(dt)
	_layout()
	queue_redraw()


func _layout() -> void:
	if size.x < 10 or size.y < 10:
		return
	_unit = minf(size.x/720.0, size.y/1180.0)
	_span = size/_unit
	if _wide != (size.x >= size.y * WIDE):
		_wide = not _wide
		_shade_dirty = true
		if home:
			_home_art()
	_paper.color = _night
	if _wide and (_art != null or _poster == PANORAMA):
		_layout_wide()
		return
	_wind.melt(-1.0,-0.5)
	_backdrop.scale = Vector2.ONE
	_backdrop.self_modulate = BACKDROP_TINT
	_backdrop.visible = size.x > size.y and _art != null and _dragon == null
	if _backdrop.visible:
		_backdrop.texture = _blur(_art)
	var x := _span.x*0.5
	_foot = _span.y - maxf(66, float(_safe.bottom)/_unit + 34)
	var light_at := Vector2(-1,0)
	if first and _age < OPEN:
		_sky.sky(size,_age,1.0-smoothstep(REVEAL,OPEN,_age))
		if _age < REVEAL:
			return
	else:
		_sky.hide()
	if home:
		var extent := PARTY * minf(_span.y / 1510.0, 0.92)
		_rect = Rect2(Vector2(x-extent.x*0.5,maxf(0,(_span.y-extent.y)*0.5)),extent)
		if _art != null:
			_wind.place(_art,_rect,_unit,Color(Color.WHITE,_faded()))
		var t := _age-REVEAL if first else _age
		var sweep := clampf((t-.10)/.49,0.,1.)
		var beam := smoothstep(.02,.24,t)*(1.-smoothstep(.57,.78,t)) if first else 0.0
		var shine := Vector3(501.,826.,162.).lerp(Vector3(824.,1088.,193.),sweep)
		_wind.illuminate(shine,SKY.lerp(CREAM,sweep),beam)
		var arrival := smoothstep(.37,.814,t) if first else 1.0
		var hit := maxf(t-1.06,0.)
		var impact := sin(hit*15.0)*exp(-hit*9.4) if first else 0.0
		var mid := Vector2(x,_foot-273+33*(1.-arrival)-impact*7)
		_orbit.orbit(mid*_unit,(191.+22.*arrival+13.*impact)*_unit,_age,SKY,.34+.12*arrival)
		if _title != null:
			var width := minf(422.0,minf(341.,_span.y*.262)*_title.get_width()/_title.get_height())
			_figures.show_title(_title,mid*_unit,width*_unit*(.805+.195*arrival+.083*impact),t if first else t+1.03,arrival)
	else:
		if _dragon != null:
			_field.size = size
			light_at = Vector2(x,_span.y*0.365)
			_figures.show_dragon(_dragon,light_at*_unit,708*_unit,_age)
			_spell.orbit(Vector2(x,_span.y*0.365)*_unit,331*_unit,_age,Color("ff7536"),1.0)
		elif _art != null:
			var w := minf(maxf(720,_span.x),_span.y * 0.73)
			var extent := _art.get_size() * (w / _art.get_width())
			var top := minf(0.0, _span.y * 0.28 - w*1.5*_focus.y)
			_rect = Rect2(Vector2(x-w*0.5,top),extent)
			_wind.place(_art,_rect,_unit,Color("b0b5eb") if mode == EndlessPlan.MODE else Color.WHITE)
			if _focal.z > 0:
				light_at = _rect.position + Vector2(_focal.x,_focal.y)*w/408.0
				_spell.orbit(light_at*_unit,_focal.z*w/408.0*_unit,_age,_element,0.80)
		_orbit.orbit(Vector2(x,_foot+136)*_unit,316*_unit,_age,_accent,0.145)
	_lights.light(_age - REVEAL if first else _age,_span,_unit,_rect,light_at,Vector2(x,_foot-273))
	if _shade_dirty:
		_shade_dirty = false
		_veil.show()
		_veil.queue_redraw()


## 뒤에서 읽은 첫 그림이 들어온 뒤 드러난 정도
func _faded() -> float:
	return 1.0 if first or _fresh < 0.05 else smoothstep(0.0,0.24,_age-_fresh)


func _layout_wide() -> void:
	_foot = _span.y - maxf(66, float(_safe.bottom)/_unit + 34)
	_panorama.fit(_span, float(_safe.left)/_unit, float(_safe.right)/_unit, home)
	if first and _age < OPEN:
		_sky.sky(size,_age,1.0-smoothstep(REVEAL,OPEN,_age))
		if _age < REVEAL:
			return
	else:
		_sky.hide()
	var t := _age-REVEAL if first else _age
	var light_at := Vector2(-1,0)
	var badge := _panorama.badge
	if home:
		_backdrop.hide()
		if not _panorama.stacked:
			_paper.color = PARCHMENT
		_rect = _panorama.picture(Vector2(1.919,1))
		if _art != null:
			_wind.place(_art,_rect,_unit,Color(Color.WHITE,_faded()))
		var sweep := clampf((t-.10)/.49,0.,1.)
		var beam := smoothstep(.02,.24,t)*(1.-smoothstep(.57,.78,t)) if first else 0.0
		_wind.illuminate(Vector3(1040.,690.,150.).lerp(Vector3(1330.,830.,190.),sweep),SKY.lerp(CREAM,sweep),beam)
		var arrival := smoothstep(.37,.814,t) if first else 1.0
		var hit := maxf(t-1.06,0.)
		var impact := sin(hit*15.0)*exp(-hit*9.4) if first else 0.0
		if _title != null:
			_figures.show_title(_title,(badge+Vector2(0,40*(1.-arrival)-impact*8))*_unit,
					_panorama.logo_width(_title.get_size())*_unit*(.805+.195*arrival+.083*impact),t if first else t+1.03,arrival)
	else:
		_backdrop.visible = _dragon == null
		if _dragon != null:
			_field.size = size
			light_at = _panorama.lair
			_figures.show_dragon(_dragon,light_at*_unit,_panorama.wingspan*_unit,_age)
			_spell.orbit(light_at*_unit,_panorama.wingspan*.47*_unit,_age,Color("ff7536"),1.0)
		elif _art != null:
			_backdrop.texture = _panorama.scene if _panorama.scene != null else _blur(_art)
			_backdrop.self_modulate = (Color("7d6fc4") if mode == EndlessPlan.MODE else Color("a9b6cc")) if _panorama.scene != null else BACKDROP_TINT
			_backdrop.pivot_offset = size*.5
			_backdrop.scale = Vector2.ONE*(1.04+minf(_age,8.0)*.008)
			_rect = _panorama.figure(_art.get_size(),_focus)
			_wind.melt(0.0,0.34)
			_wind.place(_art,_rect,_unit,Color("c3c6f2") if mode == EndlessPlan.MODE else Color.WHITE)
			if _focal.z > 0:
				var k := _rect.size.x/408.0
				light_at = _rect.position + Vector2(_focal.x,_focal.y)*k
				_spell.orbit(light_at*_unit,_focal.z*k*_unit,_age,_element,0.80)
				_spell.visible = light_at.y < _span.y*.93
	_lights.light(t,_span,_unit,_rect,light_at,badge)
	if _shade_dirty:
		_shade_dirty = false
		_veil.show()
		_veil.queue_redraw()


func _shade() -> void:
	if _font == null:
		return
	_veil.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*_unit)
	if _wide and (_art != null or _poster == PANORAMA):
		_panorama.shade(_veil,_night,home,_dragon != null,_rect)
		return
	var clear := Color(_night,0)
	if home:
		var top := minf(_foot - 498,_rect.end.y-411)
		Trim.vignette(_veil, Rect2(0, top, _span.x, 411), clear, _night)
		_veil.draw_rect(Rect2(0, top+411, _span.x, _span.y-top-411),_night)
		Trim._halo(_veil,_span.x*.5,_foot-273,610,420,Color("032256ac"))
	else:
		if _dragon != null:
			Trim._halo(_veil,_span.x*.5,_span.y*.365,880,720,Color("ec390087"))
		elif _art != null:
			var y := minf(_foot-519,_rect.end.y-217)
			Trim.vignette(_veil,Rect2(0,y,_span.x,_rect.end.y-y),clear,_night)
		var base := _foot - 267
		Trim.vignette(_veil,Rect2(0,base-185,_span.x,259),clear,_night)
		_veil.draw_rect(Rect2(0,base+74,_span.x,_span.y-base-74),_night)


func _draw() -> void:
	if _font == null or size.x < 10 or size.y < 10 or (first and _age < REVEAL):
		return
	if _wide and (_art != null or _poster == PANORAMA):
		_draw_wide()
		return
	var x := _span.x*0.5
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*_unit)
	if home:
		_opening(_span)
	else:
		_campaign(_span,_foot)
	Seal.gauge(self,Vector2(x,_foot-52),_lit,_age,_accent)
	_text(message, Vector2(x, _foot - 9), 23, Color("d8eaff"), 610)
	draw_set_transform(Vector2.ZERO)


func _draw_wide() -> void:
	var plan := _panorama
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*_unit)
	if home:
		if _art != null:
			for p: Vector2 in Panorama.GLINTS:
				_spark(_rect.position + _rect.size*p, 40+24*sin(_age*4+p.y*16),CREAM)
	else:
		_banner(plan.crest,plan.gauge.x + Panorama.GAUGE_HALF*plan.gauge_scale - plan.crest.x)
	draw_set_transform(plan.gauge*_unit,0,Vector2.ONE*_unit*plan.gauge_scale)
	Seal.gauge(self,Vector2.ZERO,_lit,_age,_accent)
	draw_set_transform(Vector2.ZERO)
	if home:
		var bright := not plan.stacked
		_line(message,plan.gauge+Vector2(0,54),34,COCOA if bright else Color("d8eaff"),plan.column,HORIZONTAL_ALIGNMENT_CENTER,bright)
		return
	_line(caption,plan.words+Vector2(0,-104),42,_accent,plan.column)
	_line(heading,plan.words,112,CREAM,plan.column)
	_line(subtitle,plan.words+Vector2(0,98),38,Color("fee1a2"),plan.column)
	_line(message,Vector2(plan.words.x,plan.gauge.y+66),34,Color("d8eaff"),plan.column)


## 글 위의 수호검과 오른쪽으로 뻗는 빛줄기 (왼쪽 정렬이라 한쪽으로만)
func _banner(p: Vector2, reach: float) -> void:
	var mark := Vector2(154,108)
	var t := fposmod(_age*0.7,1.0)
	var half := (reach-90.0)*.5
	Seal.ray(self,p+Vector2(90+half,0),Vector2(half,0),Color("ffde92d0"))
	Seal.gleam(self,p+Vector2(100+half*1.8*t,0),13,Color(CREAM,sin(t*PI)))
	draw_texture_rect(Seal.BLADE,Rect2(p-mark*0.5,mark),false)
	Seal.gleam(self,p+Vector2(0,5),19+4*sin(_age*6),Color(SKY,0.8))


## 가로 화면의 글: 확대한 좌표가 아니라 실제 크기로 새겨 또렷하게. at = 왼쪽(또는 가운데) 끝의 세로 중심, 칸보다 길면 줄인다
func _line(word: String, at: Vector2, px: int, tint: Color, width: float, align := HORIZONTAL_ALIGNMENT_LEFT, light := false) -> void:
	var side := maxi(10,roundi(px*_unit))
	var room := width*_unit
	var measured := _font.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,side).x
	if measured > room:
		side = maxi(10,floori(side*room/measured))
	var origin := at*_unit + Vector2(-room*.5 if align == HORIZONTAL_ALIGNMENT_CENTER else 0.0,(_font.get_ascent(side)-_font.get_descent(side))*.5)
	draw_string_outline(_font,origin.round(),word,align,room,side,maxi(4,roundi(side*.17)),Color("fff1dacc") if light else Color("07081ccc"))
	draw_string(_font,origin.round(),word,align,room,side,tint)


func _opening(span: Vector2) -> void:
	_edges(_rect,span)
	for p: Vector2 in [Vector2(0.503,0.023),Vector2(0.106,0.433),Vector2(0.69,0.107),Vector2(0.951,0.212),Vector2(0.548,0.514)]:
		var point := _rect.position + _rect.size * p
		_spark(point, 32 + 22 * sin(_age*4+p.y*16),CREAM)


func _edges(r: Rect2, span: Vector2) -> void:
	var clear := Color(_night,0.0)
	if r.position.x > 0.0:
		Trim.vignette(self,Rect2(r.position.x,0,76,span.y),_night,clear,true)
		Trim.vignette(self,Rect2(r.end.x-76,0,76,span.y),clear,_night,true)
		if r.position.x > 33:
			for x: float in [r.position.x-9, r.end.x+9]:
				var p := Vector2(x,span.y*0.34)
				draw_line(Vector2(x,0),Vector2(x,span.y*0.82),Color(GOLD,0.46),1.2,true)
				Trim.stone(self,p,Vector2(8,19),GOLD)
				Trim.stone(self,p,Vector2(5,13),_accent)
				for s: int in [-1,1]:
					Trim.stone(self,p+Vector2(0,s*31),Vector2(3,6),GOLD)
	if r.position.y > 0.0:
		Trim.vignette(self,Rect2(0,r.position.y,span.x,130),_night,clear)


func _campaign(span: Vector2, foot: float) -> void:
	var x := span.x * 0.5
	if _dragon == null and _art != null:
		_edges(_rect,span)
	var base := foot - 267
	Trim._halo(self, x, base, 655, 286, Color(_accent,0.19))
	_decree(Vector2(x,base-104))
	_text(caption,Vector2(x,base-42),27,_accent,624)
	_text(heading,Vector2(x,base+20),56,CREAM,650)
	_text(subtitle,Vector2(x,base+79),25,Color("fee1a2"),586)


func _decree(p: Vector2) -> void:
	var mark := Vector2(134,94)
	var t := fposmod(_age*0.84,1.0)
	for s: float in [-1,1]:
		Seal.ray(self,p+Vector2(s*143,0),Vector2(90,0),Color("ffde92ed"))
		Seal.gleam(self,p+Vector2(s*(71+144*t),0),12,Color(CREAM,sin(t*PI)))
	draw_texture_rect(Seal.BLADE,Rect2(p-mark*0.5,mark),false)
	Seal.gleam(self,p+Vector2(0,4),17+4*sin(_age*6),Color(SKY,0.8))


func _text(word: String, p: Vector2, px: int, tint: Color, width: float) -> void:
	var measured := _font.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	if measured > width:
		px = maxi(14,floori(px * width / measured))
	var origin := (p + Vector2(-width*0.5,(_font.get_ascent(px)-_font.get_descent(px))*0.5)).round()
	draw_string_outline(_font,origin,word,HORIZONTAL_ALIGNMENT_CENTER,width,px,6,Color("07081cbc"))
	draw_string(_font,origin,word,HORIZONTAL_ALIGNMENT_CENTER,width,px,tint)


func _spark(p: Vector2, side: float, tint: Color) -> void:
	draw_texture_rect(Trim.STAR, Rect2(p-Vector2.ONE * side * 0.5, Vector2.ONE * side),false,tint)


## 흐린 판: 그림을 24px 폭으로 줄였다 두 배씩 네 번 키워 부드럽게 (그림마다 한 번)
func _blur(art: Texture2D) -> Texture2D:
	var key := art.get_rid()
	if not _blurred.has(key):
		var img := art.get_image()
		img.clear_mipmaps()
		if img.is_compressed():
			img.decompress()
		var tall := maxi(1, roundi(24.0 * img.get_height() / img.get_width()))
		img.resize(24, tall, Image.INTERPOLATE_TRILINEAR)
		for step: int in 4:
			img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_BILINEAR)
		_blurred[key] = ImageTexture.create_from_image(img)
	return _blurred[key]

